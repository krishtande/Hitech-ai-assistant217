import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/models/briefing_interactive_models.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';

/// Interactive Executive Pending Tasks Sheet with add/complete/delete persisted locally.
class PendingTasksSheet extends ConsumerStatefulWidget {
  const PendingTasksSheet({super.key});

  static Future<void> show(BuildContext context) {
    final appTheme = context.appTheme;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: appTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24.0)),
        side: BorderSide(color: appTheme.border),
      ),
      builder: (_) => const PendingTasksSheet(),
    );
  }

  @override
  ConsumerState<PendingTasksSheet> createState() => _PendingTasksSheetState();
}

class _PendingTasksSheetState extends ConsumerState<PendingTasksSheet> {
  final TextEditingController _taskCtrl = TextEditingController();
  String _selectedPriority = 'High';
  String _filter = 'All'; // 'All' | 'Pending' | 'Completed'

  @override
  void dispose() {
    _taskCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitNewTask() async {
    final text = _taskCtrl.text.trim();
    if (text.isEmpty) return;
    await ref.read(briefingControllerProvider.notifier).addTask(
          text,
          priority: _selectedPriority,
          dueTime: 'Today',
        );
    _taskCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final state = ref.watch(briefingControllerProvider);
    final notifier = ref.read(briefingControllerProvider.notifier);

    final filtered = state.tasks.where((t) {
      if (_filter == 'Pending') return !t.isCompleted;
      if (_filter == 'Completed') return t.isCompleted;
      return true;
    }).toList();

    final primaryBtnText = appTheme.primary.computeLuminance() > 0.45
        ? const Color(0xFF0A0A0C)
        : Colors.white;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.82,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22.0, 14.0, 22.0, 18.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40.0,
                    height: 4.0,
                    decoration: BoxDecoration(
                      color: appTheme.mutedText.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(2.0),
                    ),
                  ),
                ),
                const SizedBox(height: 14.0),

                // Header
                Row(
                  children: [
                    Icon(Icons.task_alt_rounded, color: appTheme.primary, size: 22.0),
                    const SizedBox(width: 10.0),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Executive Pending Tasks',
                            style: GoogleFonts.inter(
                              fontSize: 18.0,
                              fontWeight: FontWeight.w800,
                              color: appTheme.text,
                            ),
                          ),
                          Text(
                            '${state.pendingTasksCount} pending · ${state.completedTasksCount} completed · Auto-saved locally',
                            style: GoogleFonts.inter(
                              fontSize: 12.0,
                              color: appTheme.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: Icon(Icons.close_rounded, color: appTheme.mutedText),
                    ),
                  ],
                ),
                const SizedBox(height: 14.0),

                // Add New Task Bar
                Container(
                  padding: const EdgeInsets.all(10.0),
                  decoration: BoxDecoration(
                    color: appTheme.surfaceHigh,
                    borderRadius: BorderRadius.circular(16.0),
                    border: Border.all(color: appTheme.border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _taskCtrl,
                              onSubmitted: (_) => _submitNewTask(),
                              style: GoogleFonts.inter(fontSize: 13.5, color: appTheme.text),
                              decoration: InputDecoration(
                                hintText: 'Add a new executive task...',
                                hintStyle: GoogleFonts.inter(
                                  fontSize: 13.5,
                                  color: appTheme.mutedText,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8.0,
                                  vertical: 8.0,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8.0),
                          ElevatedButton.icon(
                            onPressed: _submitNewTask,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: appTheme.primary,
                              foregroundColor: primaryBtnText,
                              padding: const EdgeInsets.symmetric(horizontal: 14.0, vertical: 10.0),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.0),
                              ),
                            ),
                            icon: const Icon(Icons.add_rounded, size: 17.0),
                            label: Text(
                              'Add',
                              style: GoogleFonts.inter(fontWeight: FontWeight.w700, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8.0),
                      Row(
                        children: [
                          Text(
                            'Priority:',
                            style: GoogleFonts.inter(fontSize: 11.5, color: appTheme.mutedText),
                          ),
                          const SizedBox(width: 8.0),
                          for (final prio in ['High', 'Medium', 'Low'])
                            Padding(
                              padding: const EdgeInsets.only(right: 6.0),
                              child: ChoiceChip(
                                label: Text(
                                  prio,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.0,
                                    fontWeight: FontWeight.w600,
                                    color: _selectedPriority == prio
                                        ? primaryBtnText
                                        : appTheme.text,
                                  ),
                                ),
                                selected: _selectedPriority == prio,
                                selectedColor: appTheme.primary,
                                backgroundColor: appTheme.surface,
                                side: BorderSide(color: appTheme.border),
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) => setState(() => _selectedPriority = prio),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12.0),

                // Filter Chips
                Row(
                  children: ['All', 'Pending', 'Completed'].map((tab) {
                    final selected = _filter == tab;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8.0),
                      child: ChoiceChip(
                        label: Text(
                          tab,
                          style: GoogleFonts.inter(
                            fontSize: 12.0,
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                            color: selected ? primaryBtnText : appTheme.text,
                          ),
                        ),
                        selected: selected,
                        selectedColor: appTheme.primary,
                        backgroundColor: appTheme.surfaceHigh,
                        side: BorderSide(color: selected ? appTheme.primary : appTheme.border),
                        onSelected: (_) => setState(() => _filter = tab),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 10.0),

                // Task List
                Flexible(
                  child: filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24.0),
                            child: Text(
                              'No tasks in this view. Add a new action item above.',
                              style: GoogleFonts.inter(color: appTheme.mutedText, fontSize: 13.0),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) => const SizedBox(height: 8.0),
                          itemBuilder: (context, idx) {
                            final task = filtered[idx];
                            return _taskTile(task, appTheme, notifier);
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _taskTile(
    ExecutiveTask task,
    AppThemeExtension appTheme,
    BriefingController notifier,
  ) {
    final Color prioColor;
    switch (task.priority) {
      case 'High':
        prioColor = appTheme.error;
        break;
      case 'Medium':
        prioColor = appTheme.warning;
        break;
      default:
        prioColor = appTheme.success;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: appTheme.surfaceHigh.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(14.0),
        border: Border.all(
          color: task.isCompleted
              ? appTheme.border.withValues(alpha: 0.45)
              : appTheme.border,
        ),
      ),
      child: Row(
        children: [
          Checkbox(
            value: task.isCompleted,
            onChanged: (_) => notifier.toggleTask(task.id),
            activeColor: appTheme.primary,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5.0)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  task.title,
                  style: GoogleFonts.inter(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: task.isCompleted ? appTheme.mutedText : appTheme.text,
                    decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                  ),
                ),
                const SizedBox(height: 4.0),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7.0, vertical: 2.0),
                      decoration: BoxDecoration(
                        color: prioColor.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(6.0),
                      ),
                      child: Text(
                        task.priority,
                        style: GoogleFonts.inter(
                          fontSize: 10.0,
                          fontWeight: FontWeight.w700,
                          color: prioColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8.0),
                    Text(
                      task.dueTime,
                      style: GoogleFonts.inter(fontSize: 11.0, color: appTheme.mutedText),
                    ),
                  ],
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Delete Task',
            icon: Icon(Icons.delete_outline_rounded, color: appTheme.mutedText, size: 19.0),
            onPressed: () => notifier.deleteTask(task.id),
          ),
        ],
      ),
    );
  }
}

