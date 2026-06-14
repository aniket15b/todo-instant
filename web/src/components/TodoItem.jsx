export default function TodoItem({ todo, onToggle, onEdit, onDelete }) {
  return (
    <div className={`todo-item ${todo.completed ? 'completed' : ''}`}>
      <input
        type="checkbox"
        checked={todo.completed}
        onChange={() => onToggle(todo)}
      />
      <div className="todo-text" onClick={() => onEdit(todo)}>
        <span className="todo-title">{todo.title}</span>
        {todo.description && (
          <span className="todo-desc">{todo.description}</span>
        )}
      </div>
      <button className="btn-icon delete" onClick={() => onDelete(todo)} title="Delete">
        ✕
      </button>
    </div>
  );
}
