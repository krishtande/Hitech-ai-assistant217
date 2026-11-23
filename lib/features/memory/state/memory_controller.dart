import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/features/memory/data/memory_repository.dart';
import 'package:hitech/features/memory/models/memory_item.dart';
import 'package:hitech/features/memory/state/memory_state.dart';

final memoryControllerProvider =
    StateNotifierProvider<MemoryController, MemoryState>((ref) {
  final repo = ref.watch(memoryRepositoryProvider);
  return MemoryController(repo);
});

class MemoryController extends StateNotifier<MemoryState> {
  final MemoryRepository _repo;
  final _uuid = const Uuid();
  StreamSubscription<List<MemoryItem>>? _sub;

  MemoryController(this._repo) : super(const MemoryState()) {
    _init();
  }

  Future<void> _init() async {
    state = state.copyWith(isLoading: true);
    await _repo.seedIfEmpty();
    _sub = _repo.watchMemories().listen((items) {
      state = state.copyWith(items: items, isLoading: false);
    });
  }

  Future<void> addMemory({
    required String text,
    required MemoryCategory category,
    bool pinned = false,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;

    final now = DateTime.now();
    final item = MemoryItem(
      id: _uuid.v4(),
      text: cleanText,
      category: category,
      createdAt: now,
      updatedAt: now,
      pinned: pinned,
    );

    await _repo.saveMemory(item);
  }

  Future<void> updateMemory({
    required String id,
    required String text,
    required MemoryCategory category,
    required bool pinned,
  }) async {
    final cleanText = text.trim();
    if (cleanText.isEmpty) return;

    final existing = state.items.firstWhere(
      (m) => m.id == id,
      orElse: () => MemoryItem(
        id: id,
        text: cleanText,
        category: category,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        pinned: pinned,
      ),
    );

    final updated = existing.copyWith(
      text: cleanText,
      category: category,
      pinned: pinned,
      updatedAt: DateTime.now(),
    );

    await _repo.updateMemory(updated);
  }

  Future<void> deleteMemory(String id) async {
    await _repo.deleteMemory(id);
  }

  Future<void> togglePin(String id) async {
    final item = state.items.where((i) => i.id == id).firstOrNull;
    if (item == null) return;
    await _repo.togglePin(id, !item.pinned);
  }

  Future<void> clearAllMemories() async {
    await _repo.clearAll();
  }

  void selectCategory(MemoryCategory? category) {
    if (category == null) {
      state = state.copyWith(clearCategory: true);
    } else {
      state = state.copyWith(selectedCategory: category);
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void toggleContextInjection() {
    state = state.copyWith(
      isContextInjectionEnabled: !state.isContextInjectionEnabled,
    );
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
