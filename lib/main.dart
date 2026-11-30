import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/core/desktop/desktop_service.dart';
import 'package:hitech/core/localization/app_localizations.dart';
import 'package:hitech/core/localization/language_service.dart';
import 'package:hitech/core/router/app_router.dart';
import 'package:hitech/core/theme/app_theme.dart';
import 'package:hitech/core/theme/theme_provider.dart';
import 'package:hitech/features/reminders/services/local_notification_service.dart';
import 'package:hitech/features/security/presentation/widgets/app_lock_gate.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';
import 'package:hitech/features/shell/presentation/widgets/hitech_error_boundary.dart';

void main() async {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    // Global Flutter Error Hook
    FlutterError.onError = (FlutterErrorDetails details) {
      FlutterError.presentError(details);
      debugPrint('[HiTech Core Error] ${details.exception}');
    };

    ErrorWidget.builder = (FlutterErrorDetails details) {
      return HiTechErrorScreen(
        details: details,
        onRestart: () {
          main();
        },
      );
    };

    // Initialize Desktop Window, Tray & Hotkey (guarded for desktop)
    if (DesktopService.isDesktop) {
      await DesktopService.instance.initialize();
    }

    // Initialize cross-platform notification channels safely
    await LocalNotificationService.instance.initialize(requestPermissions: false);

    runApp(
      const ProviderScope(
        child: HiTechApp(),
      ),
    );
  }, (error, stack) {
    debugPrint('[HiTech Zone Error] $error\n$stack');
  });
}

class HiTechApp extends ConsumerWidget {
  const HiTechApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeState = ref.watch(themeControllerProvider);
    final settings = ref.watch(settingsControllerProvider);

    final lightTheme = AppTheme.buildTheme(
      themeState.themeId,
      Brightness.light,
      accentIntensity: themeState.accentIntensity,
      personaTint: themeState.personaTint,
      selectedPersona: settings.selectedPersona,
    );

    final darkTheme = AppTheme.buildTheme(
      themeState.themeId,
      Brightness.dark,
      accentIntensity: themeState.accentIntensity,
      personaTint: themeState.personaTint,
      selectedPersona: settings.selectedPersona,
    );

    return MaterialApp.router(
      title: 'HiTech',
      debugShowCheckedModeBanner: false,
      locale: Locale(LanguageService.resolveAppLocaleCode(settings.language)),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeState.mode,
      themeAnimationDuration: const Duration(milliseconds: 350),
      themeAnimationCurve: Curves.easeInOutCubic,
      routerConfig: appRouter,
      builder: (context, child) =>
          // ignore: deprecated_member_use
          MaterialUiCompatibilityBridge(
        child: AppLockGate(
          child: child ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
