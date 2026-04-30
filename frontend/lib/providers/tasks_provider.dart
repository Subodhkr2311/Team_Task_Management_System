import 'package:flutter/foundation.dart';

import '../models/task_models.dart';
import '../services/api_client.dart';

class TasksProvider extends ChangeNotifier {
  TasksProvider(this._api);

  final ApiClient _api;

  String? _projectId;
  List<Task> _tasks = [];
  bool _loading = false;
  String? _error;

  List<Task> get tasks => _tasks;
  bool get isLoading => _loading;
  String? get error => _error;

  List<Task> tasksByStatus(TaskStatus status) =>
      _tasks.where((t) => t.status == status).toList();

  Future<void> load(String projectId) async {
    _projectId = projectId;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.get('/projects/$projectId/tasks') as List;
      _tasks = data
          .map((e) => Task.fromJson(e as Map<String, dynamic>))
          .toList();
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Failed to load tasks';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<Task> create({
    required String projectId,
    required String title,
    String description = '',
    TaskStatus status = TaskStatus.todo,
    TaskPriority priority = TaskPriority.medium,
    String? assigneeId,
    DateTime? dueDate,
  }) async {
    final body = <String, dynamic>{
      'title': title,
      'description': description,
      'status': status.apiValue,
      'priority': priority.apiValue,
      if (assigneeId != null) 'assigneeId': assigneeId,
      if (dueDate != null) 'dueDate': dueDate.toUtc().toIso8601String(),
    };
    final data = await _api.post('/projects/$projectId/tasks', body: body)
        as Map<String, dynamic>;
    final task = Task.fromJson(data);
    _tasks = [task, ..._tasks];
    notifyListeners();
    return task;
  }

  Future<Task> update(
    String taskId, {
    String? title,
    String? description,
    TaskStatus? status,
    TaskPriority? priority,
    Object? assigneeId = _unset,
    Object? dueDate = _unset,
  }) async {
    final body = <String, dynamic>{};
    if (title != null) body['title'] = title;
    if (description != null) body['description'] = description;
    if (status != null) body['status'] = status.apiValue;
    if (priority != null) body['priority'] = priority.apiValue;
    if (assigneeId != _unset) {
      body['assigneeId'] = assigneeId;
    }
    if (dueDate != _unset) {
      body['dueDate'] =
          dueDate is DateTime ? dueDate.toUtc().toIso8601String() : null;
    }
    final data = await _api.patch('/tasks/$taskId', body: body)
        as Map<String, dynamic>;
    final task = Task.fromJson(data);
    _tasks = _tasks.map((t) => t.id == task.id ? task : t).toList();
    notifyListeners();
    return task;
  }

  Future<void> remove(String taskId) async {
    await _api.delete('/tasks/$taskId');
    _tasks = _tasks.where((t) => t.id != taskId).toList();
    notifyListeners();
  }

  void clear() {
    _projectId = null;
    _tasks = [];
    _error = null;
    notifyListeners();
  }

  static const _unset = Object();
}
