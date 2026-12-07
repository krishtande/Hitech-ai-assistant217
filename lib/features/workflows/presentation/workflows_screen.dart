import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/chat/state/chat_controller.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/features/memory/state/memory_controller.dart';
import 'package:hitech/features/workflows/models/workflow.dart';
import 'package:hitech/features/workflows/state/workflows_controller.dart';
import 'package:hitech/shared/widgets/ghost_button.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/gold_button.dart';
import 'package:hitech/shared/widgets/luxury_text_field.dart';
import 'package:hitech/shared/widgets/staggered_entrance.dart';

class WorkflowsScreen extends ConsumerWidget {
  const WorkflowsScreen({super.key});

  void _runWorkflow(BuildContext context, WidgetRef ref, Workflow workflow) {
    switch (workflow.action) {
      case WorkflowActionType.openChatWithPrompt:
        ref.read(chatControllerProvider.notifier).newChat();
        ref.read(chatControllerProvider.notifier).sendMessage(workflow.payload);
        context.go('/chat');
        break;
      case WorkflowActionType.showBriefing:
        context.go('/briefing');
        break;
      case WorkflowActionType.addReminder:
        ref.read(memoryControllerProvider.notifier).addMemory(
              text: 'Reminder: ${workflow.payload}',
              category: MemoryCategory.fact,
              pinned: true,
            );
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pinned reminder to Cognitive Memory: "${workflow.payload}"'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        break;
    }
  }

  void _showCreateDialog(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (context) => const _CreateWorkflowDialog(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(workflowsControllerProvider);
    final notifier = ref.read(workflowsControllerProvider.notifier);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return LayoutBuilder(
      builder: (context, outerConstraints) {
        final width = outerConstraints.maxWidth.isFinite
            ? outerConstraints.maxWidth
            : MediaQuery.of(context).size.width;
        final isNarrow = width < 640;

        return SingleChildScrollView(
      padding: EdgeInsets.symmetric(
        horizontal: isNarrow ? AppSpacing.md : AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              GlassCard(
                padding: EdgeInsets.all(isNarrow ? AppSpacing.lg : AppSpacing.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 44.0,
                          height: 44.0,
                          decoration: BoxDecoration(
                            color: gold.withValues(alpha: 0.15),
                            borderRadius: AppRadius.mdBorderRadius,
                            border: Border.all(color: gold.withValues(alpha: 0.3)),
                          ),
                          child: Icon(Icons.bolt_rounded, color: gold, size: 24.0),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'HITECH WORKFLOWS',
                                style: GoogleFonts.inter(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 1.1,
                                  color: gold,
                                ),
                              ),
                              Text(
                                'Ready Templates & Routines',
                                style: GoogleFonts.playfairDisplay(
                                  fontSize: isNarrow ? 20.0 : 22.0,
                                  fontWeight: FontWeight.w700,
                                  color: textColor,
                                ),
                              ),
                              const SizedBox(height: 2.0),
                              Text(
                                'One-tap templates and custom routines for morning briefs, forex checks, and interview prep.',
                                style: GoogleFonts.inter(
                                  fontSize: 13.0,
                                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isNarrow) ...[
                          const SizedBox(width: AppSpacing.md),
                          GoldButton(
                            text: 'Create Routine',
                            icon: Icons.add_rounded,
                            onPressed: () => _showCreateDialog(context, ref),
                          ),
                        ],
                      ],
                    ),
                    if (isNarrow) ...[
                      const SizedBox(height: AppSpacing.md),
                      GoldButton(
                        text: 'Create Routine',
                        icon: Icons.add_rounded,
                        width: double.infinity,
                        onPressed: () => _showCreateDialog(context, ref),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.lg),

              // Ready Templates Gallery
              Text(
                'READY TEMPLATES',
                key: const Key('workflows_ready_templates_heading'),
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: gold,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              LayoutBuilder(
                builder: (ctx, constraints) {
                  final cardWidth = constraints.maxWidth >= 720
                      ? (constraints.maxWidth - (AppSpacing.md * 2)) / 3
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: WorkflowsController.readyTemplates.map((tpl) {
                      return SizedBox(
                        width: cardWidth,
                        child: GlassCard(
                          padding: const EdgeInsets.all(AppSpacing.md),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.auto_awesome_rounded, color: gold, size: 16.0),
                                  const SizedBox(width: 6.0),
                                  Expanded(
                                    child: Text(
                                      tpl.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.inter(
                                        fontSize: 14.0,
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6.0),
                              Text(
                                tpl.description,
                                style: GoogleFonts.inter(
                                  fontSize: 12.0,
                                  height: 1.4,
                                  color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Wrap(
                                spacing: 8.0,
                                runSpacing: 6.0,
                                children: [
                                  GhostButton(
                                    text: 'Use Template',
                                    icon: Icons.add_circle_outline_rounded,
                                    height: 32.0,
                                    onPressed: () async {
                                      await notifier.addFromTemplate(tpl);
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(
                                            content: Text('Added "${tpl.name}" to your workflows'),
                                            behavior: SnackBarBehavior.floating,
                                            duration: const Duration(seconds: 2),
                                          ),
                                        );
                                      }
                                    },
                                  ),
                                  GoldButton(
                                    text: 'Run',
                                    icon: Icons.play_arrow_rounded,
                                    height: 32.0,
                                    onPressed: () => _runWorkflow(context, ref, tpl),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: AppSpacing.xl),

              Text(
                'SAVED ROUTINES',
                style: GoogleFonts.inter(
                  fontSize: 11.0,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.2,
                  color: gold,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),

              // Loading / Error / Empty / Workflows List
              if (state.isLoading)
                const Padding(
                  padding: EdgeInsets.all(AppSpacing.xxl),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (state.errorMessage != null)
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.error_outline_rounded, color: Color(0xFFF43F5E), size: 22.0),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              state.errorMessage!,
                              style: GoogleFonts.inter(fontSize: 13.0, color: textColor),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      GoldButton(
                        text: 'Retry',
                        icon: Icons.refresh_rounded,
                        height: 36.0,
                        onPressed: () => notifier.retryLoad(),
                      ),
                    ],
                  ),
                )
              else if (state.workflows.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(AppSpacing.xxl),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.auto_mode_outlined, size: 40.0, color: gold),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'No Saved Workflows Yet',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 18.0,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Use a ready template above or create your own custom routine.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                            fontSize: 12.5,
                            color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                        GoldButton(
                          text: 'Create Routine',
                          icon: Icons.add_rounded,
                          onPressed: () => _showCreateDialog(context, ref),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: state.workflows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    final wf = state.workflows[index];

                    IconData triggerIcon;
                    String triggerLabel;
                    switch (wf.trigger) {
                      case WorkflowTrigger.timeOfDay:
                        triggerIcon = Icons.access_time_rounded;
                        triggerLabel = 'SCHEDULED: ${wf.timeString ?? '08:00 AM'}';
                        break;
                      case WorkflowTrigger.appOpen:
                        triggerIcon = Icons.login_rounded;
                        triggerLabel = 'ON APP OPEN';
                        break;
                      case WorkflowTrigger.manual:
                        triggerIcon = Icons.touch_app_rounded;
                        triggerLabel = 'MANUAL TRIGGER';
                        break;
                    }

                    final actionRow = Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        GhostButton(
                          text: 'Run Now',
                          icon: Icons.play_arrow_rounded,
                          height: 34.0,
                          onPressed: () => _runWorkflow(context, ref, wf),
                        ),
                        Switch(
                          value: wf.isEnabled,
                          activeThumbColor: gold,
                          activeTrackColor: gold.withValues(alpha: 0.3),
                          onChanged: (_) => notifier.toggleWorkflow(wf.id),
                        ),
                        IconButton(
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18.0,
                            color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                          ),
                          onPressed: () => notifier.deleteWorkflow(wf.id),
                        ),
                      ],
                    );

                    return StaggeredEntrance(
                      index: index,
                      child: GlassCard(
                        padding: EdgeInsets.all(isNarrow ? AppSpacing.md : AppSpacing.lg),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40.0,
                                  height: 40.0,
                                  decoration: BoxDecoration(
                                    color: wf.isEnabled
                                        ? gold.withValues(alpha: 0.15)
                                        : (isDark ? Colors.white10 : Colors.black12),
                                    borderRadius: AppRadius.smBorderRadius,
                                    border: Border.all(
                                      color: wf.isEnabled
                                          ? gold.withValues(alpha: 0.4)
                                          : Colors.transparent,
                                    ),
                                  ),
                                  child: Icon(
                                    triggerIcon,
                                    color: wf.isEnabled ? gold : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText),
                                    size: 20.0,
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.md),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: AppSpacing.xs,
                                        runSpacing: 4.0,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                                            decoration: BoxDecoration(
                                              color: gold.withValues(alpha: 0.1),
                                              borderRadius: AppRadius.pillBorderRadius,
                                              border: Border.all(color: gold.withValues(alpha: 0.25)),
                                            ),
                                            child: Text(
                                              triggerLabel,
                                              style: GoogleFonts.inter(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                letterSpacing: 0.8,
                                                color: gold,
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6.0, vertical: 2.0),
                                            decoration: BoxDecoration(
                                              color: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurfaceElevated,
                                              borderRadius: AppRadius.pillBorderRadius,
                                            ),
                                            child: Text(
                                              wf.action.label.toUpperCase(),
                                              style: GoogleFonts.inter(
                                                fontSize: 9.0,
                                                fontWeight: FontWeight.w600,
                                                color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6.0),
                                      Text(
                                        wf.name,
                                        style: GoogleFonts.inter(
                                          fontSize: 15.0,
                                          fontWeight: FontWeight.w700,
                                          color: textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2.0),
                                      Text(
                                        wf.description,
                                        style: GoogleFonts.inter(
                                          fontSize: 12.5,
                                          color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (!isNarrow) ...[
                                  const SizedBox(width: AppSpacing.md),
                                  actionRow,
                                ],
                              ],
                            ),
                            if (isNarrow) ...[
                              const SizedBox(height: AppSpacing.sm),
                              actionRow,
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
        ),
      ),
    );
      },
    );
  }
}

class _CreateWorkflowDialog extends ConsumerStatefulWidget {
  const _CreateWorkflowDialog();

  @override
  ConsumerState<_CreateWorkflowDialog> createState() => _CreateWorkflowDialogState();
}

class _CreateWorkflowDialogState extends ConsumerState<_CreateWorkflowDialog> {
  int _step = 1;
  WorkflowTrigger _trigger = WorkflowTrigger.manual;
  WorkflowActionType _action = WorkflowActionType.openChatWithPrompt;
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _payloadController = TextEditingController();
  final String _timeString = '08:30 AM';

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _payloadController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    ref.read(workflowsControllerProvider.notifier).addWorkflow(
          name: name,
          description: _descController.text.trim(),
          trigger: _trigger,
          action: _action,
          payload: _payloadController.text.trim(),
          timeString: _trigger == WorkflowTrigger.timeOfDay ? _timeString : null,
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final gold = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final textColor = isDark ? AppColors.ivoryText : AppColors.darkCharcoalText;

    return Dialog(
      backgroundColor: isDark ? AppColors.onyxSurfaceElevated : AppColors.pearlSurface,
      shape: RoundedRectangleBorder(
        borderRadius: AppRadius.lgBorderRadius,
        side: BorderSide(color: isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
      ),
      insetPadding: const EdgeInsets.all(AppSpacing.xl),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 540.0),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'STEP $_step OF 3',
                          style: GoogleFonts.inter(
                            fontSize: 10.0,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: gold,
                          ),
                        ),
                        Text(
                          _step == 1
                              ? '1. When this happens...'
                              : _step == 2
                                  ? '2. Then do this...'
                                  : '3. Name your routine',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 20.0,
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),

              if (_step == 1) ...[
                // Trigger selection
                ...WorkflowTrigger.values.map((trig) {
                  final isSelected = _trigger == trig;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: InkWell(
                      onTap: () => setState(() => _trigger = trig),
                      borderRadius: AppRadius.mdBorderRadius,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? gold.withValues(alpha: isDark ? 0.16 : 0.12)
                              : Colors.transparent,
                          borderRadius: AppRadius.mdBorderRadius,
                          border: Border.all(
                            color: isSelected
                                ? gold
                                : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 18.0,
                              height: 18.0,
                              margin: const EdgeInsets.only(left: 4.0, right: AppSpacing.md),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected ? gold : (isDark ? Colors.white30 : Colors.black26),
                                  width: isSelected ? 5.0 : 1.5,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    trig.label,
                                    style: GoogleFonts.inter(
                                      fontSize: 14.0,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                    ),
                                  ),
                                  Text(
                                    trig.description,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.0,
                                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ] else if (_step == 2) ...[
                // Action selection
                ...WorkflowActionType.values.map((act) {
                  final isSelected = _action == act;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: InkWell(
                      onTap: () => setState(() => _action = act),
                      borderRadius: AppRadius.mdBorderRadius,
                      child: Container(
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? gold.withValues(alpha: isDark ? 0.16 : 0.12)
                              : Colors.transparent,
                          borderRadius: AppRadius.mdBorderRadius,
                          border: Border.all(
                            color: isSelected
                                ? gold
                                : (isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 18.0,
                              height: 18.0,
                              margin: const EdgeInsets.only(left: 4.0, right: AppSpacing.md),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isSelected ? gold : (isDark ? Colors.white30 : Colors.black26),
                                  width: isSelected ? 5.0 : 1.5,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    act.label,
                                    style: GoogleFonts.inter(
                                      fontSize: 14.0,
                                      fontWeight: FontWeight.w600,
                                      color: textColor,
                                    ),
                                  ),
                                  Text(
                                    act.description,
                                    style: GoogleFonts.inter(
                                      fontSize: 12.0,
                                      color: isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                if (_action == WorkflowActionType.openChatWithPrompt ||
                    _action == WorkflowActionType.addReminder) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'PAYLOAD / PROMPT TEXT',
                    style: GoogleFonts.inter(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: gold,
                    ),
                  ),
                  const SizedBox(height: 6.0),
                  LuxuryTextField(
                    controller: _payloadController,
                    hintText: _action == WorkflowActionType.openChatWithPrompt
                        ? 'e.g., Synthesize Q4 strategic risks and EBITDA projections'
                        : 'e.g., Audit compute cluster deployment checklist',
                  ),
                ],
              ] else ...[
                // Name & Review
                Text(
                  'ROUTINE NAME',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: gold,
                  ),
                ),
                const SizedBox(height: 6.0),
                LuxuryTextField(
                  controller: _nameController,
                  hintText: 'e.g., Morning Governance Protocol',
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'DESCRIPTION (OPTIONAL)',
                  style: GoogleFonts.inter(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: gold,
                  ),
                ),
                const SizedBox(height: 6.0),
                LuxuryTextField(
                  controller: _descController,
                  hintText: 'Brief summary of what this automation executes...',
                ),
              ],

              const SizedBox(height: AppSpacing.xl),
              // Footer Navigation
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_step > 1)
                    GhostButton(
                      text: 'Back',
                      onPressed: () => setState(() => _step--),
                    )
                  else
                    const SizedBox.shrink(),
                  if (_step < 3)
                    GoldButton(
                      text: 'Next Step',
                      onPressed: () => setState(() => _step++),
                    )
                  else
                    GoldButton(
                      text: 'Save Routine',
                      icon: Icons.check_rounded,
                      onPressed: _submit,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
