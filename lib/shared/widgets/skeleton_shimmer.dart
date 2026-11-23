import 'package:flutter/material.dart';
import 'package:hitech/core/constants/app_tokens.dart';
import 'package:hitech/core/theme/app_colors.dart';

/// Reusable animated shimmer skeleton loader for asynchronous queries and lazy loading
class SkeletonBox extends StatefulWidget {
  final double width;
  final double height;
  final BorderRadius? borderRadius;

  const SkeletonBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius,
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late AnimationController _shimmerCtrl;

  @override
  void initState() {
    super.initState();
    _shimmerCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _shimmerCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isReducedMotion = MediaQuery.of(context).disableAnimations;

    final baseColor = isDark
        ? AppColors.onyxSurfaceElevated
        : AppColors.pearlSurfaceElevated;
    final highlightColor = isDark
        ? AppColors.champagneGold.withValues(alpha: 0.12)
        : AppColors.champagneGoldDeep.withValues(alpha: 0.10);

    if (isReducedMotion) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: baseColor,
          borderRadius: widget.borderRadius ?? AppRadius.smBorderRadius,
        ),
      );
    }

    return AnimatedBuilder(
      animation: _shimmerCtrl,
      builder: (context, _) {
        final progress = _shimmerCtrl.value;

        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: widget.borderRadius ?? AppRadius.smBorderRadius,
            gradient: LinearGradient(
              begin: Alignment(-1.5 + (progress * 3.0), -0.3),
              end: Alignment(-0.5 + (progress * 3.0), 0.3),
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
              stops: const [0.0, 0.5, 1.0],
            ),
          ),
        );
      },
    );
  }
}

/// Shimmer placeholder item for conversation list rows or cards
class SkeletonListItem extends StatelessWidget {
  const SkeletonListItem({super.key});

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: 8.0),
      child: Row(
        children: [
          SkeletonBox(width: 32.0, height: 32.0, borderRadius: AppRadius.smBorderRadius),
          SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 140.0, height: 12.0),
                SizedBox(height: 6.0),
                SkeletonBox(width: 220.0, height: 10.0),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
