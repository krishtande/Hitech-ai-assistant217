import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

// ---------------------------------------------------------------------------
// Table definitions
// ---------------------------------------------------------------------------

@DataClassName('ConversationRow')
class Conversations extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isVault => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MessageRow')
class Messages extends Table {
  TextColumn get id => text()();
  TextColumn get conversationId =>
      text().references(Conversations, #id, onDelete: KeyAction.cascade)();
  TextColumn get role => text()(); // 'user' | 'assistant'
  TextColumn get content => text().named('text')();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get status => text()(); // 'done' | 'error'
  TextColumn get memoryUsed => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('MemoryRow')
class Memories extends Table {
  TextColumn get id => text()();
  TextColumn get content => text().named('text')();
  TextColumn get category => text()(); // 'Preference', 'Person', 'Project', 'Fact'
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get pinned => boolean().withDefault(const Constant(false))();

  @override
  Set<Column> get primaryKey => {id};
}

@DataClassName('BriefingTaskRow')
class BriefingTasks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  BoolColumn get isCompleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

// ---------------------------------------------------------------------------
// Database
// ---------------------------------------------------------------------------

@DriftDatabase(tables: [Conversations, Messages, Memories, BriefingTasks])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? _openConnection());

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(memories);
            await m.createTable(briefingTasks);
            await m.addColumn(conversations, conversations.isVault);
            await m.addColumn(messages, messages.memoryUsed);
          }
        },
      );

  // --- Conversations ---

  Stream<List<ConversationRow>> watchAllConversations({bool includeVault = false}) {
    final query = select(conversations);
    if (!includeVault) {
      query.where((t) => t.isVault.equals(false));
    }
    return (query..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).watch();
  }

  Stream<List<ConversationRow>> watchVaultConversations() =>
      (select(conversations)
            ..where((t) => t.isVault.equals(true))
            ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
          .watch();

  Future<ConversationRow?> getConversationById(String id) =>
      (select(conversations)..where((t) => t.id.equals(id)))
          .getSingleOrNull();

  Future<void> insertConversation(ConversationsCompanion companion) =>
      into(conversations).insert(companion);

  Future<void> updateConversationTitle(String id, String newTitle) =>
      (update(conversations)..where((t) => t.id.equals(id))).write(
        ConversationsCompanion(
          title: Value(newTitle),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> setConversationVaultStatus(String id, bool isVault) =>
      (update(conversations)..where((t) => t.id.equals(id))).write(
        ConversationsCompanion(
          isVault: Value(isVault),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> touchConversation(String id) =>
      (update(conversations)..where((t) => t.id.equals(id))).write(
        ConversationsCompanion(updatedAt: Value(DateTime.now())),
      );

  Future<void> deleteConversationById(String id) =>
      (delete(conversations)..where((t) => t.id.equals(id))).go();

  Future<List<ConversationRow>> searchConversationsByTitle(
    String query, {
    bool includeVault = false,
  }) {
    final q = select(conversations)..where((t) => t.title.like('%$query%'));
    if (!includeVault) {
      q.where((t) => t.isVault.equals(false));
    }
    return (q..orderBy([(t) => OrderingTerm.desc(t.updatedAt)])).get();
  }

  // --- Messages ---

  Stream<List<MessageRow>> watchMessagesForConversation(String conversationId) =>
      (select(messages)
            ..where((t) => t.conversationId.equals(conversationId))
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  Future<List<MessageRow>> getMessagesForConversation(String conversationId) =>
      (select(messages)
            ..where((t) => t.conversationId.equals(conversationId))
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .get();

  Future<void> insertMessage(MessagesCompanion companion) =>
      into(messages).insert(companion);

  Future<void> updateMessageText(
    String id,
    String text,
    String status, {
    String? memoryUsed,
  }) =>
      (update(messages)..where((t) => t.id.equals(id))).write(
        MessagesCompanion(
          content: Value(text),
          status: Value(status),
          memoryUsed: memoryUsed != null ? Value(memoryUsed) : const Value.absent(),
        ),
      );

  Future<void> deleteMessageById(String id) =>
      (delete(messages)..where((t) => t.id.equals(id))).go();

  Future<void> deleteMessagesForConversation(String conversationId) =>
      (delete(messages)
            ..where((t) => t.conversationId.equals(conversationId)))
          .go();

  // --- Memories ---

  Stream<List<MemoryRow>> watchAllMemories() =>
      (select(memories)
            ..orderBy([
              (t) => OrderingTerm.desc(t.pinned),
              (t) => OrderingTerm.desc(t.updatedAt),
            ]))
          .watch();

  Future<List<MemoryRow>> getAllMemories() =>
      (select(memories)
            ..orderBy([
              (t) => OrderingTerm.desc(t.pinned),
              (t) => OrderingTerm.desc(t.updatedAt),
            ]))
          .get();

  Future<void> insertMemory(MemoriesCompanion companion) =>
      into(memories).insert(companion);

  Future<void> updateMemoryItem(
    String id,
    String text,
    String category,
    bool pinned,
  ) =>
      (update(memories)..where((t) => t.id.equals(id))).write(
        MemoriesCompanion(
          content: Value(text),
          category: Value(category),
          pinned: Value(pinned),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> toggleMemoryPinned(String id, bool pinned) =>
      (update(memories)..where((t) => t.id.equals(id))).write(
        MemoriesCompanion(
          pinned: Value(pinned),
          updatedAt: Value(DateTime.now()),
        ),
      );

  Future<void> deleteMemoryById(String id) =>
      (delete(memories)..where((t) => t.id.equals(id))).go();

  Future<void> deleteAllMemories() => delete(memories).go();

  // --- Briefing Tasks ---

  Stream<List<BriefingTaskRow>> watchAllTasks() =>
      (select(briefingTasks)..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .watch();

  Future<List<BriefingTaskRow>> getAllTasks() =>
      (select(briefingTasks)..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .get();

  Future<void> insertTask(BriefingTasksCompanion companion) =>
      into(briefingTasks).insert(companion);

  Future<void> toggleTaskCompleted(String id, bool isCompleted) =>
      (update(briefingTasks)..where((t) => t.id.equals(id))).write(
        BriefingTasksCompanion(isCompleted: Value(isCompleted)),
      );

  Future<void> deleteTaskById(String id) =>
      (delete(briefingTasks)..where((t) => t.id.equals(id))).go();

  // --- Data Sovereignty & Management ---

  Future<void> clearAllChatHistory({bool includeVault = false}) async {
    if (includeVault) {
      await delete(messages).go();
      await delete(conversations).go();
    } else {
      final nonVaultRows = await (select(conversations)..where((t) => t.isVault.equals(false))).get();
      for (final r in nonVaultRows) {
        await (delete(messages)..where((t) => t.conversationId.equals(r.id))).go();
        await (delete(conversations)..where((t) => t.id.equals(r.id))).go();
      }
    }
  }

  Future<Map<String, dynamic>> exportAllData() async {
    final nonVaultConvs = await (select(conversations)..where((t) => t.isVault.equals(false))).get();
    final allMessages = await select(messages).get();
    final allMems = await select(memories).get();
    final allTasks = await select(briefingTasks).get();

    return {
      'system': 'HiTech Executive Assistant',
      'schemaVersion': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'note': 'Zero-knowledge: Encrypted Private Vault conversations are excluded from plaintext export.',
      'conversations': nonVaultConvs.map((c) => {
        'id': c.id,
        'title': c.title,
        'createdAt': c.createdAt.toIso8601String(),
        'updatedAt': c.updatedAt.toIso8601String(),
      }).toList(),
      'messages': allMessages
          .where((m) => nonVaultConvs.any((c) => c.id == m.conversationId))
          .map((m) => {
            'id': m.id,
            'conversationId': m.conversationId,
            'role': m.role,
            'text': m.content,
            'createdAt': m.createdAt.toIso8601String(),
            'status': m.status,
            'memoryUsed': m.memoryUsed,
          })
          .toList(),
      'cognitiveMemories': allMems.map((m) => {
        'id': m.id,
        'text': m.content,
        'category': m.category,
        'pinned': m.pinned,
        'createdAt': m.createdAt.toIso8601String(),
      }).toList(),
      'briefingTasks': allTasks.map((t) => {
        'id': t.id,
        'title': t.title,
        'isCompleted': t.isCompleted,
        'createdAt': t.createdAt.toIso8601String(),
      }).toList(),
    };
  }

  Future<void> purgeAllData() async {
    await delete(messages).go();
    await delete(conversations).go();
    await delete(memories).go();
    await delete(briefingTasks).go();
  }
}

// ---------------------------------------------------------------------------
// Connection factory
// ---------------------------------------------------------------------------

QueryExecutor _openConnection() {
  return driftDatabase(
    name: 'hitech_chat_db',
    web: DriftWebOptions(
      sqlite3Wasm: Uri.parse('sqlite3.wasm'),
      driftWorker: Uri.parse('drift_worker.js'),
    ),
  );
}
