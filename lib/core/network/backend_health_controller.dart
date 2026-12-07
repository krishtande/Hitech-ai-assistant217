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
      'Server is waking up — cold starts can take 30–60s. Please wait or tap Retry.';
  static const String degradedKeyMessage =
      'Live AI key missing, answers will be limited';

  final BackendHealthStatus status;
  final String activeBackendUrl;
  final String? message;
  final DateTime? lastCheckedAt;
  final String chatMode; // 'live' | 'degraded'
  final bool? keyPresent;
  final String? activeChatModel;
  final List<String> availableModels;

  const BackendHealthState({
    this.status = BackendHealthStatus.idle,
    this.activeBackendUrl = '',
    this.message,
    this.lastCheckedAt,
    this.chatMode = 'live',
    this.keyPresent,
    this.activeChatModel,
    this.availableModels = const [],
  });

  bool get isChecking => status == BackendHealthStatus.checking;
  bool get isWaking => status == BackendHealthStatus.waking;
  bool get isOnline => status == BackendHealthStatus.online;
  bool get isOfflineDemo => status == BackendHealthStatus.offlineDemo;
  bool get isDegraded =>
      status == BackendHealthStatus.online &&
      (chatMode.toLowerCase() == 'degraded' || keyPresent == false);
  bool get canRetry =>
      status == BackendHealthStatus.waking ||
      status == BackendHealthStatus.offlineDemo;

  BackendHealthState copyWith({
    BackendHealthStatus? status,
    String? activeBackendUrl,
    String? message,
    bool clearMessage = false,
    DateTime? lastCheckedAt,
    String? chatMode,
    bool? keyPresent,
    String? activeChatModel,
    List<String>? availableModels,
  }) {
    return BackendHealthState(
      status: status ?? this.status,
      activeBackendUrl: activeBackendUrl ?? this.activeBackendUrl,
      message: clearMessage ? null : (message ?? this.message),
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
      chatMode: chatMode ?? this.chatMode,
      keyPresent: keyPresent ?? this.keyPresent,
      activeChatModel: activeChatModel ?? this.activeChatModel,
      availableModels: availableModels ?? this.availableModels,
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

      final parsed = _parseHealthPayload(response.body);
      if (response.statusCode == 200 && parsed.isHealthy) {
        state = BackendHealthState(
          status: BackendHealthStatus.online,
          activeBackendUrl: resolved,
          chatMode: parsed.chatMode,
          keyPresent: parsed.keyPresent,
          activeChatModel: parsed.chatModel,
          availableModels: parsed.availableModels,
          lastCheckedAt: DateTime.now(),
        );
        return true;
      }

      if (response.statusCode == 502 ||
          response.statusCode == 503 ||
          response.statusCode == 504) {
        state = BackendHealthState(
          status: BackendHealthStatus.offlineDemo,
          activeBackendUrl: resolved,
          message:
              'Server is waking up (HTTP ${response.statusCode}) — cold starts can take 30–60s. Using Offline/Demo mode, tap Retry shortly.',
          lastCheckedAt: DateTime.now(),
        );
        return false;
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

  ({
    bool isHealthy,
    String chatMode,
    bool? keyPresent,
    String? chatModel,
    List<String> availableModels,
  }) _parseHealthPayload(String body) {
    final trimmed = body.trim();
    if (trimmed.isEmpty) {
      return (
        isHealthy: true,
        chatMode: 'live',
        keyPresent: null,
        chatModel: null,
        availableModels: const [],
      );
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) {
        final status = decoded['status']?.toString().toLowerCase();
        final isHealthy =
            status == null || status == 'ok' || status == 'healthy';
        final rawMode = decoded['chat_mode']?.toString().toLowerCase();
        final keyPresent = decoded['key_present'] is bool
            ? decoded['key_present'] as bool
            : null;
        final chatMode = rawMode == 'degraded' || keyPresent == false
            ? 'degraded'
            : (rawMode ?? 'live');
        final chatModel = decoded['chat_model']?.toString();
        final available = (decoded['available_models'] as List<dynamic>? ??
                const [])
            .map((e) => e.toString())
            .toList();
        return (
          isHealthy: isHealthy,
          chatMode: chatMode,
          keyPresent: keyPresent,
          chatModel: chatModel,
          availableModels: available,
        );
      }
      return (
        isHealthy: true,
        chatMode: 'live',
        keyPresent: null,
        chatModel: null,
        availableModels: const [],
      );
    } catch (_) {
      return (
        isHealthy: false,
        chatMode: 'degraded',
        keyPresent: null,
        chatModel: null,
        availableModels: const [],
      );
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
