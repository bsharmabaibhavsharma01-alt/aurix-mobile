import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';

import '../security/secret_store.dart';

const String dbKeyName = 'db.key';
const String dbFileName = 'aurix_chats.db';

/// A new random 256-bit database key, as text.
String newDatabaseKey([Random? random]) {
  final r = random ?? Random.secure();
  final bytes = List<int>.generate(32, (_) => r.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// The database key from the phone's secure storage, made once on first run.
Future<String> loadOrCreateDatabaseKey(SecretStore store) async {
  final existing = await store.read(dbKeyName);
  if (existing != null && existing.isNotEmpty) return existing;
  final key = newDatabaseKey();
  await store.write(dbKeyName, key);
  return key;
}

/// Unlocks an encrypted SQLite file and checks the encryption library is
/// the one in use (never silently falls back to plain SQLite).
void unlockDatabase(Database db, String key) {
  if (key.contains("'")) throw ArgumentError('Bad database key');
  db.execute("PRAGMA key = '$key';");
  // Plain SQLite has no sqlite3mc_version(), so this fails if the
  // encryption library did not load.
  final version = db.select('SELECT sqlite3mc_version() AS v');
  if (version.isEmpty) {
    throw StateError('Encryption library missing; refusing to open.');
  }
  // Fails with "file is not a database" if the key is wrong.
  db.select('SELECT count(*) FROM sqlite_master;');
}

/// Opens (or creates) the encrypted chat database file.
QueryExecutor openEncryptedDatabase(File file, String key) =>
    NativeDatabase.createInBackground(
      file,
      setup: (db) => unlockDatabase(db, key),
    );

/// The chat database in the app's private folder, encrypted with a key kept
/// in the Android Keystore / iPhone Keychain.
QueryExecutor openAppDatabase(SecretStore store) => LazyDatabase(() async {
      final key = await loadOrCreateDatabaseKey(store);
      final dir = await getApplicationSupportDirectory();
      return openEncryptedDatabase(File('${dir.path}/$dbFileName'), key);
    });
