import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/features/memory/models/memory_item.dart';

class MemoryRepository {
  final AppDatabase _db;
  final _uuid = const Uuid();

  MemoryRepository(this._db);

  Stream<List<MemoryItem>> watchMemories() {
    return _db.watchAllMemories().map((rows) => rows.map(_rowToItem).toList());
  }

  Future<List<MemoryItem>> getMemories() async {
    final rows = await _db.getAllMemories();
    return rows.map(_rowToItem).toList();
  }

  Future<void> seedIfEmpty() async {
    final existing = await _db.getAllMemories();
    if (existing.isEmpty) {
      final now = DateTime.now();
      final samples = [
        MemoryItem(
          id: _uuid.v4(),
          text: 'Prefers concise, metric-dense answers with clear bottom-line recommendations first (BLUF). Avoid verbose introductory pleasantries.',
          category: MemoryCategory.preference,
          createdAt: now.subtract(const Duration(days: 14)),
          updatedAt: now.subtract(const Duration(days: 1)),
          pinned: true,
        ),
        MemoryItem(
          id: _uuid.v4(),
          text: 'Always format financial tables with year-over-year (YoY) percentage deltas and margin sensitivity comparisons.',
          category: MemoryCategory.preference,
          createdAt: now.subtract(const Duration(days: 10)),
          updatedAt: now.subtract(const Duration(days: 2)),
          pinned: true,
        ),
        MemoryItem(
          id: _uuid.v4(),
          text: 'Chairwoman is Victoria Vance. Board audit review focuses on autonomous compute governance and liquidity coverage.',
          category: MemoryCategory.person,
          createdAt: now.subtract(const Duration(days: 20)),
          updatedAt: now.subtract(const Duration(days: 3)),
          pinned: true,
        ),
        MemoryItem(
          id: _uuid.v4(),
          text: 'Project Apex: Target deployment of 4,096 next-gen compute accelerators by Q4 across Tier-4 regional hubs.',
          category: MemoryCategory.project,
          createdAt: now.subtract(const Duration(days: 12)),
          updatedAt: now.subtract(const Duration(hours: 12)),
          pinned: true,
        ),
        MemoryItem(
          id: _uuid.v4(),
          text: 'Confidentiality protocol: Never disclose internal EBITDA margins, unreleased ARR numbers, or API keys.',
          category: MemoryCategory.fact,
          createdAt: now.subtract(const Duration(days: 30)),
          updatedAt: now.subtract(const Duration(days: 5)),
          pinned: false,
        ),
      ];

      for (final sample in samples) {
        await saveMemory(sample);
      }
    }
  }

  Future<void> saveMemory(MemoryItem item) async {
    await _db.insertMemory(
      MemoriesCompanion.insert(
        id: item.id,
        content: item.text,
        category: item.category.name,
        createdAt: item.createdAt,
        updatedAt: item.updatedAt,
        pinned: Value(item.pinned),
      ),
    );
  }

  Future<void> updateMemory(MemoryItem item) async {
    await _db.updateMemoryItem(
      item.id,
      item.text,
      item.category.name,
      item.pinned,
    );
  }

  Future<void> togglePin(String id, bool pinned) async {
    await _db.toggleMemoryPinned(id, pinned);
  }

  Future<void> deleteMemory(String id) async {
    await _db.deleteMemoryById(id);
  }

  Future<void> clearAll() async {
    await _db.deleteAllMemories();
  }

  MemoryItem _rowToItem(MemoryRow row) {
    return MemoryItem(
      id: row.id,
      text: row.content,
      category: MemoryCategory.fromString(row.category),
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      pinned: row.pinned,
    );
  }
}

final memoryRepositoryProvider = Provider<MemoryRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return MemoryRepository(db);
});
