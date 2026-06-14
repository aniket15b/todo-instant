from datetime import datetime, timezone
from typing import Optional

from pydantic import BaseModel, Field, field_validator


def _ensure_utc(dt: datetime) -> datetime:
    """If datetime is naive, assume UTC and attach timezone info."""
    if dt.tzinfo is None:
        return dt.replace(tzinfo=timezone.utc)
    return dt


class TodoCreate(BaseModel):
    """Schema for creating a new todo."""
    title: str = Field(..., min_length=1, max_length=255)
    description: str = ""


class TodoUpdate(BaseModel):
    """Schema for updating an existing todo."""
    title: Optional[str] = Field(None, min_length=1, max_length=255)
    description: Optional[str] = None
    completed: Optional[bool] = None


class TodoOut(BaseModel):
    """Schema for todo response."""
    id: str
    title: str
    description: str
    completed: bool
    created_at: datetime
    updated_at: datetime
    deleted: bool

    model_config = {"from_attributes": True}

    @field_validator("created_at", "updated_at", mode="after")
    @classmethod
    def coerce_utc(cls, v: datetime) -> datetime:
        return _ensure_utc(v)


class SyncPayload(BaseModel):
    """Payload from a client requesting sync.

    The client sends its local todos and gets back the merged server state.
    """
    client_todos: list[TodoOut]
    last_synced_at: Optional[datetime] = None


class SyncResponse(BaseModel):
    """Server response after merging client and server todos."""
    todos: list[TodoOut]
    synced_at: datetime
