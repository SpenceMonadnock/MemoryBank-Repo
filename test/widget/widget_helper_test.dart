import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:memory_bank/controllers/memory_controller.dart';
import 'package:memory_bank/models/memory_model.dart';

/// Helper class for common widget testing operations
/// Provides utilities for setup, interaction simulation, and assertions
class WidgetTestHelper {
  /// Creates a MaterialApp wrapper for testing widgets
  static Widget createTestApp({
    required Widget child,
    MemoryController? memoryController,
    Map<String, Widget Function(BuildContext)>? routes,
    ThemeData? theme,
  }) {
    return MaterialApp(
      home: memoryController != null
          ? ChangeNotifierProvider<MemoryController>.value(
              value: memoryController,
              child: child,
            )
          : child,
      routes: routes ?? {},
      theme: theme ?? ThemeData(),
      // Disable animations for faster testing
      debugShowCheckedModeBanner: false,
    );
  }

  /// Creates a test app with multiple providers
  static Widget createMultiProviderTestApp({
    required Widget child,
    required List<ChangeNotifierProvider> providers,
    Map<String, Widget Function(BuildContext)>? routes,
  }) {
    return MaterialApp(
      home: MultiProvider(
        providers: providers,
        child: child,
      ),
      routes: routes ?? {},
      debugShowCheckedModeBanner: false,
    );
  }

  /// Simulates typing text with realistic delays
  static Future<void> typeText(
    WidgetTester tester,
    Finder textFieldFinder,
    String text, {
    Duration delay = const Duration(milliseconds: 50),
  }) async {
    await tester.tap(textFieldFinder);
    await tester.pumpAndSettle();

    for (int i = 0; i < text.length; i++) {
      await tester.enterText(textFieldFinder, text.substring(0, i + 1));
      await tester.pump(delay);
    }
    await tester.pumpAndSettle();
  }

  /// Simulates long press gesture
  static Future<void> longPress(
    WidgetTester tester,
    Finder finder, {
    Duration duration = const Duration(seconds: 1),
  }) async {
    final gesture = await tester.startGesture(tester.getCenter(finder));
    await tester.pump(duration);
    await gesture.up();
    await tester.pumpAndSettle();
  }

  /// Simulates swipe gesture with customizable parameters
  static Future<void> swipeGesture(
    WidgetTester tester,
    Finder finder,
    Offset offset, {
    double velocity = 1000.0,
    Duration settleDuration = const Duration(milliseconds: 300),
  }) async {
    await tester.fling(finder, offset, velocity);
    await tester.pump(settleDuration);
    await tester.pumpAndSettle();
  }

  /// Waits for a specific widget to appear
  static Future<void> waitForWidget(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) async {
    final stopwatch = Stopwatch()..start();
    
    while (stopwatch.elapsed < timeout) {
      await tester.pump(pollInterval);
      
      if (finder.evaluate().isNotEmpty) {
        stopwatch.stop();
        return;
      }
    }
    
    stopwatch.stop();
    throw TimeoutException('Widget not found within timeout', timeout);
  }

  /// Waits for a widget to disappear
  static Future<void> waitForWidgetToDisappear(
    WidgetTester tester,
    Finder finder, {
    Duration timeout = const Duration(seconds: 10),
    Duration pollInterval = const Duration(milliseconds: 100),
  }) async {
    final stopwatch = Stopwatch()..start();
    
    while (stopwatch.elapsed < timeout) {
      await tester.pump(pollInterval);
      
      if (finder.evaluate().isEmpty) {
        stopwatch.stop();
        return;
      }
    }
    
    stopwatch.stop();
    throw TimeoutException('Widget did not disappear within timeout', timeout);
  }

  /// Simulates device back button press
  static Future<void> pressBackButton(WidgetTester tester) async {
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
  }

  /// Simulates system UI overlay changes (keyboard, etc.)
  static Future<void> simulateKeyboardOpen(
    WidgetTester tester, {
    double keyboardHeight = 300.0,
  }) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/textinput',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('TextInput.show'),
      ),
      (data) {},
    );
    
    // Simulate bottom inset change
    tester.binding.window.viewInsetsTestValue = ViewInsets.fromLTRB(
      0,
      0,
      0,
      keyboardHeight,
    );
    await tester.pumpAndSettle();
  }

  /// Simulates keyboard closing
  static Future<void> simulateKeyboardClose(WidgetTester tester) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/textinput',
      const StandardMethodCodec().encodeMethodCall(
        const MethodCall('TextInput.hide'),
      ),
      (data) {},
    );
    
    tester.binding.window.viewInsetsTestValue = ViewInsets.zero;
    await tester.pumpAndSettle();
  }

  /// Changes device orientation
  static Future<void> setOrientation(
    WidgetTester tester,
    Orientation orientation,
  ) async {
    final size = tester.binding.window.physicalSize /
        tester.binding.window.devicePixelRatio;
    
    final newSize = orientation == Orientation.portrait
        ? Size(size.width.abs(), size.height.abs())
        : Size(size.height.abs(), size.width.abs());
    
    await tester.binding.setSurfaceSize(newSize);
    await tester.pumpAndSettle();
  }

  /// Sets device to dark/light theme
  static Future<void> setTheme(
    WidgetTester tester,
    Brightness brightness,
  ) async {
    tester.binding.window.platformBrightnessTestValue = brightness;
    await tester.pumpAndSettle();
  }

  /// Verifies accessibility properties
  static void verifyAccessibility(
    WidgetTester tester,
    Finder finder, {
    String? label,
    String? hint,
    bool? isButton,
    bool? isTextField,
    bool? isFocusable,
  }) {
    final semantics = tester.getSemantics(finder);
    
    if (label != null) {
      expect(semantics.label, equals(label));
    }
    
    if (hint != null) {
      expect(semantics.hint, equals(hint));
    }
    
    if (isButton == true) {
      expect(semantics.hasAction(SemanticsAction.tap), isTrue);
    }
    
    if (isTextField == true) {
      expect(semantics.hasAction(SemanticsAction.setSelection), isTrue);
    }
    
    if (isFocusable == true) {
      expect(semantics.hasAction(SemanticsAction.focus), isTrue);
    }
  }

  /// Verifies minimum touch target sizes
  static void verifyTouchTargetSize(
    WidgetTester tester,
    Finder finder, {
    double minWidth = 48.0,
    double minHeight = 48.0,
  }) {
    final size = tester.getSize(finder);
    expect(size.width, greaterThanOrEqualTo(minWidth),
        reason: 'Touch target width should be at least ${minWidth}dp');
    expect(size.height, greaterThanOrEqualTo(minHeight),
        reason: 'Touch target height should be at least ${minHeight}dp');
  }

  /// Takes a screenshot for visual regression testing
  static Future<void> takeScreenshot(
    WidgetTester tester,
    String filename,
  ) async {
    // This would integrate with golden file testing in a real implementation
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('screenshots/$filename.png'),
    );
  }

  /// Verifies that no overflow errors occurred
  static void verifyNoOverflow(WidgetTester tester) {
    expect(tester.takeException(), isNull,
        reason: 'No render overflow errors should occur');
  }

  /// Simulates network connectivity changes
  static void simulateNetworkChange(
    WidgetTester tester,
    bool isConnected,
  ) {
    // This would typically involve mocking connectivity services
    // Implementation depends on your network service structure
  }

  /// Helper to find widgets by their text content (case-insensitive)
  static Finder findTextContaining(String text) {
    return find.byWidgetPredicate((widget) {
      if (widget is Text) {
        return widget.data?.toLowerCase().contains(text.toLowerCase()) ?? false;
      }
      if (widget is RichText) {
        return widget.text.toPlainText().toLowerCase().contains(text.toLowerCase());
      }
      return false;
    });
  }

  /// Helper to find buttons by text (works with ElevatedButton, TextButton, etc.)
  static Finder findButtonWithText(String text) {
    return find.byWidgetPredicate((widget) {
      if (widget is ElevatedButton) {
        final child = widget.child;
        if (child is Text) {
          return child.data?.contains(text) ?? false;
        }
      }
      if (widget is TextButton) {
        final child = widget.child;
        if (child is Text) {
          return child.data?.contains(text) ?? false;
        }
      }
      if (widget is OutlinedButton) {
        final child = widget.child;
        if (child is Text) {
          return child.data?.contains(text) ?? false;
        }
      }
      return false;
    });
  }

  /// Helper to find TextFields by their hint text
  static Finder findTextFieldByHint(String hint) {
    return find.byWidgetPredicate((widget) {
      if (widget is TextField) {
        return widget.decoration?.hintText?.contains(hint) ?? false;
      }
      return false;
    });
  }

  /// Verifies that a loading indicator is present
  static void verifyLoadingState(WidgetTester tester) {
    expect(
      find.byType(CircularProgressIndicator).or(
        find.byType(LinearProgressIndicator),
      ),
      findsOneWidget,
      reason: 'Loading indicator should be visible',
    );
  }

  /// Verifies that no loading indicators are present
  static void verifyNotLoadingState(WidgetTester tester) {
    expect(
      find.byType(CircularProgressIndicator).or(
        find.byType(LinearProgressIndicator),
      ),
      findsNothing,
      reason: 'No loading indicators should be visible',
    );
  }

  /// Helper to verify error states
  static void verifyErrorState(
    WidgetTester tester, {
    String? errorMessage,
    bool shouldHaveRetryButton = true,
  }) {
    expect(find.byType(AlertDialog), findsOneWidget,
        reason: 'Error dialog should be displayed');
    
    if (errorMessage != null) {
      expect(findTextContaining(errorMessage), findsOneWidget,
          reason: 'Error message should be displayed');
    }
    
    if (shouldHaveRetryButton) {
      expect(find.text('Retry'), findsOneWidget,
          reason: 'Retry button should be available');
    }
  }

  /// Helper to verify success states
  static void verifySuccessState(
    WidgetTester tester, {
    String? successMessage,
  }) {
    expect(
      find.byIcon(Icons.check_circle).or(
        find.byIcon(Icons.check),
      ),
      findsAny,
      reason: 'Success indicator should be visible',
    );
    
    if (successMessage != null) {
      expect(findTextContaining(successMessage), findsOneWidget,
          reason: 'Success message should be displayed');
    }
  }

  /// Helper for testing gesture recognition
  static Future<void> testGesture(
    WidgetTester tester,
    Finder finder,
    GestureType gestureType, {
    Offset? offset,
    double? velocity,
  }) async {
    switch (gestureType) {
      case GestureType.tap:
        await tester.tap(finder);
        break;
      case GestureType.longPress:
        await longPress(tester, finder);
        break;
      case GestureType.swipeLeft:
        await swipeGesture(tester, finder, const Offset(-300, 0));
        break;
      case GestureType.swipeRight:
        await swipeGesture(tester, finder, const Offset(300, 0));
        break;
      case GestureType.swipeUp:
        await swipeGesture(tester, finder, const Offset(0, -300));
        break;
      case GestureType.swipeDown:
        await swipeGesture(tester, finder, const Offset(0, 300));
        break;
      case GestureType.pinch:
        // Pinch gesture implementation
        await tester.startGesture(tester.getCenter(finder));
        // Additional pinch logic would go here
        break;
    }
    await tester.pumpAndSettle();
  }

  /// Helper to verify responsive behavior
  static Future<void> testResponsiveDesign(
    WidgetTester tester,
    Widget widget,
    List<Size> testSizes,
  ) async {
    for (final size in testSizes) {
      await tester.binding.setSurfaceSize(size);
      await tester.pumpWidget(widget);
      await tester.pumpAndSettle();
      
      // Verify no overflow
      verifyNoOverflow(tester);
      
      // Log size for debugging
      print('Tested size: ${size.width}x${size.height}');
    }
  }

  /// Common test sizes for responsive testing
  static const List<Size> commonTestSizes = [
    Size(320, 568), // iPhone SE
    Size(375, 667), // iPhone 8
    Size(414, 896), // iPhone 11 Pro Max
    Size(360, 640), // Android small
    Size(411, 731), // Android medium
    Size(768, 1024), // iPad
    Size(1024, 768), // iPad landscape
  ];

  /// Helper to test with different text scales
  static Future<void> testTextScaling(
    WidgetTester tester,
    Widget widget,
    List<double> textScales,
  ) async {
    for (final scale in textScales) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaleFactor: scale),
          child: widget,
        ),
      );
      await tester.pumpAndSettle();
      
      verifyNoOverflow(tester);
      print('Tested text scale: $scale');
    }
  }

  /// Common text scales for accessibility testing
  static const List<double> commonTextScales = [
    0.8, // Small
    1.0, // Normal
    1.2, // Large
    1.5, // Extra Large
    2.0, // Accessibility Large
  ];
}

/// Enum for different gesture types
enum GestureType {
  tap,
  longPress,
  swipeLeft,
  swipeRight,
  swipeUp,
  swipeDown,
  pinch,
}

/// Custom exception for test timeouts
class TimeoutException implements Exception {
  final String message;
  final Duration timeout;
  
  TimeoutException(this.message, this.timeout);
  
  @override
  String toString() => 'TimeoutException: $message (timeout: $timeout)';
}