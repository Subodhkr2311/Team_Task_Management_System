import 'package:flutter/foundation.dart';

import '../models/task_models.dart';
import '../services/api_client.dart';

class MyTasksProvider extends ChangeNotifier {
  MyTasksProvider(this._api);

  final ApiClient _api;

  List<Task> _tasks = [];
  bool _loading = false;
  String? _error;

  List<Task> get tasks => _tasks;
  bool get isLoading => _loading;
  String? get error => _error;

  List<Task> tasksByStatus(TaskStatus s) =>
      _tasks.where((t) => t.status == s).toList();

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.get('/me/tasks') as List;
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

  Future<void> updateStatus(String taskId, TaskStatus status) async {
    final res = await _api.patch('/tasks/$taskId', body: {'status': status.apiValue})
        as Map<String, dynamic>;
    final updated = Task.fromJson(res);
    _tasks = _tasks.map((t) => t.id == taskId ? updated : t).toList();
    notifyListeners();
  }
}
