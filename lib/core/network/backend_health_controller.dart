import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:hitech/core/config/app_backend_config.dart';
import 'package:hitech/features/settings/state/settings_controller.dart';

/// Lifecycle states for probing the configured FastAPI backend `/health` endpoint.
enum BackendHealthStatus {
  idle,
  checking,
  waking,
  online,
  offlineDemo,
}

class BackendHealthState {
  static const String wakingMessage =
      'Server jag raha hai, 30-60 sec lag sakte hain';

  final BackendHealthStatus status;
  final String activeBackendUrl;
  final String? message;
  final DateTime? lastCheckedAt;

  const BackendHealthState({
    this.status = BackendHealthStatus.idle,
    this.activeBackendUrl = '',
    this.message,
    this.lastCheckedAt,
  });

  bool get isChecking => status == BackendHealthStatus.checking;
  bool get isWaking => status == BackendHealthStatus.waking;
  bool get isOnline => status == BackendHealthStatus.online;
  bool get isOfflineDemo => status == BackendHealthStatus.offlineDemo;
  bool get canRetry =>
      status == BackendHealthStatus.waking ||
      status == BackendHealthStatus.offlineDemo;

  BackendHealthState copyWith({
    BackendHealthStatus? status,
    String? activeBackendUrl,
    String? message,
    bool clearMessage = false,
    DateTime? lastCheckedAt,
  }) {
    return BackendHealthState(
      status: status ?? this.status,
      activeBackendUrl: activeBackendUrl ?? this.activeBackendUrl,
      message: clearMessage ? null : (message ?? this.message),
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

/// Probes `GET /health` on app startup and whenever the backend URL changes.
/// Transitions into a visible cold-start waking banner if the server responds
/// slowly (e.g. Render free-tier sleep), and falls back to [BackendHealthStatus.offlineDemo]
/// when unreachable or unconfigured.
class BackendHealthController extends StateNotifier<BackendHealthState> {
  final String Function() _resolveBackendUrl;
  final http.Client _client;
  final bool _ownsClient;
  final Duration slowWakeThreshold;
  final Duration requestTimeout;

  Timer? _slowWakeTimer;
  int _requestGeneration = 0;

  BackendHealthController({
    required String Function() resolveBackendUrl,
    http.Client? client,
    this.slowWakeThreshold = const Duration(seconds: 3),
    this.requestTimeout = const Duration(seconds: 65),
  })  : _resolveBackendUrl = resolveBackendUrl,
        _client = client ?? http.Client(),
        _ownsClient = client == null,
        super(
          BackendHealthState(
            activeBackendUrl: resolveBackendUrl(),
          ),
        );

  Future<bool> checkHealth({String? overrideUrl}) async {
    final generation = ++_requestGeneration;
    _slowWakeTimer?.cancel();

    final rawTarget = (overrideUrl ?? _resolveBackendUrl()).trim();
    final resolved = rawTarget.isEmpty
        ? ''
        : (AppBackendConfig.normalizeAndValidateUrl(rawTarget) ?? '');

    if (resolved.isEmpty) {
      if (!mounted) return false;
      state = BackendHealthState(
        status: BackendHealthStatus.offlineDemo,
        activeBackendUrl: '',
        message: 'Backend URL not configured. Using Offline/Demo mode.',
        lastCheckedAt: DateTime.now(),
      );
      return false;
    }

    if (!mounted) return false;
    state = BackendHealthState(
      status: BackendHealthStatus.checking,
      activeBackendUrl: resolved,
      lastCheckedAt: state.lastCheckedAt,
    );

    _slowWakeTimer = Timer(slowWakeThreshold, () {
      if (!mounted || generation != _requestGeneration) return;
      if (state.status == BackendHealthStatus.checking) {
        state = state.copyWith(
          status: BackendHealthStatus.waking,
          message: BackendHealthState.wakingMessage,
        );
      }
    });

    try {
      final response = await _client
          .get(Uri.parse('$resolved/health'))
          .timeout(requestTimeout);

      if (!mounted || generation != _requestGeneration) return false;
      _slowWakeTimer?.cancel();

      if (response.statusCode == 200 && _isHealthyPayload(response.body)) {
        state = BackendHealthState(
          status: BackendHealthStatus.online,
          activeBackendUrl: resolved,
          lastCheckedAt: DateTime.now(),
        );
        return true;
      }

      state = BackendHealthState(
        status: BackendHealthStatus.offlineDemo,
        activeBackendUrl: resolved,
        message: 'Backend returned HTTP ${response.statusCode}. Using Offline/Demo mode.',
        lastCheckedAt: DateTime.now(),
      );
      return false;
    } catch (_) {
      if (!mounted || generation != _requestGeneration) return false;
      _slowWakeTimer?.cancel();
      state = BackendHealthState(
        status: BackendHealthStatus.offlineDemo,
        activeBackendUrl: resolved,
        message: 'Backend unreachable. Using Offline/Demo mode.',
        lastCheckedAt: DateTime.now(),
      );
      return false;
    } finally {
      if (generation == _requestGeneration) {
        _slowWakeTimer?.cancel();
      }
    }
  }

  Future<bool> retry() => checkHealth();

  bool _isHealthyPayload(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) return true;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        final status = decoded['status']?.toString().toLowerCase();
        return status == null || status == 'ok' || status == 'healthy';
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  void dispose() {
    _requestGeneration++;
    _slowWakeTimer?.cancel();
    if (_ownsClient) {
      _client.close();
    }
    super.dispose();
  }
}

final backendHealthProvider =
    StateNotifierProvider<BackendHealthController, BackendHealthState>((ref) {
  return BackendHealthController(
    resolveBackendUrl: () => ref.read(settingsControllerProvider).backendUrl,
  );
});
