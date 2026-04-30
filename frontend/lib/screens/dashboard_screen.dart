import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_models.dart';
import '../providers/auth_provider.dart';
import '../providers/dashboard_provider.dart';
import '../providers/projects_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import '../widgets/heatmap.dart';
import 'project_detail_screen.dart';
import 'projects_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<DashboardProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading && provider.stats == null) {
          return const Center(child: CircularProgressIndicator());
        }
        if (provider.error != null && provider.stats == null) {
          return EmptyState(
            icon: Icons.error_outline,
            title: 'Could not load dashboard',
            message: provider.error!,
            action: ElevatedButton(
              onPressed: provider.load,
              child: const Text('Try again'),
            ),
          );
        }
        final stats = provider.stats!;
        final user = context.read<AuthProvider>().user;
        final firstName = (user?.displayName?.split(' ').first ??
                user?.email?.split('@').first ??
                'there')
            .trim();

        if (stats.totalProjects == 0) {
          return RefreshIndicator(
            onRefresh: provider.load,
            color: AppColors.primary,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
              children: [
                _GreetingHeader(firstName: firstName, lead: 'Let us set up your first workspace.'),
                const SizedBox(height: 24),
                _GettingStartedCard(),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: provider.load,
          color: AppColors.primary,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
            children: [
              _GreetingHeader(
                firstName: firstName,
                lead: 'Here is what is happening across your projects today.',
              ),
              const SizedBox(height: 24),
              _StatsGrid(stats: stats),
              const SizedBox(height: 24),
              ActivityHeatmap(dailyCompletions: stats.dailyCompletions),
              const SizedBox(height: 24),
              _UpcomingTasksCard(tasks: stats.upcomingTasks),
            ],
          ),
        );
      },
    );
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({required this.firstName, required this.lead});
  final String firstName;
  final String lead;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Hello, $firstName.',
          style: t.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          lead,
          style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.stats});
  final DashboardStats stats;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth > 1100
            ? 4
            : c.maxWidth > 760
                ? 3
                : c.maxWidth > 480
                    ? 2
                    : 1;
        return GridView.count(
          crossAxisCount: cols,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.9,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          children: [
            StatCard(
              label: 'Projects',
              value: stats.totalProjects.toString(),
              icon: Icons.folder_rounded,
              accent: AppColors.primary,
            ),
            StatCard(
              label: 'Total tasks',
              value: stats.totalTasks.toString(),
              icon: Icons.assignment_outlined,
              accent: AppColors.statusReview,
            ),
            StatCard(
              label: 'Assigned to me',
              value: stats.myAssignedTasks.toString(),
              icon: Icons.person_outline,
              accent: AppColors.accent,
            ),
            StatCard(
              label: 'Overdue',
              value: stats.overdueTasks.toString(),
              icon: Icons.warning_amber_rounded,
              accent: AppColors.overdue,
            ),
          ],
        );
      },
    );
  }
}

class _GettingStartedCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 56,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.rocket_launch_outlined,
                  color: Colors.white, size: 26),
            ),
            const SizedBox(height: 18),
            Text(
              'Get started in three steps',
              style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              'Create a project, invite your team, and start tracking work.',
              style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 22),
            _Step(
              number: '01',
              title: 'Create a project',
              body: 'Each project is a workspace your team shares. You become the project Admin.',
            ),
            _Step(
              number: '02',
              title: 'Invite team members',
              body: 'Open the project, switch to the Members tab, and add people by email. Promote any of them to Admin.',
            ),
            _Step(
              number: '03',
              title: 'Create and assign tasks',
              body: 'Set status, priority, assignee, and a due date. Members can update status of tasks assigned to them.',
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                ElevatedButton.icon(
                  onPressed: () => showDialog(
                    context: context,
                    builder: (_) => const ProjectFormDialog(),
                  ),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Create your first project'),
                ),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).maybePop(),
                  icon: const Icon(Icons.menu_book_outlined, size: 18),
                  label: const Text('Read the role guide'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.title, required this.body});
  final String number;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              number,
              style: t.labelLarge?.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.5,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: t.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: t.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _UpcomingTasksCard extends StatelessWidget {
  const _UpcomingTasksCard({required this.tasks});
  final List<Task> tasks;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Upcoming tasks',
                  style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                Text(
                  'Next 5',
                  style: t.bodySmall?.copyWith(color: AppColors.textMuted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (tasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text(
                    'Nothing upcoming. Enjoy the calm.',
                    style: t.bodyMedium?.copyWith(color: AppColors.textMuted),
                  ),
                ),
              )
            else
              ...tasks.map((task) => _UpcomingRow(task: task)),
          ],
        ),
      ),
    );
  }
}

class _UpcomingRow extends StatelessWidget {
  const _UpcomingRow({required this.task});
  final Task task;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        final project = context.read<ProjectsProvider>().byId(task.projectId);
        if (project == null) return;
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ProjectDetailScreen(projectId: project.id),
        ));
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        child: Row(
          children: [
            Icon(task.status.icon, size: 18, color: task.status.color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task.title,
                    style: t.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    task.assigneeName ?? 'Unassigned',
                    style: t.bodySmall?.copyWith(color: AppColors.textMuted),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              formatRelative(task.dueDate),
              style: t.bodySmall?.copyWith(
                color: task.isOverdue ? AppColors.overdue : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
