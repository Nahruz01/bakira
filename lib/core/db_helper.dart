import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DBHelper {
  static final DBHelper _instance = DBHelper._internal();
  static Database? _database;

  factory DBHelper() => _instance;
  DBHelper._internal();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB();
    return _database!;
  }

  Future<Database> _initDB() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'bakira_finance.db');

    return await openDatabase(
      path,
      version: 3, // Incremented version number
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON;');
      },
      onCreate: _createTables,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE VIEW IF NOT EXISTS v_account_balances AS
            SELECT 
              a.id AS account_id,
              a.name AS account_name,
              a.type AS account_type,
              (
                COALESCE((SELECT SUM(value) FROM transaction_record WHERE account_type_id = a.id AND transaction_type = 'Income'), 0) +
                COALESCE((SELECT SUM(value) FROM transaction_record WHERE target_account_type_id = a.id AND transaction_type = 'Transfer'), 0)
              ) - (
                COALESCE((SELECT SUM(value) FROM transaction_record WHERE account_type_id = a.id AND transaction_type = 'Expense'), 0) +
                COALESCE((SELECT SUM(value) FROM transaction_record WHERE account_type_id = a.id AND transaction_type = 'Transfer'), 0)
              ) AS current_balance
            FROM account_type a;
          ''');

          await db.execute('''
            CREATE TABLE IF NOT EXISTS account_monthly_snapshot (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              account_type_id INTEGER NOT NULL,
              month_year TEXT NOT NULL,
              ending_balance INTEGER NOT NULL,
              created_at TEXT NOT NULL,
              FOREIGN KEY (account_type_id) REFERENCES account_type(id) ON DELETE CASCADE,
              UNIQUE(account_type_id, month_year)
            );
          ''');
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE transaction_record ADD COLUMN wishlist_id INTEGER REFERENCES wishlist(id) ON DELETE SET NULL;');
          await db.execute('ALTER TABLE transaction_record ADD COLUMN debt_id INTEGER REFERENCES debt(id) ON DELETE SET NULL;');
        }
      },
    );
  }

  Future<void> _createTables(Database db, int version) async {
    // 1. Category Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS category (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL
      );
    ''');

    // 2. Account Type Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_type (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL CHECK (type IN ('Cash', 'Banking', 'E-Wallet'))
      );
    ''');

    // 3. Wishlist Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS wishlist (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        wish_name TEXT NOT NULL,
        value INTEGER NOT NULL,
        description TEXT,
        achieve INTEGER NOT NULL DEFAULT 0 CHECK (achieve IN (0, 1))
      );
    ''');

    // 4. Debt Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS debt (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        debt_to TEXT NOT NULL,
        value INTEGER NOT NULL,
        paid_when TEXT,
        paid INTEGER NOT NULL DEFAULT 0 CHECK (paid IN (0, 1))
      );
    ''');

    // 5. Budget Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budget (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        month_year TEXT NOT NULL UNIQUE,
        month_limit INTEGER NOT NULL
      );
    ''');

    // 6. Transaction Record Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaction_record (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        description TEXT,
        value INTEGER NOT NULL,
        transaction_type TEXT NOT NULL CHECK (transaction_type IN ('Income', 'Expense', 'Transfer')),
        category_id INTEGER,
        account_type_id INTEGER NOT NULL,
        target_account_type_id INTEGER,
        source_vendor TEXT,
        note TEXT,
        wishlist_id INTEGER,
        debt_id INTEGER,
        FOREIGN KEY (category_id) REFERENCES category(id) ON DELETE RESTRICT ON UPDATE CASCADE,
        FOREIGN KEY (account_type_id) REFERENCES account_type(id) ON DELETE RESTRICT ON UPDATE CASCADE,
        FOREIGN KEY (target_account_type_id) REFERENCES account_type(id) ON DELETE RESTRICT ON UPDATE CASCADE,
        FOREIGN KEY (wishlist_id) REFERENCES wishlist(id) ON DELETE SET NULL,
        FOREIGN KEY (debt_id) REFERENCES debt(id) ON DELETE SET NULL
      );
    ''');

    // 7. Logbook View
    await db.execute('''
      CREATE VIEW IF NOT EXISTS v_logbook AS
      SELECT 
        date,
        SUM(CASE WHEN transaction_type = 'Income' THEN value ELSE 0 END) AS total_income,
        SUM(CASE WHEN transaction_type = 'Expense' THEN value ELSE 0 END) AS total_expense,
        (
          SUM(CASE WHEN transaction_type = 'Income' THEN value ELSE 0 END) - 
          SUM(CASE WHEN transaction_type = 'Expense' THEN value ELSE 0 END)
        ) AS daily_net
      FROM transaction_record
      GROUP BY date;
    ''');

    // 8. Account Balances View
    await db.execute('''
      CREATE VIEW IF NOT EXISTS v_account_balances AS
      SELECT 
        a.id AS account_id,
        a.name AS account_name,
        a.type AS account_type,
        (
          COALESCE((SELECT SUM(value) FROM transaction_record WHERE account_type_id = a.id AND transaction_type = 'Income'), 0) +
          COALESCE((SELECT SUM(value) FROM transaction_record WHERE target_account_type_id = a.id AND transaction_type = 'Transfer'), 0)
        ) - (
          COALESCE((SELECT SUM(value) FROM transaction_record WHERE account_type_id = a.id AND transaction_type = 'Expense'), 0) +
          COALESCE((SELECT SUM(value) FROM transaction_record WHERE account_type_id = a.id AND transaction_type = 'Transfer'), 0)
        ) AS current_balance
      FROM account_type a;
    ''');

    // 9. Snapshot Table
    await db.execute('''
      CREATE TABLE IF NOT EXISTS account_monthly_snapshot (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        account_type_id INTEGER NOT NULL,
        month_year TEXT NOT NULL,
        ending_balance INTEGER NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (account_type_id) REFERENCES account_type(id) ON DELETE CASCADE,
        UNIQUE(account_type_id, month_year)
      );
    ''');
  }

Future<void> clearAllData() async {
    final db = await database;
    await db.transaction((txn) async {
      // 1. Delete transactions first (maintains foreign key integrity)
      await txn.delete('transaction_record');
      
      // 2. Clear planner goals and targets
      await txn.delete('wishlist');
      await txn.delete('debt');
      
      // 3. Clear monthly budgets (Table name is 'budget', not 'monthly_budget')
      await txn.delete('budget');

      // 4. Optional: Clear monthly balance snapshots
      await txn.delete('account_monthly_snapshot');
    });
  }


  // --- WISHLIST OPERATIONS ---
  Future<List<Map<String, dynamic>>> fetchWishlistWithProgress() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT 
        w.id,
        w.wish_name,
        w.value AS target_value,
        w.description,
        w.achieve,
        COALESCE(SUM(t.value), 0) AS current_saved
      FROM wishlist w
      LEFT JOIN transaction_record t ON t.wishlist_id = w.id
      GROUP BY w.id
      ORDER BY w.achieve ASC, w.id DESC
    ''');
  }

  Future<int> insertWishlistItem(String name, int targetValue, String? description) async {
    final db = await database;
    return await db.insert('wishlist', {
      'wish_name': name,
      'value': targetValue,
      'description': description,
      'achieve': 0,
    });
  }

  Future<int> updateWishlistStatus(int wishId, int isAchieved) async {
    final db = await database;
    return await db.update(
      'wishlist',
      {'achieve': isAchieved},
      where: 'id = ?',
      whereArgs: [wishId],
    );
  }

  Future<int> deleteWishlistItem(int wishId) async {
    final db = await database;
    return await db.delete('wishlist', where: 'id = ?', whereArgs: [wishId]);
  }

  // --- DEBT OPERATIONS ---
  Future<List<Map<String, dynamic>>> fetchDebtsWithProgress() async {
    final db = await database;
    return await db.rawQuery('''
      SELECT 
        d.id,
        d.debt_to,
        d.value AS total_debt,
        d.paid_when,
        d.paid,
        COALESCE(SUM(t.value), 0) AS total_paid
      FROM debt d
      LEFT JOIN transaction_record t ON t.debt_id = d.id
      GROUP BY d.id
      ORDER BY d.paid ASC, d.id DESC
    ''');
  }

  Future<int> insertDebtItem(String debtTo, int totalValue, String? paidWhen) async {
    final db = await database;
    return await db.insert('debt', {
      'debt_to': debtTo,
      'value': totalValue,
      'paid_when': paidWhen,
      'paid': 0,
    });
  }

  Future<int> updateDebtStatus(int debtId, int isPaid) async {
    final db = await database;
    return await db.update(
      'debt',
      {'paid': isPaid},
      where: 'id = ?',
      whereArgs: [debtId],
    );
  }

  Future<int> deleteDebtItem(int debtId) async {
    final db = await database;
    return await db.delete('debt', where: 'id = ?', whereArgs: [debtId]);
  }

  // --- BUDGET OPERATIONS ---
  Future<Map<String, dynamic>?> fetchBudgetForMonth(String monthYear) async {
    final db = await database;
    final result = await db.query('budget', where: 'month_year = ?', whereArgs: [monthYear]);
    return result.isNotEmpty ? result.first : null;
  }

  Future<int> setMonthlyBudget(String monthYear, int monthLimit) async {
    final db = await database;
    return await db.insert(
      'budget',
      {'month_year': monthYear, 'month_limit': monthLimit},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // --- CATEGORY OPERATIONS ---
  Future<List<Map<String, dynamic>>> fetchAllCategories() async {
    final db = await database;
    return await db.query('category', orderBy: 'id DESC');
  }

  Future<int> insertCategory(String name) async {
    final db = await database;
    return await db.insert('category', {'name': name});
  }

  Future<int> updateCategory(int catId, String newName) async {
    final db = await database;
    return await db.update(
      'category',
      {'name': newName},
      where: 'id = ?',
      whereArgs: [catId],
    );
  }

  Future<int> deleteCategoryById(int catId) async {
    final db = await database;
    return await db.delete(
      'category',
      where: 'id = ?',
      whereArgs: [catId],
    );
  }

  // --- ACCOUNT TYPE OPERATIONS ---
  Future<List<Map<String, dynamic>>> fetchAllAccountTypes() async {
    final db = await database;
    return await db.query('account_type', orderBy: 'id DESC');
  }

  Future<int> insertAccountType(String name, String aType) async {
    final db = await database;
    return await db.insert('account_type', {
      'name': name,
      'type': aType,
    });
  }

  Future<int> updateAccountType(int accId, String newName, String newType) async {
    final db = await database;
    return await db.update(
      'account_type',
      {'name': newName, 'type': newType},
      where: 'id = ?',
      whereArgs: [accId],
    );
  }

  Future<int> deleteAccountTypeById(int accId) async {
    final db = await database;
    return await db.delete(
      'account_type',
      where: 'id = ?',
      whereArgs: [accId],
    );
  }

  Future<List<Map<String, dynamic>>> fetchAccountBalances() async {
    final db = await database;
    return await db.query('v_account_balances');
  }

  // --- MISC OPERATIONS ---
  Future<void> testConnection() async {
    final db = await database; 
    debugPrint("Database opened at path: ${db.path}");

    final List<Map<String, dynamic>> tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%';"
    );

    debugPrint("Existing tables in database:");
    for (var table in tables) {
      debugPrint("- ${table['name']}");
    }
  }
}