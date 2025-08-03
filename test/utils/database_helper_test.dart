import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import 'dart:io';
import 'dart:convert';

import 'package:memory_bank/models/memory_model.dart';
import 'package:memory_bank/services/database_helper.dart';

/// Helper class for database testing operations
/// Provides utilities for setup, teardown, and test data management
class DatabaseTestHelper {
  static const String testDatabaseName = 'memory_bank_test.db';
  static const int currentDatabaseVersion = 1;
  
  static Database? _testDatabase;
  static DatabaseHelper? _testDatabaseHelper;

  /// Initialize the test database environment
  static Future<void> initializeTestEnvironment() async {
    // Initialize FFI for testing
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  /// Create a fresh test database
  static Future<Database> createTestDatabase({
    String? customName,
    int version = currentDatabaseVersion,
  }) async {
    final dbName = customName ?? inMemoryDatabasePath;
    
    final database = await openDatabase(
      dbName,
      version: version,
      onCreate: _createTables,
      onUpgrade: _upgradeTables,
    );
    
    _testDatabase = database;
    return database;
  }

  /// Get or create the shared test database helper
  static Future<DatabaseHelper> getTestDatabaseHelper() async {
    if (_testDatabaseHelper == null) {
      _testDatabase ??= await createTestDatabase();
      _testDatabaseHelper = DatabaseHelper();
      _testDatabaseHelper!.setTestDatabase(_testDatabase!);
    }
    return _testDatabaseHelper!;
  }

  /// Create database tables
  static Future<void> _createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE memories(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        rawText TEXT NOT NULL,
        summary TEXT NOT NULL,
        categories TEXT NOT NULL,
        reminder TEXT NOT NULL,
        reminders TEXT NOT NULL,
        timestamp TEXT NOT NULL,
        isProcessed INTEGER NOT NULL DEFAULT 1
      )
    ''');

    // Create indexes for better query performance
    await db.execute('''
      CREATE INDEX idx_memories_timestamp ON memories(timestamp)
    ''');

    await db.execute('''
      CREATE INDEX idx_memories_categories ON memories(categories)
    ''');

    // Create additional tables for testing purposes
    await db.execute('''
      CREATE TABLE test_metadata(
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
  }

  /// Handle database upgrades
  static Future<void> _upgradeTables(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      // Example migration: add new column
      await db.execute('ALTER TABLE memories ADD COLUMN tags TEXT DEFAULT "[]"');
    }
    
    if (oldVersion < 3) {
      // Example migration: add new table
      await db.execute('''
        CREATE TABLE user_settings(
          id INTEGER PRIMARY KEY,
          setting_key TEXT NOT NULL,
          setting_value TEXT NOT NULL,
          updated_at TEXT NOT NULL
        )
      ''');
    }
  }

  /// Clean up test database
  static Future<void> cleanupTestDatabase() async {
    if (_testDatabase != null) {
      await _testDatabase!.close();
      _testDatabase = null;
    }
    _testDatabaseHelper = null;
  }

  /// Clear all data from test database tables
  static Future<void> clearAllData({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return;

    await database.delete('memories');
    await database.delete('test_metadata');
    
    // Reset auto-increment counters
    await database.execute('DELETE FROM sqlite_sequence WHERE name = "memories"');
  }

  /// Insert test data into database
  static Future<List<int>> insertTestMemories(
    List<ProcessedMemory> memories, {
    Database? db,
  }) async {
    final database = db ?? _testDatabase;
    if (database == null) throw Exception('Test database not initialized');

    final insertedIds = <int>[];
    
    for (final memory in memories) {
      final id = await database.insert('memories', {
        'rawText': memory.rawText,
        'summary': memory.summary,
        'categories': jsonEncode(memory.categories),
        'reminder': memory.reminder,
        'reminders': jsonEncode(memory.reminders.map((r) => {
          'title': r.title,
          'description': r.description,
          'dueDate': r.dueDate.toIso8601String(),
          'isCompleted': r.isCompleted,
        }).toList()),
        'timestamp': memory.timestamp.toIso8601String(),
        'isProcessed': memory.isProcessed ? 1 : 0,
      });
      insertedIds.add(id);
    }
    
    return insertedIds;
  }

  /// Get memory count from database
  static Future<int> getMemoryCount({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return 0;

    final result = await database.rawQuery('SELECT COUNT(*) as count FROM memories');
    return result.first['count'] as int;
  }

  /// Get all memories from database as raw maps
  static Future<List<Map<String, dynamic>>> getAllMemoriesRaw({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return [];

    return await database.query('memories', orderBy: 'timestamp DESC');
  }

  /// Verify database schema
  static Future<bool> verifyDatabaseSchema({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return false;

    try {
      // Check if memories table exists with correct columns
      final result = await database.rawQuery("PRAGMA table_info(memories)");
      
      final expectedColumns = {
        'id', 'rawText', 'summary', 'categories', 
        'reminder', 'reminders', 'timestamp', 'isProcessed'
      };
      
      final actualColumns = result.map((col) => col['name'] as String).toSet();
      
      return expectedColumns.every((col) => actualColumns.contains(col));
    } catch (e) {
      return false;
    }
  }

  /// Get database file size (for performance testing)
  static Future<int> getDatabaseSize({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return 0;

    try {
      final result = await database.rawQuery('PRAGMA page_count');
      final pageCount = result.first['page_count'] as int;
      
      final pageSizeResult = await database.rawQuery('PRAGMA page_size');
      final pageSize = pageSizeResult.first['page_size'] as int;
      
      return pageCount * pageSize;
    } catch (e) {
      return 0;
    }
  }

  /// Execute custom SQL for testing
  static Future<List<Map<String, dynamic>>> executeQuery(
    String sql, {
    List<dynamic>? arguments,
    Database? db,
  }) async {
    final database = db ?? _testDatabase;
    if (database == null) throw Exception('Test database not initialized');

    return await database.rawQuery(sql, arguments);
  }

  /// Create a corrupted database scenario for testing
  static Future<Database> createCorruptedDatabase() async {
    final database = await createTestDatabase(
      customName: 'corrupted_test.db',
    );

    // Insert some normal data first
    await database.insert('memories', {
      'rawText': 'Normal memory',
      'summary': 'Normal summary',
      'categories': '["Normal"]',
      'reminder': 'Normal reminder',
      'reminders': '[]',
      'timestamp': DateTime.now().toIso8601String(),
      'isProcessed': 1,
    });

    // Insert corrupted JSON data
    await database.rawInsert('''
      INSERT INTO memories (rawText, summary, categories, reminder, reminders, timestamp, isProcessed)
      VALUES (?, ?, ?, ?, ?, ?, ?)
    ''', [
      'Corrupted memory',
      'Corrupted summary',
      'invalid json [', // Corrupted JSON
      'Corrupted reminder',
      'invalid reminders {', // Corrupted JSON
      DateTime.now().toIso8601String(),
      1,
    ]);

    return database;
  }

  /// Simulate database lock scenario
  static Future<void> simulateDatabaseLock({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return;

    // Start a transaction and don't complete it immediately
    await database.transaction((txn) async {
      await txn.rawQuery('SELECT * FROM memories');
      // Keep transaction open for a while
      await Future.delayed(Duration(milliseconds: 100));
    });
  }

  /// Create test metadata
  static Future<void> insertTestMetadata(
    Map<String, String> metadata, {
    Database? db,
  }) async {
    final database = db ?? _testDatabase;
    if (database == null) return;

    for (final entry in metadata.entries) {
      await database.insert('test_metadata', {
        'key': entry.key,
        'value': entry.value,
        'created_at': DateTime.now().toIso8601String(),
      });
    }
  }

  /// Get test metadata
  static Future<Map<String, String>> getTestMetadata({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return {};

    final result = await database.query('test_metadata');
    return Map.fromEntries(
      result.map((row) => MapEntry(
        row['key'] as String,
        row['value'] as String,
      )),
    );
  }

  /// Performance testing utilities
  static Future<Duration> measureQueryTime(
    String query, {
    List<dynamic>? arguments,
    Database? db,
  }) async {
    final database = db ?? _testDatabase;
    if (database == null) throw Exception('Test database not initialized');

    final stopwatch = Stopwatch()..start();
    await database.rawQuery(query, arguments);
    stopwatch.stop();

    return stopwatch.elapsed;
  }

  /// Batch insert for performance testing
  static Future<List<int>> batchInsertMemories(
    List<ProcessedMemory> memories, {
    int batchSize = 100,
    Database? db,
  }) async {
    final database = db ?? _testDatabase;
    if (database == null) throw Exception('Test database not initialized');

    final insertedIds = <int>[];
    
    for (int i = 0; i < memories.length; i += batchSize) {
      final batch = database.batch();
      final endIndex = (i + batchSize > memories.length) ? memories.length : i + batchSize;
      
      for (int j = i; j < endIndex; j++) {
        final memory = memories[j];
        batch.insert('memories', {
          'rawText': memory.rawText,
          'summary': memory.summary,
          'categories': jsonEncode(memory.categories),
          'reminder': memory.reminder,
          'reminders': jsonEncode(memory.reminders.map((r) => {
            'title': r.title,
            'description': r.description,
            'dueDate': r.dueDate.toIso8601String(),
            'isCompleted': r.isCompleted,
          }).toList()),
          'timestamp': memory.timestamp.toIso8601String(),
          'isProcessed': memory.isProcessed ? 1 : 0,
        });
      }
      
      final results = await batch.commit();
      insertedIds.addAll(results.cast<int>());
    }
    
    return insertedIds;
  }

  /// Validate database consistency
  static Future<List<String>> validateDatabaseConsistency({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return ['Database not initialized'];

    final issues = <String>[];

    try {
      // Check for orphaned records
      final memories = await database.query('memories');
      
      for (final memory in memories) {
        // Validate JSON fields
        try {
          jsonDecode(memory['categories'] as String);
        } catch (e) {
          issues.add('Invalid categories JSON for memory ${memory['id']}');
        }
        
        try {
          jsonDecode(memory['reminders'] as String);
        } catch (e) {
          issues.add('Invalid reminders JSON for memory ${memory['id']}');
        }
        
        // Validate timestamp
        try {
          DateTime.parse(memory['timestamp'] as String);
        } catch (e) {
          issues.add('Invalid timestamp for memory ${memory['id']}');
        }
        
        // Validate required fields
        if ((memory['rawText'] as String).isEmpty) {
          issues.add('Empty rawText for memory ${memory['id']}');
        }
        
        if ((memory['summary'] as String).isEmpty) {
          issues.add('Empty summary for memory ${memory['id']}');
        }
      }
      
      // Check database integrity
      final integrityResult = await database.rawQuery('PRAGMA integrity_check');
      if (integrityResult.first['integrity_check'] != 'ok') {
        issues.add('Database integrity check failed');
      }
      
    } catch (e) {
      issues.add('Error during consistency validation: $e');
    }

    return issues;
  }

  /// Export database for backup testing
  static Future<Map<String, dynamic>> exportDatabaseData({Database? db}) async {
    final database = db ?? _testDatabase;
    if (database == null) return {};

    final memories = await database.query('memories');
    final metadata = await database.query('test_metadata');

    return {
      'memories': memories,
      'metadata': metadata,
      'export_timestamp': DateTime.now().toIso8601String(),
      'version': currentDatabaseVersion,
    };
  }

  /// Import database data for restore testing
  static Future<bool> importDatabaseData(
    Map<String, dynamic> data, {
    Database? db,
    bool clearFirst = true,
  }) async {
    final database = db ?? _testDatabase;
    if (database == null) return false;

    try {
      if (clearFirst) {
        await clearAllData(db: database);
      }

      // Import memories
      final memories = data['memories'] as List<dynamic>?;
      if (memories != null) {
        for (final memory in memories) {
          await database.insert('memories', Map<String, dynamic>.from(memory));
        }
      }

      // Import metadata
      final metadata = data['metadata'] as List<dynamic>?;
      if (metadata != null) {
        for (final meta in metadata) {
          await database.insert('test_metadata', Map<String, dynamic>.from(meta));
        }
      }

      return true;
    } catch (e) {
      return false;
    }
  }
}