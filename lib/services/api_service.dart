import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/task.dart';
import '../models/user.dart';

class ApiService {
  static const String _baseUrl = 'https://jsonplaceholder.typicode.com';

  final http.Client _client;

  ApiService({http.Client? client}) : _client = client ?? http.Client();

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json; charset=UTF-8',
        'User-Agent': 'Flutter Todo App',
      };

  Future<List<Task>> getTasks({int? userId}) async {
    final uri = Uri.parse('$_baseUrl/todos').replace(
      queryParameters: userId != null ? {'userId': userId.toString()} : null,
    );

    final response = await _client.get(uri, headers: _headers);

    _checkResponse(response, 'Не вдалося завантажити задачі');

    final List<dynamic> data = jsonDecode(response.body);

    return data
        .map((item) => Task.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<List<User>> getUsers() async {
    final uri = Uri.parse('$_baseUrl/users');
    final response = await _client.get(uri, headers: _headers);

    _checkResponse(response, 'Не вдалося завантажити користувачів');

    final List<dynamic> data = jsonDecode(response.body);

    return data
        .map((item) => User.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<Task> createTask({
    required String title,
    required int userId,
  }) async {
    final uri = Uri.parse('$_baseUrl/todos');

    final response = await _client.post(
      uri,
      headers: _headers,
      body: jsonEncode({
        'title': title,
        'userId': userId,
        'completed': false,
      }),
    );

    _checkResponse(
      response,
      'Не вдалося створити задачу',
      allowedStatusCodes: [200, 201],
    );

    return Task.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<Task> updateTask(Task task) async {
    final uri = Uri.parse('$_baseUrl/todos/${task.id}');

    final response = await _client.put(
      uri,
      headers: _headers,
      body: jsonEncode(task.toJson()),
    );

    _checkResponse(response, 'Не вдалося оновити задачу');

    return Task.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<Task> patchTaskStatus({
    required int id,
    required bool completed,
  }) async {
    final uri = Uri.parse('$_baseUrl/todos/$id');

    final response = await _client.patch(
      uri,
      headers: _headers,
      body: jsonEncode({
        'completed': completed,
      }),
    );

    _checkResponse(response, 'Не вдалося оновити статус задачі');

    return Task.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
  }

  Future<bool> deleteTask(int id) async {
    final uri = Uri.parse('$_baseUrl/todos/$id');

    final response = await _client.delete(uri, headers: _headers);

    _checkResponse(response, 'Не вдалося видалити задачу');

    return true;
  }

  void _checkResponse(
    http.Response response,
    String errorMessage, {
    List<int> allowedStatusCodes = const [200],
  }) {
    if (!allowedStatusCodes.contains(response.statusCode)) {
      throw Exception('$errorMessage. Код: ${response.statusCode}');
    }
  }
}