import 'package:drift/drift.dart';

import '../local/app_database.dart';

class CategoryRepository {
  CategoryRepository(this._db);
  final AppDatabase _db;

  Stream<List<CategoryEntry>> watchCategories({TransactionType? type}) {
    final q = _db.select(_db.categories);
    if (type != null) q.where((c) => c.type.equalsValue(type));
    q.orderBy([(c) => OrderingTerm.asc(c.name)]);
    return q.watch();
  }

  Future<List<CategoryEntry>> getAll() => _db.select(_db.categories).get();
}
