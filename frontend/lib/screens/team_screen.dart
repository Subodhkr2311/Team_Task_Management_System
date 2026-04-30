import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_models.dart';
import '../providers/auth_provider.dart';
import '../providers/projects_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';
import 'project_detail_screen.dart';

class TeamScreen extends StatelessWidget {
  const TeamScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Consumer<ProjectsProvider>(
      builder: (context, provider, _) {
        if (provider.isLoading && provider.projects.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        if (provider.projects.isEmpty) {
          return const EmptyState(
            icon: Icons.groups_outlined,
            title: 'No teammates yet',
            message: 'Create a project, then invite teammates from its Members tab. Everyone you collaborate with will show up here.',
          );
        }

        final myUid = context.read<AuthProvider>().user?.uid ?? '';
        final teammates = _aggregate(provider.projects, myUid);

        return RefreshIndicator(
          onRefresh: provider.load,
          color: AppColors.primary,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 32),
            children: [
              Text(
                'Team',
                style: t.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${teammates.length} ${teammates.length == 1 ? "person" : "people"} across ${provider.projects.length} project${provider.projects.length == 1 ? "" : "s"}.',
                style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              if (teammates.isEmpty)
                const EmptyState(
                  icon: Icons.person_add_alt_1,
                  title: 'You are flying solo',
                  message: 'Open a project, switch to the Members tab, and invite people by email to start collaborating.',
                )
              else
                LayoutBuilder(
                  builder: (context, c) {
                    final cols = c.maxWidth > 1100
                        ? 3
                        : c.maxWidth > 720
                            ? 2
                            : 1;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: teammates.length,
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: cols,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent: 168,
                      ),
                      itemBuilder: (_, i) => _MemberCard(entry: teammates[i]),
                    );
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  List<_TeammateEntry> _aggregate(List<Project> projects, String myUid) {
    final map = <String, _TeammateEntry>{};
    for (final p in projects) {
      for (final m in p.members) {
        if (m.uid == myUid) continue;
        final existing = map[m.uid];
        if (existing == null) {
          map[m.uid] = _TeammateEntry(member: m, projects: [p], roles: {p.id: m.role});
        } else {
          existing.projects.add(p);
          existing.roles[p.id] = m.role;
        }
      }
    }
    final list = map.values.toList()
      ..sort((a, b) => a.member.displayLabel.toLowerCase().compareTo(
            b.member.displayLabel.toLowerCase(),
          ));
    return list;
  }
}

class _TeammateEntry {
  _TeammateEntry({
    required this.member,
    required this.projects,
    required this.roles,
  });
  final ProjectMember member;
  final List<Project> projects;
  final Map<String, MemberRole> roles;

  bool get anyAdmin => roles.values.any((r) => r == MemberRole.admin);
}

class _MemberCard extends StatelessWidget {
  const _MemberCard({required this.entry});
  final _TeammateEntry entry;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Avatar(label: entry.member.initials, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.member.displayLabel,
                        style: t.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (entry.member.email != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          entry.member.email!,
                          style: t.bodySmall?.copyWith(color: AppColors.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                RoleBadge(
                  role: entry.anyAdmin ? MemberRole.admin : MemberRole.member,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              entry.projects.length == 1
                  ? 'Shared project'
                  : 'Shared projects (${entry.projects.length})',
              style: t.labelSmall?.copyWith(
                color: AppColors.textMuted,
                letterSpacing: 0.6,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: entry.projects.take(4).map((p) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                ProjectDetailScreen(projectId: p.id),
                          ),
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: AppColors.surfaceAlt,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Text(
                            p.name,
                            style: t.labelSmall?.copyWith(
                              color: AppColors.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
