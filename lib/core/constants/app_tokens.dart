import 'package:material_ui/material_ui.dart';

/// Design tokens for HiTech luxury design system
class AppSpacing {
  AppSpacing._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 16.0;
  static const double lg = 24.0;
  static const double xl = 32.0;
  static const double xxl = 48.0;
  static const double xxxl = 64.0;
}

class AppRadius {
  AppRadius._();

  static const double sm = 8.0;
  static const double md = 14.0;
  static const double lg = 20.0;
  static const double xl = 28.0;
  static const double pill = 999.0;

  static const Radius smRadius = Radius.circular(sm);
  static const Radius mdRadius = Radius.circular(md);
  static const Radius lgRadius = Radius.circular(lg);
  static const Radius xlRadius = Radius.circular(xl);

  static const BorderRadius smBorderRadius = BorderRadius.all(smRadius);
  static const BorderRadius mdBorderRadius = BorderRadius.all(mdRadius);
  static const BorderRadius lgBorderRadius = BorderRadius.all(lgRadius);
  static const BorderRadius xlBorderRadius = BorderRadius.all(xlRadius);
  static const BorderRadius pillBorderRadius = BorderRadius.all(Radius.circular(pill));
}

class AppDurations {
  AppDurations._();

  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 300);
  static const Duration page = Duration(milliseconds: 450);
  static const Duration splash = Duration(milliseconds: 2200);
}

class AppCurves {
  AppCurves._();

  static const Curve entrance = Curves.easeOutCubic;
  static const Curve transition = Curves.easeInOutCubic;
  static const Curve snappy = Curves.easeOutQuad;
  static const Curve gentle = Curves.easeInOutQuad;
  static const Curve bounce = Curves.elasticOut;
}

class AppShadows {
  AppShadows._();

  static List<BoxShadow> goldAura({double opacity = 0.18, double blur = 24}) => [
    BoxShadow(
      color: const Color(0xFFD4AF37).withValues(alpha: opacity),
      blurRadius: blur,
      spreadRadius: 0,
      offset: const Offset(0, 4),
    ),
  ];

  static List<BoxShadow> cardShadow({double opacity = 0.4, double blur = 20}) => [
    BoxShadow(
      color: Colors.black.withValues(alpha: opacity),
      blurRadius: blur,
      spreadRadius: -2,
      offset: const Offset(0, 10),
    ),
  ];
}
