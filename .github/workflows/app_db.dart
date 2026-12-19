import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class AppDatabase {
  static final AppDatabase instance = AppDatabase._init();
  static Database? _database;

  AppDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('expense_tracker.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE accounts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL,
        balance REAL NOT NULL DEFAULT 0,
        currency TEXT NOT NULL DEFAULT 'BDT'
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        account_id INTEGER NOT NULL,
        note TEXT,
        occurred_at TEXT NOT NULL,
        FOREIGN KEY (account_id) REFERENCES accounts (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE savings_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        target_amount REAL NOT NULL,
        saved_amount REAL NOT NULL DEFAULT 0
      )
    ''');

    await db.insert('accounts', {'name': 'Cash Wallet', 'type': 'cash', 'balance': 0});
    await db.insert('accounts', {'name': 'Bank Account', 'type': 'bank', 'balance': 0});
    await db.insert('accounts', {'name': 'Mobile Wallet', 'type': 'mobile_wallet', 'balance': 0});
  }

  Future<List>> getAccounts() async {
    final db = await database;
    return db.query('accounts', orderBy: 'id ASC');
  }

  Future<List>> getRecentTransactions({int limit = 30}) async {
    final db = await database;
    return db.rawQuery(
      '''
      SELECT t.*, a.name AS account_name
      FROM transactions t
      LEFT JOIN accounts a ON t.account_id = a.id
      ORDER BY t.id DESC
      LIMIT ?
      ''',
      [limit],
    );
  }

  Future<void> addTransaction({
    required String type,
    required double amount,
    required String category,
    required int accountId,
    String? note,
  }) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.insert('transactions', {
        'type': type,
        'amount': amount,
        'category': category,
        'account_id': accountId,
        'note': note ?? '',
        'occurred_at': DateTime.now().toIso8601String(),
      });

      final delta = type == 'income' ? amount : -amount;
      await txn.rawUpdate(
        'UPDATE accounts SET balance = balance + ? WHERE id = ?',
        [delta, accountId],
      );
    });
  }

  Future<void> deleteTransaction(int id) async {
    final db = await database;
    await db.transaction((txn) async {
      final rows = await txn.query('transactions', where: 'id = ?', whereArgs: [id]);
      if (rows.isEmpty) return;
      final tx = rows.first;
      final amount = (tx['amount'] as num).toDouble();
      final accountId = tx['account_id'] as int;
      final revertDelta = tx['type'] == 'income' ? -amount : amount;

      await txn.rawUpdate(
        'UPDATE accounts SET balance = balance + ? WHERE id = ?',
        [revertDelta, accountId],
      );
      await txn.delete('transactions', where: 'id = ?', whereArgs: [id]);
    });
  }

  Future> getDashboardTotals() async {
    final db = await database;
    final incomeRes = await db.rawQuery(
      "SELECT COALESCE(SUM(amount), 0) AS total FROM transactions WHERE type = 'income'",
    );
    final expenseRes = await db.rawQuery(
      "SELECT COALESCE(SUM(amount), 0) AS total FROM transactions WHERE type = 'expense'",
    );
    final totalIncome = (incomeRes.first['total'] as num).toDouble();
    final totalExpense = (expenseRes.first['total'] as num).toDouble();
    return {
      'income': totalIncome,
      'expense': totalExpense,
      'balance': totalIncome - totalExpense,
    };
  }
}
