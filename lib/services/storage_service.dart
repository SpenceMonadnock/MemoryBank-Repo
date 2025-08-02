import 'dart:convert';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'api_service.dart';

// TODO: Add sqflite dependency to pubspec.yaml:
// dependencies:
//   sqflite: ^2.3.0
//   path: ^1.8.3

// TODO: Future search integration with vector embeddings
// TODO: Add full-text search capabilities
// TODO: Implement memory categorization and filtering

class StorageService {
  static Database? _database;
  static const String _databaseName = 'memory_bank.db';
  static const String _tableName = 'memories';
  static const int _databaseVersion = 1;

  // Get database instance
  static Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  // Initialize database
  static Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), _databaseName);
    
    return await openDatabase(
      path,
      version: _databaseVersion,
      onCreate: _onCreate,
    );
  }

  // Create database tables
  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableName (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        raw_text TEXT NOT NULL,
        summary TEXT NOT NULL,
        categories TEXT NOT NULL,
        embedding BLOB,
        timestamp TEXT NOT NULL,
        reminder TEXT
      )
    ''');
  }

  // Save a processed memory to database
  static Future<int> saveMemory(ProcessedMemory memory) async {
    final db = await database;
    
    final Map<String, dynamic> memoryData = {
      'raw_text': memory.rawText,
      'summary': memory.summary,
      'categories': jsonEncode(memory.categories), // Store as JSON string
      'embedding': null, // TODO: Add vector embeddings for semantic search
      'timestamp': DateTime.now().toIso8601String(),
      'reminder': memory.reminder,
    };

    return await db.insert(_tableName, memoryData);
  }

  // Get all memories, ordered by most recent
  static Future<List<Map<String, dynamic>>> getAllMemories() async {
    final db = await database;
    return await db.query(
      _tableName,
      orderBy: 'timestamp DESC',
    );
  }

  // Get memories by category
  static Future<List<Map<String, dynamic>>> getMemoriesByCategory(String category) async {
    final db = await database;
    return await db.query(
      _tableName,
      where: 'categories LIKE ?',
      whereArgs: ['%"$category"%'], // Search within JSON array
      orderBy: 'timestamp DESC',
    );
  }

  // Get memories within date range
  static Future<List<Map<String, dynamic>>> getMemoriesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    final db = await database;
    return await db.query(
      _tableName,
      where: 'timestamp BETWEEN ? AND ?',
      whereArgs: [
        startDate.toIso8601String(),
        endDate.toIso8601String(),
      ],
      orderBy: 'timestamp DESC',
    );
  }

  // Search memories by text content
  static Future<List<Map<String, dynamic>>> searchMemories(String searchTerm) async {
    final db = await database;
    return await db.query(
      _tableName,
      where: 'raw_text LIKE ? OR summary LIKE ?',
      whereArgs: ['%$searchTerm%', '%$searchTerm%'],
      orderBy: 'timestamp DESC',
    );
  }

  // Get memory by ID
  static Future<Map<String, dynamic>?> getMemoryById(int id) async {
    final db = await database;
    final List<Map<String, dynamic>> results = await db.query(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
    return results.isNotEmpty ? results.first : null;
  }

  // Delete memory by ID
  static Future<int> deleteMemory(int id) async {
    final db = await database;
    return await db.delete(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  // Get memories with reminders
  static Future<List<Map<String, dynamic>>> getMemoriesWithReminders() async {
    final db = await database;
    return await db.query(
      _tableName,
      where: 'reminder IS NOT NULL AND reminder != ""',
      orderBy: 'timestamp DESC',
    );
  }

  // Convert database row to ProcessedMemory object
  static ProcessedMemory rowToProcessedMemory(Map<String, dynamic> row) {
    return ProcessedMemory(
      rawText: row['raw_text'],
      summary: row['summary'],
      categories: List<String>.from(jsonDecode(row['categories'])),
      reminder: row['reminder'] ?? '',
    );
  }

  // Get database statistics
  static Future<Map<String, int>> getDatabaseStats() async {
    final db = await database;
    
    final totalCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_tableName')
    ) ?? 0;
    
    final reminderCount = Sqflite.firstIntValue(
      await db.rawQuery('SELECT COUNT(*) FROM $_tableName WHERE reminder IS NOT NULL AND reminder != ""')
    ) ?? 0;

    return {
      'totalMemories': totalCount,
      'memoriesWithReminders': reminderCount,
    };
  }
}