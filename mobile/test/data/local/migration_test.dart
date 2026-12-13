import 'package:drift/native.dart';
import 'package:finco/data/local/app_database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

void main() {
  test('fresh database seeds the excluded "Own accounts" category', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final own = await (db.select(db.categories)
          ..where((c) => c.name.equals(AppDatabase.ownAccountsCategory)))
        .getSingle();
    expect(own.excludeFromStats, isTrue);
    final food = await (db.select(db.categories)..where((c) => c.name.equals('Food'))).getSingle();
    expect(food.excludeFromStats, isFalse);
  });

  test('v2 database upgrades to v3 keeping data and adding "Own accounts"', () async {
    final raw = sqlite3.openInMemory();
    // Minimal v2 schema (categories without exclude_from_stats).
    raw.execute('''
      CREATE TABLE categories (id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
        type TEXT NOT NULL, icon_code_point INTEGER NOT NULL, color_value INTEGER NOT NULL);
      CREATE TABLE import_batches (id TEXT NOT NULL PRIMARY KEY, file_name TEXT NOT NULL,
        imported_at INTEGER NOT NULL, new_count INTEGER NOT NULL, existing_count INTEGER NOT NULL,
        conflict_count INTEGER NOT NULL);
      CREATE TABLE transactions (id TEXT NOT NULL PRIMARY KEY, type TEXT NOT NULL,
        amount_minor INTEGER NOT NULL, currency TEXT NOT NULL DEFAULT 'KGS',
        category_id INTEGER NULL REFERENCES categories (id) ON DELETE SET NULL,
        description TEXT NOT NULL DEFAULT '', date INTEGER NOT NULL, source TEXT NOT NULL,
        external_id TEXT NULL, fingerprint TEXT NULL,
        import_batch_id TEXT NULL REFERENCES import_batches (id),
        is_synced INTEGER NOT NULL DEFAULT 0, created_at INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL DEFAULT 0);
      INSERT INTO categories (name, type, icon_code_point, color_value) VALUES ('Food', 'expense', 1, 1);
      INSERT INTO transactions (id, type, amount_minor, category_id, date, source)
        VALUES ('t1', 'expense', 500, 1, 0, 'manual');
      PRAGMA user_version = 2;
    ''');
    final db = AppDatabase(NativeDatabase.opened(raw));
    addTearDown(db.close);

    final categories = await db.select(db.categories).get();
    expect(categories.map((c) => c.name), ['Food', AppDatabase.ownAccountsCategory]);
    expect(categories.last.excludeFromStats, isTrue);
    expect(categories.first.excludeFromStats, isFalse);
    expect((await db.select(db.transactions).getSingle()).amountMinor, 500);
    expect(await db.customSelect('PRAGMA user_version').map((r) => r.read<int>('user_version')).getSingle(), 3);
  });
}
