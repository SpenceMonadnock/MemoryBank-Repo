import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'dart:convert';

import 'package:memory_bank/services/storage_service.dart';
import 'package:memory_bank/services/database_helper.dart';
import 'package:memory_bank/models/memory_model.dart';

// TODO: Add these dependencies to pubspec.yaml:
// dev_dependencies:
//   flutter_test: sdk: flutter
//   mockito: ^5.4.0
//   build_runner: ^2.4.0

// Generate mocks by running: flutter packages pub run build_runner build
@GenerateMocks([DatabaseHelper])
import '../storage_service_test.mocks.dart';

void main() {
  group('StorageService Tests', () {
    late StorageService storageService;
    late MockDatabaseHelper mockDatabaseHelper;

    setUp(() {
      mockDatabaseHelper = MockDatabaseHelper();
      storageService = StorageService();
      // Inject mock database helper
      storageService.setDatabaseHelper(mockDatabaseHelper);
    });

    tearDown(() {
      reset(mockDatabaseHelper);
    });

    group('StorageService CRUD Operations', () {
      test('insertMemory should return valid ID for valid memory', () async {
        // Arrange
        final testMemory = TestMemoryFactory.createValidMemory();
        const expectedId = 1;
        
        when(mockDatabaseHelper.insertMemory(any))
            .thenAnswer((_) async => expectedId);

        // Act
        final result = await storageService.insertMemory(testMemory);

        // Assert
        expect(result, equals(expectedId));
        verify(mockDatabaseHelper.insertMemory(any)).called(1);
      });

      test('insertMemory should throw exception for invalid memory', () async {
        // Arrange
        final invalidMemory = TestMemoryFactory.createInvalidMemory();
        
        when(mockDatabaseHelper.insertMemory(any))
            .thenThrow(Exception('Invalid memory data'));

        // Act & Assert
        expect(
          () async => await storageService.insertMemory(invalidMemory),
          throwsA(isA<StorageException>()),
        );
      });

      test('getAllMemories should return empty list for new database', () async {
        // Arrange
        when(mockDatabaseHelper.getAllMemories())
            .thenAnswer((_) async => []);

        // Act
        final result = await storageService.getAllMemories();

        // Assert
        expect(result, isEmpty);
        verify(mockDatabaseHelper.getAllMemories()).called(1);
      });

      test('getAllMemories should return all memories in correct order', () async {
        // Arrange
        final testData = TestMemoryFactory.createTestDatabaseRows(3);
        when(mockDatabaseHelper.getAllMemories())
            .thenAnswer((_) async => testData);

        // Act
        final result = await storageService.getAllMemories();

        // Assert
        expect(result, hasLength(3));
        expect(result[0].timestamp.isAfter(result[1].timestamp), isTrue);
        verify(mockDatabaseHelper.getAllMemories()).called(1);
      });

      test('updateMemory should modify existing memory', () async {
        // Arrange
        const memoryId = 1;
        final updatedMemory = TestMemoryFactory.createValidMemory();
        final existingMemoryData = TestMemoryFactory.createDatabaseRow(id: memoryId);
        
        when(mockDatabaseHelper.getMemoryById(memoryId))
            .thenAnswer((_) async => existingMemoryData);
        when(mockDatabaseHelper.updateMemory(memoryId, any))
            .thenAnswer((_) async => 1);

        // Act
        final result = await storageService.updateMemory(memoryId, updatedMemory);

        // Assert
        expect(result, isTrue);
        verify(mockDatabaseHelper.getMemoryById(memoryId)).called(1);
        verify(mockDatabaseHelper.updateMemory(memoryId, any)).called(1);
      });

      test('updateMemory should throw exception for non-existent ID', () async {
        // Arrange
        const nonExistentId = 999;
        final updatedMemory = TestMemoryFactory.createValidMemory();
        
        when(mockDatabaseHelper.getMemoryById(nonExistentId))
            .thenAnswer((_) async => null);

        // Act & Assert
        expect(
          () async => await storageService.updateMemory(nonExistentId, updatedMemory),
          throwsA(isA<StorageException>()),
        );
        verify(mockDatabaseHelper.getMemoryById(nonExistentId)).called(1);
        verifyNever(mockDatabaseHelper.updateMemory(any, any));
      });

      test('deleteMemory should remove memory and return true', () async {
        // Arrange
        const memoryId = 1;
        final existingMemoryData = TestMemoryFactory.createDatabaseRow(id: memoryId);
        
        when(mockDatabaseHelper.getMemoryById(memoryId))
            .thenAnswer((_) async => existingMemoryData);
        when(mockDatabaseHelper.deleteMemory(memoryId))
            .thenAnswer((_) async => 1);

        // Act
        final result = await storageService.deleteMemory(memoryId);

        // Assert
        expect(result, isTrue);
        verify(mockDatabaseHelper.getMemoryById(memoryId)).called(1);
        verify(mockDatabaseHelper.deleteMemory(memoryId)).called(1);
      });

      test('deleteMemory should return false for non-existent ID', () async {
        // Arrange
        const nonExistentId = 999;
        
        when(mockDatabaseHelper.getMemoryById(nonExistentId))
            .thenAnswer((_) async => null);

        // Act
        final result = await storageService.deleteMemory(nonExistentId);

        // Assert
        expect(result, isFalse);
        verify(mockDatabaseHelper.getMemoryById(nonExistentId)).called(1);
        verifyNever(mockDatabaseHelper.deleteMemory(any));
      });
    });

    group('StorageService Search', () {
      test('searchMemories should return exact matches', () async {
        // Arrange
        const searchQuery = 'meeting';
        final testData = TestMemoryFactory.createSearchTestData();
        
        when(mockDatabaseHelper.searchMemories(searchQuery))
            .thenAnswer((_) async => testData.where((data) => 
                data['text'].toString().contains(searchQuery)).toList());

        // Act
        final result = await storageService.searchMemories(searchQuery);

        // Assert
        expect(result, isNotEmpty);
        expect(result.every((memory) => 
            memory.rawText.toLowerCase().contains(searchQuery.toLowerCase())), 
            isTrue);
        verify(mockDatabaseHelper.searchMemories(searchQuery)).called(1);
      });

      test('searchMemories should return partial matches', () async {
        // Arrange
        const searchQuery = 'meet';
        final testData = TestMemoryFactory.createSearchTestData();
        
        when(mockDatabaseHelper.searchMemories(searchQuery))
            .thenAnswer((_) async => testData.where((data) => 
                data['text'].toString().contains(searchQuery)).toList());

        // Act
        final result = await storageService.searchMemories(searchQuery);

        // Assert
        expect(result, isNotEmpty);
        expect(result.any((memory) => 
            memory.rawText.toLowerCase().contains('meeting')), 
            isTrue);
      });

      test('searchMemories should handle empty queries', () async {
        // Arrange
        const emptyQuery = '';
        final allMemoriesData = TestMemoryFactory.createTestDatabaseRows(5);
        
        when(mockDatabaseHelper.getAllMemories())
            .thenAnswer((_) async => allMemoriesData);

        // Act
        final result = await storageService.searchMemories(emptyQuery);

        // Assert
        expect(result, hasLength(5));
        verify(mockDatabaseHelper.getAllMemories()).called(1);
        verifyNever(mockDatabaseHelper.searchMemories(any));
      });

      test('searchMemories should handle special characters', () async {
        // Arrange
        const specialQuery = '@#\$%^&*()';
        
        when(mockDatabaseHelper.searchMemories(specialQuery))
            .thenAnswer((_) async => []);

        // Act
        final result = await storageService.searchMemories(specialQuery);

        // Assert
        expect(result, isEmpty);
        verify(mockDatabaseHelper.searchMemories(specialQuery)).called(1);
      });

      test('searchByDateRange should filter by date correctly', () async {
        // Arrange
        final startDate = DateTime(2024, 1, 1);
        final endDate = DateTime(2024, 1, 31);
        final testData = TestMemoryFactory.createDateRangeTestData(startDate, endDate);
        
        when(mockDatabaseHelper.getMemoriesByDateRange(startDate, endDate))
            .thenAnswer((_) async => testData);

        // Act
        final result = await storageService.searchByDateRange(startDate, endDate);

        // Assert
        expect(result, isNotEmpty);
        expect(result.every((memory) => 
            memory.timestamp.isAfter(startDate.subtract(const Duration(days: 1))) &&
            memory.timestamp.isBefore(endDate.add(const Duration(days: 1)))), 
            isTrue);
      });

      test('searchByTags should match category filters', () async {
        // Arrange
        const searchTags = ['work', 'important'];
        final testData = TestMemoryFactory.createTagTestData();
        
        when(mockDatabaseHelper.getMemoriesByTags(searchTags))
            .thenAnswer((_) async => testData);

        // Act
        final result = await storageService.searchByTags(searchTags);

        // Assert
        expect(result, isNotEmpty);
        expect(result.every((memory) => 
            memory.categories.any((category) => searchTags.contains(category))), 
            isTrue);
      });
    });

    group('StorageService Data Integrity', () {
      test('should handle corrupted JSON data gracefully', () async {
        // Arrange
        final corruptedData = TestMemoryFactory.createCorruptedDatabaseRow();
        
        when(mockDatabaseHelper.getAllMemories())
            .thenAnswer((_) async => [corruptedData]);

        // Act
        final result = await storageService.getAllMemories();

        // Assert
        // Should skip corrupted entries and continue processing
        expect(result, isEmpty);
        verify(mockDatabaseHelper.getAllMemories()).called(1);
      });

      test('should validate memory data before insertion', () async {
        // Arrange
        final invalidMemory = ProcessedMemory(
          rawText: '', // Invalid: empty text
          summary: '',
          categories: [],
          reminder: '',
          reminders: [],
          timestamp: DateTime.now(),
          similarityScore: 0.0,
          isProcessed: false,
        );

        // Act & Assert
        expect(
          () async => await storageService.insertMemory(invalidMemory),
          throwsA(isA<StorageException>()),
        );
      });

      test('should maintain referential integrity', () async {
        // Arrange
        const memoryId = 1;
        final memory = TestMemoryFactory.createValidMemory();
        
        when(mockDatabaseHelper.insertMemory(any))
            .thenAnswer((_) async => memoryId);
        when(mockDatabaseHelper.getMemoryById(memoryId))
            .thenAnswer((_) async => TestMemoryFactory.createDatabaseRow(id: memoryId));

        // Act
        final insertedId = await storageService.insertMemory(memory);
        final retrievedMemory = await storageService.getMemoryById(insertedId);

        // Assert
        expect(retrievedMemory, isNotNull);
        expect(retrievedMemory!.id, equals(memoryId));
      });

      test('should handle concurrent access safely', () async {
        // Arrange
        final memories = TestMemoryFactory.createMultipleMemories(10);
        
        when(mockDatabaseHelper.insertMemory(any))
            .thenAnswer((_) async => 1);

        // Act - Simulate concurrent insertions
        final futures = memories.map((memory) => 
            storageService.insertMemory(memory)).toList();
        final results = await Future.wait(futures);

        // Assert
        expect(results, hasLength(10));
        expect(results.every((id) => id > 0), isTrue);
        verify(mockDatabaseHelper.insertMemory(any)).called(10);
      });

      test('should recover from database corruption', () async {
        // Arrange
        when(mockDatabaseHelper.getAllMemories())
            .thenThrow(Exception('Database corruption detected'));

        // Act & Assert
        expect(
          () async => await storageService.getAllMemories(),
          throwsA(isA<StorageException>()),
        );
      });
    });

    group('StorageService Error Handling', () {
      test('should throw StorageException for database errors', () async {
        // Arrange
        final memory = TestMemoryFactory.createValidMemory();
        
        when(mockDatabaseHelper.insertMemory(any))
            .thenThrow(Exception('Database connection failed'));

        // Act & Assert
        expect(
          () async => await storageService.insertMemory(memory),
          throwsA(allOf(
            isA<StorageException>(),
            predicate((e) => e.toString().contains('Failed to insert memory')),
          )),
        );
      });

      test('should handle network connectivity issues', () async {
        // Arrange
        when(mockDatabaseHelper.getAllMemories())
            .thenThrow(Exception('Network timeout'));

        // Act & Assert
        expect(
          () async => await storageService.getAllMemories(),
          throwsA(isA<StorageException>()),
        );
      });

      test('should handle insufficient storage space', () async {
        // Arrange
        final memory = TestMemoryFactory.createValidMemory();
        
        when(mockDatabaseHelper.insertMemory(any))
            .thenThrow(Exception('No space left on device'));

        // Act & Assert
        expect(
          () async => await storageService.insertMemory(memory),
          throwsA(isA<StorageException>()),
        );
      });

      test('should validate input parameters', () async {
        // Act & Assert - Test invalid ID
        expect(
          () async => await storageService.updateMemory(-1, TestMemoryFactory.createValidMemory()),
          throwsA(isA<StorageException>()),
        );

        expect(
          () async => await storageService.deleteMemory(0),
          throwsA(isA<StorageException>()),
        );
      });
    });

    group('StorageService Additional Functionality', () {
      test('getMemoryCount should return correct count', () async {
        // Arrange
        const expectedCount = 5;
        when(mockDatabaseHelper.getDatabaseStats())
            .thenAnswer((_) async => {'total_memories': expectedCount});

        // Act
        final result = await storageService.getMemoryCount();

        // Assert
        expect(result, equals(expectedCount));
        verify(mockDatabaseHelper.getDatabaseStats()).called(1);
      });

      test('isStorageReady should check database availability', () async {
        // Arrange
        when(mockDatabaseHelper.isDatabaseReady())
            .thenAnswer((_) async => true);

        // Act
        final result = await storageService.isStorageReady();

        // Assert
        expect(result, isTrue);
        verify(mockDatabaseHelper.isDatabaseReady()).called(1);
      });

      test('clearAllMemories should remove all memories', () async {
        // Arrange
        final testMemories = TestMemoryFactory.createMultipleMemories(3);
        final testData = testMemories.map((memory) => 
            TestMemoryFactory.memoryToMap(memory)).toList();
        
        when(mockDatabaseHelper.getAllMemories())
            .thenAnswer((_) async => testData);
        when(mockDatabaseHelper.deleteMemory(any))
            .thenAnswer((_) async => 1);

        // Act
        final deletedCount = await storageService.clearAllMemories();

        // Assert
        expect(deletedCount, equals(3));
        verify(mockDatabaseHelper.getAllMemories()).called(1);
        verify(mockDatabaseHelper.deleteMemory(any)).called(3);
      });
    });
  });
}

/// Test utility class for creating test data
class TestMemoryFactory {
  static ProcessedMemory createValidMemory({
    String? text,
    List<String>? categories,
    DateTime? timestamp,
  }) {
    return ProcessedMemory(
      rawText: text ?? 'Test memory content',
      summary: 'Test summary',
      categories: categories ?? ['test', 'memory'],
      reminder: 'Test reminder',
      reminders: [
        Reminder(
          text: 'Test reminder',
          timestamp: DateTime.now().add(const Duration(hours: 1)),
        ),
      ],
      timestamp: timestamp ?? DateTime.now(),
      similarityScore: 0.85,
      isProcessed: true,
    );
  }

  static ProcessedMemory createInvalidMemory() {
    return ProcessedMemory(
      rawText: '', // Invalid: empty text
      summary: '',
      categories: [],
      reminder: '',
      reminders: [],
      timestamp: DateTime.now(),
      similarityScore: -1.0, // Invalid: negative score
      isProcessed: false,
    );
  }

  static List<ProcessedMemory> createMultipleMemories(int count) {
    return List.generate(count, (index) => createValidMemory(
      text: 'Test memory $index',
      categories: ['category$index'],
      timestamp: DateTime.now().subtract(Duration(days: index)),
    ));
  }

  static Map<String, dynamic> createDatabaseRow({int? id, String? text}) {
    return {
      'id': id ?? 1,
      'text': text ?? 'Test memory content',
      'timestamp': DateTime.now().toIso8601String(),
      'tags': 'test,memory',
      'summary': 'Test summary',
      'categories_json': jsonEncode(['test', 'memory']),
      'reminders_json': jsonEncode([
        {
          'text': 'Test reminder',
          'timestamp': DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
        }
      ]),
      'similarity_score': 0.85,
      'is_processed': 1,
    };
  }

  static List<Map<String, dynamic>> createTestDatabaseRows(int count) {
    return List.generate(count, (index) => createDatabaseRow(
      id: index + 1,
      text: 'Test memory ${index + 1}',
    ));
  }

  static List<Map<String, dynamic>> createSearchTestData() {
    return [
      createDatabaseRow(id: 1, text: 'Important meeting with team'),
      createDatabaseRow(id: 2, text: 'Personal note about weekend'),
      createDatabaseRow(id: 3, text: 'Meeting notes from yesterday'),
      createDatabaseRow(id: 4, text: 'Random thoughts and ideas'),
    ];
  }

  static List<Map<String, dynamic>> createDateRangeTestData(DateTime start, DateTime end) {
    return List.generate(5, (index) {
      final date = start.add(Duration(days: index * 3));
      final row = createDatabaseRow(id: index + 1);
      row['timestamp'] = date.toIso8601String();
      return row;
    });
  }

  static List<Map<String, dynamic>> createTagTestData() {
    return [
      {
        ...createDatabaseRow(id: 1),
        'categories_json': jsonEncode(['work', 'important']),
        'tags': 'work,important',
      },
      {
        ...createDatabaseRow(id: 2),
        'categories_json': jsonEncode(['personal', 'family']),
        'tags': 'personal,family',
      },
      {
        ...createDatabaseRow(id: 3),
        'categories_json': jsonEncode(['work', 'meeting']),
        'tags': 'work,meeting',
      },
    ];
  }

  static Map<String, dynamic> createCorruptedDatabaseRow() {
    return {
      'id': 1,
      'text': 'Test memory',
      'timestamp': 'invalid-date-format',
      'tags': 'test',
      'summary': 'Test summary',
      'categories_json': 'invalid-json-format{',
      'reminders_json': '[invalid-json]',
      'similarity_score': 'not-a-number',
      'is_processed': 'not-a-boolean',
    };
  }

  static Map<String, dynamic> memoryToMap(ProcessedMemory memory) {
    return {
      'id': memory.id,
      'text': memory.rawText,
      'timestamp': memory.timestamp.toIso8601String(),
      'tags': memory.categories.join(','),
      'summary': memory.summary,
      'categories_json': jsonEncode(memory.categories),
      'reminders_json': jsonEncode(memory.reminders.map((r) => r.toJson()).toList()),
      'similarity_score': memory.similarityScore,
      'is_processed': memory.isProcessed ? 1 : 0,
    };
  }
}