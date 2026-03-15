import 'package:flutter/material.dart';

import '../models/task.dart';
import '../models/user.dart';
import '../services/api_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiService _apiService = ApiService();

  late Future<void> _screenFuture;

  List<Task> _tasks = [];
  List<User> _users = [];

  String _selectedFilter = 'all';
  int? _selectedUserId;

  @override
  void initState() {
    super.initState();
    _screenFuture = _loadData();
  }

  Future<void> _loadData() async {
    try {
      final users = await _apiService.getUsers();
      final tasks = await _apiService.getTasks(userId: _selectedUserId);

      _users = users;
      _tasks = tasks;
    } catch (e) {
      throw Exception(_mapError(e));
    }
  }

  String _mapError(Object error) {
    final text = error.toString();
    if (text.startsWith('Exception: ')) {
      return text.replaceFirst('Exception: ', '');
    }
    return 'Сталася помилка: $text';
  }

  void _reloadData() {
    setState(() {
      _screenFuture = _loadData();
    });
  }

  List<Task> _getProcessedTasks() {
    List<Task> result = List.from(_tasks);

    if (_selectedFilter == 'completed') {
      result = result.where((task) => task.completed).toList();
    } else if (_selectedFilter == 'pending') {
      result = result.where((task) => !task.completed).toList();
    }

    return result;
  }

  String _getUserName(int userId) {
    final user = _users.cast<User?>().firstWhere(
      (user) => user?.id == userId,
      orElse: () => null,
    );

    return user?.name ?? 'Користувач #$userId';
  }

  void _showMessage(String text) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> _addTask({
    required String title,
    required int userId,
  }) async {
    try {
      final newTask = await _apiService.createTask(title: title, userId: userId);

      if (!mounted) return;

      setState(() {
        _tasks = [newTask, ..._tasks];
      });

      _showMessage('Задачу створено');
    } catch (e) {
      _showMessage(_mapError(e));
    }
  }

  Future<void> _editTask(Task task, String newTitle) async {
    try {
      final updatedTask = await _apiService.updateTask(
        task.copyWith(title: newTitle),
      );

      if (!mounted) return;

      final index = _tasks.indexWhere((item) => item.id == task.id);

      if (index != -1) {
        setState(() {
          _tasks[index] = updatedTask;
        });
      }

      _showMessage('Задачу оновлено');
    } catch (e) {
      _showMessage(_mapError(e));
    }
  }

  Future<void> _toggleTask(Task task, bool value) async {
    try {
      await _apiService.patchTaskStatus(
        id: task.id,
        completed: value,
      );

      if (!mounted) return;

      final index = _tasks.indexWhere((item) => item.id == task.id);

      if (index != -1) {
        setState(() {
          _tasks[index] = task.copyWith(completed: value);
        });
      }
    } catch (e) {
      _showMessage(_mapError(e));
    }
  }

  Future<void> _deleteTask(Task task) async {
    final index = _tasks.indexWhere((item) => item.id == task.id);

    if (index == -1) return;

    final removedTask = _tasks[index];

    setState(() {
      _tasks.removeAt(index);
    });

    try {
      await _apiService.deleteTask(task.id);

      if (!mounted) return;

      ScaffoldMessenger.of(context).clearSnackBars();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 3),
          content: Text('Задачу "${task.title}" видалено'),
          action: SnackBarAction(
            label: 'Скасувати',
            onPressed: () async {
              try {
                final restoredTask = await _apiService.createTask(
                  title: removedTask.title,
                  userId: removedTask.userId,
                );

                if (!mounted) return;

                setState(() {
                  _tasks.insert(index, restoredTask);
                });
              } catch (e) {
                _showMessage(_mapError(e));
              }
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _tasks.insert(index, removedTask);
      });

      _showMessage(_mapError(e));
    }
  }

  void _showAddTaskDialog() {
    if (_users.isEmpty) {
      _showMessage('Список користувачів ще не завантажено');
      return;
    }

    final titleController = TextEditingController();
    int selectedUserId = _selectedUserId ?? _users.first.id;

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Нова задача'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: titleController,
                      decoration: const InputDecoration(
                        labelText: 'Назва задачі',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      value: selectedUserId,
                      decoration: const InputDecoration(
                        labelText: 'Користувач',
                        border: OutlineInputBorder(),
                      ),
                      items: _users
                          .map(
                            (user) => DropdownMenuItem<int>(
                              value: user.id,
                              child: Text(user.name),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedUserId = value;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Скасувати'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final title = titleController.text.trim();

                    if (title.isEmpty) {
                      return;
                    }

                    Navigator.pop(context);

                    await _addTask(
                      title: title,
                      userId: selectedUserId,
                    );
                  },
                  child: const Text('Додати'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showEditTaskDialog(Task task) {
    final titleController = TextEditingController(text: task.title);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Редагування задачі'),
          content: TextField(
            controller: titleController,
            decoration: const InputDecoration(
              labelText: 'Нова назва',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Скасувати'),
            ),
            ElevatedButton(
              onPressed: () async {
                final newTitle = titleController.text.trim();

                if (newTitle.isEmpty) {
                  return;
                }

                Navigator.pop(context);
                await _editTask(task, newTitle);
              },
              child: const Text('Зберегти'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildErrorState(String message) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _reloadData,
              child: const Text('Спробувати ще раз'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('TODO менеджер'),
        actions: [
          IconButton(
            onPressed: _reloadData,
            icon: const Icon(Icons.refresh),
            tooltip: 'Оновити',
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddTaskDialog,
        child: const Icon(Icons.add),
      ),
      body: FutureBuilder<void>(
        future: _screenFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError) {
            return _buildErrorState(snapshot.error.toString().replaceFirst('Exception: ', ''));
          }

          final processedTasks = _getProcessedTasks();

          final totalCount = _tasks.length;
          final completedCount = _tasks.where((task) => task.completed).length;
          final pendingCount = totalCount - completedCount;

          return Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: Colors.blue.shade50,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _selectedUserId == null
                          ? 'Показано задачі всіх користувачів'
                          : 'Користувач: ${_getUserName(_selectedUserId!)}',
                    ),
                    const SizedBox(height: 6),
                    Text('Всього задач: $totalCount'),
                    Text('Виконано: $completedCount'),
                    Text('Невиконано: $pendingCount'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    DropdownButtonFormField<int?>(
                      value: _selectedUserId,
                      decoration: const InputDecoration(
                        labelText: 'Фільтр за користувачем',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem<int?>(
                          value: null,
                          child: Text('Усі користувачі'),
                        ),
                        ..._users.map(
                          (user) => DropdownMenuItem<int?>(
                            value: user.id,
                            child: Text(user.name),
                          ),
                        ),
                      ],
                      onChanged: (value) {
                        setState(() {
                          _selectedUserId = value;
                          _screenFuture = _loadData();
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _selectedFilter,
                      decoration: const InputDecoration(
                        labelText: 'Фільтр за статусом',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'all',
                          child: Text('Усі'),
                        ),
                        DropdownMenuItem(
                          value: 'completed',
                          child: Text('Виконані'),
                        ),
                        DropdownMenuItem(
                          value: 'pending',
                          child: Text('Невиконані'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value != null) {
                          setState(() {
                            _selectedFilter = value;
                          });
                        }
                      },
                    ),
                  ],
                ),
              ),
              Expanded(
                child: processedTasks.isEmpty
                    ? const Center(
                        child: Text('Немає задач за вибраними умовами'),
                      )
                    : ListView.builder(
                        itemCount: processedTasks.length,
                        itemBuilder: (context, index) {
                          final task = processedTasks[index];

                          return Dismissible(
                            key: ObjectKey(task),
                            direction: DismissDirection.endToStart,
                            background: Container(
                              color: Colors.red,
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.symmetric(horizontal: 20),
                              child: const Icon(
                                Icons.delete,
                                color: Colors.white,
                              ),
                            ),
                            onDismissed: (_) {
                              _deleteTask(task);
                            },
                            child: Card(
                              margin: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              child: ListTile(
                                leading: Checkbox(
                                  value: task.completed,
                                  onChanged: (value) {
                                    if (value != null) {
                                      _toggleTask(task, value);
                                    }
                                  },
                                ),
                                title: Text(
                                  task.title,
                                  style: TextStyle(
                                    decoration: task.completed
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Користувач: ${_getUserName(task.userId)}'),
                                    Text(
                                      task.completed
                                          ? 'Статус: виконано'
                                          : 'Статус: невиконано',
                                    ),
                                  ],
                                ),
                                trailing: IconButton(
                                  onPressed: () {
                                    _showEditTaskDialog(task);
                                  },
                                  icon: const Icon(Icons.edit),
                                  tooltip: 'Редагувати',
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}