import 'package:memory_bank/models/memory_model.dart';

/// Factory class for generating test ProcessedMemory objects
/// with realistic and varied data for comprehensive testing
class TestMemoryFactory {
  static const List<String> _sampleTexts = [
    'Today I learned about quantum computing and its potential applications',
    'Had a great meeting with the team about the new project roadmap',
    'Discovered a new recipe for homemade pasta that the family loved',
    'Attended a workshop on sustainable living and renewable energy',
    'Finished reading an interesting book about behavioral psychology',
    'Went for a hiking trip in the mountains and saw amazing wildlife',
    'Completed my first marathon after months of training',
    'Started learning Spanish through an online language course',
    'Visited the local art museum and saw an incredible photography exhibition',
    'Had an inspiring conversation with my mentor about career goals',
  ];

  static const List<String> _sampleSummaries = [
    'Learning experience about advanced technology',
    'Professional development and team collaboration',
    'Cooking achievement and family bonding',
    'Educational workshop on environmental topics',
    'Personal enrichment through reading',
    'Outdoor adventure and nature observation',
    'Athletic accomplishment and personal growth',
    'Language learning journey beginning',
    'Cultural experience and artistic appreciation',
    'Career guidance and mentorship moment',
  ];

  static const List<List<String>> _sampleCategories = [
    ['Technology', 'Learning'],
    ['Work', 'Team', 'Planning'],
    ['Cooking', 'Family', 'Achievement'],
    ['Education', 'Environment', 'Sustainability'],
    ['Books', 'Psychology', 'Personal Development'],
    ['Travel', 'Nature', 'Adventure'],
    ['Fitness', 'Sports', 'Achievement'],
    ['Languages', 'Education', 'Personal Growth'],
    ['Art', 'Culture', 'Museums'],
    ['Career', 'Mentorship', 'Professional'],
  ];

  static const List<String> _sampleReminders = [
    'Review quantum computing concepts next week',
    'Follow up on project milestones with team',
    'Try making the pasta recipe again this weekend',
    'Research local sustainability initiatives',
    'Find more books by the same author',
    'Plan another hiking trip for next month',
    'Sign up for the next marathon event',
    'Practice Spanish vocabulary daily',
    'Look up upcoming art exhibitions',
    'Schedule next mentorship session',
  ];

  /// Creates a single test ProcessedMemory with optional customization
  static ProcessedMemory createTestMemory({
    int? id,
    String? text,
    String? summary,
    List<String>? categories,
    String? reminder,
    List<Reminder>? reminders,
    DateTime? timestamp,
    double? similarityScore,
    bool? isProcessed,
    int? index,
  }) {
    final dataIndex = index ?? 0;
    final actualIndex = dataIndex % _sampleTexts.length;

    return ProcessedMemory(
      id: id,
      rawText: text ?? _sampleTexts[actualIndex],
      summary: summary ?? _sampleSummaries[actualIndex],
      categories: categories ?? List<String>.from(_sampleCategories[actualIndex]),
      reminder: reminder ?? _sampleReminders[actualIndex],
      reminders: reminders ?? _createTestReminders(actualIndex),
      timestamp: timestamp ?? DateTime.now().subtract(Duration(days: dataIndex)),
      similarityScore: similarityScore ?? (0.8 + (dataIndex * 0.02) % 0.2),
      isProcessed: isProcessed ?? true,
    );
  }

  /// Creates a list of test ProcessedMemory objects
  static List<ProcessedMemory> createTestMemories(
    int count, {
    int startIndex = 0,
    bool withIds = false,
  }) {
    return List.generate(count, (index) {
      final actualIndex = startIndex + index;
      return createTestMemory(
        id: withIds ? actualIndex + 1 : null,
        index: actualIndex,
        timestamp: DateTime.now().subtract(Duration(
          days: actualIndex,
          hours: (actualIndex * 3) % 24,
          minutes: (actualIndex * 15) % 60,
        )),
      );
    });
  }

  /// Creates a memory with specific characteristics for testing edge cases
  static ProcessedMemory createEdgeCaseMemory({
    EdgeCaseType type = EdgeCaseType.normal,
  }) {
    switch (type) {
      case EdgeCaseType.veryLong:
        return ProcessedMemory(
          rawText: 'A' * 10000, // Very long text
          summary: 'S' * 1000, // Very long summary
          categories: List.generate(50, (i) => 'Category$i'), // Many categories
          reminder: 'R' * 500, // Long reminder
          reminders: List.generate(20, (i) => Reminder(
            title: 'Reminder $i',
            description: 'Description $i' * 10,
            dueDate: DateTime.now().add(Duration(days: i)),
            isCompleted: false,
          )),
          timestamp: DateTime.now(),
          similarityScore: 1.0,
          isProcessed: true,
        );

      case EdgeCaseType.minimal:
        return ProcessedMemory(
          rawText: 'A', // Minimal text
          summary: 'S', // Minimal summary
          categories: [], // No categories
          reminder: '', // No reminder
          reminders: [], // No reminders
          timestamp: DateTime.now(),
          similarityScore: 0.0,
          isProcessed: false,
        );

      case EdgeCaseType.specialCharacters:
        return ProcessedMemory(
          rawText: 'Special chars: !@#\$%^&*()_+-=[]{}|;:\'",.<>?/~`áéíóúñü中文日本語한국어🎉🚀💡',
          summary: 'Unicode: 数学符号 ∑∏∫√∞ Emoji: 😀😃😄😁',
          categories: ['Special!@#', 'Unicode中文', 'Emoji🎉'],
          reminder: 'Reminder with émojis 🔔 and spëcial chars!',
          reminders: [
            Reminder(
              title: '测试提醒 🔔',
              description: 'Descripción con acentos y émojis 🎯',
              dueDate: DateTime.now(),
              isCompleted: false,
            ),
          ],
          timestamp: DateTime.now(),
          similarityScore: 0.75,
          isProcessed: true,
        );

      case EdgeCaseType.futureDate:
        return ProcessedMemory(
          rawText: 'Memory from the future',
          summary: 'Time travel memory',
          categories: ['Future', 'Time Travel'],
          reminder: 'Remember this in the past',
          reminders: [],
          timestamp: DateTime.now().add(Duration(days: 365)), // Future date
          similarityScore: 0.95,
          isProcessed: true,
        );

      case EdgeCaseType.veryOld:
        return ProcessedMemory(
          rawText: 'Very old memory',
          summary: 'Ancient memory',
          categories: ['Historical', 'Old'],
          reminder: 'From long ago',
          reminders: [],
          timestamp: DateTime(1900, 1, 1), // Very old date
          similarityScore: 0.1,
          isProcessed: true,
        );

      case EdgeCaseType.normal:
      default:
        return createTestMemory();
    }
  }

  /// Creates test memories with specific search patterns
  static List<ProcessedMemory> createSearchTestMemories() {
    return [
      ProcessedMemory(
        rawText: 'I love programming in Python and building web applications',
        summary: 'Programming experience with Python web development',
        categories: ['Programming', 'Python', 'Web Development'],
        reminder: 'Continue Python project',
        reminders: [],
        timestamp: DateTime.now().subtract(Duration(days: 1)),
        similarityScore: 0.9,
        isProcessed: true,
      ),
      ProcessedMemory(
        rawText: 'Learning JavaScript and React for frontend development',
        summary: 'Frontend development learning journey',
        categories: ['Programming', 'JavaScript', 'React', 'Frontend'],
        reminder: 'Practice React components',
        reminders: [],
        timestamp: DateTime.now().subtract(Duration(days: 2)),
        similarityScore: 0.85,
        isProcessed: true,
      ),
      ProcessedMemory(
        rawText: 'Cooking a delicious pasta dinner for the family',
        summary: 'Family cooking experience',
        categories: ['Cooking', 'Family', 'Dinner'],
        reminder: 'Buy pasta ingredients',
        reminders: [],
        timestamp: DateTime.now().subtract(Duration(days: 3)),
        similarityScore: 0.7,
        isProcessed: true,
      ),
      ProcessedMemory(
        rawText: 'Python data analysis project with pandas and matplotlib',
        summary: 'Data analysis work using Python libraries',
        categories: ['Programming', 'Python', 'Data Analysis'],
        reminder: 'Clean up data analysis code',
        reminders: [],
        timestamp: DateTime.now().subtract(Duration(days: 4)),
        similarityScore: 0.95,
        isProcessed: true,
      ),
    ];
  }

  /// Creates test memories for date range testing
  static List<ProcessedMemory> createDateRangeTestMemories() {
    final now = DateTime.now();
    return [
      createTestMemory(
        text: 'Today\'s memory',
        timestamp: now,
      ),
      createTestMemory(
        text: 'Yesterday\'s memory',
        timestamp: now.subtract(Duration(days: 1)),
      ),
      createTestMemory(
        text: 'Last week\'s memory',
        timestamp: now.subtract(Duration(days: 7)),
      ),
      createTestMemory(
        text: 'Last month\'s memory',
        timestamp: now.subtract(Duration(days: 30)),
      ),
      createTestMemory(
        text: 'Last year\'s memory',
        timestamp: now.subtract(Duration(days: 365)),
      ),
    ];
  }

  /// Creates test memories for performance testing
  static List<ProcessedMemory> createPerformanceTestMemories(int count) {
    return List.generate(count, (index) {
      return ProcessedMemory(
        rawText: 'Performance test memory number $index with some additional content to make it realistic',
        summary: 'Performance memory $index summary',
        categories: [
          'Performance',
          'Test',
          'Batch${index ~/ 100}',
          'Category${index % 10}',
        ],
        reminder: 'Performance reminder $index',
        reminders: _createBatchReminders(index),
        timestamp: DateTime.now().subtract(Duration(
          minutes: index,
          seconds: (index * 7) % 60,
        )),
        similarityScore: (index % 100) / 100.0,
        isProcessed: true,
      );
    });
  }

  /// Helper method to create test reminders
  static List<Reminder> _createTestReminders(int index) {
    final reminderCount = (index % 3) + 1; // 1-3 reminders
    return List.generate(reminderCount, (i) {
      return Reminder(
        title: 'Test Reminder ${index}_$i',
        description: 'Description for reminder ${index}_$i',
        dueDate: DateTime.now().add(Duration(days: i + 1)),
        isCompleted: i % 2 == 0, // Alternate completed status
      );
    });
  }

  /// Helper method to create batch reminders for performance testing
  static List<Reminder> _createBatchReminders(int batchIndex) {
    final reminderCount = (batchIndex % 2) + 1; // 1-2 reminders for performance
    return List.generate(reminderCount, (i) {
      return Reminder(
        title: 'Batch Reminder ${batchIndex}_$i',
        description: 'Batch description $batchIndex',
        dueDate: DateTime.now().add(Duration(hours: i + 1)),
        isCompleted: false,
      );
    });
  }

  /// Creates invalid memory for error testing
  static ProcessedMemory createInvalidMemory({
    InvalidType type = InvalidType.emptyText,
  }) {
    switch (type) {
      case InvalidType.emptyText:
        return ProcessedMemory(
          rawText: '',
          summary: 'Valid summary',
          categories: ['Valid'],
          reminder: 'Valid reminder',
          reminders: [],
          timestamp: DateTime.now(),
          similarityScore: 0.5,
          isProcessed: true,
        );

      case InvalidType.nullText:
        // This would require modifying the model to accept null
        // For now, use empty string
        return createInvalidMemory(type: InvalidType.emptyText);

      case InvalidType.invalidSimilarityScore:
        return ProcessedMemory(
          rawText: 'Valid text',
          summary: 'Valid summary',
          categories: ['Valid'],
          reminder: 'Valid reminder',
          reminders: [],
          timestamp: DateTime.now(),
          similarityScore: -1.0, // Invalid: negative score
          isProcessed: true,
        );

      case InvalidType.invalidTimestamp:
        return ProcessedMemory(
          rawText: 'Valid text',
          summary: 'Valid summary',
          categories: ['Valid'],
          reminder: 'Valid reminder',
          reminders: [],
          timestamp: DateTime(1800, 1, 1), // Very old date
          similarityScore: 0.5,
          isProcessed: true,
        );
    }
  }
}

/// Enum for different types of edge case memories
enum EdgeCaseType {
  normal,
  veryLong,
  minimal,
  specialCharacters,
  futureDate,
  veryOld,
}

/// Enum for different types of invalid memories
enum InvalidType {
  emptyText,
  nullText,
  invalidSimilarityScore,
  invalidTimestamp,
}