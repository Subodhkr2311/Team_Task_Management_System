import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/task_models.dart';
import '../providers/auth_provider.dart';
import '../providers/tasks_provider.dart';
import '../services/api_client.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class TaskFormDialog extends StatefulWidget {
  const TaskFormDialog({super.key, required this.project, this.task});
  final Project project;
  final Task? task;

  @override
  State<TaskFormDialog> createState() => _TaskFormDialogState();
}

class _TaskFormDialogState extends State<TaskFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title =
      TextEditingController(text: widget.task?.title ?? '');
  late final _description =
      TextEditingController(text: widget.task?.description ?? '');
  late TaskStatus _status = widget.task?.status ?? TaskStatus.todo;
  late TaskPriority _priority = widget.task?.priority ?? TaskPriority.medium;
  late String? _assigneeId = widget.task?.assigneeId;
  late DateTime? _dueDate = widget.task?.dueDate;
  bool _busy = false;

  bool get _isEdit => widget.task != null;

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: now.subtract(const Duration(days: 365)),
      lastDate: now.add(const Duration(days: 365 * 5)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: Theme.of(context).colorScheme.copyWith(
                primary: AppColors.primary,
              ),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final tasks = context.read<TasksProvider>();
    try {
      if (_isEdit) {
        await tasks.update(
          widget.task!.id,
          title: _title.text.trim(),
          description: _description.text.trim(),
          status: _status,
          priority: _priority,
          assigneeId: _assigneeId,
          dueDate: _dueDate,
        );
      } else {
        await tasks.create(
          projectId: widget.project.id,
          title: _title.text.trim(),
          description: _description.text.trim(),
          status: _status,
          priority: _priority,
          assigneeId: _assigneeId,
          dueDate: _dueDate,
        );
      }
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete() async {
    if (widget.task == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete task?'),
        content: const Text('This task will be permanently removed.'),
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
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await context.read<TasksProvider>().remove(widget.task!.id);
      if (mounted) Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) showAppSnack(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = context.read<AuthProvider>().user?.uid ?? '';
    final isAdmin = widget.project.isAdmin(uid);
    final isAssignee = widget.task?.assigneeId == uid;
    final canEditDetails = isAdmin || !_isEdit;
    final canEditStatus = isAdmin || isAssignee || !_isEdit;
    final t = Theme.of(context).textTheme;

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _isEdit ? 'Edit task' : 'New task',
                          style: t.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_isEdit && isAdmin)
                        IconButton(
                          tooltip: 'Delete',
                          onPressed: _busy ? null : _delete,
                          icon: const Icon(Icons.delete_outline,
                              color: AppColors.danger),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    canEditDetails
                        ? 'Plan, assign, and track this piece of work.'
                        : 'You can update the status of this task.',
                    style: t.bodyMedium
                        ?.copyWith(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _title,
                    autofocus: true,
                    enabled: canEditDetails,
                    decoration: const InputDecoration(labelText: 'Title'),
                    validator: (v) =>
                        (v ?? '').trim().isEmpty ? 'Title is required' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _description,
                    enabled: canEditDetails,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      labelText: 'Description',
                      alignLabelWithHint: true,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _StatusDropdown(
                          value: _status,
                          enabled: canEditStatus,
                          onChanged: (v) => setState(() => _status = v),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _PriorityDropdown(
                          value: _priority,
                          enabled: canEditDetails,
                          onChanged: (v) => setState(() => _priority = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _AssigneeDropdown(
                          members: widget.project.members,
                          value: _assigneeId,
                          enabled: canEditDetails,
                          onChanged: (v) => setState(() => _assigneeId = v),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _DueDateField(
                          value: _dueDate,
                          enabled: canEditDetails,
                          onPick: _pickDate,
                          onClear: () => setState(() => _dueDate = null),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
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
                        onPressed:
                            _busy || (!canEditDetails && !canEditStatus)
                                ? null
                                : _submit,
                        child: _busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2, color: Colors.white),
                              )
                            : Text(_isEdit ? 'Save changes' : 'Create task'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusDropdown extends StatelessWidget {
  const _StatusDropdown({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });
  final TaskStatus value;
  final bool enabled;
  final ValueChanged<TaskStatus> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<TaskStatus>(
      value: value,
      decoration: const InputDecoration(labelText: 'Status'),
      onChanged: enabled ? (v) => v != null ? onChanged(v) : null : null,
      items: TaskStatus.values
          .map((s) => DropdownMenuItem(
                value: s,
                child: Row(
                  children: [
                    Icon(s.icon, size: 16, color: s.color),
                    const SizedBox(width: 8),
                    Text(s.label),
                  ],
                ),
              ))
          .toList(),
    );
  }
}

class _PriorityDropdown extends StatelessWidget {
  const _PriorityDropdown({
    required this.value,
    required this.enabled,
    required this.onChanged,
  });
  final TaskPriority value;
  final bool enabled;
  final ValueChanged<TaskPriority> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<TaskPriority>(
      value: value,
      decoration: const InputDecoration(labelText: 'Priority'),
      onChanged: enabled ? (v) => v != null ? onChanged(v) : null : null,
      items: TaskPriority.values
          .map((p) => DropdownMenuItem(
                value: p,
                child: Row(
                  children: [
                    Icon(Icons.flag_outlined, size: 16, color: p.color),
                    const SizedBox(width: 8),
                    Text(p.label),
                  ],
                ),
              ))
          .toList(),
    );
  }
}

class _AssigneeDropdown extends StatelessWidget {
  const _AssigneeDropdown({
    required this.members,
    required this.value,
    required this.enabled,
    required this.onChanged,
  });
  final List<ProjectMember> members;
  final String? value;
  final bool enabled;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String?>(
      value: value,
      decoration: const InputDecoration(labelText: 'Assignee'),
      onChanged: enabled ? onChanged : null,
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Unassigned'),
        ),
        ...members.map((m) => DropdownMenuItem<String?>(
              value: m.uid,
              child: Row(
                children: [
                  Avatar(label: m.initials, size: 22),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      m.displayLabel,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            )),
      ],
    );
  }
}

class _DueDateField extends StatelessWidget {
  const _DueDateField({
    required this.value,
    required this.enabled,
    required this.onPick,
    required this.onClear,
  });
  final DateTime? value;
  final bool enabled;
  final VoidCallback onPick;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return InputDecorator(
      decoration: InputDecoration(
        labelText: 'Due date',
        suffixIcon: value == null
            ? const Icon(Icons.event_outlined)
            : IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: enabled ? onClear : null,
              ),
      ),
      child: InkWell(
        onTap: enabled ? onPick : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            value == null ? 'No due date' : formatDate(value),
            style: TextStyle(
              color: value == null ? AppColors.textMuted : AppColors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
