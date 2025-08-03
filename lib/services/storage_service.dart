import 'dart:convert';
import '../models/memory_model.dart';
import 'database_helper.dart';

class StorageService {
  static final StorageService _instance = StorageService._internal();
  factory StorageService() => _instance;
  StorageService._internal();

  final DatabaseHelper _dbHelper = DatabaseHelper();

  /// Insert a new memory into the database
  /// Returns the ID of the inserted memory
  Future<int> insertMemory(ProcessedMemory memory) async {
    try {
      // Prepare memory data for database insertion
      final memoryMap = {
        DatabaseHelper.columnText: memory.rawText,
        DatabaseHelper.columnTimestamp: memory.timestamp.toIso8601String(),
        DatabaseHelper.columnTags: _formatTagsForStorage(memory.categories),
        'summary': memory.summary,
        'categories_json': jsonEncode(memory.categories),
        'reminders_json': jsonEncode(
          memory.reminders.map((reminder) => reminder.toJson()).toList()
        ),
        'similarity_score': memory.similarityScore,
        'is_processed': memory.isProcessed ? 1 : 0,
      };

      final insertedId = await _dbHelper.insertMemory(memoryMap);
      
      if (insertedId <= 0) {
        throw StorageException('Failed to insert memory: Invalid ID returned');
      }

      print('Memory successfully inserted with ID: $insertedId');
      return insertedId;

    } catch (e) {
      print('Error inserting memory: $e');
      throw StorageException('Failed to insert memory: ${e.toString()}');
    }
  }

  /// Get all memories from the database
  /// Returns a list of ProcessedMemory objects ordered by timestamp (newest first)
  Future<List<ProcessedMemory>> getAllMemories() async {
    try {
      final memoriesData = await _dbHelper.getAllMemories();
      
      if (memoriesData.isEmpty) {
        print('No memories found in database');
        return [];
      }

      final memories = <ProcessedMemory>[];
      
      for (final memoryData in memoriesData) {
        try {
          final memory = _convertDatabaseRowToMemory(memoryData);
          memories.add(memory);
        } catch (e) {
          print('Error converting memory data: $e');
          // Continue processing other memories even if one fails
          continue;
        }
      }

      print('Successfully retrieved ${memories.length} memories');
      return memories;

    } catch (e) {
      print('Error getting all memories: $e');
      throw StorageException('Failed to retrieve memories: ${e.toString()}');
    }
  }

  /// Update an existing memory in the database
  /// Returns true if update was successful, false otherwise
  Future<bool> updateMemory(int memoryId, ProcessedMemory updatedMemory) async {
    try {
      if (memoryId <= 0) {
        throw StorageException('Invalid memory ID provided for update');
      }

      // Check if memory exists
      final existingMemory = await _dbHelper.getMemoryById(memoryId);
      if (existingMemory == null) {
        throw StorageException('Memory with ID $memoryId not found');
      }

      // Prepare updated data
      final updatedMemoryMap = {
        DatabaseHelper.columnText: updatedMemory.rawText,
        DatabaseHelper.columnTimestamp: updatedMemory.timestamp.toIso8601String(),
        DatabaseHelper.columnTags: _formatTagsForStorage(updatedMemory.categories),
        'summary': updatedMemory.summary,
        'categories_json': jsonEncode(updatedMemory.categories),
        'reminders_json': jsonEncode(
          updatedMemory.reminders.map((reminder) => reminder.toJson()).toList()
        ),
        'similarity_score': updatedMemory.similarityScore,
        'is_processed': updatedMemory.isProcessed ? 1 : 0,
      };

      final rowsAffected = await _dbHelper.updateMemory(memoryId, updatedMemoryMap);
      
      final success = rowsAffected > 0;
      if (success) {
        print('Memory with ID $memoryId successfully updated');
      } else {
        print('No rows affected during update of memory ID $memoryId');
      }

      return success;

    } catch (e) {
      print('Error updating memory: $e');
      throw StorageException('Failed to update memory: ${e.toString()}');
    }
  }

  /// Delete a memory from the database
  /// Returns true if deletion was successful, false otherwise
  Future<bool> deleteMemory(int memoryId) async {
    try {
      if (memoryId <= 0) {
        throw StorageException('Invalid memory ID provided for deletion');
      }

      // Check if memory exists before attempting deletion
      final existingMemory = await _dbHelper.getMemoryById(memoryId);
      if (existingMemory == null) {
        print('Memory with ID $memoryId not found for deletion');
        return false;
      }

      final rowsAffected = await _dbHelper.deleteMemory(memoryId);
      
      final success = rowsAffected > 0;
      if (success) {
        print('Memory with ID $memoryId successfully deleted');
      } else {
        print('No rows affected during deletion of memory ID $memoryId');
      }

      return success;

    } catch (e) {
      print('Error deleting memory: $e');
      throw StorageException('Failed to delete memory: ${e.toString()}');
    }
  }

  /// Get a specific memory by its ID
  /// Returns ProcessedMemory object or null if not found
  Future<ProcessedMemory?> getMemoryById(int memoryId) async {
    try {
      if (memoryId <= 0) {
        throw StorageException('Invalid memory ID provided');
      }

      final memoryData = await _dbHelper.getMemoryById(memoryId);
      
      if (memoryData == null) {
        print('Memory with ID $memoryId not found');
        return null;
      }

      final memory = _convertDatabaseRowToMemory(memoryData);
      print('Successfully retrieved memory with ID $memoryId');
      return memory;

    } catch (e) {
      print('Error getting memory by ID: $e');
      throw StorageException('Failed to retrieve memory: ${e.toString()}');
    }
  }

  /// Search memories by text content or tags
  /// Returns a list of ProcessedMemory objects that match the search query
  Future<List<ProcessedMemory>> searchMemories(String searchQuery) async {
    try {
      if (searchQuery.trim().isEmpty) {
        print('Empty search query provided, returning all memories');
        return await getAllMemories();
      }

      final searchResults = await _dbHelper.searchMemories(searchQuery.trim());
      
      if (searchResults.isEmpty) {
        print('No memories found matching query: "$searchQuery"');
        return [];
      }

      final memories = <ProcessedMemory>[];
      
      for (final memoryData in searchResults) {
        try {
          final memory = _convertDatabaseRowToMemory(memoryData);
          memories.add(memory);
        } catch (e) {
          print('Error converting search result: $e');
          continue;
        }
      }

      print('Found ${memories.length} memories matching query: "$searchQuery"');
      return memories;

    } catch (e) {
      print('Error searching memories: $e');
      throw StorageException('Failed to search memories: ${e.toString()}');
    }
  }

  /// Get memories by specific categories/tags
  Future<List<ProcessedMemory>> getMemoriesByCategories(List<String> categories) async {
    try {
      if (categories.isEmpty) {
        return [];
      }

      final memoriesData = await _dbHelper.getMemoriesByTags(categories);
      
      if (memoriesData.isEmpty) {
        print('No memories found with categories: ${categories.join(", ")}');
        return [];
      }

      final memories = <ProcessedMemory>[];
      
      for (final memoryData in memoriesData) {
        try {
          final memory = _convertDatabaseRowToMemory(memoryData);
          memories.add(memory);
        } catch (e) {
          print('Error converting memory data: $e');
          continue;
        }
      }

      print('Found ${memories.length} memories with categories: ${categories.join(", ")}');
      return memories;

    } catch (e) {
      print('Error getting memories by categories: $e');
      throw StorageException('Failed to get memories by categories: ${e.toString()}');
    }
  }

  /// Get memories within a date range
  Future<List<ProcessedMemory>> getMemoriesByDateRange(
    DateTime startDate,
    DateTime endDate,
  ) async {
    try {
      final memoriesData = await _dbHelper.getMemoriesByDateRange(startDate, endDate);
      
      if (memoriesData.isEmpty) {
        print('No memories found between ${startDate.toIso8601String()} and ${endDate.toIso8601String()}');
        return [];
      }

      final memories = <ProcessedMemory>[];
      
      for (final memoryData in memoriesData) {
        try {
          final memory = _convertDatabaseRowToMemory(memoryData);
          memories.add(memory);
        } catch (e) {
          print('Error converting memory data: $e');
          continue;
        }
      }

      print('Found ${memories.length} memories in date range');
      return memories;

    } catch (e) {
      print('Error getting memories by date range: $e');
      throw StorageException('Failed to get memories by date range: ${e.toString()}');
    }
  }

  /// Get total count of memories in database
  /// Returns the number of memories stored
  Future<int> getMemoryCount() async {
    try {
      final stats = await _dbHelper.getDatabaseStats();
      final count = stats['total_memories'] ?? 0;
      print('Total memories in database: $count');
      return count;
    } catch (e) {
      print('Error getting memory count: $e');
      throw StorageException('Failed to get memory count: ${e.toString()}');
    }
  }

  /// Check if the storage service is ready for operations
  /// Returns true if database is accessible, false otherwise
  Future<bool> isStorageReady() async {
    try {
      final isReady = await _dbHelper.isDatabaseReady();
      print('Storage ready status: $isReady');
      return isReady;
    } catch (e) {
      print('Error checking storage readiness: $e');
      return false;
    }
  }

  /// Clear all memories from the database (use with caution)
  /// Returns the number of memories deleted
  Future<int> clearAllMemories() async {
    try {
      final allMemories = await getAllMemories();
      int deletedCount = 0;

      for (final memory in allMemories) {
        if (memory.id != null) {
          final success = await deleteMemory(memory.id!);
          if (success) {
            deletedCount++;
          }
        }
      }

      print('Cleared $deletedCount memories from storage');
      return deletedCount;

    } catch (e) {
      print('Error clearing all memories: $e');
      throw StorageException('Failed to clear all memories: ${e.toString()}');
    }
  }

  /// Get search suggestions based on existing data
  /// Returns suggestions for search queries based on categories, common words, and recent searches
  Future<List<String>> getSearchSuggestions({String? partialQuery}) async {
    try {
      final suggestions = <String>{};
      
      // Get all memories to analyze for suggestions
      final allMemories = await getAllMemories();
      
      if (allMemories.isEmpty) {
        return [];
      }

      // Add category suggestions
      for (final memory in allMemories) {
        suggestions.addAll(memory.categories);
      }

      // Add common words from memory text (if partial query provided)
      if (partialQuery != null && partialQuery.trim().isNotEmpty) {
        final query = partialQuery.toLowerCase().trim();
        
        for (final memory in allMemories) {
          // Check if memory text contains the partial query
          final words = memory.rawText.toLowerCase().split(' ');
          for (final word in words) {
            if (word.contains(query) && word.length > 2) {
              suggestions.add(word);
            }
          }
          
          // Check summary text
          final summaryWords = memory.summary.toLowerCase().split(' ');
          for (final word in summaryWords) {
            if (word.contains(query) && word.length > 2) {
              suggestions.add(word);
            }
          }
        }
      } else {
        // If no partial query, return popular categories and recent terms
        final categoryFrequency = <String, int>{};
        
        for (final memory in allMemories) {
          for (final category in memory.categories) {
            categoryFrequency[category] = (categoryFrequency[category] ?? 0) + 1;
          }
        }
        
        // Sort categories by frequency and take top suggestions
        final sortedCategories = categoryFrequency.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        
        suggestions.addAll(
          sortedCategories.take(10).map((entry) => entry.key)
        );
      }

      // Clean and filter suggestions
      final filteredSuggestions = suggestions
          .where((suggestion) => suggestion.length > 1)
          .where((suggestion) => !suggestion.contains(RegExp(r'[^\w\s]'))) // Remove special chars
          .take(15)
          .toList();

      print('Generated ${filteredSuggestions.length} search suggestions');
      return filteredSuggestions;

    } catch (e) {
      print('Error getting search suggestions: $e');
      throw StorageException('Failed to get search suggestions: ${e.toString()}');
    }
  }

  /// Alias for getMemoriesByDateRange to match the search service layer naming
  Future<List<ProcessedMemory>> searchByDateRange(DateTime startDate, DateTime endDate) async {
    return await getMemoriesByDateRange(startDate, endDate);
  }

  /// Alias for getMemoriesByCategories to match the search service layer naming
  Future<List<ProcessedMemory>> searchByTags(List<String> tags) async {
    return await getMemoriesByCategories(tags);
  }

  /// Advanced search combining multiple criteria
  Future<List<ProcessedMemory>> advancedSearch({
    String? textQuery,
    List<String>? categories,
    DateTime? startDate,
    DateTime? endDate,
    double? minSimilarityScore,
  }) async {
    try {
      List<ProcessedMemory> results = [];

      // Start with all memories or text search results
      if (textQuery != null && textQuery.trim().isNotEmpty) {
        results = await searchMemories(textQuery);
      } else {
        results = await getAllMemories();
      }

      // Filter by categories if provided
      if (categories != null && categories.isNotEmpty) {
        results = results.where((memory) {
          return categories.any((category) => memory.categories.contains(category));
        }).toList();
      }

      // Filter by date range if provided
      if (startDate != null || endDate != null) {
        results = results.where((memory) {
          if (startDate != null && memory.timestamp.isBefore(startDate)) {
            return false;
          }
          if (endDate != null && memory.timestamp.isAfter(endDate)) {
            return false;
          }
          return true;
        }).toList();
      }

      // Filter by similarity score if provided
      if (minSimilarityScore != null) {
        results = results.where((memory) {
          return memory.similarityScore >= minSimilarityScore;
        }).toList();
      }

      print('Advanced search returned ${results.length} results');
      return results;

    } catch (e) {
      print('Error in advanced search: $e');
      throw StorageException('Failed to perform advanced search: ${e.toString()}');
    }
  }

  /// Get recent search terms (this would typically be stored separately)
  /// For now, returns frequently used categories
  Future<List<String>> getRecentSearchTerms({int limit = 10}) async {
    try {
      final allMemories = await getAllMemories();
      final termFrequency = <String, int>{};

      // Count category frequency as proxy for popular search terms
      for (final memory in allMemories) {
        for (final category in memory.categories) {
          termFrequency[category] = (termFrequency[category] ?? 0) + 1;
        }
      }

      // Sort by frequency and return top terms
      final sortedTerms = termFrequency.entries.toList()
        ..sort((a, b) => b.value.compareTo(a.value));

      final recentTerms = sortedTerms
          .take(limit)
          .map((entry) => entry.key)
          .toList();

      print('Retrieved ${recentTerms.length} recent search terms');
      return recentTerms;

    } catch (e) {
      print('Error getting recent search terms: $e');
      throw StorageException('Failed to get recent search terms: ${e.toString()}');
    }
  }

  /// Convert database row data to ProcessedMemory object
  ProcessedMemory _convertDatabaseRowToMemory(Map<String, dynamic> data) {
    try {
      // Parse reminders from JSON
      List<Reminder> reminders = [];
      final remindersJson = data['reminders_json'] as String?;
      if (remindersJson != null && remindersJson.isNotEmpty && remindersJson != 'null') {
        try {
          final remindersList = jsonDecode(remindersJson) as List;
          reminders = remindersList
              .map((r) => Reminder.fromJson(r as Map<String, dynamic>))
              .toList();
        } catch (e) {
          print('Error parsing reminders JSON: $e');
        }
      }

      // Parse categories from JSON
      List<String> categories = [];
      final categoriesJson = data['categories_json'] as String?;
      if (categoriesJson != null && categoriesJson.isNotEmpty && categoriesJson != 'null') {
        try {
          categories = List<String>.from(jsonDecode(categoriesJson));
        } catch (e) {
          print('Error parsing categories JSON: $e');
          // Fallback to parsing from tags column
          final tagsString = data[DatabaseHelper.columnTags] as String?;
          if (tagsString != null && tagsString.isNotEmpty) {
            categories = tagsString.split(',').map((tag) => tag.trim()).toList();
          }
        }
      }

      return ProcessedMemory(
        id: data[DatabaseHelper.columnId] as int?,
        rawText: data[DatabaseHelper.columnText] as String? ?? '',
        summary: data['summary'] as String? ?? '',
        categories: categories,
        reminder: data['reminder'] as String? ?? '',
        reminders: reminders,
        timestamp: DateTime.parse(data[DatabaseHelper.columnTimestamp] as String),
        similarityScore: (data['similarity_score'] as num?)?.toDouble() ?? 0.0,
        isProcessed: (data['is_processed'] as int?) == 1,
      );

    } catch (e) {
      throw StorageException('Failed to convert database row to ProcessedMemory: $e');
    }
  }

  /// Format tags/categories for storage in the tags column
  String _formatTagsForStorage(List<String> categories) {
    return categories.map((category) => category.trim()).join(',');
  }
}

/// Custom exception class for storage-related errors
class StorageException implements Exception {
  final String message;
  final String? details;

  StorageException(this.message, [this.details]);

  @override
  String toString() {
    if (details != null) {
      return 'StorageException: $message\nDetails: $details';
    }
    return 'StorageException: $message';
  }
}

/// Simple result wrapper for operations that might fail
class StorageResult<T> {
  final bool success;
  final T? data;
  final String? error;

  StorageResult.success(this.data) 
      : success = true, 
        error = null;

  StorageResult.failure(this.error) 
      : success = false, 
        data = null;

  bool get isSuccess => success;
  bool get isFailure => !success;
}
