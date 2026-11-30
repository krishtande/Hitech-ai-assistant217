import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/reminders/models/smart_reminder.dart';

/// Interactive confirmation card displayed before creating a reminder task,
/// letting the user edit title, date, time, and priority.
class ReminderConfirmCard extends StatefulWidget {
  final SmartReminderDraft draft;
  final String languageSettingCode;
  final ValueChanged<SmartReminderDraft> onConfirm;
  final VoidCallback onCancel;

  const ReminderConfirmCard({
    super.key,
    required this.draft,
    this.languageSettingCode = 'auto',
    required this.onConfirm,
    required this.onCancel,
  });

  @override
  State<ReminderConfirmCard> createState() => _ReminderConfirmCardState();
}

class _ReminderConfirmCardState extends State<ReminderConfirmCard> {
  late TextEditingController _titleController;
  late DateTime _scheduledAt;
  late String _priority;
  bool _isEditingTitle = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.draft.title);
    _scheduledAt = widget.draft.scheduledAt;
    _priority = widget.draft.priority;
  }

  @override
  void didUpdateWidget(covariant ReminderConfirmCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.draft.id != widget.draft.id) {
      _titleController.text = widget.draft.title;
      _scheduledAt = widget.draft.scheduledAt;
      _priority = widget.draft.priority;
      _isEditingTitle = false;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _scheduledAt.isBefore(now) ? now : _scheduledAt,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null && mounted) {
      setState(() {
        _scheduledAt = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _scheduledAt.hour,
          _scheduledAt.minute,
        );
      });
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt),
    );
    if (picked != null && mounted) {
      setState(() {
        _scheduledAt = DateTime(
          _scheduledAt.year,
          _scheduledAt.month,
          _scheduledAt.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  void _handleConfirm() {
    final finalTitle = _titleController.text.trim().isEmpty
        ? widget.draft.title
        : _titleController.text.trim();
    widget.onConfirm(
      widget.draft.copyWith(
        title: finalTitle,
        scheduledAt: _scheduledAt,
        priority: _priority,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;
    final loc = AppLocalizations.of(context, settingCode: widget.languageSettingCode);

    final langLabel = switch (widget.draft.detectedLanguage) {
      DetectedLanguage.hindi => 'Hindi',
      DetectedLanguage.hinglish => 'Hinglish',
      DetectedLanguage.english => 'English',
    };

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final chosen = DateTime(_scheduledAt.year, _scheduledAt.month, _scheduledAt.day);
    final diff = chosen.difference(today).inDays;
    final dateText = diff == 0
        ? '${loc.tr('reminder_today')} (${DateFormat('d MMM').format(_scheduledAt)})'
        : diff == 1
            ? '${loc.tr('reminder_tomorrow')} (${DateFormat('d MMM').format(_scheduledAt)})'
            : DateFormat('EEE, d MMM yyyy').format(_scheduledAt);
    final timeText = DateFormat('h:mm a').format(_scheduledAt);

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: appTheme.surfaceHigh.withValues(alpha: 0.94),
        borderRadius: AppRadius.mdBorderRadius,
        border: Border.all(
          color: appTheme.primary.withValues(alpha: 0.5),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: appTheme.primary.withValues(alpha: 0.14),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: appTheme.primary.withValues(alpha: 0.16),
                ),
                child: Icon(
                  Icons.alarm_add_rounded,
                  color: appTheme.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  loc.tr('reminder_confirm_title'),
                  style: GoogleFonts.playfairDisplay(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    color: appTheme.text,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: appTheme.primary.withValues(alpha: 0.12),
                  borderRadius: AppRadius.pillBorderRadius,
                ),
                child: Text(
                  langLabel,
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: appTheme.primary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                color: appTheme.mutedText,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: widget.onCancel,
                tooltip: 'Dismiss',
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Task Title (with Edit toggle)
          if (_isEditingTitle)
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('reminder_title_field'),
                    controller: _titleController,
                    style: TextStyle(
                      color: appTheme.text,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Reminder Title',
                      isDense: true,
                      labelStyle: TextStyle(color: appTheme.mutedText),
                    ),
                    onSubmitted: (_) => setState(() => _isEditingTitle = false),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Done editing title',
                  icon: const Icon(Icons.check_circle_rounded, color: Color(0xFF10B981)),
                  onPressed: () => setState(() => _isEditingTitle = false),
                ),
              ],
            )
          else
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        loc.tr('reminder_task_title'),
                        style: GoogleFonts.inter(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.8,
                          color: appTheme.mutedText,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _titleController.text.trim().isEmpty
                            ? widget.draft.title
                            : _titleController.text.trim(),
                        style: GoogleFonts.inter(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: appTheme.text,
                        ),
                      ),
                    ],
                  ),
                ),
                TextButton.icon(
                  key: const Key('reminder_edit_button'),
                  onPressed: () => setState(() => _isEditingTitle = true),
                  icon: Icon(Icons.edit_outlined, size: 15, color: appTheme.primary),
                  label: Text(
                    loc.tr('reminder_edit'),
                    style: GoogleFonts.inter(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: appTheme.primary,
                    ),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 10),

          // Date, Time & Priority editable pills
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                key: const Key('reminder_date_chip'),
                avatar: Icon(Icons.calendar_today_rounded, size: 14, color: appTheme.primary),
                label: Text(
                  dateText,
                  style: GoogleFonts.inter(fontSize: 12, color: appTheme.text),
                ),
                backgroundColor: appTheme.surface,
                side: BorderSide(color: appTheme.border),
                onPressed: _pickDate,
              ),
              ActionChip(
                key: const Key('reminder_time_chip'),
                avatar: Icon(Icons.schedule_rounded, size: 14, color: appTheme.primary),
                label: Text(
                  timeText,
                  style: GoogleFonts.inter(fontSize: 12, color: appTheme.text),
                ),
                backgroundColor: appTheme.surface,
                side: BorderSide(color: appTheme.border),
                onPressed: _pickTime,
              ),
              DropdownButtonHideUnderline(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  decoration: BoxDecoration(
                    color: appTheme.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: appTheme.border),
                  ),
                  child: DropdownButton<String>(
                    value: _priority,
                    isDense: true,
                    dropdownColor: appTheme.surfaceHigh,
                    style: GoogleFonts.inter(fontSize: 12, color: appTheme.text),
                    items: const [
                      DropdownMenuItem(value: 'High', child: Text('Priority: High')),
                      DropdownMenuItem(value: 'Medium', child: Text('Priority: Medium')),
                      DropdownMenuItem(value: 'Low', child: Text('Priority: Low')),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _priority = val);
                    },
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Action Row
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: widget.onCancel,
                child: Text(
                  loc.tr('reminder_cancel'),
                  style: GoogleFonts.inter(color: appTheme.mutedText, fontSize: 12.5),
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                key: const Key('reminder_confirm_button'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: appTheme.primary,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                ),
                onPressed: _handleConfirm,
                icon: const Icon(Icons.check_rounded, size: 17),
                label: Text(loc.tr('reminder_save_task')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
