# Todo Sync App

A full-stack todo application with **React** web frontend, **Flutter** mobile app, and a **FastAPI** Python backend that syncs between them.

## Project Structure

```
todo/
├── backend/                  # FastAPI Python backend
│   ├── app/
│   │   ├── main.py           # FastAPI app entry point + CORS
│   │   ├── database.py       # SQLite + SQLAlchemy setup
│   │   ├── models.py         # Todo DB model
│   │   ├── routes.py         # CRUD + sync API endpoints
│   │   └── schemas.py        # Pydantic request/response schemas
│   ├── requirements.txt
│   └── venv/                 # Python virtual environment
│
├── web/                      # React web frontend (Vite)
│   └── src/
│       ├── App.jsx           # App shell — sync on mount, error/loading states
│       ├── services/api.js   # HTTP client for backend API
│       └── components/
│           ├── TodoList.jsx  # Todo list with optimistic updates
│           ├── TodoItem.jsx  # Single todo row (checkbox, swipe-delete)
│           └── AddTodoDialog.jsx  # Modal for create/edit
│
└── mobile/                   # Flutter app (Android, iOS)
    └── lib/
        ├── main.dart                # App entry point (Material 3, dark mode)
        ├── models/todo.dart         # Todo data model with JSON serialization
        ├── services/api_service.dart # HTTP client (auto-detects localhost/10.0.2.2)
        ├── screens/todo_list_screen.dart  # Main todo list UI
        └── widgets/todo_tile.dart   # Dismissible todo row
```

## Getting Started

### 1. Backend (FastAPI)

```bash
cd backend
source venv/Scripts/activate   # macOS/Linux: source venv/bin/activate
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

API at **http://localhost:8000** — interactive docs at **http://localhost:8000/docs**.

### 2. React Web Frontend

```bash
cd web
npm install
npm run dev
```

Opens at **http://localhost:5173**. The API base URL is in `src/services/api.js`.

### 3. Flutter Mobile App

```bash
cd mobile
flutter pub get

# Android emulator
flutter run -d android

# iOS simulator (macOS only)
flutter run -d ios
```

The Flutter app auto-detects the correct API URL:
- Android emulator → `http://10.0.2.2:8000`
- iOS simulator → `http://localhost:8000`

For a physical device, update the `_baseUrl` in `lib/services/api_service.dart` to your machine's LAN IP.

## API Endpoints

| Method | Path | Description |
|--------|------|-------------|
| `GET` | `/api/todos/` | List all non-deleted todos |
| `POST` | `/api/todos/` | Create a new todo |
| `PUT` | `/api/todos/{id}` | Update a todo |
| `DELETE` | `/api/todos/{id}` | Soft-delete a todo |
| `POST` | `/api/todos/sync` | Sync client todos (last-write-wins) |

## Sync Strategy

The sync endpoint uses **last-write-wins** conflict resolution based on each todo's `updated_at` timestamp. The client sends its local todos, and the server merges them — keeping whichever side has the newer `updated_at`. Soft-deleted todos are included in sync responses so all clients can clean up.
