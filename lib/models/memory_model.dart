class ProcessedMemory {
  final int? id;
  final String rawText;
  final String summary;
  final List<String> categories;
  final String reminder;
  final List<Reminder> reminders;
  final DateTime timestamp;
  final double similarityScore;
  final bool isProcessed;

  ProcessedMemory({
    this.id,
    required this.rawText,
    required this.summary,
    required this.categories,
    required this.reminder,
    this.reminders = const [],
    DateTime? timestamp,
    this.similarityScore = 0.0,
    this.isProcessed = true,
  }) : timestamp = timestamp ?? DateTime.now();

  factory ProcessedMemory.fromJson(Map<String, dynamic> json) {
    return ProcessedMemory(
      id: json['id'],
      rawText: json['raw_text'] ?? '',
      summary: json['summary'] ?? '',
      categories: List<String>.from(json['categories'] ?? []),
      reminder: json['reminder'] ?? '',
      reminders: (json['reminders'] as List<dynamic>?)
          ?.map((r) => Reminder.fromJson(r as Map<String, dynamic>))
          .toList() ?? [],
      timestamp: json['timestamp'] != null 
          ? DateTime.parse(json['timestamp']) 
          : DateTime.now(),
      similarityScore: (json['similarity_score'] as num?)?.toDouble() ?? 0.0,
      isProcessed: json['is_processed'] ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'raw_text': rawText,
      'summary': summary,
      'categories': categories,
      'reminder': reminder,
      'reminders': reminders.map((r) => r.toJson()).toList(),
      'timestamp': timestamp.toIso8601String(),
      'similarity_score': similarityScore,
      'is_processed': isProcessed,
    };
  }

  ProcessedMemory copyWith({
    int? id,
    String? rawText,
    String? summary,
    List<String>? categories,
    String? reminder,
    List<Reminder>? reminders,
    DateTime? timestamp,
    double? similarityScore,
    bool? isProcessed,
  }) {
    return ProcessedMemory(
      id: id ?? this.id,
      rawText: rawText ?? this.rawText,
      summary: summary ?? this.summary,
      categories: categories ?? this.categories,
      reminder: reminder ?? this.reminder,
      reminders: reminders ?? this.reminders,
      timestamp: timestamp ?? this.timestamp,
      similarityScore: similarityScore ?? this.similarityScore,
      isProcessed: isProcessed ?? this.isProcessed,
    );
  }

  @override
  String toString() {
    return 'ProcessedMemory(id: $id, rawText: $rawText, summary: $summary, categories: $categories, reminder: $reminder, timestamp: $timestamp)';
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ProcessedMemory &&
        other.id == id &&
        other.rawText == rawText &&
        other.summary == summary &&
        other.categories.toString() == categories.toString() &&
        other.reminder == reminder &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode {
    return id.hashCode ^
        rawText.hashCode ^
        summary.hashCode ^
        categories.hashCode ^
        reminder.hashCode ^
        timestamp.hashCode;
  }
}

class Reminder {
  final String title;
  final String description;
  final DateTime? dueDate;
  final bool isCompleted;

  Reminder({
    required this.title,
    required this.description,
    this.dueDate,
    this.isCompleted = false,
  });

  factory Reminder.fromJson(Map<String, dynamic> json) {
    return Reminder(
      title: json['title'] ?? '',
      description: json['description'] ?? '',
      dueDate: json['due_date'] != null 
          ? DateTime.parse(json['due_date']) 
          : null,
      isCompleted: json['is_completed'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'description': description,
      'due_date': dueDate?.toIso8601String(),
      'is_completed': isCompleted,
    };
  }
}

class SearchResult {
  final ProcessedMemory memory;
  final double similarityScore;
  final List<String> matchedTerms;

  SearchResult({
    required this.memory,
    required this.similarityScore,
    required this.matchedTerms,
  });

  factory SearchResult.fromJson(Map<String, dynamic> json) {
    return SearchResult(
      memory: ProcessedMemory.fromJson(json['memory']),
      similarityScore: (json['similarity_score'] as num?)?.toDouble() ?? 0.0,
      matchedTerms: List<String>.from(json['matched_terms'] ?? []),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'memory': memory.toJson(),
      'similarity_score': similarityScore,
      'matched_terms': matchedTerms,
    };
  }
}