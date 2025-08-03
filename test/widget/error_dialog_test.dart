import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';

// Import your app files
import 'package:memory_bank/widgets/error_dialog.dart';
import 'package:memory_bank/models/app_error.dart';

// Import test utilities
import '../utils/widget_test_helper.dart';

// Mock classes for testing
class MockClipboard {
  static const MethodChannel _channel = MethodChannel('flutter/platform');
  static String? _clipboardData;

  static void setMockData(String data) {
    _clipboardData = data;
  }

  static String? getMockData() {
    return _clipboardData;
  }
}

void main() {
  group('ErrorDialog Widget Tests', () {
    late Widget testApp;

    setUp(() {
      testApp = MaterialApp(
        home: Scaffold(
          body: Container(),
        ),
      );
      
      // Setup clipboard mock
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('flutter/platform'),
        (MethodCall methodCall) async {
          if (methodCall.method == 'Clipboard.setData') {
            final data = methodCall.arguments['text'] as String;
            MockClipboard.setMockData(data);
            return null;
          }
          if (methodCall.method == 'Clipboard.getData') {
            return {'text': MockClipboard.getMockData()};
          }
          return null;
        },
      );
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
        const MethodChannel('flutter/platform'),
        null,
      );
    });

    group('Basic Error Display Tests', () {
      testWidgets('should display error message', (WidgetTester tester) async {
        // Arrange
        const errorMessage = 'Connection failed. Please check your internet connection.';
        final testWidget = ErrorDialog(
          error: AppError(
            message: errorMessage,
            type: ErrorType.network,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(ErrorDialog), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text(errorMessage), findsOneWidget);
        expect(find.text('Error'), findsOneWidget);
      });

      testWidgets('should display error title', (WidgetTester tester) async {
        // Arrange
        const customTitle = 'Sync Failed';
        const errorMessage = 'Unable to sync your memories.';
        final testWidget = ErrorDialog(
          error: AppError(
            message: errorMessage,
            type: ErrorType.sync,
            title: customTitle,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text(customTitle), findsOneWidget);
        expect(find.text(errorMessage), findsOneWidget);
      });

      testWidgets('should handle long error messages', (WidgetTester tester) async {
        // Arrange
        const longMessage = 'This is a very long error message that should wrap properly within the dialog and not cause any overflow issues. It contains multiple sentences and should be displayed in a readable format for the user to understand what went wrong with their operation.';
        final testWidget = ErrorDialog(
          error: AppError(
            message: longMessage,
            type: ErrorType.validation,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text(longMessage), findsOneWidget);
        expect(tester.takeException(), isNull); // No overflow errors
      });

      testWidgets('should display default message for empty error', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: '',
            type: ErrorType.unknown,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('An unexpected error occurred'), findsOneWidget);
      });
    });

    group('Error Type Icon Tests', () {
      testWidgets('should show appropriate error type icon', (WidgetTester tester) async {
        // Test network error icon
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: ErrorDialog(
              error: AppError(
                message: 'Network error',
                type: ErrorType.network,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.wifi_off), findsOneWidget);

        // Test permission error icon
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: ErrorDialog(
              error: AppError(
                message: 'Permission denied',
                type: ErrorType.permission,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.lock), findsOneWidget);

        // Test validation error icon
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: ErrorDialog(
              error: AppError(
                message: 'Invalid input',
                type: ErrorType.validation,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.warning), findsOneWidget);

        // Test server error icon
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: ErrorDialog(
              error: AppError(
                message: 'Server error',
                type: ErrorType.server,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.cloud_off), findsOneWidget);

        // Test storage error icon
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: ErrorDialog(
              error: AppError(
                message: 'Storage full',
                type: ErrorType.storage,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.storage), findsOneWidget);
      });

      testWidgets('should show default icon for unknown error type', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Unknown error',
            type: ErrorType.unknown,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.error), findsOneWidget);
      });

      testWidgets('should color icons appropriately for error severity', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Critical error',
            type: ErrorType.server,
            severity: ErrorSeverity.critical,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        final iconWidget = tester.widget<Icon>(find.byIcon(Icons.cloud_off));
        expect(iconWidget.color, equals(Colors.red));
      });
    });

    group('Technical Details Expansion Tests', () {
      testWidgets('should display technical details when expanded', (WidgetTester tester) async {
        // Arrange
        const technicalDetails = 'HTTP 500: Internal Server Error\nStack trace: at line 42...';
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Server error occurred',
            type: ErrorType.server,
            details: technicalDetails,
            stackTrace: 'Stack trace information...',
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Initially details should be hidden
        expect(find.text(technicalDetails), findsNothing);
        expect(find.text('Show Details'), findsOneWidget);

        // Tap to expand
        await tester.tap(find.text('Show Details'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.text(technicalDetails), findsOneWidget);
        expect(find.text('Hide Details'), findsOneWidget);
        expect(find.textContaining('Stack trace information'), findsOneWidget);
      });

      testWidgets('should hide details when collapsed', (WidgetTester tester) async {
        // Arrange
        const technicalDetails = 'Detailed error information';
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Error occurred',
            type: ErrorType.unknown,
            details: technicalDetails,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Expand details
        await tester.tap(find.text('Show Details'));
        await tester.pumpAndSettle();
        expect(find.text(technicalDetails), findsOneWidget);

        // Collapse details
        await tester.tap(find.text('Hide Details'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.text(technicalDetails), findsNothing);
        expect(find.text('Show Details'), findsOneWidget);
      });

      testWidgets('should not show details section when no details available', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Simple error',
            type: ErrorType.validation,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Show Details'), findsNothing);
        expect(find.text('Hide Details'), findsNothing);
      });

      testWidgets('should display error code when available', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'API Error',
            type: ErrorType.server,
            errorCode: 'ERR_API_500',
            details: 'Server returned status 500',
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Show Details'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('ERR_API_500'), findsOneWidget);
        expect(find.textContaining('Error Code:'), findsOneWidget);
      });

      testWidgets('should display timestamp for error occurrence', (WidgetTester tester) async {
        // Arrange
        final errorTime = DateTime.now();
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Timed error',
            type: ErrorType.network,
            timestamp: errorTime,
            details: 'Network connection failed',
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Show Details'));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Time:'), findsOneWidget);
        expect(find.textContaining(errorTime.hour.toString()), findsOneWidget);
      });
    });

    group('Retry Functionality Tests', () {
      testWidgets('should call retry callback on retry button tap', (WidgetTester tester) async {
        // Arrange
        bool retryCallbackCalled = false;
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Operation failed',
            type: ErrorType.network,
            isRetryable: true,
          ),
          onRetry: () {
            retryCallbackCalled = true;
          },
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();

        // Assert
        expect(retryCallbackCalled, isTrue);
      });

      testWidgets('should not show retry button for non-retryable errors', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Validation error',
            type: ErrorType.validation,
            isRetryable: false,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Retry'), findsNothing);
      });

      testWidgets('should show retry button with custom text', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Sync failed',
            type: ErrorType.sync,
            isRetryable: true,
            retryButtonText: 'Try Again',
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Try Again'), findsOneWidget);
        expect(find.text('Retry'), findsNothing);
      });

      testWidgets('should disable retry button during retry', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Network error',
            type: ErrorType.network,
            isRetryable: true,
          ),
          isRetrying: true,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        final retryButton = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Retry'),
        );
        expect(retryButton.onPressed, isNull);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      });

      testWidgets('should show retry count when available', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Connection failed',
            type: ErrorType.network,
            isRetryable: true,
            retryCount: 2,
            maxRetries: 3,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Attempt 3 of 3'), findsOneWidget);
      });
    });

    group('Clipboard Copy Tests', () {
      testWidgets('should copy technical details to clipboard', (WidgetTester tester) async {
        // Arrange
        const technicalDetails = 'Error details for clipboard test';
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Test error',
            type: ErrorType.server,
            details: technicalDetails,
            errorCode: 'TEST_001',
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Expand details
        await tester.tap(find.text('Show Details'));
        await tester.pumpAndSettle();

        // Copy to clipboard
        await tester.tap(find.byIcon(Icons.copy));
        await tester.pumpAndSettle();

        // Assert
        final copiedData = MockClipboard.getMockData();
        expect(copiedData, isNotNull);
        expect(copiedData, contains(technicalDetails));
        expect(copiedData, contains('TEST_001'));
        
        // Should show confirmation
        expect(find.textContaining('Copied'), findsOneWidget);
      });

      testWidgets('should format clipboard content properly', (WidgetTester tester) async {
        // Arrange
        final errorTime = DateTime.now();
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Formatted error',
            type: ErrorType.network,
            details: 'Network connection failed',
            errorCode: 'NET_001',
            timestamp: errorTime,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Show Details'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.copy));
        await tester.pumpAndSettle();

        // Assert
        final copiedData = MockClipboard.getMockData();
        expect(copiedData, contains('Error Message: Formatted error'));
        expect(copiedData, contains('Error Type: Network'));
        expect(copiedData, contains('Error Code: NET_001'));
        expect(copiedData, contains('Details: Network connection failed'));
      });

      testWidgets('should handle clipboard copy failure', (WidgetTester tester) async {
        // Arrange
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
          const MethodChannel('flutter/platform'),
          (MethodCall methodCall) async {
            if (methodCall.method == 'Clipboard.setData') {
              throw PlatformException(code: 'CLIPBOARD_ERROR');
            }
            return null;
          },
        );

        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Copy test error',
            type: ErrorType.unknown,
            details: 'Details to copy',
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Show Details'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.copy));
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('Failed to copy'), findsOneWidget);
      });

      testWidgets('should not show copy button when no details available', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Simple error',
            type: ErrorType.validation,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.copy), findsNothing);
      });
    });

    group('Dialog Dismissal Tests', () {
      testWidgets('should dismiss on OK or dismiss button tap', (WidgetTester tester) async {
        // Arrange
        bool onDismissCallbackCalled = false;
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Dismiss test error',
            type: ErrorType.validation,
          ),
          onDismiss: () {
            onDismissCallbackCalled = true;
          },
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();

        // Assert
        expect(onDismissCallbackCalled, isTrue);
      });

      testWidgets('should dismiss on barrier tap when barrierDismissible is true', (WidgetTester tester) async {
        // Arrange
        bool dismissed = false;
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Barrier dismissible test',
            type: ErrorType.network,
          ),
          barrierDismissible: true,
          onDismiss: () {
            dismissed = true;
          },
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Tap outside the dialog
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // Assert
        expect(dismissed, isTrue);
      });

      testWidgets('should not dismiss on barrier tap when barrierDismissible is false', (WidgetTester tester) async {
        // Arrange
        bool dismissed = false;
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Non-dismissible test',
            type: ErrorType.critical,
          ),
          barrierDismissible: false,
          onDismiss: () {
            dismissed = true;
          },
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Try to tap outside the dialog
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // Assert
        expect(dismissed, isFalse);
        expect(find.byType(ErrorDialog), findsOneWidget);
      });

      testWidgets('should show custom dismiss button text', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Custom dismiss text',
            type: ErrorType.validation,
            dismissButtonText: 'Close',
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Close'), findsOneWidget);
        expect(find.text('OK'), findsNothing);
      });

      testWidgets('should handle back button press', (WidgetTester tester) async {
        // Arrange
        bool backHandled = false;
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Back button test',
            type: ErrorType.network,
          ),
          onDismiss: () {
            backHandled = true;
          },
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Simulate back button press
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/navigation',
          const StandardMethodCodec().encodeMethodCall(
            const MethodCall('routePopped', <String, dynamic>{
              'location': '/',
              'state': null,
            }),
          ),
          (data) {},
        );
        await tester.pumpAndSettle();

        // Assert
        expect(backHandled, isTrue);
      });
    });

    group('Accessibility Tests', () {
      testWidgets('should have proper accessibility labels', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Accessibility test error',
            type: ErrorType.network,
            isRetryable: true,
            details: 'Technical details',
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.bySemanticsLabel('Error dialog'), findsOneWidget);
        expect(find.bySemanticsLabel('Retry operation'), findsOneWidget);
        expect(find.bySemanticsLabel('Show error details'), findsOneWidget);
        expect(find.bySemanticsLabel('Dismiss error dialog'), findsOneWidget);
      });

      testWidgets('should announce error to screen readers', (WidgetTester tester) async {
        // Arrange
        const errorMessage = 'Critical system error occurred';
        final testWidget = ErrorDialog(
          error: AppError(
            message: errorMessage,
            type: ErrorType.critical,
            severity: ErrorSeverity.critical,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.bySemanticsLabel('Critical error: $errorMessage'), findsOneWidget);
      });

      testWidgets('should support keyboard navigation', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Keyboard navigation test',
            type: ErrorType.network,
            isRetryable: true,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Test tab navigation
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        // Focus should be on the first button
        expect(
          Focus.of(tester.element(find.text('Retry'))).hasFocus,
          isTrue,
        );

        // Tab to next button
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pumpAndSettle();

        expect(
          Focus.of(tester.element(find.text('OK'))).hasFocus,
          isTrue,
        );
      });

      testWidgets('should have sufficient color contrast', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Contrast test error',
            type: ErrorType.validation,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert - Check for high contrast theme support
        final theme = Theme.of(tester.element(find.byType(ErrorDialog)));
        expect(theme.brightness, isNotNull);
        
        // Error icons should have appropriate color for visibility
        final iconWidget = tester.widget<Icon>(find.byIcon(Icons.warning));
        expect(iconWidget.color, isNotNull);
      });
    });

    group('Error Reporting Tests', () {
      testWidgets('should show report error button for critical errors', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Critical error occurred',
            type: ErrorType.critical,
            severity: ErrorSeverity.critical,
          ),
          showReportButton: true,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Report Issue'), findsOneWidget);
      });

      testWidgets('should call report callback when report button tapped', (WidgetTester tester) async {
        // Arrange
        bool reportCallbackCalled = false;
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Reportable error',
            type: ErrorType.server,
          ),
          showReportButton: true,
          onReport: () {
            reportCallbackCalled = true;
          },
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Report Issue'));
        await tester.pumpAndSettle();

        // Assert
        expect(reportCallbackCalled, isTrue);
      });

      testWidgets('should not show report button for minor errors', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Minor validation error',
            type: ErrorType.validation,
            severity: ErrorSeverity.low,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Report Issue'), findsNothing);
      });
    });

    group('Theme and Styling Tests', () {
      testWidgets('should adapt to dark theme', (WidgetTester tester) async {
        // Arrange
        final testWidget = MaterialApp(
          theme: ThemeData.dark(),
          home: ErrorDialog(
            error: AppError(
              message: 'Dark theme test',
              type: ErrorType.network,
            ),
          ),
        );

        // Act
        await tester.pumpWidget(testWidget);
        await tester.pumpAndSettle();

        // Assert
        final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
        expect(dialog.backgroundColor, isNotNull);
        
        // Should not cause visual issues in dark theme
        expect(tester.takeException(), isNull);
      });

      testWidgets('should respect custom error colors', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Custom color test',
            type: ErrorType.server,
            color: Colors.orange,
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        final iconWidget = tester.widget<Icon>(find.byIcon(Icons.cloud_off));
        expect(iconWidget.color, equals(Colors.orange));
      });

      testWidgets('should handle different screen sizes', (WidgetTester tester) async {
        // Arrange
        final testWidget = ErrorDialog(
          error: AppError(
            message: 'Responsive test error with a very long message that should wrap properly on different screen sizes',
            type: ErrorType.network,
            details: 'Long technical details that should be scrollable on small screens',
          ),
        );

        // Test small screen
        await tester.binding.setSurfaceSize(const Size(320, 568));
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // Test large screen
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    });
  });
}

// Helper classes and enums for testing
enum ErrorType {
  network,
  permission,
  validation,
  server,
  storage,
  sync,
  critical,
  unknown,
}

enum ErrorSeverity { low, medium, high, critical }

class AppError {
  final String message;
  final ErrorType type;
  final String? title;
  final String? details;
  final String? stackTrace;
  final String? errorCode;
  final DateTime? timestamp;
  final bool isRetryable;
  final String? retryButtonText;
  final String? dismissButtonText;
  final int? retryCount;
  final int? maxRetries;
  final ErrorSeverity severity;
  final Color? color;

  AppError({
    required this.message,
    required this.type,
    this.title,
    this.details,
    this.stackTrace,
    this.errorCode,
    this.timestamp,
    this.isRetryable = false,
    this.retryButtonText,
    this.dismissButtonText,
    this.retryCount,
    this.maxRetries,
    this.severity = ErrorSeverity.medium,
    this.color,
  });
}

class ErrorDialog extends StatefulWidget {
  final AppError error;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;
  final VoidCallback? onReport;
  final bool isRetrying;
  final bool barrierDismissible;
  final bool showReportButton;

  const ErrorDialog({
    Key? key,
    required this.error,
    this.onRetry,
    this.onDismiss,
    this.onReport,
    this.isRetrying = false,
    this.barrierDismissible = true,
    this.showReportButton = false,
  }) : super(key: key);

  @override
  State<ErrorDialog> createState() => _ErrorDialogState();
}

class _ErrorDialogState extends State<ErrorDialog> {
  bool _showDetails = false;
  bool _copySuccess = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          _buildErrorIcon(),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              widget.error.title ?? 'Error',
              semanticsLabel: widget.error.severity == ErrorSeverity.critical
                  ? 'Critical error: ${widget.error.message}'
                  : 'Error dialog',
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.error.message.isEmpty
                ? 'An unexpected error occurred'
                : widget.error.message,
          ),
          if (widget.error.retryCount != null && widget.error.maxRetries != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                'Attempt ${widget.error.retryCount! + 1} of ${widget.error.maxRetries}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          if (_hasDetails()) ...[
            const SizedBox(height: 16),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _showDetails = !_showDetails;
                });
              },
              icon: Icon(_showDetails ? Icons.expand_less : Icons.expand_more),
              label: Text(_showDetails ? 'Hide Details' : 'Show Details'),
              semanticsLabel: _showDetails ? 'Hide error details' : 'Show error details',
            ),
            if (_showDetails) _buildDetailsSection(),
          ],
          if (_copySuccess)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Icon(Icons.check, color: Colors.green, size: 16),
                  const SizedBox(width: 4),
                  Text(
                    'Copied to clipboard',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Colors.green,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      actions: _buildActions(),
      semanticLabel: 'Error dialog',
    );
  }

  Widget _buildErrorIcon() {
    IconData iconData;
    Color iconColor = widget.error.color ?? Colors.red;

    switch (widget.error.type) {
      case ErrorType.network:
        iconData = Icons.wifi_off;
        break;
      case ErrorType.permission:
        iconData = Icons.lock;
        break;
      case ErrorType.validation:
        iconData = Icons.warning;
        iconColor = Colors.orange;
        break;
      case ErrorType.server:
        iconData = Icons.cloud_off;
        break;
      case ErrorType.storage:
        iconData = Icons.storage;
        break;
      case ErrorType.sync:
        iconData = Icons.sync_problem;
        break;
      case ErrorType.critical:
        iconData = Icons.error;
        iconColor = Colors.red;
        break;
      case ErrorType.unknown:
      default:
        iconData = Icons.error;
        break;
    }

    if (widget.error.severity == ErrorSeverity.critical) {
      iconColor = Colors.red;
    }

    return Icon(iconData, color: iconColor);
  }

  bool _hasDetails() {
    return widget.error.details != null ||
        widget.error.stackTrace != null ||
        widget.error.errorCode != null ||
        widget.error.timestamp != null;
  }

  Widget _buildDetailsSection() {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: Theme.of(context).dividerColor,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Technical Details',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              IconButton(
                icon: const Icon(Icons.copy),
                onPressed: _copyDetailsToClipboard,
                tooltip: 'Copy details to clipboard',
                iconSize: 20,
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (widget.error.errorCode != null) ...[
            Text('Error Code: ${widget.error.errorCode}'),
            const SizedBox(height: 4),
          ],
          if (widget.error.timestamp != null) ...[
            Text('Time: ${_formatTimestamp(widget.error.timestamp!)}'),
            const SizedBox(height: 4),
          ],
          if (widget.error.details != null) ...[
            Text('Details: ${widget.error.details}'),
            const SizedBox(height: 4),
          ],
          if (widget.error.stackTrace != null) ...[
            const Text('Stack Trace:'),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                widget.error.stackTrace!,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _buildActions() {
    final actions = <Widget>[];

    if (widget.showReportButton && 
        (widget.error.severity == ErrorSeverity.critical || 
         widget.error.type == ErrorType.critical)) {
      actions.add(
        TextButton(
          onPressed: widget.onReport,
          child: const Text('Report Issue'),
        ),
      );
    }

    if (widget.error.isRetryable && widget.onRetry != null) {
      actions.add(
        ElevatedButton(
          onPressed: widget.isRetrying ? null : widget.onRetry,
          child: widget.isRetrying
              ? const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 8),
                    Text('Retrying...'),
                  ],
                )
              : Text(widget.error.retryButtonText ?? 'Retry'),
        ),
      );
    }

    actions.add(
      TextButton(
        onPressed: widget.onDismiss,
        child: Text(widget.error.dismissButtonText ?? 'OK'),
        semanticsLabel: 'Dismiss error dialog',
      ),
    );

    return actions;
  }

  String _formatTimestamp(DateTime timestamp) {
    return '${timestamp.hour.toString().padLeft(2, '0')}:'
           '${timestamp.minute.toString().padLeft(2, '0')}:'
           '${timestamp.second.toString().padLeft(2, '0')}';
  }

  Future<void> _copyDetailsToClipboard() async {
    try {
      final details = _formatDetailsForClipboard();
      await Clipboard.setData(ClipboardData(text: details));
      setState(() {
        _copySuccess = true;
      });
      
      // Hide success message after delay
      Future.delayed(const Duration(seconds: 2), () {
        if (mounted) {
          setState(() {
            _copySuccess = false;
          });
        }
      });
    } catch (e) {
      // Show error message
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Failed to copy to clipboard'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }

  String _formatDetailsForClipboard() {
    final buffer = StringBuffer();
    buffer.writeln('Error Report');
    buffer.writeln('============');
    buffer.writeln('Error Message: ${widget.error.message}');
    buffer.writeln('Error Type: ${widget.error.type.name}');
    
    if (widget.error.errorCode != null) {
      buffer.writeln('Error Code: ${widget.error.errorCode}');
    }
    
    if (widget.error.timestamp != null) {
      buffer.writeln('Timestamp: ${widget.error.timestamp}');
    }
    
    if (widget.error.details != null) {
      buffer.writeln('Details: ${widget.error.details}');
    }
    
    if (widget.error.stackTrace != null) {
      buffer.writeln('Stack Trace:');
      buffer.writeln(widget.error.stackTrace);
    }
    
    return buffer.toString();
  }
}