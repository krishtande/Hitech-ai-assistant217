import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/features/workflows/models/workflow.dart';

class WorkflowsState {
  final List<Workflow> workflows;
  final bool isLoading;
  final String? errorMessage;

  const WorkflowsState({
    this.workflows = const [],
    this.isLoading = false,
    this.errorMessage,
  });

  WorkflowsState copyWith({
    List<Workflow>? workflows,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return WorkflowsState(
      workflows: workflows ?? this.workflows,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final workflowsControllerProvider =
    StateNotifierProvider<WorkflowsController, WorkflowsState>((ref) {
  return WorkflowsController();
});

class WorkflowsController extends StateNotifier<WorkflowsState> {
  static const String _kStorageKey = 'hitech_saved_workflows';
  final _uuid = const Uuid();

  /// Three ready-to-use HiTech workflow templates.
  static const List<Workflow> readyTemplates = [
    Workflow(
      id: 'tpl_morning_brief',
      name: 'Morning brief',
      description: 'Summarize today’s priority tasks, market mood, and upcoming calendar events.',
      trigger: WorkflowTrigger.timeOfDay,
      action: WorkflowActionType.openChatWithPrompt,
      timeString: '08:30 AM',
      payload:
          'Give me my morning brief: today’s priority tasks, current market snapshot, and key high-impact calendar events.',
      isEnabled: false,
    ),
    Workflow(
      id: 'tpl_forex_premarket_check',
      name: 'Forex pre-market check',
      description: 'Review USD/INR, DXY, EUR/USD, Gold, VIX, and today’s high-impact events.',
      trigger: WorkflowTrigger.timeOfDay,
      action: WorkflowActionType.openChatWithPrompt,
      timeString: '08:00 AM',
      payload:
          'Run my forex pre-market check: check USD/INR, DXY, EUR/USD, Gold, VIX, and summarize today’s High & Medium impact economic calendar events.',
      isEnabled: true,
    ),
    Workflow(
      id: 'tpl_interview_prep',
      name: 'Interview prep',
      description: 'Interactive mock interview with technical & behavioral feedback.',
      trigger: WorkflowTrigger.manual,
      action: WorkflowActionType.openChatWithPrompt,
      payload:
          'Start an interactive interview prep session. Ask me my target role and experience level, then ask 5 structured questions one at a time with feedback after each answer.',
      isEnabled: true,
    ),
  ];

  WorkflowsController() : super(const WorkflowsState()) {
    _load();
  }

  Future<void> retryLoad() => _load();

  Future<void> _load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final jsonStr = prefs.getString(_kStorageKey);

      if (jsonStr != null && jsonStr.isNotEmpty) {
        final decoded = json.decode(jsonStr) as List;
        final list =
            decoded.map((e) => Workflow.fromJson(e as Map<String, dynamic>)).toList();
        state = state.copyWith(workflows: list, isLoading: false);
        return;
      }

      // Seed initial HiTech workflows from the 3 ready templates
      final seeded = readyTemplates
          .map((tpl) => tpl.copyWith(id: _uuid.v4()))
          .toList();

      state = state.copyWith(workflows: seeded, isLoading: false);
      await _save(seeded);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not load saved workflows: $e',
      );
    }
  }

  Future<void> _save(List<Workflow> list) async {
    final prefs = await SharedPreferences.getInstance();
    final encoded = json.encode(list.map((w) => w.toJson()).toList());
    await prefs.setString(_kStorageKey, encoded);
  }

  Future<void> toggleWorkflow(String id) async {
    final updated = state.workflows.map((w) {
      if (w.id == id) {
        return w.copyWith(isEnabled: !w.isEnabled);
      }
      return w;
    }).toList();

    state = state.copyWith(workflows: updated);
    await _save(updated);
  }

  Future<void> addFromTemplate(Workflow template) async {
    final copy = template.copyWith(
      id: _uuid.v4(),
      isEnabled: true,
    );
    final list = [copy, ...state.workflows];
    state = state.copyWith(workflows: list, clearError: true);
    await _save(list);
  }

  Future<void> addWorkflow({
    required String name,
    required String description,
    required WorkflowTrigger trigger,
    required WorkflowActionType action,
    required String payload,
    String? timeString,
  }) async {
    final newWorkflow = Workflow(
      id: _uuid.v4(),
      name: name.trim(),
      description: description.trim(),
      trigger: trigger,
      action: action,
      payload: payload.trim(),
      timeString: timeString,
      isEnabled: true,
    );

    final list = [newWorkflow, ...state.workflows];
    state = state.copyWith(workflows: list, clearError: true);
    await _save(list);
  }

  Future<void> deleteWorkflow(String id) async {
    final list = state.workflows.where((w) => w.id != id).toList();
    state = state.copyWith(workflows: list);
    await _save(list);
  }
}
