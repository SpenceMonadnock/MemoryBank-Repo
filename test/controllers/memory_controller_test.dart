import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';

import 'package:memory_bank/controllers/memory_controller.dart';
import 'package:memory_bank/services/voice_service.dart';
import 'package:memory_bank/services/api_service.dart';
import 'package:memory_bank/services/storage_service.dart';
import 'package:memory_bank/models/memory_model.dart';

// TODO: Add these dependencies to pubspec.yaml:
// dev_dependencies:
//   flutter_test: sdk: flutter
//   mockito: ^5.4.0
//   build_runner: ^2.4.0

// Generate mocks by running: flutter packages pub run build_runner build
@GenerateMocks([VoiceService, StorageService])
import '../memory_controller_test.mocks.dart';

// Mock ApiService (static methods require different approach)
class MockApiService {
  static ProcessedMemory? mockProcessInputResponse;
  static Exception? mockProcessInputException;
  static List<SearchResult>? mockSearchResponse;
  static Exception? mockSearchException;

  static Future<ProcessedMemory> processInput(String text) async {
    if (mockProcessInputException != null) {
      throw mockProcessInputException!;
    }
    return mockProcessInputResponse!;
  }

  static Future<List<SearchResult>> searchMemories(String query) async {
    if (mockSearchException != null) {
      throw mockSearchException!;
    }
    return mockSearchResponse!;
  }

  static void reset() {
    mockProcessInputResponse = null;
    mockProcessInputException = null;
    mockSearchResponse = null;
    mockSearchException = null;
  }
}

void main() {
  group('MemoryController Tests', () {
    late MemoryController memoryController;
    late MockVoiceService mockVoiceService;
    late MockStorageService mockStorageService;

    setUp(() {
      mockVoiceService = MockVoiceService();
      mockStorageService = MockStorageService();
      
      // Reset API service mocks
      MockApiService.reset();
      
      // Create controller with mocked dependencies
      memoryController = MemoryController();
      memoryController.setVoiceService(mockVoiceService);
      memoryController.setStorageService(mockStorageService);
      memoryController.setApiService(MockApiService);
    });

    tearDown(() {
      reset(mockVoiceService);
      reset(mockStorageService);
      MockApiService.reset();
      memoryController.dispose();
    });

    group('MemoryController Processing', () {
      test('processWithAI should update processedMemory on success', () async {
        // Arrange
        const inputText = 'Test memory input';
        final expectedMemory = TestMemoryFactory.createValidMemory(text: inputText);
        MockApiService.mockProcessInputResponse = expectedMemory;

        // Act
        await memoryController.processWithAI(inputText);

        // Assert
        expect(memoryController.processedMemory, isNotNull);
        expect(memoryController.processedMemory!.rawText, equals(inputText));
        expect(memoryController.isProcessing, isFalse);
        expect(memoryController.errorMessage, isEmpty);
      });

      test('processWithAI should set error state on API failure', () async {
        // Arrange
        const inputText = 'Test memory input';
        MockApiService.mockProcessInputException = Exception('AI service unavailable');

        // Act
        await memoryController.processWithAI(inputText);

        // Assert
        expect(memoryController.processedMemory, isNull);
        expect(memoryController.isProcessing, isFalse);
        expect(memoryController.errorMessage, contains('AI processing failed'));
      });

      test('processWithAI should handle network timeouts', () async {
        // Arrange
        const inputText = 'Test memory input';
        MockApiService.mockProcessInputException = Exception('Connection timeout');

        // Act
        await memoryController.processWithAI(inputText);

        // Assert
        expect(memoryController.processedMemory, isNull);
        expect(memoryController.isProcessing, isFalse);
        expect(memoryController.errorMessage, contains('AI processing failed'));
        expect(memoryController.errorMessage, contains('timeout'));
      });

      test('saveCurrentMemory should call StorageService.insertMemory', () async {
        // Arrange
        final testMemory = TestMemoryFactory.createValidMemory();
        memoryController.setProcessedMemory(testMemory);
        const expectedId = 1;

        when(mockStorageService.insertMemory(any))
            .thenAnswer((_) async => expectedId);

        // Act
        await memoryController.saveCurrentMemory();

        // Assert
        verify(mockStorageService.insertMemory(testMemory)).called(1);
        expect(memoryController.isSaving, isFalse);
      });

      test('saveCurrentMemory should update lastOperationSuccess flag', () async {
        // Arrange
        final testMemory = TestMemoryFactory.createValidMemory();
        memoryController.setProcessedMemory(testMemory);
        const expectedId = 1;

        when(mockStorageService.insertMemory(any))
            .thenAnswer((_) async => expectedId);

        // Act
        await memoryController.saveCurrentMemory();

        // Assert
        expect(memoryController.lastOperationSuccess, isTrue);
        expect(memoryController.errorMessage, isEmpty);
      });
    });

    group('MemoryController State Management', () {
      test('should start with initial state', () {
        // Assert
        expect(memoryController.isListening, isFalse);
        expect(memoryController.isProcessing, isFalse);
        expect(memoryController.isSaving, isFalse);
        expect(memoryController.isSearching, isFalse);
        expect(memoryController.isLoading, isFalse);
        expect(memoryController.processedMemory, isNull);
        expect(memoryController.allMemories, isEmpty);
        expect(memoryController.errorMessage, isEmpty);
        expect(memoryController.lastOperationSuccess, isFalse);
      });

      test('isLoading should be true during operations', () async {
        // Arrange
        final testMemory = TestMemoryFactory.createValidMemory();
        MockApiService.mockProcessInputResponse = testMemory;

        // Act & Assert - Check loading state during processing
        final processingFuture = memoryController.processWithAI('test');
        expect(memoryController.isProcessing, isTrue);
        expect(memoryController.isLoading, isTrue);

        await processingFuture;
        expect(memoryController.isProcessing, isFalse);
        expect(memoryController.isLoading, isFalse);
      });

      test('errorMessage should be set on failures', () async {
        // Arrange
        MockApiService.mockProcessInputException = Exception('Test error');

        // Act
        await memoryController.processWithAI('test');

        // Assert
        expect(memoryController.errorMessage, isNotEmpty);
        expect(memoryController.errorMessage, contains('AI processing failed'));
      });

      test('errorMessage should be cleared on new operations', () async {
        // Arrange - Set initial error
        MockApiService.mockProcessInputException = Exception('First error');
        await memoryController.processWithAI('test');
        expect(memoryController.errorMessage, isNotEmpty);

        // Act - Successful operation
        final testMemory = TestMemoryFactory.createValidMemory();
        MockApiService.mockProcessInputResponse = testMemory;
        MockApiService.mockProcessInputException = null;
        
        await memoryController.processWithAI('test success');

        // Assert
        expect(memoryController.errorMessage, isEmpty);
        expect(memoryController.processedMemory, isNotNull);
      });

      test('should notify listeners on state changes', () async {
        // Arrange
        var notificationCount = 0;
        memoryController.addListener(() {
          notificationCount++;
        });

        final testMemory = TestMemoryFactory.createValidMemory();
        MockApiService.mockProcessInputResponse = testMemory;

        // Act
        await memoryController.processWithAI('test');

        // Assert
        expect(notificationCount, greaterThan(0));
      });
    });

    group('MemoryController Voice Input', () {
      test('startVoiceInput should set isListening to true', () async {
        // Arrange
        when(mockVoiceService.isAvailable).thenReturn(true);
        when(mockVoiceService.startListening())
            .thenAnswer((_) async => 'transcribed text');

        // Act
        final listeningFuture = memoryController.startVoiceInput();
        
        // Assert - Check state during listening
        expect(memoryController.isListening, isTrue);
        
        await listeningFuture;
        expect(memoryController.isListening, isFalse);
      });

      test('startVoiceInput should return transcribed text', () async {
        // Arrange
        const expectedText = 'Hello, this is a test transcription';
        when(mockVoiceService.isAvailable).thenReturn(true);
        when(mockVoiceService.startListening())
            .thenAnswer((_) async => expectedText);

        // Act
        final result = await memoryController.startVoiceInput();

        // Assert
        expect(result, equals(expectedText));
        verify(mockVoiceService.startListening()).called(1);
      });

      test('startVoiceInput should handle permission denied', () async {
        // Arrange
        when(mockVoiceService.isAvailable).thenReturn(false);

        // Act
        final result = await memoryController.startVoiceInput();

        // Assert
        expect(result, isNull);
        expect(memoryController.errorMessage, contains('Speech recognition not available'));
        expect(memoryController.isListening, isFalse);
      });

      test('startVoiceInput should handle service unavailable', () async {
        // Arrange
        when(mockVoiceService.isAvailable).thenReturn(true);
        when(mockVoiceService.startListening())
            .thenThrow(Exception('Voice service not available'));

        // Act
        final result = await memoryController.startVoiceInput();

        // Assert
        expect(result, isNull);
        expect(memoryController.errorMessage, contains('Voice input failed'));
        expect(memoryController.isListening, isFalse);
      });
    });

    group('MemoryController Memory Management', () {
      test('loadAllMemories should populate allMemories list', () async {
        // Arrange
        final testMemories = TestMemoryFactory.createMultipleMemories(3);
        when(mockStorageService.getAllMemories())
            .thenAnswer((_) async => testMemories);

        // Act
        await memoryController.loadAllMemories();

        // Assert
        expect(memoryController.allMemories, hasLength(3));
        expect(memoryController.allMemories, equals(testMemories));
        verify(mockStorageService.getAllMemories()).called(1);
      });

      test('searchMemories should filter memories correctly', () async {
        // Arrange
        const searchQuery = 'important';
        final searchResults = TestMemoryFactory.createMultipleMemories(2);
        when(mockStorageService.searchMemories(searchQuery))
            .thenAnswer((_) async => searchResults);

        // Act
        final result = await memoryController.searchMemories(searchQuery);

        // Assert
        expect(result, hasLength(2));
        expect(result, equals(searchResults));
        verify(mockStorageService.searchMemories(searchQuery)).called(1);
      });

      test('updateMemory should modify existing memory', () async {
        // Arrange
        const memoryId = 1;
        final updatedMemory = TestMemoryFactory.createValidMemory();
        final existingMemories = [
          TestMemoryFactory.createValidMemory()..id = memoryId,
          TestMemoryFactory.createValidMemory()..id = 2,
        ];

        // Setup initial state
        when(mockStorageService.getAllMemories())
            .thenAnswer((_) async => existingMemories);
        await memoryController.loadAllMemories();

        when(mockStorageService.updateMemory(memoryId, updatedMemory))
            .thenAnswer((_) async => true);

        // Act
        final result = await memoryController.updateMemory(memoryId, updatedMemory);

        // Assert
        expect(result, isTrue);
        verify(mockStorageService.updateMemory(memoryId, updatedMemory)).called(1);
        expect(memoryController.lastOperationSuccess, isTrue);
      });

      test('deleteMemory should remove memory from list', () async {
        // Arrange
        const memoryId = 1;
        final existingMemories = [
          TestMemoryFactory.createValidMemory()..id = memoryId,
          TestMemoryFactory.createValidMemory()..id = 2,
        ];

        // Setup initial state
        when(mockStorageService.getAllMemories())
            .thenAnswer((_) async => existingMemories);
        await memoryController.loadAllMemories();

        when(mockStorageService.deleteMemory(memoryId))
            .thenAnswer((_) async => true);

        // Act
        final result = await memoryController.deleteMemory(memoryId);

        // Assert
        expect(result, isTrue);
        verify(mockStorageService.deleteMemory(memoryId)).called(1);
        expect(memoryController.allMemories.any((m) => m.id == memoryId), isFalse);
        expect(memoryController.lastOperationSuccess, isTrue);
      });

      test('refreshMemories should reload from storage', () async {
        // Arrange
        final initialMemories = TestMemoryFactory.createMultipleMemories(2);
        final refreshedMemories = TestMemoryFactory.createMultipleMemories(3);

        // Setup initial state
        when(mockStorageService.getAllMemories())
            .thenAnswer((_) async => initialMemories);
        await memoryController.loadAllMemories();
        expect(memoryController.allMemories, hasLength(2));

        // Setup refreshed state
        when(mockStorageService.getAllMemories())
            .thenAnswer((_) async => refreshedMemories);

        // Act
        await memoryController.refreshMemories();

        // Assert
        expect(memoryController.allMemories, hasLength(3));
        expect(memoryController.allMemories, equals(refreshedMemories));
        verify(mockStorageService.getAllMemories()).called(2); // Initial + refresh
      });
    });

    group('MemoryController Advanced Functionality', () {
      test('searchWithAI should fallback to local search on API failure', () async {
        // Arrange
        const searchQuery = 'test query';
        final localResults = TestMemoryFactory.createMultipleMemories(2);
        
        MockApiService.mockSearchException = Exception('API unavailable');
        when(mockStorageService.searchMemories(searchQuery))
            .thenAnswer((_) async => localResults);

        // Act
        final result = await memoryController.searchWithAI(searchQuery);

        // Assert
        expect(result, hasLength(2));
        verify(mockStorageService.searchMemories(searchQuery)).called(1);
      });

      test('getMemoryById should return correct memory', () async {
        // Arrange
        const targetId = 2;
        final memories = [
          TestMemoryFactory.createValidMemory()..id = 1,
          TestMemoryFactory.createValidMemory()..id = targetId,
          TestMemoryFactory.createValidMemory()..id = 3,
        ];

        when(mockStorageService.getAllMemories())
            .thenAnswer((_) async => memories);
        await memoryController.loadAllMemories();

        // Act
        final result = memoryController.getMemoryById(targetId);

        // Assert
        expect(result, isNotNull);
        expect(result!.id, equals(targetId));
      });

      test('getMemoriesByCategory should filter correctly', () async {
        // Arrange
        const targetCategory = 'work';
        final memories = [
          TestMemoryFactory.createValidMemory(categories: ['personal'])..id = 1,
          TestMemoryFactory.createValidMemory(categories: ['work', 'important'])..id = 2,
          TestMemoryFactory.createValidMemory(categories: ['work'])..id = 3,
        ];

        when(mockStorageService.getAllMemories())
            .thenAnswer((_) async => memories);
        await memoryController.loadAllMemories();

        // Act
        final result = memoryController.getMemoriesByCategory(targetCategory);

        // Assert
        expect(result, hasLength(2));
        expect(result.every((m) => m.categories.contains(targetCategory)), isTrue);
      });

      test('getRecentMemories should return limited results', () async {
        // Arrange
        final memories = TestMemoryFactory.createMultipleMemories(5);
        when(mockStorageService.getAllMemories())
            .thenAnswer((_) async => memories);
        await memoryController.loadAllMemories();

        // Act
        final result = memoryController.getRecentMemories(3);

        // Assert
        expect(result, hasLength(3));
      });

      test('clearProcessedMemory should reset current memory', () {
        // Arrange
        final testMemory = TestMemoryFactory.createValidMemory();
        memoryController.setProcessedMemory(testMemory);
        expect(memoryController.processedMemory, isNotNull);

        // Act
        memoryController.clearProcessedMemory();

        // Assert
        expect(memoryController.processedMemory, isNull);
      });

      test('clearError should reset error message', () async {
        // Arrange - Set error state
        MockApiService.mockProcessInputException = Exception('Test error');
        await memoryController.processWithAI('test');
        expect(memoryController.errorMessage, isNotEmpty);

        // Act
        memoryController.clearError();

        // Assert
        expect(memoryController.errorMessage, isEmpty);
      });
    });

    group('MemoryController Error Scenarios', () {
      test('should handle storage service failures gracefully', () async {
        // Arrange
        when(mockStorageService.getAllMemories())
            .thenThrow(Exception('Database connection failed'));

        // Act
        await memoryController.loadAllMemories();

        // Assert
        expect(memoryController.errorMessage, contains('Failed to load memories'));
        expect(memoryController.allMemories, isEmpty);
      });

      test('should handle concurrent operations safely', () async {
        // Arrange
        final testMemory = TestMemoryFactory.createValidMemory();
        MockApiService.mockProcessInputResponse = testMemory;

        // Act - Start multiple concurrent operations
        final futures = List.generate(3, (_) => 
            memoryController.processWithAI('concurrent test'));
        await Future.wait(futures);

        // Assert - Should handle concurrent calls without errors
        expect(memoryController.errorMessage, isEmpty);
        expect(memoryController.processedMemory, isNotNull);
      });

      test('should validate operations when no processed memory exists', () async {
        // Arrange - No processed memory set
        expect(memoryController.processedMemory, isNull);

        // Act
        await memoryController.saveCurrentMemory();

        // Assert
        expect(memoryController.errorMessage, contains('No processed memory to save'));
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

  static List<ProcessedMemory> createMultipleMemories(int count) {
    return List.generate(count, (index) => createValidMemory(
      text: 'Test memory $index',
      categories: ['category$index'],
      timestamp: DateTime.now().subtract(Duration(days: index)),
    ));
  }

  static SearchResult createSearchResult(ProcessedMemory memory) {
    return SearchResult(
      memory: memory,
      similarityScore: 0.85,
      matchedTerms: ['test'],
    );
  }
}

/// Extension for MemoryController testing
extension MemoryControllerTestExtension on MemoryController {
  void setVoiceService(VoiceService voiceService) {
    // This would need to be added to the actual MemoryController class
    // for dependency injection during testing
  }

  void setStorageService(StorageService storageService) {
    // This would need to be added to the actual MemoryController class
    // for dependency injection during testing
  }

  void setApiService(Type apiServiceClass) {
    // This would need to be added to the actual MemoryController class
    // for dependency injection during testing
  }

  void setProcessedMemory(ProcessedMemory memory) {
    // This would need to be added to the actual MemoryController class
    // for testing purposes
  }
}