import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/features/briefing/state/briefing_controller.dart';

/// Modal sheet to drag-reorder and show/hide Smart Widgets on Executive Briefing.
class SmartWidgetsSheet extends ConsumerWidget {
  const SmartWidgetsSheet({super.key});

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
      builder: (_) => const SmartWidgetsSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appTheme = context.appTheme;
    final state = ref.watch(briefingControllerProvider);
    final notifier = ref.read(briefingControllerProvider.notifier);
    final configs = state.widgetConfigs;

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.80,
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

              Row(
                children: [
                  Icon(Icons.dashboard_customize_rounded, color: appTheme.primary, size: 22.0),
                  const SizedBox(width: 10.0),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Customize Smart Widgets',
                          style: GoogleFonts.inter(
                            fontSize: 18.0,
                            fontWeight: FontWeight.w800,
                            color: appTheme.text,
                          ),
                        ),
                        Text(
                          'Drag handle to reorder · Toggle switch to show/hide cards',
                          style: GoogleFonts.inter(
                            fontSize: 12.0,
                            color: appTheme.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => notifier.resetWidgetsLayout(),
                    icon: Icon(Icons.restart_alt_rounded, size: 17.0, color: appTheme.primary),
                    label: Text(
                      'Reset',
                      style: GoogleFonts.inter(
                        color: appTheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12.0),

              Flexible(
                child: ReorderableListView.builder(
                  shrinkWrap: true,
                  buildDefaultDragHandles: false,
                  itemCount: configs.length,
                  onReorderItem: (oldIndex, newIndex) => notifier.reorderWidgets(
                    oldIndex,
                    newIndex,
                    indexAlreadyAdjusted: true,
                  ),
                  proxyDecorator: (child, index, animation) {
                    return Material(
                      color: Colors.transparent,
                      elevation: 6.0,
                      child: child,
                    );
                  },
                  itemBuilder: (context, idx) {
                    final item = configs[idx];
                    return Container(
                      key: ValueKey('sheet-${item.id.name}'),
                      margin: const EdgeInsets.only(bottom: 8.0),
                      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 10.0),
                      decoration: BoxDecoration(
                        color: appTheme.surfaceHigh,
                        borderRadius: BorderRadius.circular(14.0),
                        border: Border.all(
                          color: item.isVisible
                              ? appTheme.border
                              : appTheme.border.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          ReorderableDragStartListener(
                            index: idx,
                            child: Padding(
                              padding: const EdgeInsets.only(right: 10.0),
                              child: Icon(
                                Icons.drag_indicator_rounded,
                                color: appTheme.mutedText,
                                size: 22.0,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  style: GoogleFonts.inter(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: item.isVisible
                                        ? appTheme.text
                                        : appTheme.mutedText,
                                  ),
                                ),
                                const SizedBox(height: 2.0),
                                Text(
                                  item.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 11.5,
                                    color: appTheme.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Switch.adaptive(
                            value: item.isVisible,
                            activeTrackColor: appTheme.primary,
                            onChanged: (_) => notifier.toggleWidgetVisibility(item.id),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

