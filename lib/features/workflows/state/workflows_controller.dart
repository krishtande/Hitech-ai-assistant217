import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/features/workflows/models/workflow.dart';

class WorkflowsState {
  final List<Workflow> workflows;
  final bool isLoading;

  const WorkflowsState({
    this.workflows = const [],
    this.isLoading = false,
  });

  WorkflowsState copyWith({
    List<Workflow>? workflows,
    bool? isLoading,
  }) {
    return WorkflowsState(
      workflows: workflows ?? this.workflows,
      isLoading: isLoading ?? this.isLoading,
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

  WorkflowsController() : super(const WorkflowsState()) {
    _load();
  }

  Future<void> _load() async {
    state = state.copyWith(isLoading: true);
    final prefs = await SharedPreferences.getInstance();
    final jsonStr = prefs.getString(_kStorageKey);

    if (jsonStr != null && jsonStr.isNotEmpty) {
      try {
        final decoded = json.decode(jsonStr) as List;
        final list = decoded.map((e) => Workflow.fromJson(e as Map<String, dynamic>)).toList();
        state = state.copyWith(workflows: list, isLoading: false);
        return;
      } catch (_) {}
    }

    // Seed initial executive workflows
    final seeded = [
      Workflow(
        id: _uuid.v4(),
        name: 'Morning Briefing Routine',
        description: 'Auto-synthesizes macro intelligence & today’s strategic agenda.',
        trigger: WorkflowTrigger.timeOfDay,
        action: WorkflowActionType.showBriefing,
        timeString: '08:30 AM',
        payload: '',
        isEnabled: false,
      ),
      Workflow(
        id: _uuid.v4(),
        name: 'Board Strategy Assistant',
        description: 'Opens a private chat with a pre-configured Q4 governance prompt.',
        trigger: WorkflowTrigger.manual,
        action: WorkflowActionType.openChatWithPrompt,
        payload: 'Prepare executive summary for Q4 board review with YoY margins.',
        isEnabled: true,
      ),
      Workflow(
        id: _uuid.v4(),
        name: 'Executive Summary Triage',
        description: 'App launch routine verifying liquidity coverage and key action items.',
        trigger: WorkflowTrigger.appOpen,
        action: WorkflowActionType.addReminder,
        payload: 'Review Tier-1 cloud accelerator commitments before EOD.',
        isEnabled: false,
      ),
    ];

    state = state.copyWith(workflows: seeded, isLoading: false);
    await _save(seeded);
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
    state = state.copyWith(workflows: list);
    await _save(list);
  }

  Future<void> deleteWorkflow(String id) async {
    final list = state.workflows.where((w) => w.id != id).toList();
    state = state.copyWith(workflows: list);
    await _save(list);
  }
}
