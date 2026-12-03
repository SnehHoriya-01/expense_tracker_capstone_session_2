import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/expense.dart';
import '../models/favorite_item.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('expense_tracker.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 4,
      onCreate: _createDB,
      onUpgrade: _onUpgrade,
    );
  }

  Future _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        date TEXT NOT NULL,
        synced INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE favorites (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        expense_id INTEGER NOT NULL UNIQUE,
        title TEXT NOT NULL,
        amount REAL NOT NULL,
        category TEXT NOT NULL,
        saved_on TEXT NOT NULL
      )
    ''');
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS categories (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL UNIQUE
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS favorites (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          expense_id INTEGER NOT NULL UNIQUE,
          title TEXT NOT NULL,
          amount REAL NOT NULL,
          category TEXT NOT NULL,
          saved_on TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 4) {
      await db.execute('ALTER TABLE expenses ADD COLUMN synced INTEGER NOT NULL DEFAULT 0');
      await db.execute('ALTER TABLE expenses ADD COLUMN updated_at TEXT');
    }
  }

  Future<int> insertExpense(Expense expense) async {
    final db = await database;
    final map = expense.toMap();
    map['synced'] = 0;
    map['updated_at'] = DateTime.now().toIso8601String();
    return await db.insert('expenses', map);
  }

  Future<int> updateExpense(Expense expense) async {
    final db = await database;
    final map = expense.toMap();
    map['synced'] = 0;
    map['updated_at'] = DateTime.now().toIso8601String();
    return await db.update('expenses', map, where: 'id = ?', whereArgs: [expense.id]);
  }

  Future<List<Expense>> getExpenses() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('expenses', orderBy: 'id DESC');
    return maps.map((map) => Expense.fromMap(map)).toList();
  }

  Future<int> deleteExpense(int id) async {
    final db = await database;
    await removeFavorite(id);
    return await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  Future<int> getPendingSyncCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) FROM expenses WHERE synced = ?',
      [0],
    );
    return Sqflite.firstIntValue(result) ?? 0;
  }

  Future<int> simulateSync() async {
    final db = await database;
    return await db.update(
      'expenses',
      {'synced': 1},
      where: 'synced = ?',
      whereArgs: [0],
    );
  }

  Future<int> addFavorite(dynamic item) async {
    final db = await database;
    if (item is FavoriteItem) {
      return await db.insert(
        'favorites',
        item.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else if (item is Expense) {
      final favorite = FavoriteItem(
        expenseId: item.id!,
        title: item.title,
        amount: item.amount,
        category: item.category,
        savedOn: DateTime.now().toIso8601String().split('T')[0],
      );
      return await db.insert(
        'favorites',
        favorite.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else {
      throw ArgumentError('addFavorite expects FavoriteItem or Expense');
    }
  }

  Future<int> removeFavorite(int expenseId) async {
    final db = await database;
    return await db.delete('favorites', where: 'expense_id = ?', whereArgs: [expenseId]);
  }

  Future<List<FavoriteItem>> getFavorites() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query('favorites', orderBy: 'id DESC');
    return maps.map((map) => FavoriteItem.fromMap(map)).toList();
  }

  Future<List<String>> getTables() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%';"
    );
    return maps.map((map) => map['name'] as String).toList();
  }
}
