import 'package:flutter/foundation.dart';

import '../models/task_models.dart';
import '../services/api_client.dart';

class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._api);

  final ApiClient _api;

  DashboardStats? _stats;
  bool _loading = false;
  String? _error;

  DashboardStats? get stats => _stats;
  bool get isLoading => _loading;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.get('/dashboard') as Map<String, dynamic>;
      _stats = DashboardStats.fromJson(data);
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Failed to load dashboard';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }
}
