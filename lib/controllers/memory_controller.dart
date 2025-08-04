import 'package:flutter/material.dart';
import '../models/memory_model.dart';
import '../services/voice_service.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

// TODO: Consider using Provider, Riverpod, or BLoC for state management

// Custom exception classes for better error handling
class NetworkException implements Exception {
  final String message;
  NetworkException(this.message);
  
  @override
  String toString() => 'NetworkException: $message';
}

class RateLimitException implements Exception {
  final String message;
  RateLimitException(this.message);
  
  @override
  String toString() => 'RateLimitException: $message';
}

class ApiException implements Exception {
  final String message;
  ApiException(this.message);
  
  @override
  String toString() => 'ApiException: $message';
}

class MemoryController extends ChangeNotifier {
  final VoiceService _voiceService = VoiceService();
  final StorageService _storageService = StorageService();
  
  // State variables
  bool _isListening = false;
  bool _isProcessing = false;
  bool _isSaving = false;
  bool _isSearching = false;
  bool _isLoading = false;
  ProcessedMemory? _processedMemory;
  List<ProcessedMemory> _allMemories = [];
  List<SearchResult> _searchResults = [];
  String _errorMessage = '';
  bool _lastOperationSuccess = false;
  String _currentInput = ''; // Add current input tracking

  // Getters
  bool get isListening => _isListening;
  bool get isProcessing => _isProcessing;
  bool get isSaving => _isSaving;
  bool get isSearching => _isSearching;
  bool get isLoading => _isListening || _isProcessing || _isSaving || _isSearching || _isLoading;
  ProcessedMemory? get processedMemory => _processedMemory;
  List<ProcessedMemory> get allMemories => List.unmodifiable(_allMemories);
  List<SearchResult> get searchResults => List.unmodifiable(_searchResults);
  String get errorMessage => _errorMessage;
  bool get lastOperationSuccess => _lastOperationSuccess;
  bool get hasMemories => _allMemories.isNotEmpty;
  int get memoryCount => _allMemories.length;
  String get currentInput => _currentInput;

  // Initialize services and load existing memories
  Future<void> initialize() async {
    try {
      await _voiceService.initialize();
      
      // Check if storage is ready
      final isStorageReady = await _storageService.isStorageReady();
      if (!isStorageReady) {
        _setError('Database not available. Please restart the app.');
        return;
      }
      
      // Load existing memories on startup
      await loadAllMemories();
      
    } catch (e) {
      _setError('Failed to initialize app: ${e.toString()}');
    }
  }

  // Load all memories from database
  Future<void> loadAllMemories() async {
    _setLoading(true);
    _clearError();

    try {
      final memories = await _storageService.getAllMemories();
      _allMemories = memories;
      _setLoading(false);
      
      print('Loaded ${memories.length} memories from database');
      
    } catch (e) {
      _setLoading(false);
      _setError('Failed to load memories: ${e.toString()}');
      print('Error loading memories: $e');
    }
  }

  // Save a processed memory to database
  Future<int?> saveMemory(ProcessedMemory memory) async {
    _setSaving(true);
    _clearError();
    _lastOperationSuccess = false;

    try {
      final memoryId = await _storageService.insertMemory(memory);
      
      // Update the memory with the database ID
      final updatedMemory = ProcessedMemory(
        id: memoryId,
        rawText: memory.rawText,
        summary: memory.summary,
        categories: memory.categories,
        reminder: memory.reminder,
        reminders: memory.reminders,
        timestamp: memory.timestamp,
        similarityScore: memory.similarityScore,
        isProcessed: memory.isProcessed,
      );
      
      // Add to local list for immediate UI update
      _allMemories.insert(0, updatedMemory);
      
      _setSaving(false);
      _lastOperationSuccess = true;
      
      print('Memory saved successfully with ID: $memoryId');
      return memoryId;
      
    } catch (e) {
      _setSaving(false);
      _setError('Failed to save memory: ${e.toString()}');
      print('Error saving memory: $e');
      return null;
    }
  }

  // Search memories in database
  Future<List<ProcessedMemory>> searchMemories(String query) async {
    _setSearching(true);
    _clearError();

    try {
      final searchResults = await _storageService.searchMemories(query);
      _searchResults = searchResults.map((memory) => SearchResult(
        memory: memory,
        similarityScore: 1.0, // Default score for local search
        matchedTerms: [],
      )).toList();
      
      _setSearching(false);
      
      print('Found ${searchResults.length} memories matching: "$query"');
      return searchResults;
      
    } catch (e) {
      _setSearching(false);
      _setError('Search failed: ${e.toString()}');
      print('Error searching memories: $e');
      return [];
    }
  }

  // Refresh memory list by reloading from database
  Future<void> refreshMemories() async {
    print('Refreshing memories...');
    await loadAllMemories();
  }

  // Update an existing memory
  Future<bool> updateMemory(int memoryId, ProcessedMemory updatedMemory) async {
    _setSaving(true);
    _clearError();
    _lastOperationSuccess = false;

    try {
      final success = await _storageService.updateMemory(memoryId, updatedMemory);
      
      if (success) {
        // Update local list
        final index = _allMemories.indexWhere((m) => m.id == memoryId);
        if (index != -1) {
          _allMemories[index] = updatedMemory;
        }
        _lastOperationSuccess = true;
        print('Memory updated successfully: $memoryId');
      }
      
      _setSaving(false);
      return success;
      
    } catch (e) {
      _setSaving(false);
      _setError('Failed to update memory: ${e.toString()}');
      print('Error updating memory: $e');
      return false;
    }
  }

  // Delete a memory from database
  Future<bool> deleteMemory(int memoryId) async {
    _setSaving(true);
    _clearError();
    _lastOperationSuccess = false;

    try {
      final success = await _storageService.deleteMemory(memoryId);
      
      if (success) {
        // Remove from local list
        _allMemories.removeWhere((m) => m.id == memoryId);
        _lastOperationSuccess = true;
        print('Memory deleted successfully: $memoryId');
      }
      
      _setSaving(false);
      return success;
      
    } catch (e) {
      _setSaving(false);
      _setError('Failed to delete memory: ${e.toString()}');
      print('Error deleting memory: $e');
      return false;
    }
  }

  // Get memory count from database
  Future<int> getMemoryCount() async {
    try {
      return await _storageService.getMemoryCount();
    } catch (e) {
      _setError('Failed to get memory count: ${e.toString()}');
      return 0;
    }
  }

  // Clear all memories (with confirmation)
  Future<bool> clearAllMemories() async {
    _setLoading(true);
    _clearError();

    try {
      final deletedCount = await _storageService.clearAllMemories();
      _allMemories.clear();
      _setLoading(false);
      
      print('Cleared $deletedCount memories');
      return true;
      
    } catch (e) {
      _setLoading(false);
      _setError('Failed to clear memories: ${e.toString()}');
      return false;
    }
  }

  // Voice input workflow
  Future<String?> startVoiceInput() async {
    if (!_voiceService.isAvailable) {
      _setError('Speech recognition not available');
      return null;
    }

    _setListening(true);
    _clearError();

    try {
      final transcribed = await _voiceService.startListening();
      _setListening(false);
      
      if (transcribed.isNotEmpty) {
        print('Voice transcription: $transcribed');
      }
      
      return transcribed;
    } catch (e) {
      _setListening(false);
      _setError('Voice input failed: ${e.toString()}');
      print('Voice input error: $e');
      return null;
    }
  }

  // AI processing workflow - uses current input
  Future<void> processCurrentInputWithAI() async {
    if (_currentInput.isEmpty) return;
    
    try {
      _isProcessing = true;
      _errorMessage = '';
      notifyListeners();
      
      final result = await ApiService.processInput(_currentInput);
      
      _processedMemory = ProcessedMemory(
        rawText: _currentInput,
        summary: result.summary,
        categories: result.categories,
        reminder: result.reminder,
        reminders: result.reminders,
        timestamp: DateTime.now(),
        similarityScore: 1.0,
        isProcessed: true,
      );
      
    } on NetworkException catch (e) {
      _errorMessage = 'Connection Error: ${e.message}';
    } on RateLimitException catch (e) {
      _errorMessage = 'Rate Limit: ${e.message}';  
    } on ApiException catch (e) {
      _errorMessage = 'API Error: ${e.message}';
    } catch (e) {
      _errorMessage = 'Unexpected error: $e';
    } finally {
      _isProcessing = false;
      notifyListeners();
    }
  }

  // AI processing workflow - with explicit text parameter
  Future<void> processWithAI(String text) async {
    setCurrentInput(text);
    await processCurrentInputWithAI();
  }

  // Search with backend API (for advanced AI search)
  Future<List<SearchResult>> searchWithAI(String query) async {
    _setSearching(true);
    _clearError();

    try {
      final results = await ApiService.searchMemories(query);
      _searchResults = results;
      _setSearching(false);
      
      print('AI search completed for: "$query", found ${results.length} results');
      return results;
      
    } catch (e) {
      _setSearching(false);
      _setError('AI search failed: ${e.toString()}');
      print('AI search error: $e');
      
      // Fallback to local search
      print('Falling back to local search...');
      final localResults = await searchMemories(query);
      return localResults.map((memory) => SearchResult(
        memory: memory,
        similarityScore: 0.8,
        matchedTerms: [],
      )).toList();
    }
  }

  // Save the current processed memory to database
  Future<void> saveCurrentMemory() async {
    if (_processedMemory != null) {
      await saveMemory(_processedMemory!);
    } else {
      _setError('No processed memory to save');
    }
  }

  // Private state management methods
  void _setListening(bool value) {
    _isListening = value;
    notifyListeners();
  }

  void _setSaving(bool value) {
    _isSaving = value;
    notifyListeners();
  }

  void _setSearching(bool value) {
    _isSearching = value;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }

  void _setError(String error) {
    _errorMessage = error;
    _lastOperationSuccess = false;
    print('MemoryController Error: $error');
    notifyListeners();
  }

  void _clearError() {
    _errorMessage = '';
    notifyListeners();
  }

  // Public utility methods
  void clearError() {
    _clearError();
  }

  // Reset success flag after UI has handled it
  void clearSuccessFlag() {
    _lastOperationSuccess = false;
    notifyListeners();
  }

  void clearProcessedMemory() {
    _processedMemory = null;
    notifyListeners();
  }

  void clearSearchResults() {
    _searchResults.clear();
    notifyListeners();
  }

  // Set current input for processing
  void setCurrentInput(String input) {
    _currentInput = input;
    notifyListeners();
  }

  // Get memory by ID
  ProcessedMemory? getMemoryById(int id) {
    try {
      return _allMemories.firstWhere((memory) => memory.id == id);
    } catch (e) {
      return null;
    }
  }

  // Check if a memory exists
  bool hasMemoryWithId(int id) {
    return _allMemories.any((memory) => memory.id == id);
  }

  // Get memories by category
  List<ProcessedMemory> getMemoriesByCategory(String category) {
    return _allMemories.where((memory) => 
      memory.categories.contains(category)
    ).toList();
  }

  // Get recent memories (last N memories)
  List<ProcessedMemory> getRecentMemories(int count) {
    if (_allMemories.length <= count) {
      return List.from(_allMemories);
    }
    return _allMemories.sublist(0, count);
  }

  @override
  void dispose() {
    _voiceService.dispose();
    super.dispose();
  }
}