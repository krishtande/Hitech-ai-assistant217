import 'package:material_ui/material_ui.dart';
import 'package:hitech/core/theme/app_theme_extension.dart';
import 'package:hitech/shared/widgets/glass_card.dart';
import 'package:hitech/shared/widgets/skeleton_shimmer.dart';

/// Theme-aware Bento Shimmer Skeleton shown during initial load and manual pull-to-refresh.
class BriefingLoadingSkeleton extends StatelessWidget {
  const BriefingLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final appTheme = context.appTheme;

    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24.0, 20.0, 24.0, 48.0),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1380.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header shimmer
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SkeletonBox(width: 220.0, height: 28.0),
                      SizedBox(height: 8.0),
                      SkeletonBox(width: 260.0, height: 14.0),
                    ],
                  ),
                  Row(
                    children: [
                      SkeletonBox(width: 38.0, height: 38.0),
                      SizedBox(width: 10.0),
                      SkeletonBox(width: 38.0, height: 38.0),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24.0),

              // Bento Hero + Side Cards Skeleton
              GlassCard(
                padding: const EdgeInsets.all(24.0),
                borderColor: appTheme.border,
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 190.0, height: 22.0),
                    SizedBox(height: 18.0),
                    SkeletonBox(width: 320.0, height: 38.0),
                    SizedBox(height: 12.0),
                    SkeletonBox(width: 420.0, height: 16.0),
                    SizedBox(height: 22.0),
                    SkeletonBox(width: 170.0, height: 42.0),
                    SizedBox(height: 24.0),
                    SkeletonBox(width: double.infinity, height: 64.0),
                  ],
                ),
              ),
              const SizedBox(height: 20.0),

              const GlassCard(
                padding: EdgeInsets.all(22.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 180.0, height: 18.0),
                    SizedBox(height: 16.0),
                    SkeletonBox(width: double.infinity, height: 140.0),
                  ],
                ),
              ),
              const SizedBox(height: 20.0),

              const GlassCard(
                padding: EdgeInsets.all(22.0),
                child: Column(
                  children: [
                    SkeletonListItem(),
                    SizedBox(height: 8.0),
                    SkeletonListItem(),
                    SizedBox(height: 8.0),
                    SkeletonListItem(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

