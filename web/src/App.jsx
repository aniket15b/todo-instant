import { useState, useEffect, useCallback, useRef } from 'react';
import TodoList from './components/TodoList';
import * as api from './services/api';
import './App.css';

export default function App() {
  const [todos, setTodos] = useState([]);
  const [lastSyncedAt, setLastSyncedAt] = useState(null);
  const [loading, setLoading] = useState(true);
  const [syncing, setSyncing] = useState(false);
  const [error, setError] = useState(null);

  // Refs always hold the latest values, avoiding stale-closure bugs.
  const todosRef = useRef(todos);
  todosRef.current = todos;
  const lastSyncedAtRef = useRef(lastSyncedAt);
  lastSyncedAtRef.current = lastSyncedAt;

  const sync = useCallback(async (showLoader = true) => {
    if (showLoader) setLoading(true);
    setSyncing(true);
    setError(null);
    try {
      const result = await api.syncTodos(
        todosRef.current,
        lastSyncedAtRef.current,
      );
      setTodos(result.todos.filter((t) => !t.deleted));
      setLastSyncedAt(result.synced_at);
    } catch (e) {
      if (todosRef.current.length === 0) {
        setError('Could not connect to server. Make sure the backend is running on port 8000.');
      }
    } finally {
      setLoading(false);
      setSyncing(false);
    }
  }, []);

  useEffect(() => {
    sync();
  }, [sync]);

  return (
    <div className="app">
      <header className="app-header">
        <h1>Todos</h1>
        <button
          className={`btn-icon sync ${syncing ? 'spinning' : ''}`}
          onClick={() => sync(false)}
          disabled={syncing}
          title="Sync"
        >
          ↻
        </button>
      </header>

      {loading ? (
        <div className="center">
          <div className="spinner" />
        </div>
      ) : error ? (
        <div className="center">
          <div className="error-state">
            <span className="empty-icon">☁️</span>
            <p>{error}</p>
            <button className="btn-primary" onClick={() => sync(true)}>
              Retry
            </button>
          </div>
        </div>
      ) : (
        <TodoList
          todos={todos}
          setTodos={setTodos}
          lastSyncedAt={lastSyncedAt}
          setLastSyncedAt={setLastSyncedAt}
          setError={setError}
        />
      )}
    </div>
  );
}
