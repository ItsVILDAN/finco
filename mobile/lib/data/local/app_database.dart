import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';
import 'package:flutter/material.dart' show Icons, Colors;

import '../models/enums.dart';
import 'tables.dart';

export '../models/enums.dart';
export 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(tables: [Categories, Transactions, ImportBatches])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor]) : super(executor ?? driftDatabase(name: 'finco'));

  @override
  int get schemaVersion => 3;

  /// Category for money moved between the user's own accounts (also used by the
  /// server's statement import). Its transactions are excluded from analytics.
  static const ownAccountsCategory = 'Own accounts';

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedCategories();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(importBatches);
            await m.addColumn(transactions, transactions.importBatchId);
          }
          if (from < 3) {
            await m.addColumn(categories, categories.excludeFromStats);
            final existing = await (select(categories)..where((c) => c.name.equals(ownAccountsCategory))).getSingleOrNull();
            if (existing == null) {
              await into(categories).insert(_ownAccountsCompanion());
            } else {
              await (update(categories)..where((c) => c.id.equals(existing.id)))
                  .write(const CategoriesCompanion(excludeFromStats: Value(true)));
            }
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _seedCategories() async {
    final seeds = <(String, TransactionType, int, int)>[
      ('Food', TransactionType.expense, Icons.restaurant.codePoint, Colors.orange.toARGB32()),
      ('Transport', TransactionType.expense, Icons.directions_bus.codePoint, Colors.blue.toARGB32()),
      ('Shopping', TransactionType.expense, Icons.shopping_bag.codePoint, Colors.purple.toARGB32()),
      ('Bills', TransactionType.expense, Icons.receipt_long.codePoint, Colors.red.toARGB32()),
      ('Health', TransactionType.expense, Icons.local_hospital.codePoint, Colors.pink.toARGB32()),
      ('Entertainment', TransactionType.expense, Icons.movie.codePoint, Colors.indigo.toARGB32()),
      ('Transfers', TransactionType.expense, Icons.swap_horiz.codePoint, Colors.blueGrey.toARGB32()),
      ('Other', TransactionType.expense, Icons.more_horiz.codePoint, Colors.grey.toARGB32()),
      ('Salary', TransactionType.income, Icons.work.codePoint, Colors.green.toARGB32()),
      ('Gifts', TransactionType.income, Icons.card_giftcard.codePoint, Colors.teal.toARGB32()),
      ('Other income', TransactionType.income, Icons.attach_money.codePoint, Colors.lightGreen.toARGB32()),
    ];
    await batch((b) {
      b.insertAll(categories, [
        for (final (name, type, icon, color) in seeds)
          CategoriesCompanion.insert(name: name, type: type, iconCodePoint: icon, colorValue: color),
      ]);
      b.insert(categories, _ownAccountsCompanion());
    });
  }

  static CategoriesCompanion _ownAccountsCompanion() => CategoriesCompanion.insert(
        name: ownAccountsCategory,
        type: TransactionType.expense,
        iconCodePoint: Icons.account_balance.codePoint,
        colorValue: Colors.cyan.toARGB32(),
        excludeFromStats: const Value(true),
      );
}
