import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hitech/data/database/app_database.dart';

/// Riverpod provider for the singleton [AppDatabase].
/// Disposed automatically when the ProviderScope is destroyed.
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
