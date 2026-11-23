import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/features/memory/data/memory_repository.dart';
import 'package:hitech/features/memory/models/memory_item.dart';

abstract class MemoryService {
  Future<List<MemoryItem>> getRelevant(String query);
}

class LocalMemoryService implements MemoryService {
  final MemoryRepository _repo;

  LocalMemoryService(this._repo);

  @override
  Future<List<MemoryItem>> getRelevant(String query) async {
    final allMemories = await _repo.getMemories();
    if (allMemories.isEmpty) return [];

    final cleanQuery = query.toLowerCase().trim();
    if (cleanQuery.isEmpty) {
      // If empty query, return pinned memories as active context
      return allMemories.where((m) => m.pinned).toList();
    }

    final queryWords = cleanQuery
        .replaceAll(RegExp(r'[^\w\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 2)
        .toSet();

    if (queryWords.isEmpty) {
      return allMemories.where((m) => m.pinned).toList();
    }

    // Score memories based on keyword occurrences + pinned bonus
    final scored = <MemoryItem, int>{};

    for (final memory in allMemories) {
      final memoryText = memory.text.toLowerCase();
      final categoryText = memory.category.label.toLowerCase();

      int score = 0;
      for (final word in queryWords) {
        if (memoryText.contains(word)) score += 3;
        if (categoryText.contains(word)) score += 2;
      }

      // Check common associations
      if (cleanQuery.contains('budget') || cleanQuery.contains('financial') || cleanQuery.contains('margin')) {
        if (memoryText.contains('financial') || memoryText.contains('margin') || memoryText.contains('yoy')) {
          score += 5;
        }
      }
      if (cleanQuery.contains('board') || cleanQuery.contains('vance') || cleanQuery.contains('governance')) {
        if (memoryText.contains('vance') || memoryText.contains('board') || memoryText.contains('governance')) {
          score += 5;
        }
      }
      if (cleanQuery.contains('apex') || cleanQuery.contains('compute') || cleanQuery.contains('gpu')) {
        if (memoryText.contains('apex') || memoryText.contains('compute') || memoryText.contains('accelerator')) {
          score += 5;
        }
      }
      if (cleanQuery.contains('secret') || cleanQuery.contains('confidential') || cleanQuery.contains('ebitda')) {
        if (memoryText.contains('confidentiality') || memoryText.contains('ebitda')) {
          score += 5;
        }
      }
      if (cleanQuery.contains('summary') || cleanQuery.contains('brief') || cleanQuery.contains('format')) {
        if (memoryText.contains('bluf') || memoryText.contains('concise')) {
          score += 4;
        }
      }

      if (memory.pinned) score += 2;

      if (score > 0) {
        scored[memory] = score;
      }
    }

    final results = scored.keys.toList()
      ..sort((a, b) => scored[b]!.compareTo(scored[a]!));

    return results;
  }
}

final memoryServiceProvider = Provider<MemoryService>((ref) {
  final repo = ref.watch(memoryRepositoryProvider);
  return LocalMemoryService(repo);
});
