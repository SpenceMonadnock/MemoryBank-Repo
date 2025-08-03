import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/memory_model.dart';

// TODO: Add http dependency to pubspec.yaml:
// dependencies:
//   http: ^1.1.0

// TODO: Update BASE_URL to your actual backend URL
const String BASE_URL = 'http://localhost:5000';  // Change for production

class ApiService {
  /// Process user input with AI and return enhanced memory
  static Future<ProcessedMemory> processInput(String text) async {
    // TODO: Uncomment when backend is running
    /*
    try {
      final response = await http.post(
        Uri.parse('$BASE_URL/process_input'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'text': text,
          'timestamp': DateTime.now().toIso8601String(),
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return ProcessedMemory.fromJson(data);
      } else {
        throw Exception('Failed to process input: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error connecting to backend: $e');
    }
    */
    
    // Temporary mock response for testing - matches your model structure
    await Future.delayed(const Duration(seconds: 2)); // Simulate network delay
    
    // Create realistic mock reminders
    final mockReminders = <Reminder>[];
    if (text.toLowerCase().contains('meeting')) {
      mockReminders.add(Reminder(
        title: 'Follow up on meeting action items',
        description: 'Follow up on meeting action items',
        dueDate: DateTime.now().add(const Duration(days: 1)),
      ));
    }
    if (text.toLowerCase().contains('busy') || text.toLowerCase().contains('overwhelmed')) {
      mockReminders.add(Reminder(
        title: 'Schedule some downtime',
        description: 'Schedule some downtime',
        dueDate: DateTime.now().add(const Duration(hours: 4)),
      ));
    }
    
    // Generate categories based on content
    final categories = <String>[];
    if (text.toLowerCase().contains('work') || text.toLowerCase().contains('meeting')) {
      categories.addAll(['work', 'professional']);
    }
    if (text.toLowerCase().contains('idea') || text.toLowerCase().contains('think')) {
      categories.addAll(['ideas', 'brainstorming']);
    }
    if (text.toLowerCase().contains('personal') || text.toLowerCase().contains('family')) {
      categories.addAll(['personal', 'life']);
    }
    if (text.toLowerCase().contains('busy') || text.toLowerCase().contains('overwhelmed')) {
      categories.addAll(['stress', 'productivity']);
    }
    if (categories.isEmpty) {
      categories.add('general');
    }
    
    // Generate AI summary
    String summary;
    if (text.length > 100) {
      summary = "Key insight: ${text.substring(0, 80)}... The main themes appear to be ${categories.take(2).join(' and ')}.";
    } else {
      summary = "Quick note about ${categories.first}. ${text.split(' ').take(10).join(' ')}${text.split(' ').length > 10 ? '...' : ''}";
    }
    
    return ProcessedMemory(
      // id will be set by StorageService when saved
      rawText: text,
      summary: summary,
      categories: categories,
      reminder: mockReminders.isNotEmpty ? mockReminders.first.title : '',
      reminders: mockReminders,
      timestamp: DateTime.now(),
      similarityScore: 1.0, // Full score for new memories
      isProcessed: true,
    );
  }

  /// Advanced AI search for memories (fallback for complex queries)
  static Future<List<SearchResult>> searchMemoriesWithAI(String query) async {
    // TODO: Uncomment when backend is running
    /*
    try {
      final response = await http.post(
        Uri.parse('$BASE_URL/search'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'query': query,
          'limit': 10,
          'include_similarity': true,
        }),
      );

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> results = data['results'] ?? [];
        
        return results
            .map((result) => SearchResult.fromJson(result))
            .toList();
      } else {
        throw Exception('Failed to search memories: ${response.statusCode}');
      }
    } catch (e) {
      throw Exception('Error searching memories: $e');
    }
    */
    
    // Temporary mock response for testing
    await Future.delayed(const Duration(seconds: 1)); // Simulate network delay
    
    // Return mock search results that match the query
    final mockResults = <SearchResult>[];
    
    if (query.toLowerCase().contains('meeting')) {
      mockResults.add(SearchResult(
        memory: ProcessedMemory(
          id: 1,
          rawText: "Had a productive meeting with the team today about Q4 planning",
          summary: "Team meeting focused on Q4 strategic planning and resource allocation",
          categories: ["work", "meetings", "planning"],
          reminder: "Follow up on Q4 budget allocation",
          reminders: [
            Reminder(
              title: "Follow up on Q4 budget allocation",
              description: "Follow up on Q4 budget allocation",
              dueDate: DateTime.now().add(const Duration(days: 1)),
            ),
          ],
          timestamp: DateTime.now().subtract(const Duration(days: 2)),
          similarityScore: 0.95,
          isProcessed: true,
        ),
        similarityScore: 0.95,
        matchedTerms: ['meeting', 'team'],
      ));
    }
    
    if (query.toLowerCase().contains('idea')) {
      mockResults.add(SearchResult(
        memory: ProcessedMemory(
          id: 2,
          rawText: "Great idea for improving the user onboarding process",
          summary: "Innovative approach to streamline user onboarding experience",
          categories: ["ideas", "product", "improvement"],
          reminder: "",
          reminders: [],
          timestamp: DateTime.now().subtract(const Duration(days: 5)),
          similarityScore: 0.88,
          isProcessed: true,
        ),
        similarityScore: 0.88,
        matchedTerms: ['idea'],
      ));
    }
    
    // If no specific matches, return a generic result
    if (mockResults.isEmpty) {
      mockResults.add(SearchResult(
        memory: ProcessedMemory(
          id: 3,
          rawText: "This is a sample memory that might relate to your search for '$query'",
          summary: "AI-generated response for query: $query",
          categories: ["general", "ai-generated"],
          reminder: "",
          reminders: [],
          timestamp: DateTime.now().subtract(const Duration(days: 1)),
          similarityScore: 0.65,
          isProcessed: true,
        ),
        similarityScore: 0.65,
        matchedTerms: [query],
      ));
    }
    
    return mockResults;
  }

  /// Legacy method for backward compatibility
  /// Note: This is used by MemoryController.searchWithAI() for backend fallback
  static Future<List<SearchResult>> searchMemories(String query) async {
    return await searchMemoriesWithAI(query);
  }

  /// Check if backend is healthy and available
  static Future<bool> checkHealth() async {
    try {
      final response = await http.get(
        Uri.parse('$BASE_URL/health'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 5));
      
      return response.statusCode == 200;
    } catch (e) {
      print('Backend health check failed: $e');
      return false;
    }
  }

  /// Get backend status and capabilities
  static Future<Map<String, dynamic>> getStatus() async {
    try {
      final response = await http.get(
        Uri.parse('$BASE_URL/status'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to get status: ${response.statusCode}');
      }
    } catch (e) {
      print('Backend status check failed: $e');
      return {
        'status': 'offline',
        'error': e.toString(),
        'capabilities': <String>[],
      };
    }
  }

  /// Post/save a memory to the backend
  static Future<Map<String, dynamic>> postMemory(ProcessedMemory memory) async {
    try {
      final response = await _makeRequestWithRetry(() async {
        return await http.post(
          Uri.parse('$BASE_URL/memories'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(memory.toJson()),
        );
      });

      if (response.statusCode == 201 || response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return {
          'success': true,
          'id': data['id'],
          'message': 'Memory saved successfully',
        };
      } else {
        throw Exception('Failed to post memory: ${response.statusCode}');
      }
    } catch (e) {
      print('Post memory failed: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Get search results from backend AI
  static Future<List<SearchResult>> getSearchResults(String query) async {
    try {
      final response = await _makeRequestWithRetry(() async {
        return await http.post(
          Uri.parse('$BASE_URL/search'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'query': query,
            'limit': 20,
            'include_similarity': true,
            'min_score': 0.3,
          }),
        );
      });

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final List<dynamic> results = data['results'] ?? [];
        
        return results
            .map((result) => SearchResult.fromJson(result as Map<String, dynamic>))
            .toList();
      } else {
        throw Exception('Failed to get search results: ${response.statusCode}');
      }
    } catch (e) {
      print('Get search results failed: $e');
      // Return mock data as fallback
      return await searchMemoriesWithAI(query);
    }
  }

  /// Sync multiple memories to backend
  static Future<Map<String, dynamic>> syncMemories(List<ProcessedMemory> memories) async {
    try {
      final memoriesJson = memories.map((memory) => memory.toJson()).toList();
      
      final response = await _makeRequestWithRetry(() async {
        return await http.post(
          Uri.parse('$BASE_URL/sync_memories'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'memories': memoriesJson,
            'sync_timestamp': DateTime.now().toIso8601String(),
          }),
        );
      });

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        return {
          'success': true,
          'synced_count': data['synced_count'] ?? memories.length,
          'failed_count': data['failed_count'] ?? 0,
          'sync_id': data['sync_id'],
        };
      } else {
        throw Exception('Failed to sync memories: ${response.statusCode}');
      }
    } catch (e) {
      print('Sync memories failed: $e');
      return {
        'success': false,
        'error': e.toString(),
        'synced_count': 0,
        'failed_count': memories.length,
      };
    }
  }

  /// Get a specific memory by ID from backend
  static Future<ProcessedMemory?> getMemoryById(String id) async {
    try {
      final response = await _makeRequestWithRetry(() async {
        return await http.get(
          Uri.parse('$BASE_URL/memories/$id'),
          headers: {'Content-Type': 'application/json'},
        );
      });

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        return ProcessedMemory.fromJson(data);
      } else if (response.statusCode == 404) {
        return null; // Memory not found
      } else {
        throw Exception('Failed to get memory: ${response.statusCode}');
      }
    } catch (e) {
      print('Get memory by ID failed: $e');
      return null;
    }
  }

  /// Retry logic for HTTP requests
  static Future<http.Response> _makeRequestWithRetry(
    Future<http.Response> Function() request, {
    int maxRetries = 3,
    Duration delay = const Duration(seconds: 1),
  }) async {
    int retryCount = 0;
    
    while (retryCount < maxRetries) {
      try {
        final response = await request().timeout(const Duration(seconds: 10));
        
        // If successful or client error (4xx), don't retry
        if (response.statusCode < 500) {
          return response;
        }
        
        // Server error (5xx), retry
        throw Exception('Server error: ${response.statusCode}');
        
      } catch (e) {
        retryCount++;
        
        if (retryCount >= maxRetries) {
          rethrow; // Final attempt failed
        }
        
        print('Request failed (attempt $retryCount/$maxRetries): $e');
        print('Retrying in ${delay.inSeconds} seconds...');
        
        await Future.delayed(delay);
        
        // Exponential backoff
        delay = Duration(milliseconds: (delay.inMilliseconds * 1.5).round());
      }
    }
    
    throw Exception('All retry attempts failed');
  }

  /// Batch operations for efficient syncing
  static Future<Map<String, dynamic>> batchOperation({
    List<ProcessedMemory>? memoriesToPost,
    List<String>? memoryIdsToGet,
    List<String>? searchQueries,
  }) async {
    try {
      final batchRequest = <String, dynamic>{};
      
      if (memoriesToPost != null && memoriesToPost.isNotEmpty) {
        batchRequest['post_memories'] = memoriesToPost.map((m) => m.toJson()).toList();
      }
      
      if (memoryIdsToGet != null && memoryIdsToGet.isNotEmpty) {
        batchRequest['get_memory_ids'] = memoryIdsToGet;
      }
      
      if (searchQueries != null && searchQueries.isNotEmpty) {
        batchRequest['search_queries'] = searchQueries;
      }
      
      final response = await _makeRequestWithRetry(() async {
        return await http.post(
          Uri.parse('$BASE_URL/batch'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode(batchRequest),
        );
      });

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Batch operation failed: ${response.statusCode}');
      }
    } catch (e) {
      print('Batch operation failed: $e');
      return {
        'success': false,
        'error': e.toString(),
      };
    }
  }

  /// Get AI-powered insights about user's memories
  static Future<Map<String, dynamic>> getInsights() async {
    try {
      final response = await http.get(
        Uri.parse('$BASE_URL/insights'),
        headers: {'Content-Type': 'application/json'},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return jsonDecode(response.body) as Map<String, dynamic>;
      } else {
        throw Exception('Failed to get insights: ${response.statusCode}');
      }
    } catch (e) {
      print('Insights request failed: $e');
      return {
        'patterns': <String>[],
        'suggestions': <String>[],
        'trends': <String>[],
      };
    }
  }
}