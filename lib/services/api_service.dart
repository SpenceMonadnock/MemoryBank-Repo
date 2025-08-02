import 'dart:convert';
import 'package:http/http.dart' as http;

// TODO: Add http dependency to pubspec.yaml:
// dependencies:
//   http: ^1.1.0

// TODO: Update BASE_URL to your actual backend URL
const String BASE_URL = 'http://localhost:5000';  // Change for production

class ProcessedMemory {
  final String rawText;
  final String summary;
  final List<String> categories;
  final String reminder;

  ProcessedMemory({
    required this.rawText,
    required this.summary,
    required this.categories,
    required this.reminder,
  });

  factory ProcessedMemory.fromJson(Map<String, dynamic> json) {
    return ProcessedMemory(
      rawText: json['raw_text'] ?? '',
      summary: json['summary'] ?? '',
      categories: List<String>.from(json['categories'] ?? []),
      reminder: json['reminder'] ?? '',
    );
  }
}

class SearchResult {
  final int id;
  final String rawText;
  final String summary;
  final String timestamp;
  final double similarityScore;

  SearchResult({
    required this.id,
    required this.rawText,
    required this.summary,
    required this.timestamp,
    required this.similarityScore,
  });

  factory SearchResult.fromJson(Map<String, dynamic> json) {
    return SearchResult(
      id: json['id'],
      rawText: json['raw_text'],
      summary: json['summary'],
      timestamp: json['timestamp'],
      similarityScore: json['similarity_score']?.toDouble() ?? 0.0,
    );
  }
}

class ApiService {
  static Future<ProcessedMemory> processInput(String text) async {
    try {
      final response = await http.post(
        Uri.parse('$BASE_URL/process_input'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'text': text,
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
  }

  static Future<List<SearchResult>> searchMemories(String query) async {
    try {
      final response = await http.post(
        Uri.parse('$BASE_URL/search'),
        headers: {
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'query': query,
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
  }

  static Future<bool> checkHealth() async {
    try {
      final response = await http.get(Uri.parse('$BASE_URL/health'));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }
}