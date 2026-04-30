import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_models.dart';
import '../providers/auth_provider.dart';
import '../providers/projects_provider.dart';
import '../providers/tasks_provider.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'projects_screen.dart';
import 'task_form_dialog.dart';

class ProjectDetailScreen extends StatefulWidget {
  const ProjectDetailScreen({super.key, required this.projectId});
  final String projectId;

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs = TabController(length: 2, vsync: this)
    ..addListener(() {
      if (mounted) setState(() {});
    });

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TasksProvider>().load(widget.projectId);
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ProjectsProvider>(
      builder: (context, projects, _) {
        final project = projects.byId(widget.projectId);
        if (project == null) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final uid = context.read<AuthProvider>().user?.uid ?? '';
        final isAdmin = project.isAdmin(uid);

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.folder_rounded,
                      color: AppColors.primary, size: 18),
                ),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(project.name, overflow: TextOverflow.ellipsis),
                ),
                const SizedBox(width: 10),
                RoleBadge(role: isAdmin ? MemberRole.admin : MemberRole.member),
              ],
            ),
            actions: [
              if (isAdmin)
                IconButton(
                  tooltip: 'Edit project',
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => ProjectFormDialog(project: project),
                  ),
                  icon: const Icon(Icons.edit_outlined),
                ),
              if (project.ownerId == uid)
                IconButton(
                  tooltip: 'Delete project',
                  onPressed: () => _confirmDelete(context, project),
                  icon: const Icon(Icons.delete_outline,
                      color: AppColors.danger),
                ),
              const SizedBox(width: 8),
            ],
            bottom: TabBar(
              controller: _tabs,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primary,
              indicatorSize: TabBarIndicatorSize.label,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
              tabs: const [
                Tab(text: 'Tasks'),
                Tab(text: 'Members'),
              ],
            ),
          ),
          floatingActionButton: isAdmin && _tabs.index == 0
              ? FloatingActionButton.extended(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => TaskFormDialog(project: project),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('New task'),
                )
              : null,
          body: TabBarView(
            controller: _tabs,
            children: [
              _TasksTab(project: project),
              _MembersTab(project: project),
            ],
          ),
        );
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context, Project project) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete project?'),
        content: Text(
          'This will permanently delete "${project.name}" and all its tasks. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await context.read<ProjectsProvider>().remove(project.id);
      if (mounted) {
        Navigator.of(context).maybePop();
        showAppSnack(context, 'Project deleted');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    }
  }
}

class _TasksTab extends StatelessWidget {
  const _TasksTab({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    return Consumer<TasksProvider>(
      builder: (context, tasks, _) {
        if (tasks.isLoading && tasks.tasks.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (tasks.error != null && tasks.tasks.isEmpty) {
          return EmptyState(
            icon: Icons.error_outline,
            title: 'Could not load tasks',
            message: tasks.error!,
            action: ElevatedButton(
              onPressed: () => tasks.load(project.id),
              child: const Text('Try again'),
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: () => tasks.load(project.id),
          color: AppColors.primary,
          child: LayoutBuilder(
            builder: (context, c) {
              if (c.maxWidth >= 1100) {
                return _TaskBoard(project: project);
              }
              return _TaskList(project: project);
            },
          ),
        );
      },
    );
  }
}

class _TaskBoard extends StatelessWidget {
  const _TaskBoard({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TasksProvider>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: TaskStatus.values.map((status) {
          final list = tasks.tasksByStatus(status);
          return Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: _StatusColumn(
                status: status,
                project: project,
                tasks: list,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _StatusColumn extends StatelessWidget {
  const _StatusColumn({
    required this.status,
    required this.project,
    required this.tasks,
  });

  final TaskStatus status;
  final Project project;
  final List<Task> tasks;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Row(
              children: [
                Icon(status.icon, size: 16, color: status.color),
                const SizedBox(width: 8),
                Text(
                  status.label,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    letterSpacing: 0.1,
                  ),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: status.color.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    tasks.length.toString(),
                    style: TextStyle(
                      color: status.color,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: tasks.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: Center(
                      child: Text(
                        'Drop tasks here',
                        style: TextStyle(color: AppColors.textMuted),
                      ),
                    ),
                  )
                : ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.all(10),
                    itemCount: tasks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) =>
                        _TaskTile(task: tasks[i], project: project),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TaskList extends StatelessWidget {
  const _TaskList({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<TasksProvider>();
    if (tasks.tasks.isEmpty) {
      final uid = context.read<AuthProvider>().user?.uid ?? '';
      final isAdmin = project.isAdmin(uid);
      return EmptyState(
        icon: Icons.assignment_outlined,
        title: 'No tasks yet',
        message: isAdmin
            ? 'Create your first task to get started.'
            : 'No tasks have been created in this project yet.',
        action: isAdmin
            ? ElevatedButton.icon(
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => TaskFormDialog(project: project),
                ),
                icon: const Icon(Icons.add),
                label: const Text('New task'),
              )
            : null,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
      itemCount: TaskStatus.values.length,
      separatorBuilder: (_, __) => const SizedBox(height: 16),
      itemBuilder: (_, i) {
        final status = TaskStatus.values[i];
        final list = tasks.tasksByStatus(status);
        if (list.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8, left: 4),
              child: Row(
                children: [
                  Icon(status.icon, size: 16, color: status.color),
                  const SizedBox(width: 8),
                  Text(
                    status.label,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    list.length.toString(),
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            ...list.map((t) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: _TaskTile(task: t, project: project),
                )),
          ],
        );
      },
    );
  }
}

class _TaskTile extends StatelessWidget {
  const _TaskTile({required this.task, required this.project});
  final Task task;
  final Project project;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final uid = context.read<AuthProvider>().user?.uid ?? '';
    final isAdmin = project.isAdmin(uid);
    final isAssignee = task.assigneeId == uid;
    final canEditStatus = isAdmin || isAssignee;

    final isDone = task.status == TaskStatus.done;
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => showDialog(
          context: context,
          builder: (_) => TaskFormDialog(project: project, task: task),
        ),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.border),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _CompleteCheckbox(
                    task: task,
                    enabled: canEditStatus,
                    onTap: canEditStatus
                        ? () => _toggleDone(context, task)
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      task.title,
                      style: t.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDone ? AppColors.textMuted : AppColors.textPrimary,
                        decoration: isDone ? TextDecoration.lineThrough : null,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (canEditStatus)
                    _StatusMenu(task: task)
                  else
                    StatusChip(status: task.status, compact: true),
                ],
              ),
              if (task.description.isNotEmpty) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 30),
                  child: Text(
                    task.description,
                    style: t.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 30),
                child: Row(
                  children: [
                    PriorityChip(priority: task.priority, compact: true),
                    const SizedBox(width: 6),
                    if (task.isOverdue) const OverdueChip(),
                    if (task.dueDate != null && !task.isOverdue)
                      _DueChip(due: task.dueDate!),
                    const Spacer(),
                    if (task.assigneeName != null)
                      Tooltip(
                        message: task.assigneeName!,
                        child: Avatar(
                          label: _initials(task.assigneeName!),
                          size: 22,
                        ),
                      )
                    else
                      Text(
                        'Unassigned',
                        style: t.bodySmall?.copyWith(color: AppColors.textMuted),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _toggleDone(BuildContext context, Task task) async {
    final newStatus = task.status == TaskStatus.done
        ? TaskStatus.inProgress
        : TaskStatus.done;
    try {
      await context.read<TasksProvider>().update(task.id, status: newStatus);
    } on ApiException catch (e) {
      if (context.mounted) {
        showAppSnack(context, e.message, isError: true);
      }
    }
  }

  String _initials(String s) {
    final parts = s.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts[0].substring(0, 1).toUpperCase();
    return (parts[0].substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }
}

class _CompleteCheckbox extends StatelessWidget {
  const _CompleteCheckbox({
    required this.task,
    required this.enabled,
    required this.onTap,
  });
  final Task task;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isDone = task.status == TaskStatus.done;
    return Tooltip(
      message: enabled
          ? (isDone ? 'Mark as in progress' : 'Mark as done')
          : 'Only the assignee or an admin can change status',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Icon(
            isDone ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 22,
            color: isDone
                ? AppColors.statusDone
                : (enabled ? AppColors.textSecondary : AppColors.textMuted),
          ),
        ),
      ),
    );
  }
}

class _StatusMenu extends StatelessWidget {
  const _StatusMenu({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<TaskStatus>(
      tooltip: 'Change status',
      offset: const Offset(0, 30),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(10),
        side: const BorderSide(color: AppColors.border),
      ),
      color: AppColors.surface,
      onSelected: (s) async {
        try {
          await context.read<TasksProvider>().update(task.id, status: s);
        } on ApiException catch (e) {
          if (context.mounted) {
            showAppSnack(context, e.message, isError: true);
          }
        }
      },
      itemBuilder: (_) => TaskStatus.values
          .map(
            (s) => PopupMenuItem<TaskStatus>(
              value: s,
              child: Row(
                children: [
                  Icon(s.icon, size: 16, color: s.color),
                  const SizedBox(width: 8),
                  Text(s.label),
                ],
              ),
            ),
          )
          .toList(),
      child: StatusChip(status: task.status, compact: true),
    );
  }
}

class _DueChip extends StatelessWidget {
  const _DueChip({required this.due});
  final DateTime due;
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceAlt,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.event_outlined, size: 12, color: AppColors.textSecondary),
          const SizedBox(width: 5),
          Text(
            formatDate(due),
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _MembersTab extends StatelessWidget {
  const _MembersTab({required this.project});
  final Project project;

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user?.uid ?? '';
    final isAdmin = project.isAdmin(uid);
    final t = Theme.of(context).textTheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Team members',
                      style: t.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    if (isAdmin)
                      ElevatedButton.icon(
                        onPressed: () => showDialog(
                          context: context,
                          builder: (_) =>
                              _AddMemberDialog(projectId: project.id),
                        ),
                        icon: const Icon(Icons.person_add_alt_1, size: 18),
                        label: const Text('Add member'),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Admins manage tasks and members. Members update their own tasks.',
                  style: t.bodyMedium
                      ?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                ...project.members.map(
                  (m) => _MemberRow(
                    project: project,
                    member: m,
                    canManage: isAdmin && m.uid != project.ownerId,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({
    required this.project,
    required this.member,
    required this.canManage,
  });
  final Project project;
  final ProjectMember member;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final isOwner = member.uid == project.ownerId;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Avatar(label: member.initials, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        member.displayLabel,
                        style: t.bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w700),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isOwner) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.accent.withOpacity(0.10),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: AppColors.accent.withOpacity(0.25)),
                        ),
                        child: const Text(
                          'Owner',
                          style: TextStyle(
                            color: AppColors.accent,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                if (member.email != null)
                  Text(
                    member.email!,
                    style: t.bodySmall?.copyWith(color: AppColors.textMuted),
                  ),
              ],
            ),
          ),
          RoleBadge(role: member.role),
          if (canManage) ...[
            const SizedBox(width: 8),
            PopupMenuButton<String>(
              tooltip: 'Manage',
              icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
                side: const BorderSide(color: AppColors.border),
              ),
              color: AppColors.surface,
              onSelected: (action) async {
                final provider = context.read<ProjectsProvider>();
                try {
                  if (action == 'make_admin') {
                    await provider.updateMemberRole(
                      project.id,
                      memberUid: member.uid,
                      role: MemberRole.admin,
                    );
                  } else if (action == 'make_member') {
                    await provider.updateMemberRole(
                      project.id,
                      memberUid: member.uid,
                      role: MemberRole.member,
                    );
                  } else if (action == 'remove') {
                    await provider.removeMember(project.id, member.uid);
                  }
                } on ApiException catch (e) {
                  if (context.mounted) {
                    showAppSnack(context, e.message, isError: true);
                  }
                }
              },
              itemBuilder: (_) => [
                if (member.role == MemberRole.member)
                  const PopupMenuItem(
                    value: 'make_admin',
                    child: Row(
                      children: [
                        Icon(Icons.shield_outlined, size: 18),
                        SizedBox(width: 10),
                        Text('Make admin'),
                      ],
                    ),
                  ),
                if (member.role == MemberRole.admin)
                  const PopupMenuItem(
                    value: 'make_member',
                    child: Row(
                      children: [
                        Icon(Icons.person_outline, size: 18),
                        SizedBox(width: 10),
                        Text('Make member'),
                      ],
                    ),
                  ),
                const PopupMenuItem(
                  value: 'remove',
                  child: Row(
                    children: [
                      Icon(Icons.person_remove_outlined,
                          size: 18, color: AppColors.danger),
                      SizedBox(width: 10),
                      Text('Remove from project',
                          style: TextStyle(color: AppColors.danger)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AddMemberDialog extends StatefulWidget {
  const _AddMemberDialog({required this.projectId});
  final String projectId;

  @override
  State<_AddMemberDialog> createState() => _AddMemberDialogState();
}

class _AddMemberDialogState extends State<_AddMemberDialog> {
  final _email = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  MemberRole _role = MemberRole.member;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final email = _email.text.trim().toLowerCase();
    final api = context.read<ApiClient>();
    final auth = context.read<AuthProvider>().service;
    final projects = context.read<ProjectsProvider>();
    try {
      final res = await api.post(
        '/projects/${widget.projectId}/invites',
        body: {'email': email, 'role': _role.apiValue},
      ) as Map<String, dynamic>;
      final added = res['added'] == true;
      final token = res['token'] as String?;

      if (added) {
        await projects.load();
        if (mounted) {
          Navigator.of(context).pop();
          showAppSnack(context, 'Added $email to the project');
        }
        return;
      }

      if (token != null && token.isNotEmpty) {
        final origin = Uri.base.origin;
        final continueUrl =
            '$origin/?invite=$token&email=${Uri.encodeComponent(email)}';
        try {
          await auth.sendInviteEmailLink(email: email, continueUrl: continueUrl);
          if (mounted) {
            Navigator.of(context).pop();
            showAppSnack(
              context,
              'Invite email sent to $email. They will be added when they sign in via the link.',
            );
          }
        } catch (e) {
          if (mounted) {
            Navigator.of(context).pop();
            await _showLinkFallback(context, '$origin/?invite=$token&email=${Uri.encodeComponent(email)}', email);
          }
        }
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } catch (e) {
      if (mounted) showAppSnack(context, 'Could not send invite: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showLinkFallback(BuildContext context, String url, String email) async {
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Email send failed — share this link'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Send this link to $email manually. They sign up/in, then are added to the project.'),
            const SizedBox(height: 12),
            SelectableText(url, style: const TextStyle(fontSize: 12)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Invite a member',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Existing users are added immediately. Otherwise, we email a sign-in link that joins them automatically.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                      height: 1.4),
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _email,
                  autofocus: true,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.alternate_email),
                  ),
                  validator: (v) {
                    final value = (v ?? '').trim();
                    if (value.isEmpty) return 'Email is required';
                    if (!value.contains('@')) return 'Enter a valid email';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                _RoleSelector(
                  value: _role,
                  onChanged: (r) => setState(() => _role = r),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed:
                          _busy ? null : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _busy ? null : _submit,
                      child: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text('Add member'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RoleSelector extends StatelessWidget {
  const _RoleSelector({required this.value, required this.onChanged});
  final MemberRole value;
  final ValueChanged<MemberRole> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: MemberRole.values.map((r) {
        final selected = value == r;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: r == MemberRole.values.last ? 0 : 8),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onChanged(r),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary.withOpacity(0.06) : AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: selected ? AppColors.primary : AppColors.border,
                    width: selected ? 1.4 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      r == MemberRole.admin
                          ? Icons.shield_outlined
                          : Icons.person_outline,
                      size: 18,
                      color: selected ? AppColors.primary : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      r.label,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: selected ? AppColors.primary : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}
