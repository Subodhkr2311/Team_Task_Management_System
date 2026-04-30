import 'package:flutter/foundation.dart';

import '../models/task_models.dart';
import '../services/api_client.dart';

class ProjectsProvider extends ChangeNotifier {
  ProjectsProvider(this._api);

  final ApiClient _api;

  List<Project> _projects = [];
  bool _loading = false;
  String? _error;

  List<Project> get projects => _projects;
  bool get isLoading => _loading;
  String? get error => _error;

  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final data = await _api.get('/projects') as List;
      _projects = data
          .map((e) => Project.fromJson(e as Map<String, dynamic>))
          .toList();
    } on ApiException catch (e) {
      _error = e.message;
    } catch (e) {
      _error = 'Failed to load projects';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<Project> create({required String name, String description = ''}) async {
    final data = await _api.post(
      '/projects',
      body: {'name': name, 'description': description},
    ) as Map<String, dynamic>;
    final project = Project.fromJson(data);
    _projects = [project, ..._projects];
    notifyListeners();
    return project;
  }

  Future<Project> update(
    String projectId, {
    String? name,
    String? description,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name;
    if (description != null) body['description'] = description;
    final data = await _api.patch('/projects/$projectId', body: body)
        as Map<String, dynamic>;
    final updated = Project.fromJson(data);
    _replace(updated);
    return updated;
  }

  Future<void> remove(String projectId) async {
    await _api.delete('/projects/$projectId');
    _projects = _projects.where((p) => p.id != projectId).toList();
    notifyListeners();
  }

  Future<Project> addMember(
    String projectId, {
    required String email,
    MemberRole role = MemberRole.member,
  }) async {
    final data = await _api.post(
      '/projects/$projectId/members',
      body: {'email': email, 'role': role.apiValue},
    ) as Map<String, dynamic>;
    final updated = Project.fromJson(data);
    _replace(updated);
    return updated;
  }

  Future<Project> updateMemberRole(
    String projectId, {
    required String memberUid,
    required MemberRole role,
  }) async {
    final data = await _api.patch(
      '/projects/$projectId/members/$memberUid',
      body: {'role': role.apiValue},
    ) as Map<String, dynamic>;
    final updated = Project.fromJson(data);
    _replace(updated);
    return updated;
  }

  Future<Project> removeMember(String projectId, String memberUid) async {
    final data = await _api.delete('/projects/$projectId/members/$memberUid')
        as Map<String, dynamic>;
    final updated = Project.fromJson(data);
    _replace(updated);
    return updated;
  }

  Project? byId(String id) {
    for (final p in _projects) {
      if (p.id == id) return p;
    }
    return null;
  }

  void _replace(Project p) {
    _projects = _projects.map((x) => x.id == p.id ? p : x).toList();
    notifyListeners();
  }
}
