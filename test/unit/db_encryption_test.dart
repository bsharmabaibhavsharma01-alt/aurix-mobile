import 'dart:io';

import 'package:aurix/core/db/encrypted_database.dart';
import 'package:aurix/core/security/secret_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('aurix_db'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('The database key is made once and kept', () async {
    final store = MemorySecretStore();
    final a = await loadOrCreateDatabaseKey(store);
    final b = await loadOrCreateDatabaseKey(store);
    expect(a, b);
    expect(a.length, greaterThanOrEqualTo(42));
    expect(newDatabaseKey(), isNot(a));
  });

  test('The chat file is encrypted: unreadable without the key', () {
    final path = '${dir.path}/chats.db';
    final key = newDatabaseKey();

    final db = sqlite3.open(path);
    unlockDatabase(db, key);
    db.execute('CREATE TABLE t (secret TEXT)');
    db.execute("INSERT INTO t VALUES ('my private chat')");
    db.close();

    // The raw file does not contain the text.
    final raw = File(path).readAsBytesSync();
    expect(String.fromCharCodes(raw).contains('my private chat'), isFalse);

    // Wrong key: cannot read.
    final wrong = sqlite3.open(path);
    expect(() => unlockDatabase(wrong, newDatabaseKey()), throwsA(anything));
    wrong.close();

    // Right key: reads back.
    final again = sqlite3.open(path);
    unlockDatabase(again, key);
    expect(again.select('SELECT secret FROM t').single['secret'],
        'my private chat');
    again.close();
  });
}
