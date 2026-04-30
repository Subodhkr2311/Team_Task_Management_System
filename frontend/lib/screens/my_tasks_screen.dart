import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_models.dart';
import '../providers/my_tasks_provider.dart';
import '../providers/projects_provider.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'project_detail_screen.dart';

class MyTasksScreen extends StatefulWidget {
  const MyTasksScreen({super.key});

  @override
  State<MyTasksScreen> createState() => _MyTasksScreenState();
}

class _MyTasksScreenState extends State<MyTasksScreen> {
  TaskStatus? _filter;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<MyTasksProvider>().load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Consumer<MyTasksProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading && provider.tasks.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (provider.error != null && provider.tasks.isEmpty) {
          return EmptyState(
            icon: Icons.error_outline,
            title: 'Could not load tasks',
            message: provider.error!,
            action: ElevatedButton(
              onPressed: provider.load,
              child: const Text('Try again'),
            ),
          );
        }
        if (provider.tasks.isEmpty) {
          return const EmptyState(
            icon: Icons.task_alt_outlined,
            title: 'No tasks assigned to you',
            message: 'When an admin assigns a task to you, it will show up here so you can track and update it.',
          );
        }

        final filtered = _filter == null
            ? provider.tasks
            : provider.tasksByStatus(_filter!);
        final overdue = provider.tasks.where((x) => x.isOverdue).length;

        return RefreshIndicator(
          onRefresh: provider.load,
          color: AppColors.primary,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
            children: [
              Text(
                'My tasks',
                style: t.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tasks assigned to you across every project. ${provider.tasks.length} total · $overdue overdue.',
                style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterPill(
                      label: 'All',
                      count: provider.tasks.length,
                      selected: _filter == null,
                      onTap: () => setState(() => _filter = null),
                    ),
                    for (final s in TaskStatus.values)
                      Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: _FilterPill(
                          label: s.label,
                          count: provider.tasksByStatus(s).length,
                          color: s.color,
                          selected: _filter == s,
                          onTap: () => setState(() => _filter = s),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < filtered.length; i++) ...[
                      _MyTaskRow(task: filtered[i]),
                      if (i != filtered.length - 1)
                        const Divider(height: 1, color: AppColors.border),
                    ],
                    if (filtered.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 36),
                        child: Center(
                          child: Text(
                            'Nothing in this status.',
                            style: t.bodyMedium?.copyWith(color: AppColors.textMuted),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.color,
  });
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (color != null) ...[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.textPrimary,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withOpacity(0.15)
                    : AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                count.toString(),
                style: TextStyle(
                  color: selected ? Colors.white : AppColors.textSecondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyTaskRow extends StatelessWidget {
  const _MyTaskRow({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final project = context.read<ProjectsProvider>().byId(task.projectId);
    return InkWell(
      onTap: () {
        if (project == null) return;
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ProjectDetailScreen(projectId: project.id),
        ));
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _MyTaskCheckbox(task: task),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    task.title,
                    style: t.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: task.status == TaskStatus.done
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                      decoration: task.status == TaskStatus.done
                          ? TextDecoration.lineThrough
                          : null,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        project?.name ?? 'Project',
                        style: t.bodySmall?.copyWith(
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (task.dueDate != null)
                        Text(
                          '· due ${formatDate(task.dueDate)}',
                          style: t.bodySmall?.copyWith(
                            color: task.isOverdue
                                ? AppColors.overdue
                                : AppColors.textMuted,
                            fontWeight: task.isOverdue
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            PriorityChip(priority: task.priority, compact: true),
            const SizedBox(width: 8),
            _MyTaskStatusMenu(task: task),
          ],
        ),
      ),
    );
  }
}

class _MyTaskCheckbox extends StatelessWidget {
  const _MyTaskCheckbox({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final isDone = task.status == TaskStatus.done;
    return Tooltip(
      message: isDone ? 'Mark as in progress' : 'Mark as done',
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          final next = isDone ? TaskStatus.inProgress : TaskStatus.done;
          try {
            await context.read<MyTasksProvider>().updateStatus(task.id, next);
          } on ApiException catch (e) {
            if (context.mounted) showAppSnack(context, e.message, isError: true);
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Icon(
            isDone ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 24,
            color: isDone ? AppColors.statusDone : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _MyTaskStatusMenu extends StatelessWidget {
  const _MyTaskStatusMenu({required this.task});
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
          await context.read<MyTasksProvider>().updateStatus(task.id, s);
        } on ApiException catch (e) {
          if (context.mounted) showAppSnack(context, e.message, isError: true);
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

