import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:hitech/data/database/app_database.dart';
import 'package:hitech/data/database/database_provider.dart';
import 'package:hitech/data/repositories/message_sources_cache.dart';
import 'package:hitech/models/chat_message.dart';
import 'package:hitech/models/conversation.dart';

/// Repository providing clean domain-level access to chat persistence.
/// All UI and state management classes depend on this, never on Drift directly.
class ConversationRepository {
  final AppDatabase _db;
  final _uuid = const Uuid();

  ConversationRepository(this._db);

  // ---------------------------------------------------------------------------
  // Conversations
  // ---------------------------------------------------------------------------

  /// Emits the full conversation list (with messages) whenever anything changes.
  Stream<List<Conversation>> watchConversations() {
    return _db.watchAllConversations().asyncMap((rows) async {
      final metaMap = await MessageSourcesCache.loadAllMeta();
      final convFutures = rows.map((row) async {
        final messages = await _db.getMessagesForConversation(row.id);
        return _rowToConversation(row, messages, metaMap);
      });
      return Future.wait(convFutures);
    });
  }

  /// Fetches a single conversation with all messages.
  Future<Conversation?> getConversation(String id) async {
    final row = await _db.getConversationById(id);
    if (row == null) return null;
    final metaMap = await MessageSourcesCache.loadAllMeta();
    final messages = await _db.getMessagesForConversation(id);
    return _rowToConversation(row, messages, metaMap);
  }

  /// Creates a new conversation and returns its id.
  Future<String> createConversation({String title = 'New Conversation'}) async {
    final id = _uuid.v4();
    final now = DateTime.now();
    await _db.insertConversation(
      ConversationsCompanion.insert(
        id: id,
        title: title,
        createdAt: now,
        updatedAt: now,
      ),
    );
    return id;
  }

  /// Updates the title of an existing conversation.
  Future<void> updateTitle(String id, String title) =>
      _db.updateConversationTitle(id, title);

  /// Deletes a conversation and all its messages (cascade handled by Drift).
  Future<void> deleteConversation(String id) =>
      _db.deleteConversationById(id);

  /// Searches conversations by title substring.
  Future<List<Conversation>> searchConversations(String query) async {
    final metaMap = await MessageSourcesCache.loadAllMeta();
    final rows = await _db.searchConversationsByTitle(query);
    final convFutures = rows.map((row) async {
      final messages = await _db.getMessagesForConversation(row.id);
      return _rowToConversation(row, messages, metaMap);
    });
    return Future.wait(convFutures);
  }

  // ---------------------------------------------------------------------------
  // Messages
  // ---------------------------------------------------------------------------

  /// Saves a [ChatMessage] to a conversation (inserts or updates).
  Future<void> saveMessage(String conversationId, ChatMessage message) async {
    await _db.insertMessage(
      MessagesCompanion.insert(
        id: message.id,
        conversationId: conversationId,
        role: message.role.name,
        content: message.text,
        createdAt: message.createdAt,
        status: message.status.name,
        memoryUsed: message.memoryUsed != null ? Value(message.memoryUsed) : const Value.absent(),
      ),
    );
    await MessageSourcesCache.saveMetaForMessage(
      message.id,
      MessageMetaEntry(
        modelName: message.modelName,
        isLiveSearch: message.isLiveSearch,
        isOffline: message.isOffline,
        sources: message.sources,
      ),
    );
    await _db.touchConversation(conversationId);
  }

  /// Updates the text and status of an existing message (e.g. after streaming).
  Future<void> updateMessage(
    String conversationId,
    ChatMessage message,
  ) async {
    await _db.updateMessageText(
      message.id,
      message.text,
      message.status.name,
      memoryUsed: message.memoryUsed,
    );
    await MessageSourcesCache.saveMetaForMessage(
      message.id,
      MessageMetaEntry(
        modelName: message.modelName,
        isLiveSearch: message.isLiveSearch,
        isOffline: message.isOffline,
        sources: message.sources,
      ),
    );
    await _db.touchConversation(conversationId);
  }

  /// Deletes a single message by id.
  Future<void> deleteMessage(String id) async {
    await _db.deleteMessageById(id);
    await MessageSourcesCache.removeForMessage(id);
  }

  /// Toggle vault status of conversation.
  Future<void> setVaultStatus(String id, bool isVault) =>
      _db.setConversationVaultStatus(id, isVault);

  /// Watch vault conversations.
  Stream<List<Conversation>> watchVaultConversations() {
    return _db.watchVaultConversations().asyncMap((rows) async {
      final convFutures = rows.map((row) async {
        final messages = await _db.getMessagesForConversation(row.id);
        return _rowToConversation(row, messages);
      });
      return Future.wait(convFutures);
    });
  }

  /// Clears all non-vault chat history
  Future<void> clearAllChatHistory({bool includeVault = false}) async {
    await _db.clearAllChatHistory(includeVault: includeVault);
    await MessageSourcesCache.clear();
  }

  /// Exports all non-vault data as a JSON-serializable Map
  Future<Map<String, dynamic>> exportAllData() => _db.exportAllData();

  /// Hard purge of all application data
  Future<void> purgeAllData() async {
    await _db.purgeAllData();
    await MessageSourcesCache.clear();
  }

  /// Generates N mock messages using Drift batch insertion to benchmark scrolling performance
  Future<String> generateStressTestMessages({int count = 2000}) async {
    final convId = await createConversation(title: 'High-Density Stress Test ($count Msgs)');
    final now = DateTime.now();

    await _db.batch((batch) {
      for (var i = 1; i <= count; i++) {
        final isUser = i.isOdd;
        batch.insert(
          _db.messages,
          MessagesCompanion.insert(
            id: 'stress_${convId}_$i',
            conversationId: convId,
            role: isUser ? 'user' : 'assistant',
            content: isUser
                ? 'Benchmark Query #$i: Synthesize EBITDA projection matrix and liquidity buffers.'
                : 'Benchmark Response #$i: **Analysis confirmed**. Enterprise resilience index remains stable at 94.2%. Liquidity buffer is fully solvent.',
            createdAt: now.add(Duration(seconds: i)),
            status: 'done',
          ),
        );
      }
    });

    return convId;
  }

  // ---------------------------------------------------------------------------
  // Mappers
  // ---------------------------------------------------------------------------

  Conversation _rowToConversation(
    ConversationRow row,
    List<MessageRow> messageRows, [
    Map<String, MessageMetaEntry> metaMap = const {},
  ]) {
    return Conversation(
      id: row.id,
      title: row.title,
      createdAt: row.createdAt,
      updatedAt: row.updatedAt,
      messages: messageRows.map((m) => _rowToMessage(m, metaMap)).toList(),
      isVault: row.isVault,
    );
  }

  ChatMessage _rowToMessage(
    MessageRow row, [
    Map<String, MessageMetaEntry> metaMap = const {},
  ]) {
    final meta = metaMap[row.id];
    return ChatMessage(
      id: row.id,
      role: MessageRole.values.firstWhere((e) => e.name == row.role),
      text: row.content,
      createdAt: row.createdAt,
      status: MessageStatus.values.firstWhere(
        (e) => e.name == row.status,
        orElse: () => MessageStatus.done,
      ),
      memoryUsed: row.memoryUsed,
      sources: meta?.sources ?? const [],
      modelName: meta?.modelName,
      isLiveSearch: meta?.isLiveSearch ?? false,
      isOffline: meta?.isOffline ?? false,
    );
  }
}

/// Riverpod provider for [ConversationRepository].
final conversationRepositoryProvider = Provider<ConversationRepository>((ref) {
  final db = ref.watch(appDatabaseProvider);
  return ConversationRepository(db);
});
