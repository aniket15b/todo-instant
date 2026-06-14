import 'package:flutter/material.dart';
import '../models/todo.dart';
import '../services/api_service.dart';
import '../widgets/todo_tile.dart';

class TodoListScreen extends StatefulWidget {
  final ApiService apiService;

  const TodoListScreen({super.key, required this.apiService});

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen>
    with WidgetsBindingObserver {
  List<Todo> _todos = [];
  DateTime? _lastSyncedAt;
  bool _isLoading = true;
  String? _error;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadTodos();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Auto-sync whenever the app resumes (user switches back from web).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadTodos();
    }
  }

  Future<void> _loadTodos() async {
    // Only show full-screen spinner on the very first load.
    if (_todos.isEmpty) {
      setState(() => _isLoading = true);
    }
    setState(() {
      _isSyncing = true;
      _error = null;
    });
    try {
      final result = await widget.apiService.sync(_todos, _lastSyncedAt);
      setState(() {
        _todos = result.todos.where((t) => !t.deleted).toList();
        _lastSyncedAt = result.syncedAt;
        _isLoading = false;
        _isSyncing = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _isSyncing = false;
        // Only show the full-screen error if we have no cached data.
        if (_todos.isEmpty) {
          _error = 'Could not connect to server. Working offline.';
        }
      });
      // Always show a snackbar so the user knows sync failed.
      if (mounted) {
        _showError('Sync failed — showing cached data. Check your connection.');
      }
    }
  }

  Future<void> _addTodo() async {
    final titleController = TextEditingController();
    final descController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Todo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'What needs to be done?',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descController,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
              ),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Add'),
          ),
        ],
      ),
    );

    if (result != true || titleController.text.trim().isEmpty) return;

    try {
      final todo = await widget.apiService.createTodo(
        titleController.text.trim(),
        descController.text.trim(),
      );
      setState(() => _todos.insert(0, todo));
    } catch (e) {
      _showError('Failed to create todo');
    }
  }

  Future<void> _toggleTodo(Todo todo) async {
    final updated = todo.copyWith(completed: !todo.completed);
    setState(() {
      final idx = _todos.indexWhere((t) => t.id == todo.id);
      if (idx != -1) _todos[idx] = updated;
    });
    try {
      await widget.apiService.updateTodo(updated);
    } catch (e) {
      // Revert on failure
      setState(() {
        final idx = _todos.indexWhere((t) => t.id == updated.id);
        if (idx != -1) _todos[idx] = todo;
      });
      _showError('Failed to update todo');
    }
  }

  Future<void> _deleteTodo(Todo todo) async {
    setState(() => _todos.removeWhere((t) => t.id == todo.id));
    try {
      await widget.apiService.deleteTodo(todo.id);
    } catch (e) {
      setState(() => _todos.insert(0, todo));
      _showError('Failed to delete todo');
    }
  }

  Future<void> _editTodo(Todo todo) async {
    final titleController = TextEditingController(text: todo.title);
    final descController = TextEditingController(text: todo.description);

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Todo'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleController,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descController,
              decoration: const InputDecoration(labelText: 'Description'),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (result != true || titleController.text.trim().isEmpty) return;

    final updated = todo.copyWith(
      title: titleController.text.trim(),
      description: descController.text.trim(),
    );

    setState(() {
      final idx = _todos.indexWhere((t) => t.id == todo.id);
      if (idx != -1) _todos[idx] = updated;
    });

    try {
      await widget.apiService.updateTodo(updated);
    } catch (e) {
      setState(() {
        final idx = _todos.indexWhere((t) => t.id == updated.id);
        if (idx != -1) _todos[idx] = todo;
      });
      _showError('Failed to update todo');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Todos'),
        actions: [
          if (_isSyncing)
            const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.sync),
              tooltip: 'Sync',
              onPressed: _loadTodos,
            ),
        ],
      ),
      body: _buildBody(),
      floatingActionButton: FloatingActionButton(
        onPressed: _addTodo,
        child: const Icon(Icons.add),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null && _todos.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off, size: 64, color: Colors.grey),
            const SizedBox(height: 16),
            Text(_error!, style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _loadTodos,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      );
    }

    if (_todos.isEmpty) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.checklist, size: 64, color: Colors.grey),
            SizedBox(height: 16),
            Text('No todos yet!', style: TextStyle(color: Colors.grey)),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadTodos,
      child: ListView.builder(
        itemCount: _todos.length,
        itemBuilder: (context, index) {
          final todo = _todos[index];
          return TodoTile(
            todo: todo,
            onTap: () => _editTodo(todo),
            onToggle: () => _toggleTodo(todo),
            onDelete: () => _deleteTodo(todo),
          );
        },
      ),
    );
  }
}
