import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:path/path.dart';
import 'dart:io';
import 'dart:async';

// Import your app files
import 'package:memory_bank/services/storage_service.dart';
import 'package:memory_bank/services/database_helper.dart';
import 'package:memory_bank/models/memory_model.dart';

// Import test utilities
import '../utils/test_memory_factory.dart';
import '../utils/database_test_helper.dart';

void main() {
  // Setup for testing with sqflite_ffi
  setUpAll(() {
    // Initialize FFI for testing
    sqfliteFfiInit();
    // Use ffi factory for testing
    databaseFactory = databaseFactoryFfi;
  });

  group('Database Integration Tests', () {
    late StorageService storageService;
    late DatabaseHelper databaseHelper;
    late Database testDatabase;
    
    setUp(() async {
      // Create in-memory database for each test
      testDatabase = await openDatabase(
        inMemoryDatabasePath,
        version: 1,
        onCreate: (db, version) async {
          // Create the memories table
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
        },
      );
      
      // Initialize services with test database
      databaseHelper = DatabaseHelper();
      databaseHelper.setTestDatabase(testDatabase);
      storageService = StorageService();
      storageService.setDatabaseHelper(databaseHelper);
    });

    tearDown(() async {
      await testDatabase.close();
    });

    group('Full Memory Lifecycle', () {
      test('create, read, update, delete complete workflow', () async {
        // 1. CREATE - Insert a new memory
        final testMemory = TestMemoryFactory.createTestMemory(
          text: 'Test memory for lifecycle',
        );
        
        final insertedId = await storageService.insertMemory(testMemory);
        expect(insertedId, isA<int>());
        expect(insertedId, greaterThan(0));

        // 2. READ - Retrieve the memory
        final retrievedMemories = await storageService.getAllMemories();
        expect(retrievedMemories.length, equals(1));
        
        final retrievedMemory = retrievedMemories.first;
        expect(retrievedMemory.id, equals(insertedId));
        expect(retrievedMemory.rawText, equals(testMemory.rawText));
        expect(retrievedMemory.summary, equals(testMemory.summary));

        // 3. UPDATE - Modify the memory
        final updatedMemory = retrievedMemory.copyWith(
          summary: 'Updated summary for lifecycle test',
          categories: ['Updated Category'],
        );
        
        final updateResult = await storageService.updateMemory(updatedMemory);
        expect(updateResult, isTrue);

        // Verify update
        final updatedMemories = await storageService.getAllMemories();
        final verifyMemory = updatedMemories.first;
        expect(verifyMemory.summary, equals('Updated summary for lifecycle test'));
        expect(verifyMemory.categories, contains('Updated Category'));

        // 4. DELETE - Remove the memory
        final deleteResult = await storageService.deleteMemory(insertedId);
        expect(deleteResult, isTrue);

        // Verify deletion
        final finalMemories = await storageService.getAllMemories();
        expect(finalMemories.length, equals(0));
      });

      test('multiple memories lifecycle with complex operations', () async {
        // Insert multiple memories
        final memories = TestMemoryFactory.createTestMemories(5);
        final insertedIds = <int>[];
        
        for (final memory in memories) {
          final id = await storageService.insertMemory(memory);
          insertedIds.add(id);
        }

        // Verify all inserted
        final allMemories = await storageService.getAllMemories();
        expect(allMemories.length, equals(5));

        // Update some memories
        final firstMemory = allMemories[0];
        final updatedFirst = firstMemory.copyWith(
          summary: 'Batch updated summary',
        );
        await storageService.updateMemory(updatedFirst);

        // Delete some memories
        await storageService.deleteMemory(insertedIds[1]);
        await storageService.deleteMemory(insertedIds[3]);

        // Verify final state
        final finalMemories = await storageService.getAllMemories();
        expect(finalMemories.length, equals(3));
        
        // Verify the updated memory is still there with changes
        final updatedMemory = finalMemories.firstWhere(
          (m) => m.id == insertedIds[0],
        );
        expect(updatedMemory.summary, equals('Batch updated summary'));
      });
    });

    group('Concurrent Database Operations', () {
      test('simultaneous insertions should not cause conflicts', () async {
        final memories = TestMemoryFactory.createTestMemories(10);
        
        // Start multiple insertions simultaneously
        final futures = memories.map((memory) => 
          storageService.insertMemory(memory)
        );
        
        final results = await Future.wait(futures);
        
        // All insertions should succeed with unique IDs
        expect(results.length, equals(10));
        expect(results.every((id) => id > 0), isTrue);
        expect(results.toSet().length, equals(10)); // All IDs should be unique
        
        // Verify all memories are in database
        final allMemories = await storageService.getAllMemories();
        expect(allMemories.length, equals(10));
      });

      test('concurrent read operations should be safe', () async {
        // Insert some test data
        final testMemories = TestMemoryFactory.createTestMemories(5);
        for (final memory in testMemories) {
          await storageService.insertMemory(memory);
        }
        
        // Start multiple read operations simultaneously
        final readFutures = List.generate(10, (_) => 
          storageService.getAllMemories()
        );
        
        final results = await Future.wait(readFutures);
        
        // All reads should return the same data
        for (final result in results) {
          expect(result.length, equals(5));
        }
      });

      test('concurrent mixed operations should maintain data integrity', () async {
        // Insert initial data
        final initialMemories = TestMemoryFactory.createTestMemories(3);
        for (final memory in initialMemories) {
          await storageService.insertMemory(memory);
        }
        
        // Mix of operations running concurrently
        final futures = <Future>[];
        
        // Add more insertions
        final newMemories = TestMemoryFactory.createTestMemories(2);
        futures.addAll(newMemories.map((m) => storageService.insertMemory(m)));
        
        // Add reads
        futures.add(storageService.getAllMemories());
        futures.add(storageService.searchMemories('test'));
        
        // Add updates (using IDs we know exist)
        final existingMemories = await storageService.getAllMemories();
        if (existingMemories.isNotEmpty) {
          final updatedMemory = existingMemories.first.copyWith(
            summary: 'Concurrently updated',
          );
          futures.add(storageService.updateMemory(updatedMemory));
        }
        
        // Execute all operations
        await Future.wait(futures);
        
        // Verify final state is consistent
        final finalMemories = await storageService.getAllMemories();
        expect(finalMemories.length, equals(5)); // 3 initial + 2 new
        
        // Check if update succeeded
        final updatedExists = finalMemories.any(
          (m) => m.summary == 'Concurrently updated',
        );
        expect(updatedExists, isTrue);
      });
    });

    group('Database Migration and Versioning', () {
      test('should handle database version upgrades', () async {
        // This test simulates upgrading from version 1 to version 2
        // Close current database
        await testDatabase.close();
        
        // Create database with version 1 schema
        final v1Database = await openDatabase(
          inMemoryDatabasePath,
          version: 1,
          onCreate: (db, version) async {
            await db.execute('''
              CREATE TABLE memories(
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                rawText TEXT NOT NULL,
                summary TEXT NOT NULL,
                categories TEXT NOT NULL,
                timestamp TEXT NOT NULL
              )
            ''');
          },
        );
        
        // Insert data in v1 format
        await v1Database.insert('memories', {
          'rawText': 'Version 1 memory',
          'summary': 'V1 summary',
          'categories': '["Category1"]',
          'timestamp': DateTime.now().toIso8601String(),
        });
        
        await v1Database.close();
        
        // Now open with version 2 (with migration)
        final v2Database = await openDatabase(
          inMemoryDatabasePath,
          version: 2,
          onUpgrade: (db, oldVersion, newVersion) async {
            if (oldVersion == 1) {
              // Add new columns for version 2
              await db.execute('ALTER TABLE memories ADD COLUMN reminder TEXT DEFAULT ""');
              await db.execute('ALTER TABLE memories ADD COLUMN reminders TEXT DEFAULT "[]"');
              await db.execute('ALTER TABLE memories ADD COLUMN isProcessed INTEGER DEFAULT 1');
            }
          },
        );
        
        // Verify data survived migration
        final result = await v2Database.query('memories');
        expect(result.length, equals(1));
        expect(result.first['rawText'], equals('Version 1 memory'));
        expect(result.first['reminder'], equals(''));
        expect(result.first['isProcessed'], equals(1));
        
        await v2Database.close();
      });

      test('should handle schema changes gracefully', () async {
        // Test adding a new table
        await testDatabase.execute('''
          CREATE TABLE user_preferences(
            id INTEGER PRIMARY KEY,
            key TEXT NOT NULL,
            value TEXT NOT NULL
          )
        ''');
        
        // Insert test data
        await testDatabase.insert('user_preferences', {
          'key': 'theme',
          'value': 'dark',
        });
        
        // Verify table exists and data is accessible
        final result = await testDatabase.query('user_preferences');
        expect(result.length, equals(1));
        expect(result.first['key'], equals('theme'));
      });
    });

    group('Large Dataset Performance', () {
      test('should handle 1000+ memories efficiently', () async {
        final stopwatch = Stopwatch()..start();
        
        // Insert 1000 memories in batches for better performance
        const batchSize = 100;
        const totalMemories = 1000;
        
        for (int i = 0; i < totalMemories; i += batchSize) {
          final batch = TestMemoryFactory.createTestMemories(
            batchSize,
            startIndex: i,
          );
          
          // Insert batch
          for (final memory in batch) {
            await storageService.insertMemory(memory);
          }
        }
        
        final insertTime = stopwatch.elapsedMilliseconds;
        stopwatch.reset();
        
        // Test retrieval performance
        final allMemories = await storageService.getAllMemories();
        final retrievalTime = stopwatch.elapsedMilliseconds;
        
        stopwatch.reset();
        
        // Test search performance
        final searchResults = await storageService.searchMemories('test');
        final searchTime = stopwatch.elapsedMilliseconds;
        
        // Performance assertions
        expect(allMemories.length, equals(totalMemories));
        expect(insertTime, lessThan(10000)); // Should insert 1000 in < 10 seconds
        expect(retrievalTime, lessThan(1000)); // Should retrieve all in < 1 second
        expect(searchTime, lessThan(2000)); // Should search in < 2 seconds
        
        print('Performance metrics:');
        print('Insert time: ${insertTime}ms');
        print('Retrieval time: ${retrievalTime}ms');
        print('Search time: ${searchTime}ms');
      });

      test('should maintain performance with frequent operations', () async {
        const operationCount = 500;
        final times = <int>[];
        
        // Perform alternating insert/read operations
        for (int i = 0; i < operationCount; i++) {
          final stopwatch = Stopwatch()..start();
          
          if (i % 2 == 0) {
            // Insert operation
            final memory = TestMemoryFactory.createTestMemory(
              text: 'Performance test memory $i',
            );
            await storageService.insertMemory(memory);
          } else {
            // Read operation
            await storageService.getAllMemories();
          }
          
          times.add(stopwatch.elapsedMilliseconds);
        }
        
        // Calculate average time
        final avgTime = times.reduce((a, b) => a + b) / times.length;
        
        // Performance should remain consistent
        expect(avgTime, lessThan(50)); // Average operation should be < 50ms
        
        // No operation should be extremely slow
        expect(times.every((time) => time < 500), isTrue);
      });
    });

    group('Database Backup and Restore', () {
      test('should export and import database data', () async {
        // Insert test data
        final originalMemories = TestMemoryFactory.createTestMemories(10);
        for (final memory in originalMemories) {
          await storageService.insertMemory(memory);
        }
        
        // Export data (simulate backup)
        final exportedData = await storageService.exportAllMemories();
        expect(exportedData.length, equals(10));
        
        // Clear database
        for (final memory in exportedData) {
          if (memory.id != null) {
            await storageService.deleteMemory(memory.id!);
          }
        }
        
        // Verify database is empty
        final emptyMemories = await storageService.getAllMemories();
        expect(emptyMemories.length, equals(0));
        
        // Import data (simulate restore)
        for (final memory in exportedData) {
          // Create new memory without ID for import
          final importMemory = ProcessedMemory(
            rawText: memory.rawText,
            summary: memory.summary,
            categories: memory.categories,
            reminder: memory.reminder,
            reminders: memory.reminders,
            timestamp: memory.timestamp,
            similarityScore: memory.similarityScore,
            isProcessed: memory.isProcessed,
          );
          await storageService.insertMemory(importMemory);
        }
        
        // Verify restoration
        final restoredMemories = await storageService.getAllMemories();
        expect(restoredMemories.length, equals(10));
        
        // Verify data integrity
        for (int i = 0; i < originalMemories.length; i++) {
          expect(
            restoredMemories[i].rawText,
            equals(originalMemories[i].rawText),
          );
          expect(
            restoredMemories[i].summary,
            equals(originalMemories[i].summary),
          );
        }
      });

      test('should handle corrupted data during import', () async {
        // Create corrupted memory data
        final corruptedMemory = ProcessedMemory(
          rawText: '', // Invalid: empty text
          summary: 'Valid summary',
          categories: [],
          reminder: '',
          reminders: [],
          timestamp: DateTime.now(),
          similarityScore: 0.0,
          isProcessed: true,
        );
        
        // Attempt to insert corrupted data
        expect(
          () => storageService.insertMemory(corruptedMemory),
          throwsA(isA<Exception>()),
        );
        
        // Verify database remains clean
        final memories = await storageService.getAllMemories();
        expect(memories.length, equals(0));
      });
    });

    group('Error Recovery and Resilience', () {
      test('should recover from database connection issues', () async {
        // Insert some data first
        final testMemory = TestMemoryFactory.createTestMemory();
        await storageService.insertMemory(testMemory);
        
        // Simulate connection issue by closing database
        await testDatabase.close();
        
        // Attempt operation on closed database should fail gracefully
        expect(
          () => storageService.getAllMemories(),
          throwsA(isA<Exception>()),
        );
        
        // Reinitialize database connection
        testDatabase = await openDatabase(
          inMemoryDatabasePath,
          version: 1,
          onCreate: (db, version) async {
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
          },
        );
        
        databaseHelper.setTestDatabase(testDatabase);
        
        // Should be able to operate normally after reconnection
        final newMemory = TestMemoryFactory.createTestMemory(
          text: 'Post-recovery memory',
        );
        final insertedId = await storageService.insertMemory(newMemory);
        expect(insertedId, greaterThan(0));
      });

      test('should handle transaction rollbacks properly', () async {
        // This test requires implementing transaction support
        // For now, we'll test basic error handling
        
        final invalidMemory = ProcessedMemory(
          rawText: 'Valid text',
          summary: 'Valid summary',
          categories: [],
          reminder: '',
          reminders: [],
          timestamp: DateTime.now(),
          similarityScore: -1.0, // Invalid similarity score
          isProcessed: true,
        );
        
        // Should fail validation
        expect(
          () => storageService.insertMemory(invalidMemory),
          throwsA(isA<Exception>()),
        );
        
        // Database should remain clean
        final memories = await storageService.getAllMemories();
        expect(memories.length, equals(0));
        
        // Should still be able to insert valid data
        final validMemory = TestMemoryFactory.createTestMemory();
        final insertedId = await storageService.insertMemory(validMemory);
        expect(insertedId, greaterThan(0));
      });
    });
  });
}