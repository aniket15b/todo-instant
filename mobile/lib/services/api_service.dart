import 'dart:convert';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../models/todo.dart';

/// Returns the default base URL depending on the platform.
/// - Android emulator → 10.0.2.2 (the host machine)
/// - iOS simulator → localhost
/// - Physical device → you MUST pass baseUrl or set TODO_API_URL env var
String _defaultBaseUrl() {
  // Let the user override via environment or by passing baseUrl explicitly.
  if (Platform.environment['TODO_API_URL'] != null &&
      Platform.environment['TODO_API_URL']!.isNotEmpty) {
    return Platform.environment['TODO_API_URL']!;
  }
  // Auto-detect based on platform.
  if (!kIsWeb && Platform.isAndroid) {
    // Android emulator uses 10.0.2.2 to reach the host. Physical devices
    // need the LAN IP — set TODO_API_URL or pass baseUrl.
    return 'http://10.0.2.2:8000/api/todos/';
  }
  // iOS simulator, web, desktop — localhost works.
  return 'http://localhost:8000/api/todos/';
}

class ApiService {
  final Uri _baseUrl;
  final http.Client _client;

  ApiService({http.Client? client, String? baseUrl})
      : _baseUrl = (() {
          final raw = baseUrl ?? _defaultBaseUrl();
          return Uri.parse(raw.endsWith('/') ? raw : '$raw/');
        })(),
        _client = client ?? http.Client();

  /// Fetch all todos from the server.
  Future<List<Todo>> getTodos() async {
    final response = await _client.get(_baseUrl);
    if (response.statusCode == 200) {
      final List<dynamic> data = jsonDecode(response.body);
      return data.map((j) => Todo.fromJson(j as Map<String, dynamic>)).toList();
    }
    throw ApiException('Failed to fetch todos', response.statusCode);
  }

  /// Create a new todo.
  Future<Todo> createTodo(String title, String description) async {
    final response = await _client.post(
      _baseUrl,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'title': title, 'description': description}),
    );
    if (response.statusCode == 201) {
      return Todo.fromJson(jsonDecode(response.body));
    }
    throw ApiException('Failed to create todo', response.statusCode);
  }

  /// Update an existing todo.
  Future<Todo> updateTodo(Todo todo) async {
    final url = _baseUrl.resolve(todo.id);
    final response = await _client.put(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'title': todo.title,
        'description': todo.description,
        'completed': todo.completed,
      }),
    );
    if (response.statusCode == 200) {
      return Todo.fromJson(jsonDecode(response.body));
    }
    throw ApiException('Failed to update todo', response.statusCode);
  }

  /// Delete a todo (soft-delete).
  Future<void> deleteTodo(String id) async {
    final url = _baseUrl.resolve(id);
    final response = await _client.delete(url);
    if (response.statusCode != 204) {
      throw ApiException('Failed to delete todo', response.statusCode);
    }
  }

  /// Sync local todos with the server (last-write-wins).
  Future<SyncResult> sync(List<Todo> localTodos, DateTime? lastSyncedAt) async {
    final url = _baseUrl.resolve('sync');
    final response = await _client.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'client_todos': localTodos.map((t) => t.toJson()).toList(),
        'last_synced_at':
            lastSyncedAt?.toUtc().toIso8601String(),
      }),
    );
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final List<dynamic> todoList = data['todos'];
      return SyncResult(
        todos: todoList
            .map((j) => Todo.fromJson(j as Map<String, dynamic>))
            .toList(),
        syncedAt: DateTime.parse(data['synced_at']),
      );
    }
    throw ApiException('Sync failed', response.statusCode);
  }

  void dispose() {
    _client.close();
  }
}

class SyncResult {
  final List<Todo> todos;
  final DateTime syncedAt;

  SyncResult({required this.todos, required this.syncedAt});
}

class ApiException implements Exception {
  final String message;
  final int statusCode;

  ApiException(this.message, this.statusCode);

  @override
  String toString() => 'ApiException($statusCode): $message';
}
