import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'package:provider/provider.dart';

// Import your app files
import 'package:memory_bank/screens/memory_detail_screen.dart';
import 'package:memory_bank/controllers/memory_controller.dart';
import 'package:memory_bank/widgets/memory_display_card.dart';
import 'package:memory_bank/widgets/edit_memory_form.dart';
import 'package:memory_bank/widgets/reminder_list.dart';
import 'package:memory_bank/widgets/category_chips.dart';
import 'package:memory_bank/models/memory_model.dart';

// Import test utilities
import '../utils/test_memory_factory.dart';
import '../utils/widget_test_helper.dart';
import '../mocks/mock_services.dart';

// Generate mocks
@GenerateMocks([
  MemoryController,
])
import 'memory_detail_screen_test.mocks.dart';

void main() {
  group('MemoryDetailScreen Widget Tests', () {
    late MockMemoryController mockMemoryController;
    late ProcessedMemory testMemory;
    late Widget testWidget;

    setUp(() {
      mockMemoryController = MockMemoryController();
      
      // Create test memory with rich content
      testMemory = TestMemoryFactory.createTestMemory(
        text: 'Today I learned about Flutter widget testing and how to create comprehensive test suites',
      );
      
      // Setup default mock behaviors
      when(mockMemoryController.currentMemory).thenReturn(testMemory);
      when(mockMemoryController.isEditing).thenReturn(false);
      when(mockMemoryController.isLoading).thenReturn(false);
      when(mockMemoryController.errorMessage).thenReturn('');
      when(mockMemoryController.hasUnsavedChanges).thenReturn(false);
      when(mockMemoryController.editedMemory).thenReturn(null);
      when(mockMemoryController.lastOperationSuccess).thenReturn(false);
      
      // Create test widget with mock controller
      testWidget = MaterialApp(
        home: ChangeNotifierProvider<MemoryController>(
          create: (_) => mockMemoryController,
          child: const MemoryDetailScreen(),
        ),
        routes: {
          '/home': (context) => const Scaffold(body: Text('Home')),
          '/edit': (context) => const Scaffold(body: Text('Edit')),
        },
      );
    });

    group('Memory Content Display Tests', () {
      testWidgets('should display memory content', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert - Check main content
        expect(find.text(testMemory.rawText), findsOneWidget);
        expect(find.text(testMemory.summary), findsOneWidget);
        
        // Check metadata display
        expect(find.byType(MemoryDisplayCard), findsOneWidget);
        
        // Check timestamp display
        expect(find.textContaining('ago') || 
               find.textContaining(testMemory.timestamp.day.toString()), findsAny);
        
        // Check categories
        expect(find.byType(CategoryChips), findsOneWidget);
        for (final category in testMemory.categories) {
          expect(find.text(category), findsOneWidget);
        }
      });

      testWidgets('should display reminders section', (WidgetTester tester) async {
        // Arrange
        final memoryWithReminders = testMemory.copyWith(
          reminders: [
            Reminder(
              title: 'Follow up on Flutter testing',
              description: 'Practice more widget testing techniques',
              dueDate: DateTime.now().add(Duration(days: 3)),
              isCompleted: false,
            ),
            Reminder(
              title: 'Review test coverage',
              description: 'Ensure all widgets are properly tested',
              dueDate: DateTime.now().add(Duration(days: 7)),
              isCompleted: true,
            ),
          ],
        );
        when(mockMemoryController.currentMemory).thenReturn(memoryWithReminders);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(ReminderList), findsOneWidget);
        expect(find.text('Follow up on Flutter testing'), findsOneWidget);
        expect(find.text('Review test coverage'), findsOneWidget);
        
        // Check reminder status indicators
        expect(find.byIcon(Icons.radio_button_unchecked), findsOneWidget); // Incomplete
        expect(find.byIcon(Icons.check_circle), findsOneWidget); // Completed
      });

      testWidgets('should show memory similarity score if available', (WidgetTester tester) async {
        // Arrange
        final memoryWithScore = testMemory.copyWith(similarityScore: 0.87);
        when(mockMemoryController.currentMemory).thenReturn(memoryWithScore);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('87%') || find.textContaining('0.87'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        
        final progressIndicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(progressIndicator.value, equals(0.87));
      });

      testWidgets('should display processing status', (WidgetTester tester) async {
        // Test processed memory
        final processedMemory = testMemory.copyWith(isProcessed: true);
        when(mockMemoryController.currentMemory).thenReturn(processedMemory);

        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.check_circle) || find.textContaining('Processed'), findsAny);

        // Test unprocessed memory
        final unprocessedMemory = testMemory.copyWith(isProcessed: false);
        when(mockMemoryController.currentMemory).thenReturn(unprocessedMemory);

        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        expect(find.byIcon(Icons.pending) || find.textContaining('Processing'), findsAny);
      });

      testWidgets('should handle empty or missing content gracefully', (WidgetTester tester) async {
        // Arrange
        final emptyMemory = testMemory.copyWith(
          summary: '',
          categories: [],
          reminders: [],
          reminder: '',
        );
        when(mockMemoryController.currentMemory).thenReturn(emptyMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text(emptyMemory.rawText), findsOneWidget); // Raw text should still show
        expect(find.textContaining('No summary') || find.textContaining('Add summary'), findsAny);
        expect(find.textContaining('No categories') || find.textContaining('Add categories'), findsAny);
      });

      testWidgets('should display action buttons', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.edit), findsOneWidget);
        expect(find.byIcon(Icons.share), findsOneWidget);
        expect(find.byIcon(Icons.copy), findsOneWidget);
        expect(find.byIcon(Icons.delete), findsOneWidget);
        
        // Check for floating action button or prominent edit button
        expect(find.byType(FloatingActionButton) || 
               find.widgetWithText(ElevatedButton, 'Edit'), findsAny);
      });
    });

    group('Edit Mode Tests', () {
      testWidgets('should enter edit mode on edit button tap', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.edit));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.enterEditMode()).called(1);
      });

      testWidgets('should display edit form in edit mode', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(EditMemoryForm), findsOneWidget);
        expect(find.byType(TextField), findsAtLeastNWidgets(2)); // Text and summary fields
        expect(find.text('Save'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
      });

      testWidgets('should populate edit form with current memory data', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text(testMemory.rawText), findsOneWidget);
        expect(find.text(testMemory.summary), findsOneWidget);
        
        // Check that form fields are editable
        final textFields = find.byType(TextField);
        expect(textFields, findsAtLeastNWidgets(2));
        
        for (final textField in textFields.evaluate()) {
          final widget = textField.widget as TextField;
          expect(widget.enabled, isTrue);
        }
      });

      testWidgets('should update memory data when editing', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        const newText = 'Updated memory content with new information';
        await tester.enterText(find.byType(TextField).first, newText);
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.updateEditedMemoryText(newText)).called(1);
      });

      testWidgets('should save changes in edit mode', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);
        when(mockMemoryController.saveEditedMemory()).thenAnswer((_) async {});
        when(mockMemoryController.lastOperationSuccess).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.saveEditedMemory()).called(1);
      });

      testWidgets('should cancel edit mode', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.cancelEdit()).called(1);
      });

      testWidgets('should validate edited content before saving', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);
        when(mockMemoryController.saveEditedMemory())
            .thenThrow(Exception('Validation failed: Content cannot be empty'));

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        // Clear the text field
        await tester.enterText(find.byType(TextField).first, '');
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Validation failed'), findsOneWidget);
        expect(find.byType(SnackBar), findsOneWidget);
      });

      testWidgets('should show save success feedback', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);
        when(mockMemoryController.saveEditedMemory()).thenAnswer((_) async {});
        when(mockMemoryController.lastOperationSuccess).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.check) || find.textContaining('Saved'), findsAny);
        expect(find.byType(SnackBar), findsOneWidget);
      });
    });

    group('Unsaved Changes Warning Tests', () {
      testWidgets('should show unsaved changes warning', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.hasUnsavedChanges).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        // Try to navigate back
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.textContaining('Unsaved changes'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
        expect(find.text('Discard'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
      });

      testWidgets('should save and exit when Save is chosen', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.hasUnsavedChanges).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);
        when(mockMemoryController.saveAndExit()).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.pageBack();
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.saveAndExit()).called(1);
      });

      testWidgets('should discard changes when Discard is chosen', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.hasUnsavedChanges).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.pageBack();
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.discardChanges()).called(1);
      });

      testWidgets('should cancel navigation when Cancel is chosen', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.hasUnsavedChanges).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.pageBack();
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(MemoryDetailScreen), findsOneWidget);
        // Should still be in edit mode
        verify(mockMemoryController.discardChanges()).called(0);
      });

      testWidgets('should show unsaved changes indicator in edit mode', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.hasUnsavedChanges).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.circle) || find.textContaining('•'), findsAny);
        expect(find.textContaining('Unsaved') || find.textContaining('*'), findsAny);
      });
    });

    group('Delete Memory Tests', () {
      testWidgets('should delete memory with confirmation', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.textContaining('Delete'), findsOneWidget);
        expect(find.textContaining('permanently'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
      });

      testWidgets('should confirm delete action', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.deleteCurrentMemory()).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.deleteCurrentMemory()).called(1);
      });

      testWidgets('should cancel delete action', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(MemoryDetailScreen), findsOneWidget);
        verify(mockMemoryController.deleteCurrentMemory()).called(0);
      });

      testWidgets('should show delete confirmation with memory preview', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining(testMemory.rawText.substring(0, 50)), findsOneWidget);
        expect(find.textContaining('This action cannot be undone'), findsOneWidget);
      });

      testWidgets('should navigate back after successful delete', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.deleteCurrentMemory()).thenAnswer((_) async {});
        when(mockMemoryController.lastOperationSuccess).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.navigateBackAfterDelete()).called(1);
      });

      testWidgets('should show delete error if operation fails', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.deleteCurrentMemory())
            .thenThrow(Exception('Delete failed: Database error'));

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.delete));
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Delete'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Delete failed'), findsOneWidget);
        expect(find.byType(SnackBar), findsOneWidget);
      });
    });

    group('Share Memory Tests', () {
      testWidgets('should share memory content', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.shareCurrentMemory()).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.share));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.shareCurrentMemory()).called(1);
      });

      testWidgets('should show share options dialog', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.share));
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(BottomSheet) || find.byType(AlertDialog), findsOneWidget);
        expect(find.text('Share Memory'), findsOneWidget);
        expect(find.text('Share Text'), findsOneWidget);
        expect(find.text('Share Summary'), findsOneWidget);
        expect(find.text('Share Full Details'), findsOneWidget);
      });

      testWidgets('should share different content formats', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.shareMemory(any, any)).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.share));
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Share Text'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.shareMemory(testMemory, ShareFormat.textOnly)).called(1);
      });

      testWidgets('should handle share failure gracefully', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.shareCurrentMemory())
            .thenThrow(Exception('Share not available'));

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.share));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Share not available'), findsOneWidget);
        expect(find.byType(SnackBar), findsOneWidget);
      });
    });

    group('Copy to Clipboard Tests', () {
      testWidgets('should copy memory to clipboard', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.copyCurrentMemoryToClipboard()).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.copyCurrentMemoryToClipboard()).called(1);
      });

      testWidgets('should show copy success feedback', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.copyCurrentMemoryToClipboard()).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Copied') || find.textContaining('clipboard'), findsOneWidget);
        expect(find.byType(SnackBar), findsOneWidget);
      });

      testWidgets('should show copy options for different formats', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await WidgetTestHelper.longPress(tester, find.byIcon(Icons.copy));
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Copy Options'), findsOneWidget);
        expect(find.text('Copy Text'), findsOneWidget);
        expect(find.text('Copy Summary'), findsOneWidget);
        expect(find.text('Copy All Details'), findsOneWidget);
      });

      testWidgets('should copy specific content format', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.copyMemoryToClipboard(any, any)).thenAnswer((_) async {});

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await WidgetTestHelper.longPress(tester, find.byIcon(Icons.copy));
        await tester.pumpAndSettle();
        
        await tester.tap(find.text('Copy Summary'));
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.copyMemoryToClipboard(testMemory, CopyFormat.summary))
            .called(1);
      });

      testWidgets('should handle clipboard access failure', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.copyCurrentMemoryToClipboard())
            .thenThrow(PlatformException(code: 'CLIPBOARD_ERROR'));

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('clipboard') && find.textContaining('error'), findsOneWidget);
      });
    });

    group('Navigation and State Tests', () {
      testWidgets('should navigate back with proper state cleanup', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        await tester.pageBack();
        await tester.pumpAndSettle();

        // Assert
        verify(mockMemoryController.exitDetailView()).called(1);
      });

      testWidgets('should preserve memory state during orientation changes', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        // Change orientation
        await WidgetTestHelper.setOrientation(tester, Orientation.landscape);

        // Assert
        expect(find.text(testMemory.rawText), findsOneWidget);
        expect(find.text(testMemory.summary), findsOneWidget);
      });

      testWidgets('should handle memory updates from external sources', (WidgetTester tester) async {
        // Arrange
        final updatedMemory = testMemory.copyWith(
          summary: 'Updated summary from external source',
        );

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();
        
        // Simulate external update
        when(mockMemoryController.currentMemory).thenReturn(updatedMemory);
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Updated summary from external source'), findsOneWidget);
      });

      testWidgets('should show loading state during operations', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isLoading).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.textContaining('Loading') || find.textContaining('Processing'), findsAny);
      });
    });

    group('Accessibility Tests', () {
      testWidgets('should have proper accessibility labels', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.bySemanticsLabel('Edit memory'), findsOneWidget);
        expect(find.bySemanticsLabel('Share memory'), findsOneWidget);
        expect(find.bySemanticsLabel('Copy memory'), findsOneWidget);
        expect(find.bySemanticsLabel('Delete memory'), findsOneWidget);
      });

      testWidgets('should support keyboard navigation', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Test tab navigation through action buttons
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        // Should focus on first interactive element
        expect(
          Focus.of(tester.element(find.byIcon(Icons.edit))).hasFocus,
          isTrue,
        );
      });

      testWidgets('should provide semantic descriptions for content', (WidgetTester tester) async {
        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.bySemanticsLabel('Memory content: ${testMemory.rawText}'), findsOneWidget);
        expect(find.bySemanticsLabel('Summary: ${testMemory.summary}'), findsOneWidget);
        expect(find.bySemanticsLabel('Categories: ${testMemory.categories.join(', ')}'), findsOneWidget);
      });

      testWidgets('should announce state changes to screen readers', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.isEditing).thenReturn(false);

        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Act - Enter edit mode
        when(mockMemoryController.isEditing).thenReturn(true);
        when(mockMemoryController.editedMemory).thenReturn(testMemory);
        
        await tester.tap(find.byIcon(Icons.edit));
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.bySemanticsLabel('Edit mode active'), findsOneWidget);
      });
    });

    group('Error Handling Tests', () {
      testWidgets('should handle memory loading errors', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.currentMemory).thenReturn(null);
        when(mockMemoryController.errorMessage).thenReturn('Memory not found');
        when(mockMemoryController.hasError).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Memory not found'), findsOneWidget);
        expect(find.text('Go Back'), findsOneWidget);
      });

      testWidgets('should show retry option for recoverable errors', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.errorMessage).thenReturn('Network error: Could not load memory');
        when(mockMemoryController.hasError).thenReturn(true);
        when(mockMemoryController.isRecoverableError).thenReturn(true);

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Retry'), findsOneWidget);
        
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        
        verify(mockMemoryController.retryLoadMemory()).called(1);
      });

      testWidgets('should handle corrupted memory data gracefully', (WidgetTester tester) async {
        // Arrange
        when(mockMemoryController.currentMemory).thenThrow(
          FormatException('Invalid memory data format'),
        );

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('corrupted') || find.textContaining('invalid'), findsAny);
        expect(find.text('Report Issue'), findsOneWidget);
      });
    });
  });
}

// Helper enums for testing
enum ShareFormat { textOnly, summary, fullDetails }
enum CopyFormat { text, summary, allDetails }

// Mock widgets for testing
class EditMemoryForm extends StatelessWidget {
  const EditMemoryForm({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        TextField(decoration: InputDecoration(labelText: 'Memory Text')),
        TextField(decoration: InputDecoration(labelText: 'Summary')),
        Row(
          children: [
            ElevatedButton(onPressed: () {}, child: Text('Save')),
            TextButton(onPressed: () {}, child: Text('Cancel')),
          ],
        ),
      ],
    );
  }
}

class ReminderList extends StatelessWidget {
  const ReminderList({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const Column();
  }
}

class CategoryChips extends StatelessWidget {
  const CategoryChips({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return const Wrap();
  }
}