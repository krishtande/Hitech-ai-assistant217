import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class ConnectivityState {
  final bool isOnline;
  final bool justReconnected;
  final String connectionLabel;
  final DateTime lastCheckedAt;

  const ConnectivityState({
    this.isOnline = true,
    this.justReconnected = false,
    this.connectionLabel = 'Online',
    required this.lastCheckedAt,
  });

  bool get isOffline => !isOnline;

  ConnectivityState copyWith({
    bool? isOnline,
    bool? justReconnected,
    String? connectionLabel,
    DateTime? lastCheckedAt,
  }) {
    return ConnectivityState(
      isOnline: isOnline ?? this.isOnline,
      justReconnected: justReconnected ?? this.justReconnected,
      connectionLabel: connectionLabel ?? this.connectionLabel,
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

final connectivityProvider =
    StateNotifierProvider<ConnectivityController, ConnectivityState>((ref) {
  return ConnectivityController();
});

/// Monitors device network connectivity (`connectivity_plus`), announces offline/online
/// transitions cleanly, and exposes deterministic offline/online hooks for auto-refresh & tests.
class ConnectivityController extends StateNotifier<ConnectivityState> {
  final Connectivity _connectivity;
  final Stream<List<ConnectivityResult>>? _streamOverride;
  final Future<List<ConnectivityResult>> Function()? _initialCheckOverride;
  final VoidCallback? _onReconnect;

  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _reconnectBadgeTimer;
  Timer? _checkGuardTimer;

  ConnectivityController({
    Connectivity? connectivity,
    Stream<List<ConnectivityResult>>? streamOverride,
    Future<List<ConnectivityResult>> Function()? initialCheckOverride,
    VoidCallback? onReconnect,
    bool startMonitoring = true,
  })  : _connectivity = connectivity ?? Connectivity(),
        _streamOverride = streamOverride,
        _initialCheckOverride = initialCheckOverride,
        _onReconnect = onReconnect,
        super(ConnectivityState(lastCheckedAt: DateTime.now())) {
    if (startMonitoring) {
      _init();
    }
  }

  Future<void> _init() async {
    await checkNow();
    try {
      final stream = _streamOverride ?? _connectivity.onConnectivityChanged;
      _sub = stream.listen(
        applyResults,
        onError: (_) {},
      );
    } catch (_) {
      // Unsupported platform test harness stays safely online unless overridden
    }
  }

  Future<void> checkNow() async {
    try {
      final overrideCheck = _initialCheckOverride;
      final future = overrideCheck != null ? overrideCheck() : _connectivity.checkConnectivity();
      final completer = Completer<List<ConnectivityResult>>();
      _checkGuardTimer?.cancel();
      _checkGuardTimer = Timer(const Duration(milliseconds: 500), () {
        if (!completer.isCompleted) {
          completer.complete(const [ConnectivityResult.wifi]);
        }
      });
      unawaited(future.then((res) {
        if (!completer.isCompleted) completer.complete(res);
      }).catchError((_) {
        if (!completer.isCompleted) completer.complete(const [ConnectivityResult.wifi]);
      }));
      final results = await completer.future;
      if (!mounted) return;
      applyResults(results);
    } catch (_) {
      // Headless unit tests without plugin channel default cleanly to online
    } finally {
      _checkGuardTimer?.cancel();
      _checkGuardTimer = null;
    }
  }

  void applyResults(List<ConnectivityResult> results) {
    final nowOnline = results.any((r) => r != ConnectivityResult.none);
    final label = _resolveLabel(results);
    final wasOffline = state.isOffline;

    if (wasOffline && nowOnline) {
      _reconnectBadgeTimer?.cancel();
      state = state.copyWith(
        isOnline: true,
        justReconnected: true,
        connectionLabel: label,
        lastCheckedAt: DateTime.now(),
      );
      _onReconnect?.call();
      _reconnectBadgeTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) {
          state = state.copyWith(justReconnected: false);
        }
      });
    } else {
      state = state.copyWith(
        isOnline: nowOnline,
        justReconnected: false,
        connectionLabel: nowOnline ? label : 'Offline',
        lastCheckedAt: DateTime.now(),
      );
    }
  }

  /// Helper for widget tests & manual offline preview verification.
  void setSimulatedOffline(bool offline) {
    applyResults(
      offline ? const [ConnectivityResult.none] : const [ConnectivityResult.wifi],
    );
  }

  static String _resolveLabel(List<ConnectivityResult> results) {
    if (results.contains(ConnectivityResult.ethernet)) return 'Ethernet';
    if (results.contains(ConnectivityResult.wifi)) return 'Wi-Fi';
    if (results.contains(ConnectivityResult.mobile)) return 'Mobile Data';
    if (results.any((r) => r != ConnectivityResult.none)) return 'Online';
    return 'Offline';
  }

  @override
  void dispose() {
    _checkGuardTimer?.cancel();
    _reconnectBadgeTimer?.cancel();
    _sub?.cancel();
    super.dispose();
  }
}
