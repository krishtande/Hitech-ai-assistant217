import 'dart:ui';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';
import 'package:hitech/features/shell/presentation/widgets/desktop_sidebar.dart';

class MobileBottomNav extends StatelessWidget {
  final String currentRoute;

  const MobileBottomNav({
    super.key,
    required this.currentRoute,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final goldColor = isDark ? AppColors.champagneGold : AppColors.champagneGoldDeep;
    final borderColor = isDark ? AppColors.goldBorderDark : AppColors.goldBorderLight;
    final bgFill = isDark ? AppColors.onyxSurface.withValues(alpha: 0.85) : AppColors.pearlSurface.withValues(alpha: 0.90);

    final mobileItems = kNavItems.where((i) => ['/briefing', '/vault', '/image-studio', '/chat', '/settings'].contains(i.route)).toList();

    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16.0, sigmaY: 16.0),
        child: Container(
          decoration: BoxDecoration(
            color: bgFill,
            border: Border(
              top: BorderSide(color: borderColor, width: 1.0),
            ),
          ),
          padding: const EdgeInsets.only(
            top: AppSpacing.sm,
            bottom: AppSpacing.md,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: mobileItems.map((item) {
              final isActive = currentRoute.startsWith(item.route);
              final textColor = isActive
                  ? goldColor
                  : (isDark ? AppColors.mutedGreyText : AppColors.darkSecondaryText);

              return Expanded(
                child: InkWell(
                  onTap: () => context.go(item.route),
                  splashColor: Colors.transparent,
                  highlightColor: Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: AppDurations.fast,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8.0,
                          vertical: 4.0,
                        ),
                        decoration: BoxDecoration(
                          color: isActive
                              ? goldColor.withValues(alpha: isDark ? 0.16 : 0.12)
                              : Colors.transparent,
                          borderRadius: AppRadius.pillBorderRadius,
                        ),
                        child: Icon(
                          isActive ? item.activeIcon : item.icon,
                          size: 20.0,
                          color: isActive ? goldColor : textColor,
                        ),
                      ),
                      const SizedBox(height: 3.0),
                      Text(
                        item.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.inter(
                          fontSize: 10.5,
                          fontWeight: isActive ? FontWeight.w600 : FontWeight.w400,
                          color: textColor,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
