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
        type TEXT NOT NULL,          -- cash, bank, card, mobile_wallet
        balance REAL NOT NULL DEFAULT 0,
        currency TEXT NOT NULL DEFAULT 'BDT'
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        type TEXT NOT NULL,          -- income, expense
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        account_id INTEGER NOT NULL,
        note TEXT,
        receipt_path TEXT,
        occurred_at TEXT NOT NULL,
        is_recurring INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (account_id) REFERENCES accounts (id)
      )
    ''');

    await db.execute('''
      CREATE TABLE budgets (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        category TEXT NOT NULL,
        period TEXT NOT NULL,        -- daily, weekly, monthly
        limit_amount REAL NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE savings_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        target_amount REAL NOT NULL,
        saved_amount REAL NOT NULL DEFAULT 0,
        target_date TEXT
      )
    ''');

    // Default starter accounts
    await db.insert('accounts', {'name': 'Cash Wallet', 'type': 'cash', 'balance': 0});
    await db.insert('accounts', {'name': 'Bank Account', 'type': 'bank', 'balance': 0});
    await db.insert('accounts', {'name': 'Mobile Wallet', 'type': 'mobile_wallet', 'balance': 0});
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
