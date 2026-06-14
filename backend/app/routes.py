from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException
from sqlalchemy.orm import Session

from app.database import get_db
from app.models import Todo
from app.schemas import TodoCreate, TodoOut, TodoUpdate, SyncPayload, SyncResponse, _ensure_utc

router = APIRouter(prefix="/api/todos", tags=["todos"])


@router.get("/", response_model=list[TodoOut])
def list_todos(db: Session = Depends(get_db)):
    """Return all non-deleted todos."""
    return db.query(Todo).filter(Todo.deleted == False).order_by(Todo.created_at.desc()).all()


@router.post("/", response_model=TodoOut, status_code=201)
def create_todo(payload: TodoCreate, db: Session = Depends(get_db)):
    """Create a new todo."""
    todo = Todo(title=payload.title, description=payload.description)
    db.add(todo)
    db.commit()
    db.refresh(todo)
    return todo


@router.put("/{todo_id}", response_model=TodoOut)
def update_todo(todo_id: str, payload: TodoUpdate, db: Session = Depends(get_db)):
    """Update an existing todo."""
    todo = db.query(Todo).filter(Todo.id == todo_id).first()
    if not todo:
        raise HTTPException(status_code=404, detail="Todo not found")

    update_data = payload.model_dump(exclude_unset=True)
    for key, value in update_data.items():
        setattr(todo, key, value)

    todo.updated_at = datetime.now(timezone.utc)
    db.commit()
    db.refresh(todo)
    return todo


@router.delete("/{todo_id}", status_code=204)
def delete_todo(todo_id: str, db: Session = Depends(get_db)):
    """Soft-delete a todo."""
    todo = db.query(Todo).filter(Todo.id == todo_id).first()
    if not todo:
        raise HTTPException(status_code=404, detail="Todo not found")

    todo.deleted = True
    todo.updated_at = datetime.now(timezone.utc)
    db.commit()
    return None


@router.post("/sync", response_model=SyncResponse)
def sync_todos(payload: SyncPayload, db: Session = Depends(get_db)):
    """Sync client todos with the server.

    Strategy: last-write-wins per todo based on updated_at, BUT a server-side
    delete always wins — a client that hasn't seen the deletion cannot
    accidentally resurrect a deleted todo.
    """
    now = datetime.now(timezone.utc)

    # Build a map of ALL server todos (including soft-deleted).
    server_todos: dict[str, Todo] = {t.id: t for t in db.query(Todo).all()}

    for client_todo in payload.client_todos:
        server_todo = server_todos.get(client_todo.id)

        if server_todo is None:
            # New todo from client — insert.
            new_todo = Todo(
                id=client_todo.id,
                title=client_todo.title,
                description=client_todo.description,
                completed=client_todo.completed,
                created_at=client_todo.created_at,
                updated_at=client_todo.updated_at,
                deleted=client_todo.deleted,
            )
            db.add(new_todo)
            # Also track it in our map so later client todos in the same batch
            # don't try to re-insert.
            server_todos[client_todo.id] = new_todo
        else:
            # Both exist — last-write-wins, but a server delete is sticky.
            client_updated = client_todo.updated_at
            server_updated = server_todo.updated_at

            if client_updated is None:
                continue

            # Rule 1: if the server already deleted this todo, the client
            # cannot resurrect it (even with a newer updated_at).
            if server_todo.deleted:
                continue

            # Rule 2: if the CLIENT says deleted, apply it regardless of
            # timestamp (deletes from any device win).
            if client_todo.deleted:
                server_todo.deleted = True
                server_todo.updated_at = now
                continue

            # Rule 3: for normal updates, last-write-wins.
            # Normalize both to UTC in case one side is offset-naive
            # (SQLite can return naive datetimes; clients may send naive).
            cmp_client = _ensure_utc(client_updated) if client_updated is not None else None
            cmp_server = _ensure_utc(server_updated) if server_updated is not None else None
            if cmp_server is None or (cmp_client is not None and cmp_client > cmp_server):
                server_todo.title = client_todo.title
                server_todo.description = client_todo.description
                server_todo.completed = client_todo.completed
                server_todo.updated_at = client_updated

    db.commit()

    # Return the full merged list (including soft-deleted so clients clean up).
    all_todos = db.query(Todo).order_by(Todo.created_at.desc()).all()
    return SyncResponse(
        todos=[TodoOut.model_validate(t) for t in all_todos],
        synced_at=now,
    )
