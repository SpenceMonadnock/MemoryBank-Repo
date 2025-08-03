import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// Import your app files
import 'package:memory_bank/controllers/memory_controller.dart';
import 'package:memory_bank/services/api_service.dart';
import 'package:memory_bank/services/voice_service.dart';
import 'package:memory_bank/services/storage_service.dart';
import 'package:memory_bank/services/database_helper.dart';
import 'package:memory_bank/models/memory_model.dart';

// Import test utilities
import '../utils/test_memory_factory.dart';
import '../utils/database_test_helper.dart';
import '../mocks/mock_services.dart';

// Generate mocks
@GenerateMocks([
  ApiService,
  VoiceService,
  StorageService,
  DatabaseHelper,
])
import 'memory_flow_integration_test.mocks.dart';

void main() {
  // Setup for testing with sqflite_ffi
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Memory Flow Integration Tests', () {
    late MemoryController memoryController;
    late MockApiService mockApiService;
    late MockVoiceService mockVoiceService;
    late StorageService realStorageService;
    late DatabaseHelper realDatabaseHelper;
    late Database testDatabase;

    setUp(() async {
      // Initialize real database components
      testDatabase = await DatabaseTestHelper.createTestDatabase();
      realDatabaseHelper = DatabaseHelper();
      realDatabaseHelper.setTestDatabase(testDatabase);
      realStorageService = StorageService();
      realStorageService.setDatabaseHelper(realDatabaseHelper);

      // Initialize mocks
      mockApiService = MockApiService();
      mockVoiceService = MockVoiceService();

      // Initialize controller with mixed real/mock services
      memoryController = MemoryController();
      memoryController.setApiService(mockApiService);
      memoryController.setVoiceService(mockVoiceService);
      memoryController.setStorageService(realStorageService);
    });

    tearDown(() async {
      await DatabaseTestHelper.cleanupTestDatabase();
      memoryController.dispose();
    });

    group('Voice Input → AI Processing → Database Storage', () {
      test('successful voice to storage workflow', () async {
        // Arrange
        const voiceInput = 'Today I learned about quantum computing and its applications in cryptography';
        final expectedProcessedMemory = ProcessedMemory(
          rawText: voiceInput,
          summary: 'Learning about quantum computing and cryptography applications',
          categories: ['Technology', 'Learning', 'Quantum Computing'],
          reminder: 'Review quantum computing concepts next week',
          reminders: [
            Reminder(
              title: 'Study quantum cryptography',
              description: 'Deep dive into quantum encryption methods',
              dueDate: DateTime.now().add(Duration(days: 7)),
              isCompleted: false,
            ),
          ],
          timestamp: DateTime.now(),
          similarityScore: 0.0,
          isProcessed: true,
        );

        // Mock voice service
        when(mockVoiceService.startListening()).thenAnswer((_) async => true);
        when(mockVoiceService.stopListening()).thenAnswer((_) async => voiceInput);
        when(mockVoiceService.getLastWords()).thenReturn(voiceInput);

        // Mock API service
        when(mockApiService.processInput(voiceInput))
            .thenAnswer((_) async => expectedProcessedMemory);

        // Act
        final voiceResult = await memoryController.startVoiceInput();
        expect(voiceResult, equals(voiceInput));
        expect(memoryController.isListening, isFalse);

        await memoryController.processWithAI();
        expect(memoryController.processedMemory, isNotNull);
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.errorMessage, isEmpty);

        await memoryController.saveCurrentMemory();
        expect(memoryController.lastOperationSuccess, isTrue);

        // Assert - Verify data was saved to database
        final savedMemories = await realStorageService.getAllMemories();
        expect(savedMemories.length, equals(1));

        final savedMemory = savedMemories.first;
        expect(savedMemory.rawText, equals(voiceInput));
        expect(savedMemory.summary, equals(expectedProcessedMemory.summary));
        expect(savedMemory.categories, equals(expectedProcessedMemory.categories));
        expect(savedMemory.isProcessed, isTrue);

        // Verify service interactions
        verify(mockVoiceService.startListening()).called(1);
        verify(mockVoiceService.stopListening()).called(1);
        verify(mockApiService.processInput(voiceInput)).called(1);
      });

      test('voice input with processing failure should handle gracefully', () async {
        // Arrange
        const voiceInput = 'Failed processing test';
        
        when(mockVoiceService.startListening()).thenAnswer((_) async => true);
        when(mockVoiceService.stopListening()).thenAnswer((_) async => voiceInput);
        when(mockVoiceService.getLastWords()).thenReturn(voiceInput);
        when(mockApiService.processInput(voiceInput))
            .thenThrow(Exception('API processing failed'));

        // Act
        final voiceResult = await memoryController.startVoiceInput();
        expect(voiceResult, equals(voiceInput));

        await memoryController.processWithAI();

        // Assert
        expect(memoryController.processedMemory, isNull);
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.errorMessage, isNotEmpty);
        expect(memoryController.errorMessage, contains('processing failed'));

        // Verify no data was saved
        final savedMemories = await realStorageService.getAllMemories();
        expect(savedMemories.length, equals(0));
      });

      test('voice permission denied should be handled properly', () async {
        // Arrange
        when(mockVoiceService.startListening())
            .thenThrow(Exception('Microphone permission denied'));

        // Act & Assert
        expect(
          () => memoryController.startVoiceInput(),
          throwsA(isA<Exception>()),
        );

        expect(memoryController.isListening, isFalse);
        expect(memoryController.errorMessage, isNotEmpty);
      });

      test('voice service unavailable should fallback gracefully', () async {
        // Arrange
        when(mockVoiceService.startListening())
            .thenThrow(Exception('Speech recognition service unavailable'));

        // Act
        try {
          await memoryController.startVoiceInput();
        } catch (e) {
          // Expected to throw
        }

        // Assert
        expect(memoryController.isListening, isFalse);
        expect(memoryController.errorMessage, contains('unavailable'));
        
        // Should still be able to use text input
        memoryController.updateCurrentText('Manual text input');
        expect(memoryController.currentText, equals('Manual text input'));
      });
    });

    group('Text Input → AI Processing → Database Storage', () {
      test('successful text to storage workflow', () async {
        // Arrange
        const textInput = 'I had a great meeting with my team about the new product roadmap';
        final expectedProcessedMemory = ProcessedMemory(
          rawText: textInput,
          summary: 'Productive team meeting about product planning',
          categories: ['Work', 'Team', 'Planning', 'Product'],
          reminder: 'Follow up on roadmap milestones next week',
          reminders: [
            Reminder(
              title: 'Review roadmap progress',
              description: 'Check team progress on planned milestones',
              dueDate: DateTime.now().add(Duration(days: 5)),
              isCompleted: false,
            ),
          ],
          timestamp: DateTime.now(),
          similarityScore: 0.0,
          isProcessed: true,
        );

        when(mockApiService.processInput(textInput))
            .thenAnswer((_) async => expectedProcessedMemory);

        // Act
        memoryController.updateCurrentText(textInput);
        expect(memoryController.currentText, equals(textInput));

        await memoryController.processWithAI();
        expect(memoryController.processedMemory, isNotNull);
        expect(memoryController.isLoading, isFalse);

        await memoryController.saveCurrentMemory();

        // Assert
        final savedMemories = await realStorageService.getAllMemories();
        expect(savedMemories.length, equals(1));

        final savedMemory = savedMemories.first;
        expect(savedMemory.rawText, equals(textInput));
        expect(savedMemory.summary, equals(expectedProcessedMemory.summary));
        expect(savedMemory.categories, containsAll(['Work', 'Team', 'Planning']));

        verify(mockApiService.processInput(textInput)).called(1);
      });

      test('empty text input should be rejected', () async {
        // Act & Assert
        memoryController.updateCurrentText('');
        
        expect(
          () => memoryController.processWithAI(),
          throwsA(isA<Exception>()),
        );

        expect(memoryController.errorMessage, contains('empty'));
        
        // Verify no API call was made
        verifyNever(mockApiService.processInput(any));
      });

      test('very long text input should be handled', () async {
        // Arrange
        final longText = 'A' * 10000; // Very long text
        final processedMemory = TestMemoryFactory.createTestMemory(
          text: longText,
          summary: 'Long text summary',
        );

        when(mockApiService.processInput(longText))
            .thenAnswer((_) async => processedMemory);

        // Act
        memoryController.updateCurrentText(longText);
        await memoryController.processWithAI();
        await memoryController.saveCurrentMemory();

        // Assert
        final savedMemories = await realStorageService.getAllMemories();
        expect(savedMemories.length, equals(1));
        expect(savedMemories.first.rawText.length, equals(10000));
      });

      test('special characters in text should be preserved', () async {
        // Arrange
        const specialText = 'Special chars: !@#\$%^&*()_+-=[]{}|;:\'",.<>?/~`áéíóúñü中文🎉';
        final processedMemory = TestMemoryFactory.createEdgeCaseMemory(
          type: EdgeCaseType.specialCharacters,
        );

        when(mockApiService.processInput(specialText))
            .thenAnswer((_) async => processedMemory);

        // Act
        memoryController.updateCurrentText(specialText);
        await memoryController.processWithAI();
        await memoryController.saveCurrentMemory();

        // Assert
        final savedMemories = await realStorageService.getAllMemories();
        expect(savedMemories.length, equals(1));
        expect(savedMemories.first.rawText, contains('中文'));
        expect(savedMemories.first.rawText, contains('🎉'));
      });
    });

    group('Search Query → Database Retrieval → Result Display', () {
      test('successful search workflow with results', () async {
        // Arrange - Insert test data
        final testMemories = TestMemoryFactory.createSearchTestMemories();
        for (final memory in testMemories) {
          await realStorageService.insertMemory(memory);
        }

        // Mock API search response
        final searchResults = [
          SearchResult(
            memory: testMemories[0],
            similarityScore: 0.95,
            matchedTerms: ['Python', 'programming'],
          ),
          SearchResult(
            memory: testMemories[3],
            similarityScore: 0.87,
            matchedTerms: ['Python', 'data analysis'],
          ),
        ];

        when(mockApiService.searchMemories('Python programming'))
            .thenAnswer((_) async => searchResults);

        // Act
        await memoryController.searchMemories('Python programming');

        // Assert
        expect(memoryController.searchResults.length, equals(2));
        expect(memoryController.searchResults.first.similarityScore, equals(0.95));
        expect(memoryController.searchResults.first.matchedTerms, contains('Python'));
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.errorMessage, isEmpty);

        verify(mockApiService.searchMemories('Python programming')).called(1);
      });

      test('search with no results should handle gracefully', () async {
        // Arrange
        when(mockApiService.searchMemories('nonexistent query'))
            .thenAnswer((_) async => <SearchResult>[]);

        // Act
        await memoryController.searchMemories('nonexistent query');

        // Assert
        expect(memoryController.searchResults.length, equals(0));
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.errorMessage, isEmpty);
      });

      test('search with database error should be handled', () async {
        // Arrange
        when(mockApiService.searchMemories('error query'))
            .thenThrow(Exception('Database connection failed'));

        // Act
        await memoryController.searchMemories('error query');

        // Assert
        expect(memoryController.searchResults.length, equals(0));
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.errorMessage, isNotEmpty);
        expect(memoryController.errorMessage, contains('failed'));
      });

      test('search performance with large dataset', () async {
        // Arrange - Insert large dataset
        final largeDataset = TestMemoryFactory.createPerformanceTestMemories(500);
        for (final memory in largeDataset) {
          await realStorageService.insertMemory(memory);
        }

        final searchResults = largeDataset.take(10).map((m) => SearchResult(
          memory: m,
          similarityScore: 0.8,
          matchedTerms: ['performance'],
        )).toList();

        when(mockApiService.searchMemories('performance'))
            .thenAnswer((_) async => searchResults);

        // Act
        final stopwatch = Stopwatch()..start();
        await memoryController.searchMemories('performance');
        stopwatch.stop();

        // Assert
        expect(stopwatch.elapsedMilliseconds, lessThan(2000)); // Should complete in < 2s
        expect(memoryController.searchResults.length, equals(10));
      });
    });

    group('Memory Editing → Validation → Database Update', () {
      test('successful memory edit workflow', () async {
        // Arrange - Insert initial memory
        final originalMemory = TestMemoryFactory.createTestMemory(
          text: 'Original memory text',
        );
        final memoryId = await realStorageService.insertMemory(originalMemory);
        
        final updatedMemory = originalMemory.copyWith(
          id: memoryId,
          rawText: 'Updated memory text',
          summary: 'Updated summary',
          categories: ['Updated', 'Categories'],
        );

        // Act
        memoryController.setCurrentMemoryForEditing(updatedMemory);
        await memoryController.updateMemory(updatedMemory);

        // Assert
        expect(memoryController.lastOperationSuccess, isTrue);
        expect(memoryController.errorMessage, isEmpty);

        final retrievedMemories = await realStorageService.getAllMemories();
        final updatedInDb = retrievedMemories.firstWhere((m) => m.id == memoryId);
        
        expect(updatedInDb.rawText, equals('Updated memory text'));
        expect(updatedInDb.summary, equals('Updated summary'));
        expect(updatedInDb.categories, containsAll(['Updated', 'Categories']));
      });

      test('edit validation should reject invalid data', () async {
        // Arrange
        final invalidMemory = TestMemoryFactory.createInvalidMemory(
          type: InvalidType.emptyText,
        );

        // Act & Assert
        expect(
          () => memoryController.updateMemory(invalidMemory),
          throwsA(isA<Exception>()),
        );

        expect(memoryController.errorMessage, contains('invalid'));
        expect(memoryController.lastOperationSuccess, isFalse);
      });

      test('edit non-existent memory should fail gracefully', () async {
        // Arrange
        final nonExistentMemory = TestMemoryFactory.createTestMemory().copyWith(
          id: 99999, // Non-existent ID
        );

        // Act
        await memoryController.updateMemory(nonExistentMemory);

        // Assert
        expect(memoryController.lastOperationSuccess, isFalse);
        expect(memoryController.errorMessage, isNotEmpty);
      });

      test('concurrent edit attempts should be handled', () async {
        // Arrange - Insert memory
        final memory = TestMemoryFactory.createTestMemory();
        final memoryId = await realStorageService.insertMemory(memory);
        
        final update1 = memory.copyWith(
          id: memoryId,
          summary: 'First update',
        );
        final update2 = memory.copyWith(
          id: memoryId,
          summary: 'Second update',
        );

        // Act - Attempt concurrent updates
        final futures = [
          memoryController.updateMemory(update1),
          memoryController.updateMemory(update2),
        ];

        // Wait for both to complete
        await Future.wait(futures);

        // Assert - One should succeed, final state should be consistent
        final finalMemories = await realStorageService.getAllMemories();
        final finalMemory = finalMemories.firstWhere((m) => m.id == memoryId);
        
        expect(finalMemory.summary, anyOf('First update', 'Second update'));
      });
    });

    group('Error Recovery in Multi-Step Workflows', () {
      test('voice → AI failure → retry → success workflow', () async {
        // Arrange
        const voiceInput = 'Retry test input';
        final successMemory = TestMemoryFactory.createTestMemory(text: voiceInput);

        when(mockVoiceService.startListening()).thenAnswer((_) async => true);
        when(mockVoiceService.stopListening()).thenAnswer((_) async => voiceInput);
        when(mockVoiceService.getLastWords()).thenReturn(voiceInput);

        // First call fails, second succeeds
        when(mockApiService.processInput(voiceInput))
            .thenThrow(Exception('Temporary API failure'))
            .thenAnswer((_) async => successMemory);

        // Act - First attempt fails
        await memoryController.startVoiceInput();
        await memoryController.processWithAI();

        expect(memoryController.errorMessage, isNotEmpty);
        expect(memoryController.processedMemory, isNull);

        // Retry succeeds
        await memoryController.processWithAI();

        // Assert
        expect(memoryController.errorMessage, isEmpty);
        expect(memoryController.processedMemory, isNotNull);
        expect(memoryController.processedMemory!.rawText, equals(voiceInput));

        verify(mockApiService.processInput(voiceInput)).called(2);
      });

      test('AI → storage failure → retry → success workflow', () async {
        // Arrange
        const textInput = 'Storage retry test';
        final processedMemory = TestMemoryFactory.createTestMemory(text: textInput);

        when(mockApiService.processInput(textInput))
            .thenAnswer((_) async => processedMemory);

        // Mock storage service to fail first time
        final mockStorageService = MockStorageService();
        memoryController.setStorageService(mockStorageService);

        when(mockStorageService.insertMemory(any))
            .thenThrow(Exception('Database temporarily unavailable'))
            .thenAnswer((_) async => 1);

        // Act
        memoryController.updateCurrentText(textInput);
        await memoryController.processWithAI();
        
        // First save attempt fails
        await memoryController.saveCurrentMemory();
        expect(memoryController.lastOperationSuccess, isFalse);
        expect(memoryController.errorMessage, isNotEmpty);

        // Retry save succeeds
        await memoryController.saveCurrentMemory();

        // Assert
        expect(memoryController.lastOperationSuccess, isTrue);
        expect(memoryController.errorMessage, isEmpty);

        verify(mockStorageService.insertMemory(any)).called(2);
      });

      test('network failure during search → offline fallback', () async {
        // Arrange - Insert local data
        final localMemories = TestMemoryFactory.createSearchTestMemories();
        for (final memory in localMemories) {
          await realStorageService.insertMemory(memory);
        }

        // Mock API to fail (network issue)
        when(mockApiService.searchMemories('Python'))
            .thenThrow(Exception('Network connection failed'));

        // Act
        await memoryController.searchMemories('Python');

        // Assert - Should still return local results
        expect(memoryController.searchResults.length, greaterThan(0));
        expect(memoryController.errorMessage, contains('offline'));
      });

      test('memory corruption recovery workflow', () async {
        // Arrange - Insert valid memory first
        final validMemory = TestMemoryFactory.createTestMemory();
        await realStorageService.insertMemory(validMemory);

        // Simulate corruption during retrieval
        final mockStorageService = MockStorageService();
        memoryController.setStorageService(mockStorageService);

        when(mockStorageService.getAllMemories())
            .thenThrow(Exception('Database corruption detected'))
            .thenAnswer((_) async => [validMemory]);

        // Act
        await memoryController.loadAllMemories();

        // First attempt fails
        expect(memoryController.errorMessage, isNotEmpty);
        expect(memoryController.allMemories.length, equals(0));

        // Recovery attempt succeeds
        await memoryController.refreshMemories();

        // Assert
        expect(memoryController.allMemories.length, equals(1));
        expect(memoryController.errorMessage, isEmpty);
      });

      test('complete workflow state consistency after errors', () async {
        // This test ensures that after any error, the controller
        // returns to a consistent state
        
        const textInput = 'State consistency test';
        
        // Setup failure scenario
        when(mockApiService.processInput(textInput))
            .thenThrow(Exception('Processing failed'));

        // Act - Trigger failure
        memoryController.updateCurrentText(textInput);
        await memoryController.processWithAI();

        // Assert initial failure state
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.errorMessage, isNotEmpty);
        expect(memoryController.processedMemory, isNull);

        // Clear error and try new operation
        memoryController.clearError();
        expect(memoryController.errorMessage, isEmpty);

        // Setup success scenario
        final successMemory = TestMemoryFactory.createTestMemory(text: textInput);
        when(mockApiService.processInput(textInput))
            .thenAnswer((_) async => successMemory);

        // Retry should work
        await memoryController.processWithAI();

        // Assert recovery state
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.errorMessage, isEmpty);
        expect(memoryController.processedMemory, isNotNull);
        expect(memoryController.processedMemory!.rawText, equals(textInput));
      });

      test('resource cleanup after workflow interruption', () async {
        // Arrange
        when(mockVoiceService.startListening()).thenAnswer((_) async => true);
        
        // Act - Start voice input but don't complete
        await memoryController.startVoiceInput();
        expect(memoryController.isListening, isTrue);

        // Simulate interruption (e.g., app backgrounded)
        memoryController.dispose();

        // Assert - Resources should be cleaned up
        verify(mockVoiceService.dispose()).called(1);
        
        // Controller should be in clean state for next use
        expect(memoryController.isListening, isFalse);
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.currentText, isEmpty);
      });
    });
  });
}