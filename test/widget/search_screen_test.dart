import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'package:provider/provider.dart';

// Import your app files
import 'package:memory_bank/screens/results_screen.dart';
import 'package:memory_bank/screens/memory_detail_screen.dart';
import 'package:memory_bank/controllers/memory_controller.dart';
import 'package:memory_bank/widgets/voice_input_button.dart';
import 'package:memory_bank/widgets/memory_display_card.dart';
import 'package:memory_bank/widgets/loading_indicator.dart';
import 'package:memory_bank/widgets/search_results_list.dart';
import 'package:memory_bank/models/memory_model.dart';

// Import test utilities
import '../utils/test_memory_factory.dart';
import '../utils/widget_test_helper.dart';
import '../mocks/mock_services.dart';

// Generate mocks
@GenerateMocks([
  MemoryController,
])
import 'search_screen_test.mocks.dart';

void main() {
  group('SearchScreen Widget Tests', () {
    late MockMemoryController mockMemoryController;
    late Widget testWidget;

    setUp(() {
      mockMemoryController = MockMemoryController();
      
      // Setup default mock behaviors
      when(mockMemoryController.searchQuery).thenReturn('');
      when(mockMemoryController.searchResults).thenReturn([]);
      when(mockMemoryController.isLoading).thenReturn(false);
      when(mockMemoryController.isListening).thenReturn(false);
      when(mockMemoryController.errorMessage).thenReturn('');
      when(mockMemoryController.hasSearched).thenReturn(false);
      when(mockMemoryController.isSearching).thenReturn(false);
      when(mockMemoryController.searchSuggestions).thenReturn([]);
      when(mockMemoryController.recentSearches).thenReturn([]);
      
      // Create test widget with mock controller
      testWidget = MaterialApp(
        home: ChangeNotifierProvider<MemoryController>(
          create: (_) => mockMemoryController,
          child: const ResultsScreen(),
        ),
        routes: {
          '/memory-detail': (context) => const MemoryDetailScreen(),
          '/home': (context) => const Scaffold(body: Text('Home')),
        },
      );
    });

    group('UI Element Display Tests', () {
      testWidgets('should display search input field', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(TextField), findsOneWidget);
        expect(find.byType(SearchBar), findsOneWidget);
        
        // Verify search field properties
        final searchField = tester.widget<TextField>(find.byType(TextField));
        expect(searchField.decoration?.hintText, contains('Search'));
        expect(searchField.decoration?.prefixIcon, isNotNull);
        expect(searchField.textInputAction, equals(TextInputAction.search));
      });

      testWidgets('should display voice search button', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(VoiceInputButton), findsOneWidget);
        expect(find.byIcon(Icons.mic), findsOneWidget);
        
        // Verify voice button is in search mode
        final voiceButton = tester.widget<VoiceInputButton>(
          find.byType(VoiceInputButton),
        );
        expect(voiceButton.mode, equals(VoiceInputMode.search));
      });

      testWidgets('should display search filters and options', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.filter_list), findsOneWidget);
        expect(find.byIcon(Icons.sort), findsOneWidget);
        
        // Check for category filter chips
        expect(find.text('All Categories'), findsAny);
        
        // Check for date range filter
        expect(find.byIcon(Icons.date_range), findsAny);
      });

      testWidgets('should show recent searches when search field is focused', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.recentSearches).thenReturn([
          'quantum computing',
          'team meeting',
          'cooking recipes',
        ]);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byType(TextField));
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Recent Searches'), findsOneWidget);
        expect(find.text('quantum computing'), findsOneWidget);
        expect(find.text('team meeting'), findsOneWidget);
        expect(find.text('cooking recipes'), findsOneWidget);
        
        // Should have clear recent searches option
        expect(find.byIcon(Icons.clear_all), findsOneWidget);
      });

      testWidgets('should show search suggestions as user types', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchSuggestions).thenReturn([
          'programming projects',
          'programming languages',
          'programming tutorials',
        ]);
        when(mockMemoryController.searchQuery).thenReturn('programm');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.enterText(find.byType(TextField), 'programm');
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('programming projects'), findsOneWidget);
        expect(find.text('programming languages'), findsOneWidget);
        expect(find.text('programming tutorials'), findsOneWidget);
        
        // Should show autocomplete icon
        expect(find.byIcon(Icons.auto_awesome), findsAny);
      });

      testWidgets('should display empty search state initially', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Search your memories'), findsOneWidget);
        expect(find.textContaining('Type or speak to find'), findsOneWidget);
        expect(find.byIcon(Icons.search_outlined), findsOneWidget);
        
        // Should show helpful search tips
        expect(find.textContaining('Try searching for') || find.textContaining('Examples'), findsAny);
      });
    });

    group('Search Input Interaction Tests', () {
      testWidgets('should update search query when typing', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        const searchQuery = 'test search query';
        await tester.enterText(find.byType(TextField), searchQuery);
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.updateSearchQuery(searchQuery)).called(1);
      });

      testWidgets('should trigger search on submit', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchMemories(any))
            .thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        const searchQuery = 'submit search test';
        await tester.enterText(find.byType(TextField), searchQuery);
        await tester.testTextInput.receiveAction(TextInputAction.search);
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.searchMemories(searchQuery)).called(1);
      });

      testWidgets('should trigger search with search button', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchQuery).thenReturn('button search test');
        when(mockMemoryController.searchMemories(any))
            .thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        await tester.enterText(find.byType(TextField), 'button search test');
        await tester.tap(find.byIcon(Icons.search));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.searchMemories('button search test')).called(1);
      });

      testWidgets('should clear search when clear button is pressed', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchQuery).thenReturn('text to clear');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.clear));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.clearSearch()).called(1);
      });

      testWidgets('should handle voice search input', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.startVoiceSearch())
            .thenAnswer((_) async => 'voice search query');
        when(mockMemoryController.searchMemories(any))
            .thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byType(VoiceInputButton));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.startVoiceSearch()).called(1);
      });

      testWidgets('should select search suggestion on tap', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchSuggestions).thenReturn([
          'suggested search term',
        ]);
        when(mockMemoryController.searchMemories(any))
            .thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.enterText(find.byType(TextField), 'sugg');
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('suggested search term'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.searchMemories('suggested search term')).called(1);
      });
    });

    group('Search Results Display Tests', () {
      testWidgets('should show search results', (WidgetTester tester) async {
        // Arrange
        final testResults = [
          SearchResult(
            memory: TestMemoryFactory.createTestMemory(
              text: 'First search result memory',
            ),
            similarityScore: 0.95,
            matchedTerms: ['search', 'result'],
          ),
          SearchResult(
            memory: TestMemoryFactory.createTestMemory(
              text: 'Second search result memory',
            ),
            similarityScore: 0.87,
            matchedTerms: ['search', 'memory'],
          ),
        ];
        
        when(mockMemoryController.searchResults).thenReturn(testResults);
        when(mockMemoryController.hasSearched).thenReturn(true);
        when(mockMemoryController.searchQuery).thenReturn('search');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(SearchResultsListWidget), findsOneWidget);
        expect(find.text('First search result memory'), findsOneWidget);
        expect(find.text('Second search result memory'), findsOneWidget);
        
        // Should show similarity scores
        expect(find.textContaining('95%') || find.textContaining('0.95'), findsOneWidget);
        expect(find.textContaining('87%') || find.textContaining('0.87'), findsOneWidget);
        
        // Should highlight matched terms
        expect(find.byType(RichText), findsAtLeastNWidgets(2));
      });

      testWidgets('should display search result metadata', (WidgetTester tester) async {
        // Arrange
        final testMemory = TestMemoryFactory.createTestMemory(
          text: 'Memory with metadata',
        );
        final testResults = [
          SearchResult(
            memory: testMemory,
            similarityScore: 0.92,
            matchedTerms: ['metadata'],
          ),
        ];
        
        when(mockMemoryController.searchResults).thenReturn(testResults);
        when(mockMemoryController.hasSearched).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        // Should show timestamp
        expect(find.textContaining('ago') || find.textContaining(testMemory.timestamp.day.toString()), findsAny);
        
        // Should show categories
        for (final category in testMemory.categories) {
          expect(find.text(category), findsOneWidget);
        }
        
        // Should show similarity score indicator
        expect(find.byType(LinearProgressIndicator) || find.byIcon(Icons.star), findsAny);
      });

      testWidgets('should group results by relevance', (WidgetTester tester) async {
        // Arrange
        final highRelevanceResults = TestMemoryFactory.createSearchTestMemories()
            .take(2)
            .map((m) => SearchResult(
                  memory: m,
                  similarityScore: 0.9,
                  matchedTerms: ['high'],
                ))
            .toList();
            
        final lowRelevanceResults = TestMemoryFactory.createSearchTestMemories()
            .skip(2)
            .take(2)
            .map((m) => SearchResult(
                  memory: m,
                  similarityScore: 0.5,
                  matchedTerms: ['low'],
                ))
            .toList();
        
        when(mockMemoryController.searchResults)
            .thenReturn([...highRelevanceResults, ...lowRelevanceResults]);
        when(mockMemoryController.hasSearched).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Highly Relevant'), findsOneWidget);
        expect(find.text('Other Results'), findsOneWidget);
      });

      testWidgets('should show search result count', (WidgetTester tester) async {
        // Arrange
        final testResults = TestMemoryFactory.createSearchTestMemories()
            .map((m) => SearchResult(
                  memory: m,
                  similarityScore: 0.8,
                  matchedTerms: ['test'],
                ))
            .toList();
            
        when(mockMemoryController.searchResults).thenReturn(testResults);
        when(mockMemoryController.hasSearched).thenReturn(true);
        when(mockMemoryController.searchQuery).thenReturn('test');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('${testResults.length} results'), findsOneWidget);
        expect(find.textContaining('for "test"'), findsOneWidget);
      });

      testWidgets('should handle very long result lists', (WidgetTester tester) async {
        // Arrange
        final manyResults = List.generate(100, (index) => SearchResult(
              memory: TestMemoryFactory.createTestMemory(
                text: 'Result number $index',
              ),
              similarityScore: 0.8 - (index * 0.001),
              matchedTerms: ['result'],
            ));
            
        when(mockMemoryController.searchResults).thenReturn(manyResults);
        when(mockMemoryController.hasSearched).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(ListView), findsOneWidget);
        expect(find.text('Result number 0'), findsOneWidget);
        
        // Should support scrolling
        await tester.scrollUntilVisible(
          find.text('Result number 50'),
          500.0,
        );
        expect(find.text('Result number 50'), findsOneWidget);
      });
    });

    group('No Results State Tests', () {
      testWidgets('should show no results found state', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchResults).thenReturn([]);
        when(mockMemoryController.hasSearched).thenReturn(true);
        when(mockMemoryController.searchQuery).thenReturn('nonexistent query');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('No memories found'), findsOneWidget);
        expect(find.textContaining('nonexistent query'), findsOneWidget);
        expect(find.byIcon(Icons.search_off), findsOneWidget);
        
        // Should show helpful suggestions
        expect(find.textContaining('Try different keywords'), findsOneWidget);
        expect(find.textContaining('Check spelling'), findsOneWidget);
      });

      testWidgets('should show search suggestions when no results', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchResults).thenReturn([]);
        when(mockMemoryController.hasSearched).thenReturn(true);
        when(mockMemoryController.searchQuery).thenReturn('empty search');
        when(mockMemoryController.getSearchSuggestions()).thenReturn([
          'Try: programming',
          'Try: meetings',
          'Try: recipes',
        ]);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Suggestions'), findsOneWidget);
        expect(find.text('Try: programming'), findsOneWidget);
        expect(find.text('Try: meetings'), findsOneWidget);
        expect(find.text('Try: recipes'), findsOneWidget);
      });

      testWidgets('should offer to create new memory when no results', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchResults).thenReturn([]);
        when(mockMemoryController.hasSearched).thenReturn(true);
        when(mockMemoryController.searchQuery).thenReturn('new topic');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Create New Memory'), findsOneWidget);
        expect(find.textContaining('about "new topic"'), findsOneWidget);
        
        // Test create new memory action
        await tester.tap(find.text('Create New Memory'));
        await tester.pumpAndSettle();
        
        verify(mockMemoryController.createMemoryFromSearch('new topic')).called(1);
      });

      testWidgets('should show recently viewed memories when no results', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchResults).thenReturn([]);
        when(mockMemoryController.hasSearched).thenReturn(true);
        when(mockMemoryController.recentMemories).thenReturn(
          TestMemoryFactory.createTestMemories(3)
        );

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Recent Memories'), findsOneWidget);
        expect(find.byType(MemoryDisplayCard), findsNWidgets(3));
      });
    });

    group('Navigation Tests', () {
      testWidgets('should navigate to memory detail on result tap', (WidgetTester tester) async {
        // Arrange
        final testMemory = TestMemoryFactory.createTestMemory(
          text: 'Tappable memory result',
        );
        final testResults = [
          SearchResult(
            memory: testMemory,
            similarityScore: 0.9,
            matchedTerms: ['tappable'],
          ),
        ];
        
        when(mockMemoryController.searchResults).thenReturn(testResults);
        when(mockMemoryController.hasSearched).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Tappable memory result'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(MemoryDetailScreen), findsOneWidget);
      });

      testWidgets('should pass correct memory data to detail screen', (WidgetTester tester) async {
        // Arrange
        final testMemory = TestMemoryFactory.createTestMemory(
          text: 'Detailed memory content',
        );
        final testResults = [
          SearchResult(
            memory: testMemory,
            similarityScore: 0.85,
            matchedTerms: ['detailed'],
          ),
        ];
        
        when(mockMemoryController.searchResults).thenReturn(testResults);
        when(mockMemoryController.hasSearched).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Detailed memory content'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.setCurrentMemoryForViewing(testMemory)).called(1);
      });

      testWidgets('should navigate back to home on back button', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Home'), findsOneWidget);
      });

      testWidgets('should preserve search state when navigating back', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.searchQuery).thenReturn('preserved search');
        when(mockMemoryController.searchResults).thenReturn([]);
        when(mockMemoryController.hasSearched).thenReturn(true);

        // Navigate away and back
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        // Simulate navigation to detail and back
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        
        // Navigate back to search
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('preserved search'), findsOneWidget);
      });
    });

    group('Loading States Tests', () {
      testWidgets('should show loading indicator during search', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isSearching).thenReturn(true);
        when(mockMemoryController.searchQuery).thenReturn('loading test');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(LoadingIndicator), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.textContaining('Searching') || find.textContaining('Loading'), findsOneWidget);
      });

      testWidgets('should disable search input during loading', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isSearching).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        final searchField = tester.widget<TextField>(find.byType(TextField));
        expect(searchField.enabled, isFalse);
        
        final voiceButton = tester.widget<VoiceInputButton>(find.byType(VoiceInputButton));
        expect(voiceButton.enabled, isFalse);
      });

      testWidgets('should show search progress for slow searches', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isSearching).thenReturn(true);
        when(mockMemoryController.searchProgress).thenReturn(0.7);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        
        final progressIndicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(progressIndicator.value, equals(0.7));
      });

      testWidgets('should show different loading states for different operations', (WidgetTester tester) async {
        // Test voice search loading
        when(mockMemoryController.isListening).thenReturn(true);
        when(mockMemoryController.isSearching).thenReturn(false);

        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        expect(find.textContaining('Listening'), findsAny);
        
        // Test search processing loading
        when(mockMemoryController.isListening).thenReturn(false);
        when(mockMemoryController.isSearching).thenReturn(true);

        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        expect(find.textContaining('Searching'), findsAny);
      });
    });

    group('Filter and Sort Tests', () {
      testWidgets('should open filter dialog when filter button tapped', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.filter_list));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Filter Results'), findsOneWidget);
        expect(find.text('Categories'), findsOneWidget);
        expect(find.text('Date Range'), findsOneWidget);
      });

      testWidgets('should apply category filters', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.filter_list));
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Work'));
        await tester.tap(find.text('Apply'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.applySearchFilters(
          categories: ['Work'],
        )).called(1);
      });

      testWidgets('should open sort dialog when sort button tapped', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.sort));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Sort Results'), findsOneWidget);
        expect(find.text('Relevance'), findsOneWidget);
        expect(find.text('Date'), findsOneWidget);
      });

      testWidgets('should apply sort options', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.sort));
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Date'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.sortSearchResults(SortOption.date)).called(1);
      });

      testWidgets('should show active filters as chips', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.activeFilters).thenReturn({
          'categories': ['Work', 'Personal'],
          'dateRange': 'Last 30 days',
        });

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(Chip), findsNWidgets(3)); // 2 categories + 1 date range
        expect(find.text('Work'), findsOneWidget);
        expect(find.text('Personal'), findsOneWidget);
        expect(find.text('Last 30 days'), findsOneWidget);
      });

      testWidgets('should remove filters when chip is tapped', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.activeFilters).thenReturn({
          'categories': ['Work'],
        });

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.removeFilter('categories', 'Work')).called(1);
      });
    });

    group('Error Handling Tests', () {
      testWidgets('should show error message when search fails', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.errorMessage).thenReturn('Search failed: Network error');
        when(mockMemoryController.hasError).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.textContaining('Search failed'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
      });

      testWidgets('should handle offline search gracefully', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isOffline).thenReturn(true);
        when(mockMemoryController.searchResults).thenReturn([]);
        when(mockMemoryController.hasSearched).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Offline'), findsOneWidget);
        expect(find.textContaining('local search'), findsOneWidget);
        expect(find.byIcon(Icons.wifi_off), findsOneWidget);
      });

      testWidgets('should show retry button for failed searches', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.errorMessage).thenReturn('Search timeout');
        when(mockMemoryController.hasError).thenReturn(true);
        when(mockMemoryController.searchMemories(any))
            .thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.retryLastSearch()).called(1);
      });
    });

    group('Accessibility Tests', () {
      testWidgets('should have proper accessibility labels', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.bySemanticsLabel('Search memories'), findsOneWidget);
        expect(find.bySemanticsLabel('Voice search'), findsOneWidget);
        expect(find.bySemanticsLabel('Filter results'), findsOneWidget);
        expect(find.bySemanticsLabel('Sort results'), findsOneWidget);
      });

      testWidgets('should support keyboard navigation', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Test tab navigation
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        // Assert - Focus should move to next focusable element
        expect(Focus.of(tester.element(find.byType(TextField))).hasFocus, isTrue);
      });

      testWidgets('should announce search results count to screen readers', (WidgetTester tester) async {
        // Arrange
        final testResults = TestMemoryFactory.createSearchTestMemories()
            .take(3)
            .map((m) => SearchResult(
                  memory: m,
                  similarityScore: 0.8,
                  matchedTerms: ['test'],
                ))
            .toList();
            
        when(mockMemoryController.searchResults).thenReturn(testResults);
        when(mockMemoryController.hasSearched).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.bySemanticsLabel('3 search results found'), findsOneWidget);
      });
    });
  });
}

// Helper enums and classes for testing
enum VoiceInputMode { input, search }
enum SortOption { relevance, date, category }

class SearchResultsListWidget extends StatelessWidget {
  const SearchResultsListWidget({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const ListView();
  }
}

class SearchBar extends StatelessWidget {
  const SearchBar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const TextField();
  }
}