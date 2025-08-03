import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'package:provider/provider.dart';

// Import your app files
import 'package:memory_bank/screens/home_screen.dart';
import 'package:memory_bank/screens/results_screen.dart';
import 'package:memory_bank/controllers/memory_controller.dart';
import 'package:memory_bank/widgets/voice_input_button.dart';
import 'package:memory_bank/widgets/memory_input_field.dart';
import 'package:memory_bank/widgets/action_buttons.dart';
import 'package:memory_bank/widgets/loading_indicator.dart';
import 'package:memory_bank/widgets/error_dialog.dart';
import 'package:memory_bank/models/memory_model.dart';

// Import test utilities
import '../utils/test_memory_factory.dart';
import '../utils/widget_test_helper.dart';
import '../mocks/mock_services.dart';

// Generate mocks
@GenerateMocks([
  MemoryController,
])
import 'home_screen_test.mocks.dart';

void main() {
  group('HomeScreen Widget Tests', () {
    late MockMemoryController mockMemoryController;
    late Widget testWidget;

    setUp(() {
      mockMemoryController = MockMemoryController();
      
      // Setup default mock behaviors
      when(mockMemoryController.currentText).thenReturn('');
      when(mockMemoryController.isLoading).thenReturn(false);
      when(mockMemoryController.isListening).thenReturn(false);
      when(mockMemoryController.errorMessage).thenReturn('');
      when(mockMemoryController.processedMemory).thenReturn(null);
      when(mockMemoryController.lastOperationSuccess).thenReturn(false);
      when(mockMemoryController.searchResults).thenReturn([]);
      
      // Create test widget with mock controller
      testWidget = MaterialApp(
        home: ChangeNotifierProvider<MemoryController>(
          create: (_) => mockMemoryController,
          child: const HomeScreen(),
        ),
        routes: {
          '/results': (context) => const ResultsScreen(),
        },
      );
    });

    group('UI Element Display Tests', () {
      testWidgets('should display voice input button', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(VoiceInputButton), findsOneWidget);
        expect(find.byIcon(Icons.mic), findsOneWidget);
        
        // Verify button is initially not pressed/active
        final voiceButton = tester.widget<VoiceInputButton>(
          find.byType(VoiceInputButton),
        );
        expect(voiceButton.isListening, isFalse);
      });

      testWidgets('should display text input field', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(MemoryInputField), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        
        // Verify input field properties
        final textField = tester.widget<TextField>(find.byType(TextField));
        expect(textField.decoration?.hintText, contains('memory') || contains('thought'));
        expect(textField.maxLines, greaterThan(1)); // Should be multiline
      });

      testWidgets('should display save memory button', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(ActionButtons), findsOneWidget);
        expect(find.text('Process & Save'), findsOneWidget);
        expect(find.text('Search'), findsOneWidget);
        
        // Verify button states
        final processButton = find.text('Process & Save');
        expect(tester.widget<ElevatedButton>(processButton.first), isNotNull);
      });

      testWidgets('should display app title and branding', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Memory Bank'), findsOneWidget);
        expect(find.byType(AppBar), findsOneWidget);
        
        // Check for logo or icon if present
        expect(find.byIcon(Icons.lightbulb_outline), findsAny);
      });

      testWidgets('should show empty state when no content', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('capture') || find.textContaining('memory'), findsAny);
        expect(find.textContaining('voice') || find.textContaining('type'), findsAny);
        
        // Should show helpful hints for first-time users
        expect(find.textContaining('tap') || find.textContaining('speak'), findsAny);
      });

      testWidgets('should display current memory when available', (WidgetTester tester) async {
        // Arrange
        final testMemory = TestMemoryFactory.createTestMemory(
          text: 'Test memory content for display',
        );
        when(mockMemoryController.processedMemory).thenReturn(testMemory);
        when(mockMemoryController.currentText).thenReturn(testMemory.rawText);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Test memory content'), findsOneWidget);
        
        // Should show processed memory details
        if (testMemory.summary.isNotEmpty) {
          expect(find.textContaining(testMemory.summary), findsOneWidget);
        }
        
        // Should show categories if available
        for (final category in testMemory.categories) {
          expect(find.textContaining(category), findsAny);
        }
      });
    });

    group('Voice Input Interaction Tests', () {
      testWidgets('voice button should trigger voice input', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.startVoiceInput())
            .thenAnswer((_) async => 'Voice input test');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byType(VoiceInputButton));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.startVoiceInput()).called(1);
      });

      testWidgets('should show listening state during voice input', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isListening).thenReturn(true);
        when(mockMemoryController.startVoiceInput())
            .thenAnswer((_) async => 'Voice input test');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Should show listening indicator
        expect(find.byType(CircularProgressIndicator), findsAny);
        expect(find.textContaining('Listening') || find.textContaining('Speaking'), findsAny);
        
        // Voice button should show active state
        final voiceButton = tester.widget<VoiceInputButton>(
          find.byType(VoiceInputButton),
        );
        expect(voiceButton.isListening, isTrue);
      });

      testWidgets('should handle voice input completion', (WidgetTester tester) async {
        // Arrange
        const voiceText = 'Voice input completed successfully';
        when(mockMemoryController.startVoiceInput())
            .thenAnswer((_) async => voiceText);
        when(mockMemoryController.currentText).thenReturn(voiceText);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.tap(find.byType(VoiceInputButton));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.startVoiceInput()).called(1);
        expect(find.textContaining(voiceText), findsOneWidget);
      });

      testWidgets('should handle voice input cancellation', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isListening).thenReturn(true);
        when(mockMemoryController.stopVoiceInput()).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        // Tap voice button again to cancel
        await tester.tap(find.byType(VoiceInputButton));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.stopVoiceInput()).called(1);
      });

      testWidgets('should show voice permission dialog when needed', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.startVoiceInput())
            .thenThrow(Exception('Microphone permission denied'));

        // Act
        await tester.pumpWidget(testWidget);
        await tester.tap(find.byType(VoiceInputButton));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.textContaining('permission') || find.textContaining('microphone'), findsOneWidget);
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
      });
    });

    group('Text Input Interaction Tests', () {
      testWidgets('should update controller when text is entered', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        const testText = 'Manual text input test';
        await tester.enterText(find.byType(TextField), testText);
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.updateCurrentText(testText)).called(1);
      });

      testWidgets('should handle long text input', (WidgetTester tester) async {
        // Arrange
        final longText = 'A' * 1000; // Very long text

        // Act
        await tester.pumpWidget(testWidget);
        await tester.enterText(find.byType(TextField), longText);
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.updateCurrentText(longText)).called(1);
        
        // Should handle long text gracefully without UI issues
        expect(tester.takeException(), isNull);
      });

      testWidgets('should show character count for long text', (WidgetTester tester) async {
        // Arrange
        final mediumText = 'A' * 200;
        when(mockMemoryController.currentText).thenReturn(mediumText);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Should show character count when text is substantial
        expect(find.textContaining('200') || find.textContaining('characters'), findsAny);
      });

      testWidgets('should clear text when clear button is pressed', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.currentText).thenReturn('Text to clear');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        // Find and tap clear button (if present)
        final clearButton = find.byIcon(Icons.clear);
        if (clearButton.evaluate().isNotEmpty) {
          await tester.tap(clearButton);
          await tester.pumpAndSettle();
          
          // Assert
          verify(mockMemoryController.clearCurrentText()).called(1);
        }
      });
    });

    group('Save Memory Button Tests', () {
      testWidgets('save button should process and save memory', (WidgetTester tester) async {
        // Arrange
        const testText = 'Memory to process and save';
        when(mockMemoryController.currentText).thenReturn(testText);
        when(mockMemoryController.processWithAI()).thenAnswer((_) async {});
        when(mockMemoryController.saveCurrentMemory()).thenAnswer((_) async {});
        when(mockMemoryController.lastOperationSuccess).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Process & Save'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.processWithAI()).called(1);
        verify(mockMemoryController.saveCurrentMemory()).called(1);
      });

      testWidgets('should disable save button when text is empty', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.currentText).thenReturn('');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        final saveButton = find.text('Process & Save');
        final buttonWidget = tester.widget<ElevatedButton>(saveButton);
        expect(buttonWidget.onPressed, isNull); // Should be disabled
      });

      testWidgets('should disable save button during processing', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.currentText).thenReturn('Test text');
        when(mockMemoryController.isLoading).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        final saveButton = find.text('Process & Save');
        final buttonWidget = tester.widget<ElevatedButton>(saveButton);
        expect(buttonWidget.onPressed, isNull); // Should be disabled during loading
      });

      testWidgets('should show success feedback after saving', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.currentText).thenReturn('Success test');
        when(mockMemoryController.lastOperationSuccess).thenReturn(true);
        when(mockMemoryController.processWithAI()).thenAnswer((_) async {});
        when(mockMemoryController.saveCurrentMemory()).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.tap(find.text('Process & Save'));
        await tester.pumpAndSettle();

        // Assert - Should show success indicator
        expect(find.byIcon(Icons.check_circle) || find.textContaining('Saved'), findsAny);
        expect(find.byType(SnackBar), findsOneWidget);
      });

      testWidgets('should validate text before processing', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.currentText).thenReturn('   '); // Only whitespace
        when(mockMemoryController.processWithAI())
            .thenThrow(Exception('Empty or invalid input'));

        // Act
        await tester.pumpWidget(testWidget);
        await tester.tap(find.text('Process & Save'));
        await tester.pumpAndSettle();

        // Assert - Should show validation error
        expect(find.textContaining('empty') || find.textContaining('invalid'), findsAny);
      });
    });

    group('Loading States Tests', () {
      testWidgets('should show loading states during operations', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isLoading).thenReturn(true);
        when(mockMemoryController.currentText).thenReturn('Loading test');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(LoadingIndicator), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsAny);
        expect(find.textContaining('Processing') || find.textContaining('Loading'), findsAny);
      });

      testWidgets('should show different loading states for different operations', (WidgetTester tester) async {
        // Arrange - Voice processing state
        when(mockMemoryController.isLoading).thenReturn(true);
        when(mockMemoryController.isListening).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Listening'), findsAny);
        
        // Change to AI processing state
        when(mockMemoryController.isListening).thenReturn(false);
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        expect(find.textContaining('Processing'), findsAny);
      });

      testWidgets('should disable interactions during loading', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isLoading).thenReturn(true);
        when(mockMemoryController.currentText).thenReturn('Test');

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Buttons should be disabled
        final saveButton = tester.widget<ElevatedButton>(find.text('Process & Save'));
        expect(saveButton.onPressed, isNull);
        
        final voiceButton = tester.widget<VoiceInputButton>(find.byType(VoiceInputButton));
        expect(voiceButton.enabled, isFalse);
      });

      testWidgets('should show progress indicator for long operations', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isLoading).thenReturn(true);
        when(mockMemoryController.loadingProgress).thenReturn(0.65);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(LinearProgressIndicator), findsAny);
        
        final progressIndicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(progressIndicator.value, equals(0.65));
      });
    });

    group('Error Dialog Tests', () {
      testWidgets('should display error dialogs on failures', (WidgetTester tester) async {
        // Arrange
        const errorMessage = 'Processing failed: Network error';
        when(mockMemoryController.errorMessage).thenReturn(errorMessage);
        when(mockMemoryController.hasError).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(ErrorDialog), findsOneWidget);
        expect(find.textContaining('Error') || find.textContaining('Failed'), findsOneWidget);
        expect(find.textContaining(errorMessage), findsOneWidget);
        expect(find.text('OK') || find.text('Dismiss'), findsOneWidget);
      });

      testWidgets('should handle different error types appropriately', (WidgetTester tester) async {
        // Arrange - Network error
        when(mockMemoryController.errorMessage).thenReturn('Network connection failed');
        when(mockMemoryController.errorType).thenReturn(ErrorType.network);
        when(mockMemoryController.hasError).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.wifi_off) || find.byIcon(Icons.signal_wifi_off), findsAny);
        expect(find.text('Retry'), findsOneWidget);
        
        // Test retry functionality
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        
        verify(mockMemoryController.retryLastOperation()).called(1);
      });

      testWidgets('should show voice permission error dialog', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.errorMessage).thenReturn('Microphone permission required');
        when(mockMemoryController.errorType).thenReturn(ErrorType.permission);
        when(mockMemoryController.hasError).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.mic_off), findsAny);
        expect(find.text('Settings'), findsOneWidget);
        expect(find.textContaining('permission'), findsOneWidget);
      });

      testWidgets('should dismiss error dialog and clear error', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.errorMessage).thenReturn('Test error');
        when(mockMemoryController.hasError).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.clearError()).called(1);
      });

      testWidgets('should show error details when expanded', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.errorMessage).thenReturn('API Error');
        when(mockMemoryController.errorDetails).thenReturn('HTTP 500: Internal Server Error');
        when(mockMemoryController.hasError).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        // Tap to expand details
        await tester.tap(find.text('Details') || find.byIcon(Icons.expand_more));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('HTTP 500'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget); // Copy to clipboard option
      });
    });

    group('Navigation Tests', () {
      testWidgets('should navigate to search on swipe gesture', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Perform swipe gesture (left to right)
        await tester.fling(
          find.byType(HomeScreen),
          const Offset(300, 0),
          1000,
        );
        await tester.pumpAndSettle();

        // Assert - Should navigate to results/search screen
        expect(find.byType(ResultsScreen), findsOneWidget);
      });

      testWidgets('should navigate to search when search button pressed', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Search'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(ResultsScreen), findsOneWidget);
      });

      testWidgets('should handle back navigation properly', (WidgetTester tester) async {
        // Arrange - Navigate to search first
        await tester.pumpWidget(testWidget);
        await tester.tap(find.text('Search'));
        await tester.pumpAndSettle();

        // Act - Navigate back
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Assert - Should be back on home screen
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byType(ResultsScreen), findsNothing);
      });

      testWidgets('should preserve state when navigating back', (WidgetTester tester) async {
        // Arrange
        const testText = 'Text to preserve';
        when(mockMemoryController.currentText).thenReturn(testText);

        await tester.pumpWidget(testWidget);
        await tester.enterText(find.byType(TextField), testText);
        
        // Navigate away and back
        await tester.tap(find.text('Search'));
        await tester.pumpAndSettle();
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Assert - Text should be preserved
        expect(find.text(testText), findsOneWidget);
      });
    });

    group('Accessibility Tests', () {
      testWidgets('should have proper accessibility labels', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.bySemanticsLabel('Voice input button'), findsOneWidget);
        expect(find.bySemanticsLabel('Memory text input'), findsOneWidget);
        expect(find.bySemanticsLabel('Process and save memory'), findsOneWidget);
        expect(find.bySemanticsLabel('Search memories'), findsOneWidget);
      });

      testWidgets('should support screen reader navigation', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Check semantic properties
        final voiceButtonSemantic = tester.getSemantics(find.byType(VoiceInputButton));
        expect(voiceButtonSemantic.hasAction(SemanticsAction.tap), isTrue);
        
        final textFieldSemantic = tester.getSemantics(find.byType(TextField));
        expect(textFieldSemantic.hasAction(SemanticsAction.setSelection), isTrue);
      });

      testWidgets('should have sufficient touch targets', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Check minimum touch target sizes (48x48 dp)
        final voiceButton = tester.getSize(find.byType(VoiceInputButton));
        expect(voiceButton.width, greaterThanOrEqualTo(48.0));
        expect(voiceButton.height, greaterThanOrEqualTo(48.0));
        
        final saveButton = tester.getSize(find.text('Process & Save'));
        expect(saveButton.height, greaterThanOrEqualTo(48.0));
      });
    });

    group('Responsive Design Tests', () {
      testWidgets('should adapt to different screen sizes', (WidgetTester tester) async {
        // Test tablet size
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Should use tablet layout optimizations
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Test phone size
        await tester.binding.setSurfaceSize(const Size(400, 800));
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Should use phone layout
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('should handle landscape orientation', (WidgetTester tester) async {
        // Act - Simulate landscape mode
        await tester.binding.setSurfaceSize(const Size(800, 400));
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Should adapt to landscape layout
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(tester.takeException(), isNull);
        
        // UI should still be fully functional
        expect(find.byType(VoiceInputButton), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
      });
    });
  });
}

// Helper enums for testing
enum ErrorType { network, permission, validation, server, unknown }