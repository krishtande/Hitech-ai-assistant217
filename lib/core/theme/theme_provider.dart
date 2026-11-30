import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:hitech/core/theme/app_palette.dart';
import 'package:hitech/core/theme/app_theme_id.dart';
import 'package:hitech/core/theme/web_theme_meta.dart';

const String _kPrefsThemeId = 'hitech_theme_id';
const String _kPrefsThemeMode = 'hitech_theme_mode';
const String _kPrefsAccentIntensity = 'hitech_accent_intensity';
const String _kPrefsPersonaTint = 'hitech_persona_tint';
const String _kPrefsAmbientGlow = 'hitech_ambient_glow';

/// Complete state definition for the active appearance & theme.
class ThemeState {
  final AppThemeId themeId;
  final ThemeMode mode;
  final double accentIntensity; // 0.8 (subtle) to 1.2 (vivid)
  final bool personaTint;
  final bool ambientGlow;

  const ThemeState({
    this.themeId = AppThemeId.auroraMidnight,
    this.mode = ThemeMode.light,
    this.accentIntensity = 1.0,
    this.personaTint = false,
    this.ambientGlow = true,
  });

  ThemeState copyWith({
    AppThemeId? themeId,
    ThemeMode? mode,
    double? accentIntensity,
    bool? personaTint,
    bool? ambientGlow,
  }) {
    return ThemeState(
      themeId: themeId ?? this.themeId,
      mode: mode ?? this.mode,
      accentIntensity: accentIntensity ?? this.accentIntensity,
      personaTint: personaTint ?? this.personaTint,
      ambientGlow: ambientGlow ?? this.ambientGlow,
    );
  }
}

class ThemeController extends StateNotifier<ThemeState> {
  final Completer<void> _initCompleter = Completer<void>();
  bool _hasMutated = false;

  ThemeController() : super(const ThemeState()) {
    _loadFromPrefs();
  }

  Future<void> get initialized => _initCompleter.future;

  Future<void> _loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (_hasMutated) {
        return;
      }
      final savedIdStr = prefs.getString(_kPrefsThemeId);
      final savedModeStr = prefs.getString(_kPrefsThemeMode);
      final savedIntensity = prefs.getDouble(_kPrefsAccentIntensity);
      final savedPersonaTint = prefs.getBool(_kPrefsPersonaTint);
      final savedAmbientGlow = prefs.getBool(_kPrefsAmbientGlow);

      final themeId = AppThemeId.fromJsonString(savedIdStr);

      var mode = ThemeMode.light;
      if (savedModeStr == 'dark') {
        mode = ThemeMode.dark;
      } else if (savedModeStr == 'system') {
        mode = ThemeMode.system;
      }

      state = state.copyWith(
        themeId: themeId,
        mode: mode,
        accentIntensity: savedIntensity ?? 1.0,
        personaTint: savedPersonaTint ?? false,
        ambientGlow: savedAmbientGlow ?? true,
      );

      _syncWebMeta();
    } catch (_) {
      // Fallback gracefully to default
    } finally {
      if (!_initCompleter.isCompleted) {
        _initCompleter.complete();
      }
    }
  }

  Future<void> setThemeId(AppThemeId id) async {
    _hasMutated = true;
    state = state.copyWith(themeId: id);
    _syncWebMeta();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPrefsThemeId, id.toJsonString());
    } catch (_) {}
  }

  Future<void> setMode(ThemeMode mode) async {
    _hasMutated = true;
    state = state.copyWith(mode: mode);
    _syncWebMeta();
    try {
      final prefs = await SharedPreferences.getInstance();
      final val = mode == ThemeMode.light
          ? 'light'
          : mode == ThemeMode.dark
              ? 'dark'
              : 'system';
      await prefs.setString(_kPrefsThemeMode, val);
    } catch (_) {}
  }

  Future<void> setAccentIntensity(double val) async {
    _hasMutated = true;
    final clamped = val.clamp(0.8, 1.2);
    state = state.copyWith(accentIntensity: clamped);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kPrefsAccentIntensity, clamped);
    } catch (_) {}
  }

  Future<void> setPersonaTint(bool enabled) async {
    _hasMutated = true;
    state = state.copyWith(personaTint: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kPrefsPersonaTint, enabled);
    } catch (_) {}
  }

  Future<void> setAmbientGlow(bool enabled) async {
    _hasMutated = true;
    state = state.copyWith(ambientGlow: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kPrefsAmbientGlow, enabled);
    } catch (_) {}
  }

  Future<void> resetToDefaults() async {
    _hasMutated = true;
    state = const ThemeState(
      themeId: AppThemeId.auroraMidnight,
      mode: ThemeMode.light,
      accentIntensity: 1.0,
      personaTint: false,
      ambientGlow: true,
    );
    _syncWebMeta();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kPrefsThemeId);
      await prefs.remove(_kPrefsThemeMode);
      await prefs.remove(_kPrefsAccentIntensity);
      await prefs.remove(_kPrefsPersonaTint);
      await prefs.remove(_kPrefsAmbientGlow);
    } catch (_) {}
  }

  void _syncWebMeta() {
    final brightness = state.mode == ThemeMode.light ? Brightness.light : Brightness.dark;
    final palette = AppPalette.forTheme(state.themeId, brightness);
    updateWebThemeMetaTag(palette.bg);
  }
}

/// Main Riverpod provider for active theme configuration
final themeControllerProvider =
    StateNotifierProvider<ThemeController, ThemeState>((ref) {
  return ThemeController();
});

/// Backward-compatible themeMode provider
final themeModeProvider =
    StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  final controller = ref.watch(themeControllerProvider.notifier);
  final currentMode = ref.watch(themeControllerProvider).mode;
  return ThemeModeNotifier(currentMode, controller);
});

/// Backward-compatible ThemeModeNotifier
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  final ThemeController? _controller;
  ThemeModeNotifier([super.initial = ThemeMode.light, this._controller]);

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    await _controller?.setMode(mode);
  }

  Future<void> toggleTheme() async {
    final next = state == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    await setThemeMode(next);
  }
}

