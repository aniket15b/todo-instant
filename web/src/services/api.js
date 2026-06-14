// IMPORTANT: trailing slash avoids FastAPI 307 redirects
const BASE_URL = 'http://localhost:8000/api/todos/';

async function request(path, options = {}) {
  const url = `${BASE_URL}${path}`;
  const res = await fetch(url, {
    headers: { 'Content-Type': 'application/json' },
    ...options,
  });
  if (!res.ok) {
    const body = await res.text();
    throw new Error(`API error ${res.status}: ${body || res.statusText}`);
  }
  if (res.status === 204) return null;
  return res.json();
}

export async function getTodos() {
  return request('');
}

export async function createTodo(title, description) {
  return request('', {
    method: 'POST',
    body: JSON.stringify({ title, description }),
  });
}

export async function updateTodo(todo) {
  return request(todo.id, {
    method: 'PUT',
    body: JSON.stringify({
      title: todo.title,
      description: todo.description,
      completed: todo.completed,
    }),
  });
}

export async function deleteTodo(id) {
  return request(id, { method: 'DELETE' });
}

export async function syncTodos(clientTodos, lastSyncedAt) {
  return request('sync', {
    method: 'POST',
    body: JSON.stringify({
      client_todos: clientTodos,
      last_synced_at: lastSyncedAt ? new Date(lastSyncedAt).toISOString() : null,
    }),
  });
}
