import 'dart:io' show Platform;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:hotkey_manager/hotkey_manager.dart';
import 'package:launch_at_startup/launch_at_startup.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

/// Centralized service managing desktop windowing, system tray, launch-at-startup,
/// and global hotkeys across Windows, Linux, and macOS.
///
/// All methods are strictly guarded for web and mobile.
class DesktopService with WindowListener, TrayListener {
  DesktopService._();
  static final DesktopService instance = DesktopService._();

  static bool get isDesktop =>
      !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

  static const String _kKeyWindowWidth = 'hitech_window_width';
  static const String _kKeyWindowHeight = 'hitech_window_height';
  static const String _kKeyWindowX = 'hitech_window_x';
  static const String _kKeyWindowY = 'hitech_window_y';
  static const String _kKeyCloseToTray = 'hitech_close_to_tray';
  static const String _kKeyLaunchAtStartup = 'hitech_launch_at_startup';

  bool _isInitialized = false;
  bool _closeToTray = false;
  bool _isMaximized = false;
  HotKey? _registeredHotKey;

  VoidCallback? onQuickAskTriggered;
  VoidCallback? onNewChatTriggered;
  VoidCallback? onVoiceTriggered;
  VoidCallback? onLockVaultTriggered;
  VoidCallback? onOpenSettingsTriggered;
  VoidCallback? onCaptureClipboardTriggered;
  VoidCallback? onAnalyzeScreenTriggered;

  bool get isMaximized => _isMaximized;
  bool get closeToTray => _closeToTray;

  /// Initialize desktop windowing, system tray, and startup integrations
  Future<void> initialize({
    VoidCallback? onQuickAsk,
    VoidCallback? onNewChat,
    VoidCallback? onVoice,
    VoidCallback? onLockVault,
    VoidCallback? onOpenSettings,
    VoidCallback? onCaptureClipboard,
  }) async {
    if (!isDesktop || _isInitialized) return;
    _isInitialized = true;

    onQuickAskTriggered = onQuickAsk;
    onNewChatTriggered = onNewChat;
    onVoiceTriggered = onVoice;
    onLockVaultTriggered = onLockVault;
    onOpenSettingsTriggered = onOpenSettings;
    onCaptureClipboardTriggered = onCaptureClipboard;

    try {
      final prefs = await SharedPreferences.getInstance();
      _closeToTray = prefs.getBool(_kKeyCloseToTray) ?? false;
      final savedLaunch = prefs.getBool(_kKeyLaunchAtStartup) ?? false;

      // 1. Window Manager Setup
      await windowManager.ensureInitialized();
      windowManager.addListener(this);

      final savedW = prefs.getDouble(_kKeyWindowWidth) ?? 1280.0;
      final savedH = prefs.getDouble(_kKeyWindowHeight) ?? 820.0;
      final savedX = prefs.getDouble(_kKeyWindowX);
      final savedY = prefs.getDouble(_kKeyWindowY);

      final windowOptions = WindowOptions(
        size: Size(savedW, savedH),
        minimumSize: const Size(480, 640),
        center: savedX == null || savedY == null,
        backgroundColor: Colors.transparent,
        skipTaskbar: false,
        titleBarStyle: TitleBarStyle.hidden,
      );

      await windowManager.waitUntilReadyToShow(windowOptions, () async {
        if (savedX != null && savedY != null) {
          await windowManager.setPosition(Offset(savedX, savedY));
        }
        await windowManager.show();
        await windowManager.focus();
        _isMaximized = await windowManager.isMaximized();
      });

      // 2. Tray Manager Setup
      await _initTray();

      // 3. Launch at Startup Setup
      launchAtStartup.setup(
        appName: 'HiTech',
        appPath: Platform.resolvedExecutable,
      );
      if (savedLaunch) {
        await launchAtStartup.enable();
      }

      // 4. Global Hotkey Setup (hotkey_manager)
      await hotKeyManager.unregisterAll();
      await registerDefaultQuickAskHotKey();
    } catch (e) {
      debugPrint('[DesktopService] Init error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Window Management Actions
  // ---------------------------------------------------------------------------

  Future<void> minimizeWindow() async {
    if (!isDesktop) return;
    await windowManager.minimize();
  }

  Future<void> toggleMaximizeWindow() async {
    if (!isDesktop) return;
    if (await windowManager.isMaximized()) {
      await windowManager.unmaximize();
      _isMaximized = false;
    } else {
      await windowManager.maximize();
      _isMaximized = true;
    }
  }

  Future<void> closeWindow() async {
    if (!isDesktop) return;
    if (_closeToTray) {
      await windowManager.hide();
    } else {
      await windowManager.close();
    }
  }

  Future<void> showAndFocus() async {
    if (!isDesktop) return;
    await windowManager.show();
    await windowManager.focus();
  }

  void setCloseToTray(bool value) async {
    _closeToTray = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyCloseToTray, value);
    } catch (_) {}
  }

  Future<void> setLaunchAtStartupEnabled(bool enable) async {
    if (!isDesktop) return;
    try {
      if (enable) {
        await launchAtStartup.enable();
      } else {
        await launchAtStartup.disable();
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kKeyLaunchAtStartup, enable);
    } catch (e) {
      debugPrint('[DesktopService] launchAtStartup error: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // WindowListener Callbacks
  // ---------------------------------------------------------------------------

  @override
  void onWindowClose() async {
    if (_closeToTray) {
      await windowManager.hide();
    } else {
      await _saveWindowBounds();
      await windowManager.destroy();
    }
  }

  @override
  void onWindowMaximize() {
    _isMaximized = true;
  }

  @override
  void onWindowUnmaximize() {
    _isMaximized = false;
  }

  @override
  void onWindowResized() {
    _saveWindowBounds();
  }

  @override
  void onWindowMoved() {
    _saveWindowBounds();
  }

  Future<void> _saveWindowBounds() async {
    if (!isDesktop) return;
    try {
      final isMax = await windowManager.isMaximized();
      if (isMax) return;

      final bounds = await windowManager.getBounds();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_kKeyWindowWidth, bounds.width);
      await prefs.setDouble(_kKeyWindowHeight, bounds.height);
      await prefs.setDouble(_kKeyWindowX, bounds.left);
      await prefs.setDouble(_kKeyWindowY, bounds.top);
    } catch (_) {}
  }

  // ---------------------------------------------------------------------------
  // System Tray Management
  // ---------------------------------------------------------------------------

  Future<void> _initTray() async {
    if (!isDesktop) return;
    try {
      trayManager.addListener(this);

      // On Windows use ico asset or native icon
      final iconPath = Platform.isWindows
          ? 'assets/app_icon.ico'
          : 'assets/app_icon.ico';

      await trayManager.setIcon(iconPath);
      await trayManager.setToolTip('HiTech · Sovereign AI Assistant');

      final menu = Menu(
        items: [
          MenuItem(
            key: 'open_app',
            label: 'Open HiTech',
          ),
          MenuItem.separator(),
          MenuItem(
            key: 'new_chat',
            label: 'New Conversation',
          ),
          MenuItem(
            key: 'quick_ask',
            label: 'Quick Ask (Ctrl+Space)',
          ),
          MenuItem(
            key: 'capture_clipboard',
            label: 'Capture Clipboard (Universal Capture)',
          ),
          MenuItem(
            key: 'analyze_screen',
            label: 'Analyze Screen (Screen-Aware Help)',
          ),
          MenuItem(
            key: 'voice_mode',
            label: 'Voice Consultation',
          ),
          MenuItem(
            key: 'lock_vault',
            label: 'Lock Private Vault',
          ),
          MenuItem.separator(),
          MenuItem(
            key: 'quit_app',
            label: 'Quit HiTech',
          ),
        ],
      );

      await trayManager.setContextMenu(menu);
    } catch (e) {
      debugPrint('[DesktopService] Tray init error: $e');
    }
  }

  @override
  void onTrayIconMouseDown() {
    showAndFocus();
  }

  @override
  void onTrayIconRightMouseDown() {
    trayManager.popUpContextMenu();
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case 'open_app':
        showAndFocus();
        break;
      case 'new_chat':
        showAndFocus();
        onNewChatTriggered?.call();
        break;
      case 'quick_ask':
        onQuickAskTriggered?.call();
        break;
      case 'capture_clipboard':
        showAndFocus();
        onCaptureClipboardTriggered?.call();
        break;
      case 'analyze_screen':
        showAndFocus();
        onAnalyzeScreenTriggered?.call();
        break;
      case 'voice_mode':
        showAndFocus();
        onVoiceTriggered?.call();
        break;
      case 'lock_vault':
        onLockVaultTriggered?.call();
        break;
      case 'quit_app':
        windowManager.destroy();
        break;
    }
  }

  // ---------------------------------------------------------------------------
  // Global Hotkey Management (hotkey_manager)
  // ---------------------------------------------------------------------------

  Future<bool> registerDefaultQuickAskHotKey() async {
    if (!isDesktop) return false;

    // Windows/Linux: Control + Space, macOS: Alt/Option + Space
    final isMac = Platform.isMacOS;
    final hotKey = HotKey(
      key: PhysicalKeyboardKey.space,
      modifiers: [isMac ? HotKeyModifier.alt : HotKeyModifier.control],
      scope: HotKeyScope.system,
    );

    return registerQuickAskHotKey(hotKey);
  }

  Future<bool> registerQuickAskHotKey(HotKey hotKey) async {
    if (!isDesktop) return false;
    try {
      if (_registeredHotKey != null) {
        await hotKeyManager.unregister(_registeredHotKey!);
      }

      await hotKeyManager.register(
        hotKey,
        keyDownHandler: (key) {
          onQuickAskTriggered?.call();
        },
      );
      _registeredHotKey = hotKey;
      return true;
    } catch (e) {
      debugPrint('[DesktopService] Global hotkey registration error: $e');
      return false;
    }
  }

  void dispose() {
    if (isDesktop) {
      windowManager.removeListener(this);
      trayManager.removeListener(this);
      hotKeyManager.unregisterAll();
    }
  }
}
