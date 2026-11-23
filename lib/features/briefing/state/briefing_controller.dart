import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/features/briefing/data/briefing_repository.dart';
import 'package:hitech/features/briefing/models/briefing_data.dart';
import 'package:hitech/features/briefing/state/briefing_state.dart';

final briefingRepositoryProvider = Provider<BriefingRepository>((ref) {
  return BriefingRepository();
});

final briefingControllerProvider =
    StateNotifierProvider<BriefingController, BriefingState>((ref) {
  final repo = ref.watch(briefingRepositoryProvider);
  return BriefingController(repo);
});

class BriefingController extends StateNotifier<BriefingState> {
  final BriefingRepository _repo;
  Timer? _refreshTimer;

  BriefingController(this._repo) : super(const BriefingState()) {
    loadBriefing();
  }

  void loadBriefing() {
    state = state.copyWith(status: BriefingStatus.loading);
    try {
      final digest = _repo.getExecutiveBriefing();
      state = state.copyWith(
        status: BriefingStatus.ready,
        digest: digest,
      );
      // Seamlessly fetch real-time live market quotes immediately
      refreshBriefing();
      _startPeriodicRefresh();
    } catch (e) {
      state = state.copyWith(
        status: BriefingStatus.error,
        errorMessage: 'Unable to synthesize daily briefing: $e',
      );
    }
  }

  void _startPeriodicRefresh() {
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      refreshBriefing();
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  Future<void> refreshBriefing() async {
    state = state.copyWith(status: BriefingStatus.refreshing);
    try {
      final digest = await _repo.fetchLiveBriefing(forceRefresh: true);
      state = state.copyWith(
        status: BriefingStatus.ready,
        digest: digest,
      );
    } catch (e) {
      state = state.copyWith(
        status: BriefingStatus.error,
        errorMessage: 'Unable to refresh briefing: $e',
      );
    }
  }

  void toggleAgendaItem(String id) {
    final digest = state.digest;
    if (digest == null) return;

    final updatedAgenda = digest.agenda.map((item) {
      if (item.id == id) {
        return item.copyWith(isCompleted: !item.isCompleted);
      }
      return item;
    }).toList();

    state = state.copyWith(
      digest: BriefingDigest(
        greeting: digest.greeting,
        dateString: digest.dateString,
        executiveSummary: digest.executiveSummary,
        keyTakeaways: digest.keyTakeaways,
        markets: digest.markets,
        agenda: updatedAgenda,
        signals: digest.signals,
        recommendedActions: digest.recommendedActions,
        economicEvents: digest.economicEvents,
      ),
    );
  }

  void toggleAudioPlayer() {
    state = state.copyWith(isAudioPlaying: !state.isAudioPlaying);
  }

  void selectCategory(String category) {
    state = state.copyWith(selectedCategory: category);
  }
}
