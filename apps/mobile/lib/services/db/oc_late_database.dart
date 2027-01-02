import 'dart:async';

import 'package:drift/backends.dart';

/// A database opened when it is first asked for, like drift's LazyDatabase, with one difference: when [opener] fails (the phone is locked, its
/// disk is full), the next one who asks tries again. LazyDatabase would keep that failure until the app is closed.
class OcLateDatabase extends QueryExecutor {
  OcLateDatabase(this.opener);

  final FutureOr<QueryExecutor> Function() opener;
  Future<QueryExecutor>? _opening;
  QueryExecutor? _db;

  Future<QueryExecutor> _ready() => _opening ??= () async {
        try {
          return _db = await opener();
        } catch (_) {
          _opening = null;
          rethrow;
        }
      }();

  @override
  SqlDialect get dialect => SqlDialect.sqlite;

  @override
  Future<bool> ensureOpen(QueryExecutorUser user) async => (await _ready()).ensureOpen(user);

  // (drift asks for these only after `ensureOpen`)
  @override
  QueryExecutor beginExclusive() => _db!.beginExclusive();
  @override
  TransactionExecutor beginTransaction() => _db!.beginTransaction();
  @override
  Future<void> runBatched(BatchedStatements statements) => _db!.runBatched(statements);
  @override
  Future<void> runCustom(String statement, [List<Object?>? args]) => _db!.runCustom(statement, args);
  @override
  Future<int> runDelete(String statement, List<Object?> args) => _db!.runDelete(statement, args);
  @override
  Future<int> runInsert(String statement, List<Object?> args) => _db!.runInsert(statement, args);
  @override
  Future<List<Map<String, Object?>>> runSelect(String statement, List<Object?> args) => _db!.runSelect(statement, args);
  @override
  Future<int> runUpdate(String statement, List<Object?> args) => _db!.runUpdate(statement, args);

  @override
  Future<void> close() async {
    if (_opening case final opening?) await (await opening).close();
  }
}
