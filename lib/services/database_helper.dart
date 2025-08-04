import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  // Table and column names
  static const String tableMemories = 'memories';
  static const String columnId = 'id';
  static const String columnText = 'text';
  static const String columnTimestamp = 'timestamp';
  static const String columnTags = 'tags';

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'memorybank.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: _onCreate,
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $tableMemories(
        $columnId INTEGER PRIMARY KEY AUTOINCREMENT,
        $columnText TEXT NOT NULL,
        $columnTimestamp TEXT NOT NULL,
        $columnTags TEXT,
        summary TEXT,
        categories_json TEXT,
        reminders_json TEXT,
        similarity_score REAL DEFAULT 0.0,
        is_processed INTEGER DEFAULT 1
      )
    ''');
  }

  // Insert a new memory
  Future<int> insertMemory(Map<String, dynamic> memory) async {
    final db = await database;
    return await db.insert(tableMemories, memory);
  }

  // Get all memories
  Future<List<Map<String, dynamic>>> getAllMemories() async {
    final db = await database;
    return await db.query(
      tableMemories,
      orderBy: '$columnTimestamp DESC',
    );
  }

  // Get memory by ID
  Future<Map<String, dynamic>?> getMemoryById(int id) async {
    final db = await database;
    final results = await db.query(
      tableMemories,
      where: '$columnId = ?',
      whereArgs: [id],
    );
    return results.isNotEmpty ? results.first : null;
  }

  // Search memories
  Future<List<Map<String, dynamic>>> searchMemories(String query) async {
    final db = await database;
    final searchTerm = '%$query%';
    return await db.query(
      tableMemories,
      where: '$columnText LIKE ? OR $columnTags LIKE ? OR summary LIKE ?',
      whereArgs: [searchTerm, searchTerm, searchTerm],
      orderBy: '$columnTimestamp DESC',
    );
  }

  // Get memories by date range
  Future<List<Map<String, dynamic>>> getMemoriesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    return await db.query(
      tableMemories,
      where: '$columnTimestamp BETWEEN ? AND ?',
      whereArgs: [startDate.toIso8601String(), endDate.toIso8601String()],
      orderBy: '$columnTimestamp DESC',
    );
  }

  // Get memories by tags
  Future<List<Map<String, dynamic>>> getMemoriesByTags(List<String> tags) async {
    final db = await database;
    final tagString = tags.join(',');
    return await db.query(
      tableMemories,
      where: '$columnTags LIKE ?',
      whereArgs: ['%$tagString%'],
      orderBy: '$columnTimestamp DESC',
    );
  }

  // Update memory
  Future<int> updateMemory(int id, Map<String, dynamic> memory) async {
    final db = await database;
    return await db.update(
      tableMemories,
      memory,
      where: '$columnId = ?',
      whereArgs: [id],
    );
  }

  // Delete memory
  Future<int> deleteMemory(int id) async {
    final db = await database;
    return await db.delete(
      tableMemories,
      where: '$columnId = ?',
      whereArgs: [id],
    );
  }

  // Get database statistics
  Future<Map<String, dynamic>> getDatabaseStats() async {
    final db = await database;
    final result = await db.rawQuery('SELECT COUNT(*) as total_memories FROM $tableMemories');
    return {'total_memories': result.first['total_memories']};
  }

  // Check if database is ready
  Future<bool> isDatabaseReady() async {
    try {
      final db = await database;
      await db.query(tableMemories, limit: 1);
      return true;
    } catch (e) {
      return false;
    }
  }

  // Close database
  Future<void> close() async {
    final db = await database;
    await db.close();
  }
} 