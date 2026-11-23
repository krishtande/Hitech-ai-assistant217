import 'package:hitech/features/briefing/models/briefing_data.dart';

enum BriefingStatus { loading, ready, refreshing, error }

class BriefingState {
  final BriefingStatus status;
  final BriefingDigest? digest;
  final bool isAudioPlaying;
  final String selectedCategory; // 'All' or specific category
  final String? errorMessage;

  const BriefingState({
    this.status = BriefingStatus.loading,
    this.digest,
    this.isAudioPlaying = false,
    this.selectedCategory = 'All',
    this.errorMessage,
  });

  BriefingState copyWith({
    BriefingStatus? status,
    BriefingDigest? digest,
    bool? isAudioPlaying,
    String? selectedCategory,
    String? errorMessage,
  }) {
    return BriefingState(
      status: status ?? this.status,
      digest: digest ?? this.digest,
      isAudioPlaying: isAudioPlaying ?? this.isAudioPlaying,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      errorMessage: errorMessage ?? this.errorMessage,
    );
  }
}
