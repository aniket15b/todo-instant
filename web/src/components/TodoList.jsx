import { useState } from 'react';
import TodoItem from './TodoItem';
import AddTodoDialog from './AddTodoDialog';
import * as api from '../services/api';

export default function TodoList({ todos, setTodos, lastSyncedAt, setLastSyncedAt, setError }) {
  const [editingTodo, setEditingTodo] = useState(null);
  const [showAdd, setShowAdd] = useState(false);

  const handleToggle = async (todo) => {
    const updated = { ...todo, completed: !todo.completed, updated_at: new Date().toISOString() };
    setTodos((prev) => prev.map((t) => (t.id === todo.id ? updated : t)));
    try {
      await api.updateTodo(updated);
    } catch {
      setTodos((prev) => prev.map((t) => (t.id === todo.id ? todo : t)));
      setError('Failed to update todo');
    }
  };

  const handleDelete = async (todo) => {
    setTodos((prev) => prev.filter((t) => t.id !== todo.id));
    try {
      await api.deleteTodo(todo.id);
    } catch {
      setTodos((prev) => [...prev, todo]);
      setError('Failed to delete todo');
    }
  };

  const handleSave = async (todo) => {
    setEditingTodo(null);
    setShowAdd(false);

    if (todo.id) {
      // Edit existing
      const updated = { ...todo, updated_at: new Date().toISOString() };
      setTodos((prev) => prev.map((t) => (t.id === todo.id ? updated : t)));
      try {
        await api.updateTodo(updated);
      } catch {
        setError('Failed to update todo');
      }
    } else {
      // Create new
      try {
        const created = await api.createTodo(todo.title, todo.description);
        setTodos((prev) => [created, ...prev]);
      } catch {
        setError('Failed to create todo');
      }
    }
  };

  return (
    <>
      <div className="todo-list">
        {todos.length === 0 ? (
          <div className="empty-state">
            <span className="empty-icon">📋</span>
            <p>No todos yet!</p>
          </div>
        ) : (
          todos.map((todo) => (
            <TodoItem
              key={todo.id}
              todo={todo}
              onToggle={handleToggle}
              onEdit={setEditingTodo}
              onDelete={handleDelete}
            />
          ))
        )}
      </div>

      <button className="fab" onClick={() => setShowAdd(true)} title="Add todo">
        +
      </button>

      {showAdd && (
        <AddTodoDialog
          onSave={handleSave}
          onClose={() => setShowAdd(false)}
        />
      )}

      {editingTodo && (
        <AddTodoDialog
          todo={editingTodo}
          onSave={handleSave}
          onClose={() => setEditingTodo(null)}
        />
      )}
    </>
  );
}
