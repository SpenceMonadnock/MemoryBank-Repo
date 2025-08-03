import 'package:mockito/mockito.dart';
import 'package:memory_bank/services/api_service.dart';
import 'package:memory_bank/services/voice_service.dart';
import 'package:memory_bank/services/storage_service.dart';
import 'package:memory_bank/services/database_helper.dart';
import 'package:memory_bank/models/memory_model.dart';

/// Mock implementations for testing memory flow integration
/// These mocks allow us to simulate various scenarios and edge cases

/// Mock API Service for testing AI processing workflows
class MockApiService extends Mock implements ApiService {
  // Mock responses can be configured in tests using when() statements
  
  @override
  Future<ProcessedMemory> processInput(String input) => 
      super.noSuchMethod(
        Invocation.method(#processInput, [input]),
        returnValue: Future.value(_createDefaultProcessedMemory(input)),
      );

  @override
  Future<List<SearchResult>> searchMemories(String query) =>
      super.noSuchMethod(
        Invocation.method(#searchMemories, [query]),
        returnValue: Future.value(<SearchResult>[]),
      );

  @override
  Future<bool> checkHealth() =>
      super.noSuchMethod(
        Invocation.method(#checkHealth, []),
        returnValue: Future.value(true),
      );

  // Helper method to create default response
  ProcessedMemory _createDefaultProcessedMemory(String input) {
    return ProcessedMemory(
      rawText: input,
      summary: 'Mock summary for: $input',
      categories: ['Mock', 'Category'],
      reminder: 'Mock reminder',
      reminders: [],
      timestamp: DateTime.now(),
      similarityScore: 0.0,
      isProcessed: true,
    );
  }
}

/// Mock Voice Service for testing speech recognition workflows
class MockVoiceService extends Mock implements VoiceService {
  bool _isListening = false;
  String _lastWords = '';

  @override
  Future<bool> startListening() => 
      super.noSuchMethod(
        Invocation.method(#startListening, []),
        returnValue: Future.value(true),
      );

  @override
  Future<String> stopListening() =>
      super.noSuchMethod(
        Invocation.method(#stopListening, []),
        returnValue: Future.value(''),
      );

  @override
  String getLastWords() =>
      super.noSuchMethod(
        Invocation.method(#getLastWords, []),
        returnValue: _lastWords,
      );

  @override
  bool get isListening => 
      super.noSuchMethod(
        Invocation.getter(#isListening),
        returnValue: _isListening,
      );

  @override
  void dispose() =>
      super.noSuchMethod(Invocation.method(#dispose, []));

  // Helper methods for test setup
  void setMockListeningState(bool listening) {
    _isListening = listening;
  }

  void setMockLastWords(String words) {
    _lastWords = words;
  }
}

/// Mock Storage Service for testing database operations
class MockStorageService extends Mock implements StorageService {
  final List<ProcessedMemory> _mockMemories = [];
  int _nextId = 1;

  @override
  Future<int> insertMemory(ProcessedMemory memory) =>
      super.noSuchMethod(
        Invocation.method(#insertMemory, [memory]),
        returnValue: Future.value(_nextId++),
      );

  @override
  Future<List<ProcessedMemory>> getAllMemories() =>
      super.noSuchMethod(
        Invocation.method(#getAllMemories, []),
        returnValue: Future.value(List.from(_mockMemories)),
      );

  @override
  Future<List<ProcessedMemory>> searchMemories(String query) =>
      super.noSuchMethod(
        Invocation.method(#searchMemories, [query]),
        returnValue: Future.value(<ProcessedMemory>[]),
      );

  @override
  Future<bool> updateMemory(ProcessedMemory memory) =>
      super.noSuchMethod(
        Invocation.method(#updateMemory, [memory]),
        returnValue: Future.value(true),
      );

  @override
  Future<bool> deleteMemory(int id) =>
      super.noSuchMethod(
        Invocation.method(#deleteMemory, [id]),
        returnValue: Future.value(true),
      );

  @override
  Future<List<ProcessedMemory>> getMemoriesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) =>
      super.noSuchMethod(
        Invocation.method(#getMemoriesByDateRange, [startDate, endDate]),
        returnValue: Future.value(<ProcessedMemory>[]),
      );

  @override
  Future<List<ProcessedMemory>> getMemoriesByCategories(
    List<String> categories,
  ) =>
      super.noSuchMethod(
        Invocation.method(#getMemoriesByCategories, [categories]),
        returnValue: Future.value(<ProcessedMemory>[]),
      );

  @override
  Future<List<ProcessedMemory>> exportAllMemories() =>
      super.noSuchMethod(
        Invocation.method(#exportAllMemories, []),
        returnValue: Future.value(List.from(_mockMemories)),
      );

  @override
  Future<bool> importMemories(List<ProcessedMemory> memories) =>
      super.noSuchMethod(
        Invocation.method(#importMemories, [memories]),
        returnValue: Future.value(true),
      );

  // Helper methods for test setup
  void addMockMemory(ProcessedMemory memory) {
    _mockMemories.add(memory.copyWith(id: _nextId++));
  }

  void clearMockMemories() {
    _mockMemories.clear();
    _nextId = 1;
  }

  List<ProcessedMemory> getMockMemories() {
    return List.from(_mockMemories);
  }
}

/// Mock Database Helper for low-level database testing
class MockDatabaseHelper extends Mock implements DatabaseHelper {
  final Map<int, Map<String, dynamic>> _mockData = {};
  int _nextId = 1;

  @override
  Future<int> insertMemory(Map<String, dynamic> memory) =>
      super.noSuchMethod(
        Invocation.method(#insertMemory, [memory]),
        returnValue: Future.value(_nextId++),
      );

  @override
  Future<List<Map<String, dynamic>>> getAllMemories() =>
      super.noSuchMethod(
        Invocation.method(#getAllMemories, []),
        returnValue: Future.value(_mockData.values.toList()),
      );

  @override
  Future<List<Map<String, dynamic>>> searchMemories(String query) =>
      super.noSuchMethod(
        Invocation.method(#searchMemories, [query]),
        returnValue: Future.value(<Map<String, dynamic>>[]),
      );

  @override
  Future<int> updateMemory(int id, Map<String, dynamic> memory) =>
      super.noSuchMethod(
        Invocation.method(#updateMemory, [id, memory]),
        returnValue: Future.value(1),
      );

  @override
  Future<int> deleteMemory(int id) =>
      super.noSuchMethod(
        Invocation.method(#deleteMemory, [id]),
        returnValue: Future.value(1),
      );

  @override
  Future<void> close() =>
      super.noSuchMethod(Invocation.method(#close, []));

  // Helper methods for test setup
  void setMockData(Map<int, Map<String, dynamic>> data) {
    _mockData.clear();
    _mockData.addAll(data);
  }

  void addMockMemory(Map<String, dynamic> memory) {
    final id = _nextId++;
    _mockData[id] = {...memory, 'id': id};
  }

  void clearMockData() {
    _mockData.clear();
    _nextId = 1;
  }
}

/// Mock Network Controller for testing connectivity scenarios
class MockNetworkController extends Mock {
  bool _isConnected = true;
  bool _isWifi = true;

  bool get isConnected => _isConnected;
  bool get isWifi => _isWifi;

  void setConnected(bool connected) {
    _isConnected = connected;
  }

  void setWifi(bool wifi) {
    _isWifi = wifi;
  }

  // Simulate network state changes
  void simulateNetworkLoss() {
    _isConnected = false;
  }

  void simulateNetworkRestoration() {
    _isConnected = true;
  }

  void simulateWifiToMobile() {
    _isWifi = false;
  }

  void simulateMobileToWifi() {
    _isWifi = true;
  }
}

/// Mock Sync Service for testing offline/online synchronization
class MockSyncService extends Mock {
  final List<ProcessedMemory> _pendingSync = [];
  bool _isSyncing = false;

  bool get isSyncing => _isSyncing;
  int get pendingSyncCount => _pendingSync.length;

  Future<void> queueForSync(ProcessedMemory memory) async {
    _pendingSync.add(memory);
  }

  Future<bool> syncPendingMemories() async {
    _isSyncing = true;
    try {
      // Simulate sync delay
      await Future.delayed(Duration(milliseconds: 100));
      _pendingSync.clear();
      return true;
    } finally {
      _isSyncing = false;
    }
  }

  void clearPendingSync() {
    _pendingSync.clear();
  }

  List<ProcessedMemory> getPendingMemories() {
    return List.from(_pendingSync);
  }
}

/// Factory class for creating configured mock services
class MockServiceFactory {
  /// Create a mock API service with realistic responses
  static MockApiService createRealisticApiService() {
    final mockApi = MockApiService();
    
    // Default successful responses
    when(mockApi.processInput(any)).thenAnswer((invocation) async {
      final input = invocation.positionalArguments[0] as String;
      return ProcessedMemory(
        rawText: input,
        summary: _generateSummary(input),
        categories: _generateCategories(input),
        reminder: _generateReminder(input),
        reminders: _generateReminders(input),
        timestamp: DateTime.now(),
        similarityScore: 0.0,
        isProcessed: true,
      );
    });

    when(mockApi.searchMemories(any)).thenAnswer((invocation) async {
      final query = invocation.positionalArguments[0] as String;
      return _generateSearchResults(query);
    });

    when(mockApi.checkHealth()).thenAnswer((_) async => true);

    return mockApi;
  }

  /// Create a mock voice service with realistic behavior
  static MockVoiceService createRealisticVoiceService() {
    final mockVoice = MockVoiceService();
    
    when(mockVoice.startListening()).thenAnswer((_) async {
      mockVoice.setMockListeningState(true);
      return true;
    });

    when(mockVoice.stopListening()).thenAnswer((_) async {
      mockVoice.setMockListeningState(false);
      return mockVoice.getLastWords();
    });

    return mockVoice;
  }

  // Helper methods for generating realistic mock data
  static String _generateSummary(String input) {
    if (input.toLowerCase().contains('meeting')) {
      return 'Meeting discussion and outcomes';
    } else if (input.toLowerCase().contains('learn')) {
      return 'Learning experience and insights';
    } else if (input.toLowerCase().contains('cooking')) {
      return 'Cooking activity and results';
    } else {
      return 'Personal experience and reflection';
    }
  }

  static List<String> _generateCategories(String input) {
    final categories = <String>[];
    final lowerInput = input.toLowerCase();

    if (lowerInput.contains('work') || lowerInput.contains('meeting')) {
      categories.addAll(['Work', 'Professional']);
    }
    if (lowerInput.contains('learn') || lowerInput.contains('study')) {
      categories.addAll(['Learning', 'Education']);
    }
    if (lowerInput.contains('family') || lowerInput.contains('home')) {
      categories.addAll(['Family', 'Personal']);
    }
    if (lowerInput.contains('cooking') || lowerInput.contains('recipe')) {
      categories.addAll(['Cooking', 'Food']);
    }
    if (lowerInput.contains('travel') || lowerInput.contains('trip')) {
      categories.addAll(['Travel', 'Adventure']);
    }

    return categories.isEmpty ? ['General'] : categories;
  }

  static String _generateReminder(String input) {
    final lowerInput = input.toLowerCase();
    
    if (lowerInput.contains('meeting')) {
      return 'Follow up on meeting outcomes';
    } else if (lowerInput.contains('learn')) {
      return 'Review and practice what was learned';
    } else if (lowerInput.contains('recipe') || lowerInput.contains('cooking')) {
      return 'Try this recipe again';
    } else {
      return 'Reflect on this experience';
    }
  }

  static List<Reminder> _generateReminders(String input) {
    final reminders = <Reminder>[];
    final lowerInput = input.toLowerCase();

    if (lowerInput.contains('meeting')) {
      reminders.add(Reminder(
        title: 'Meeting follow-up',
        description: 'Review action items from the meeting',
        dueDate: DateTime.now().add(Duration(days: 3)),
        isCompleted: false,
      ));
    }

    if (lowerInput.contains('learn') || lowerInput.contains('study')) {
      reminders.add(Reminder(
        title: 'Practice new knowledge',
        description: 'Apply what was learned in practice',
        dueDate: DateTime.now().add(Duration(days: 7)),
        isCompleted: false,
      ));
    }

    return reminders;
  }

  static List<SearchResult> _generateSearchResults(String query) {
    // Generate mock search results based on query
    final results = <SearchResult>[];
    final queryWords = query.toLowerCase().split(' ');

    // Simulate finding relevant memories
    for (int i = 0; i < 3; i++) {
      final mockMemory = ProcessedMemory(
        id: i + 1,
        rawText: 'Mock memory containing $query',
        summary: 'Mock summary for search result $i',
        categories: ['Search', 'Mock'],
        reminder: 'Mock reminder',
        reminders: [],
        timestamp: DateTime.now().subtract(Duration(days: i)),
        similarityScore: 0.9 - (i * 0.1),
        isProcessed: true,
      );

      results.add(SearchResult(
        memory: mockMemory,
        similarityScore: 0.9 - (i * 0.1),
        matchedTerms: queryWords,
      ));
    }

    return results;
  }
}