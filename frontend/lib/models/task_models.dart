import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum TaskStatus { todo, inProgress, review, done }

extension TaskStatusX on TaskStatus {
  String get apiValue {
    switch (this) {
      case TaskStatus.todo:
        return 'todo';
      case TaskStatus.inProgress:
        return 'in_progress';
      case TaskStatus.review:
        return 'review';
      case TaskStatus.done:
        return 'done';
    }
  }

  String get label {
    switch (this) {
      case TaskStatus.todo:
        return 'To do';
      case TaskStatus.inProgress:
        return 'In progress';
      case TaskStatus.review:
        return 'In review';
      case TaskStatus.done:
        return 'Done';
    }
  }

  Color get color {
    switch (this) {
      case TaskStatus.todo:
        return AppColors.statusTodo;
      case TaskStatus.inProgress:
        return AppColors.statusProgress;
      case TaskStatus.review:
        return AppColors.statusReview;
      case TaskStatus.done:
        return AppColors.statusDone;
    }
  }

  IconData get icon {
    switch (this) {
      case TaskStatus.todo:
        return Icons.radio_button_unchecked_outlined;
      case TaskStatus.inProgress:
        return Icons.timelapse_outlined;
      case TaskStatus.review:
        return Icons.rate_review_outlined;
      case TaskStatus.done:
        return Icons.check_circle_outline;
    }
  }

  static TaskStatus fromApi(String value) {
    switch (value) {
      case 'in_progress':
        return TaskStatus.inProgress;
      case 'review':
        return TaskStatus.review;
      case 'done':
        return TaskStatus.done;
      default:
        return TaskStatus.todo;
    }
  }
}

enum TaskPriority { low, medium, high }

extension TaskPriorityX on TaskPriority {
  String get apiValue => name;

  String get label {
    switch (this) {
      case TaskPriority.low:
        return 'Low';
      case TaskPriority.medium:
        return 'Medium';
      case TaskPriority.high:
        return 'High';
    }
  }

  Color get color {
    switch (this) {
      case TaskPriority.low:
        return AppColors.statusTodo;
      case TaskPriority.medium:
        return AppColors.statusProgress;
      case TaskPriority.high:
        return AppColors.danger;
    }
  }

  static TaskPriority fromApi(String value) {
    switch (value) {
      case 'high':
        return TaskPriority.high;
      case 'low':
        return TaskPriority.low;
      default:
        return TaskPriority.medium;
    }
  }
}

enum MemberRole { admin, member }

extension MemberRoleX on MemberRole {
  String get apiValue => name;
  String get label => this == MemberRole.admin ? 'Admin' : 'Member';

  static MemberRole fromApi(String value) =>
      value == 'admin' ? MemberRole.admin : MemberRole.member;
}

class ProjectMember {
  final String uid;
  final String? email;
  final String? displayName;
  final MemberRole role;

  const ProjectMember({
    required this.uid,
    required this.role,
    this.email,
    this.displayName,
  });

  String get displayLabel => displayName ?? email ?? uid;
  String get initials {
    final src = (displayName ?? email ?? '?').trim();
    if (src.isEmpty) return '?';
    final parts = src.split(RegExp(r'[\s@._-]+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return src.substring(0, 1).toUpperCase();
    if (parts.length == 1) return parts[0].substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  factory ProjectMember.fromJson(Map<String, dynamic> json) => ProjectMember(
        uid: json['uid'] as String,
        email: json['email'] as String?,
        displayName: json['displayName'] as String?,
        role: MemberRoleX.fromApi(json['role'] as String? ?? 'member'),
      );
}

class Project {
  final String id;
  final String name;
  final String description;
  final String ownerId;
  final List<ProjectMember> members;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Project({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
    required this.members,
    this.createdAt,
    this.updatedAt,
  });

  ProjectMember? memberByUid(String uid) {
    for (final m in members) {
      if (m.uid == uid) return m;
    }
    return null;
  }

  bool isAdmin(String uid) => memberByUid(uid)?.role == MemberRole.admin;
  bool isMember(String uid) => memberByUid(uid) != null;

  factory Project.fromJson(Map<String, dynamic> json) => Project(
        id: json['id'] as String,
        name: json['name'] as String,
        description: (json['description'] as String?) ?? '',
        ownerId: json['ownerId'] as String,
        members: ((json['members'] as List?) ?? const [])
            .map((m) => ProjectMember.fromJson(m as Map<String, dynamic>))
            .toList(),
        createdAt: _parseDate(json['createdAt']),
        updatedAt: _parseDate(json['updatedAt']),
      );
}

class Task {
  final String id;
  final String projectId;
  final String title;
  final String description;
  final TaskStatus status;
  final TaskPriority priority;
  final String? assigneeId;
  final String? assigneeName;
  final String createdBy;
  final DateTime? dueDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? completedAt;

  const Task({
    required this.id,
    required this.projectId,
    required this.title,
    required this.description,
    required this.status,
    required this.priority,
    required this.createdBy,
    this.assigneeId,
    this.assigneeName,
    this.dueDate,
    this.createdAt,
    this.updatedAt,
    this.completedAt,
  });

  bool get isOverdue {
    if (dueDate == null || status == TaskStatus.done) return false;
    return dueDate!.isBefore(DateTime.now());
  }

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: json['id'] as String,
        projectId: json['projectId'] as String,
        title: json['title'] as String,
        description: (json['description'] as String?) ?? '',
        status: TaskStatusX.fromApi(json['status'] as String? ?? 'todo'),
        priority: TaskPriorityX.fromApi(json['priority'] as String? ?? 'medium'),
        assigneeId: json['assigneeId'] as String?,
        assigneeName: json['assigneeName'] as String?,
        createdBy: json['createdBy'] as String? ?? '',
        dueDate: _parseDate(json['dueDate']),
        createdAt: _parseDate(json['createdAt']),
        updatedAt: _parseDate(json['updatedAt']),
        completedAt: _parseDate(json['completedAt']),
      );
}

class DashboardStats {
  final int totalProjects;
  final int totalTasks;
  final Map<TaskStatus, int> tasksByStatus;
  final int overdueTasks;
  final int myAssignedTasks;
  final List<Task> upcomingTasks;
  final Map<DateTime, int> dailyCompletions;

  const DashboardStats({
    required this.totalProjects,
    required this.totalTasks,
    required this.tasksByStatus,
    required this.overdueTasks,
    required this.myAssignedTasks,
    required this.upcomingTasks,
    required this.dailyCompletions,
  });

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    final raw = (json['tasksByStatus'] as Map?)?.cast<String, dynamic>() ?? {};
    final byStatus = <TaskStatus, int>{};
    for (final s in TaskStatus.values) {
      byStatus[s] = (raw[s.apiValue] as num?)?.toInt() ?? 0;
    }
    final dailyRaw = (json['dailyCompletions'] as Map?)?.cast<String, dynamic>() ?? {};
    final daily = <DateTime, int>{};
    for (final entry in dailyRaw.entries) {
      final parsed = DateTime.tryParse(entry.key);
      if (parsed == null) continue;
      daily[DateTime(parsed.year, parsed.month, parsed.day)] =
          (entry.value as num?)?.toInt() ?? 0;
    }
    return DashboardStats(
      totalProjects: (json['totalProjects'] as num?)?.toInt() ?? 0,
      totalTasks: (json['totalTasks'] as num?)?.toInt() ?? 0,
      tasksByStatus: byStatus,
      overdueTasks: (json['overdueTasks'] as num?)?.toInt() ?? 0,
      myAssignedTasks: (json['myAssignedTasks'] as num?)?.toInt() ?? 0,
      upcomingTasks: ((json['upcomingTasks'] as List?) ?? const [])
          .map((t) => Task.fromJson(t as Map<String, dynamic>))
          .toList(),
      dailyCompletions: daily,
    );
  }
}

DateTime? _parseDate(dynamic value) {
  if (value == null) return null;
  if (value is String) return DateTime.tryParse(value)?.toLocal();
  if (value is num) {
    return DateTime.fromMillisecondsSinceEpoch(value.toInt() * 1000).toLocal();
  }
  return null;
}
