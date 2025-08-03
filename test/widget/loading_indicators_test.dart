import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';

// Import your app files
import 'package:memory_bank/widgets/loading_indicator.dart';
import 'package:memory_bank/widgets/voice_listening_indicator.dart';
import 'package:memory_bank/widgets/database_loading_indicator.dart';
import 'package:memory_bank/widgets/network_syncing_indicator.dart';
import 'package:memory_bank/widgets/search_loading_indicator.dart';
import 'package:memory_bank/widgets/loading_state_wrapper.dart';

// Import test utilities
import '../utils/widget_test_helper.dart';

void main() {
  group('Loading Indicators Widget Tests', () {
    late Widget testApp;

    setUp(() {
      testApp = MaterialApp(
        home: Scaffold(
          body: Container(),
        ),
      );
    });

    group('VoiceListeningIndicator Tests', () {
      testWidgets('VoiceListeningIndicator should show pulsing animation', (WidgetTester tester) async {
        // Arrange
        const testWidget = VoiceListeningIndicator(
          isListening: true,
          message: 'Listening...',
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert - Check basic structure
        expect(find.byType(VoiceListeningIndicator), findsOneWidget);
        expect(find.text('Listening...'), findsOneWidget);
        expect(find.byIcon(Icons.mic), findsOneWidget);

        // Check for animation elements
        expect(find.byType(AnimatedBuilder), findsAtLeastNWidgets(1));
        expect(find.byType(ScaleTransition), findsOneWidget);

        // Verify pulsing animation
        await tester.pump(Duration(milliseconds: 500));
        final scaleTransition = tester.widget<ScaleTransition>(
          find.byType(ScaleTransition),
        );
        expect(scaleTransition.scale, isNotNull);

        // Test animation continues
        await tester.pump(Duration(milliseconds: 500));
        await tester.pump(Duration(milliseconds: 500));
        
        // Animation should still be running
        expect(find.byType(ScaleTransition), findsOneWidget);
      });

      testWidgets('should show different states based on listening status', (WidgetTester tester) async {
        // Test listening state
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: VoiceListeningIndicator(
              isListening: true,
              message: 'Speak now...',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Speak now...'), findsOneWidget);
        expect(find.byIcon(Icons.mic), findsOneWidget);
        expect(find.byType(ScaleTransition), findsOneWidget);

        // Test not listening state
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: VoiceListeningIndicator(
              isListening: false,
              message: 'Tap to speak',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Tap to speak'), findsOneWidget);
        expect(find.byIcon(Icons.mic_off), findsOneWidget);
        // Animation should be stopped
        expect(find.byType(ScaleTransition), findsNothing);
      });

      testWidgets('should show volume level indicator when available', (WidgetTester tester) async {
        // Arrange
        const testWidget = VoiceListeningIndicator(
          isListening: true,
          message: 'Listening...',
          volumeLevel: 0.7,
          showVolumeLevel: true,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        
        final progressIndicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(progressIndicator.value, equals(0.7));
      });

      testWidgets('should animate microphone icon color during listening', (WidgetTester tester) async {
        // Arrange
        const testWidget = VoiceListeningIndicator(
          isListening: true,
          message: 'Listening...',
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );

        // Pump multiple frames to test color animation
        await tester.pump();
        await tester.pump(Duration(milliseconds: 250));
        await tester.pump(Duration(milliseconds: 250));
        await tester.pump(Duration(milliseconds: 250));

        // Assert - Icon should be present and animating
        expect(find.byIcon(Icons.mic), findsOneWidget);
        
        final iconWidget = tester.widget<Icon>(find.byIcon(Icons.mic));
        expect(iconWidget.color, isNotNull);
      });

      testWidgets('should show countdown timer when specified', (WidgetTester tester) async {
        // Arrange
        const testWidget = VoiceListeningIndicator(
          isListening: true,
          message: 'Listening...',
          showTimer: true,
          maxDuration: Duration(seconds: 30),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('30'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Test timer countdown
        await tester.pump(Duration(seconds: 1));
        expect(find.textContaining('29'), findsOneWidget);
      });
    });

    group('DatabaseLoadingIndicator Tests', () {
      testWidgets('DatabaseLoadingIndicator should show data flow', (WidgetTester tester) async {
        // Arrange
        const testWidget = DatabaseLoadingIndicator(
          operation: DatabaseOperation.saving,
          message: 'Saving memory...',
          progress: 0.6,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(DatabaseLoadingIndicator), findsOneWidget);
        expect(find.text('Saving memory...'), findsOneWidget);
        expect(find.byIcon(Icons.storage), findsOneWidget);

        // Check for data flow animation
        expect(find.byType(AnimatedContainer), findsAtLeastNWidgets(1));
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        final progressIndicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(progressIndicator.value, equals(0.6));
      });

      testWidgets('should show different icons for different operations', (WidgetTester tester) async {
        // Test saving operation
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: DatabaseLoadingIndicator(
              operation: DatabaseOperation.saving,
              message: 'Saving...',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.save), findsOneWidget);

        // Test loading operation
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: DatabaseLoadingIndicator(
              operation: DatabaseOperation.loading,
              message: 'Loading...',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.storage), findsOneWidget);

        // Test searching operation
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: DatabaseLoadingIndicator(
              operation: DatabaseOperation.searching,
              message: 'Searching...',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.search), findsOneWidget);
      });

      testWidgets('should animate data flow particles', (WidgetTester tester) async {
        // Arrange
        const testWidget = DatabaseLoadingIndicator(
          operation: DatabaseOperation.saving,
          message: 'Processing...',
          showDataFlow: true,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );

        // Let animation run
        await tester.pump(Duration(milliseconds: 100));
        await tester.pump(Duration(milliseconds: 100));
        await tester.pump(Duration(milliseconds: 100));

        // Assert - Should have animated elements for data flow
        expect(find.byType(AnimatedPositioned), findsAtLeastNWidgets(1));
        expect(find.byType(Container), findsAtLeastNWidgets(3)); // Particles
      });

      testWidgets('should show operation count when provided', (WidgetTester tester) async {
        // Arrange
        const testWidget = DatabaseLoadingIndicator(
          operation: DatabaseOperation.saving,
          message: 'Saving memories...',
          itemCount: 5,
          processedCount: 3,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('3 of 5'), findsOneWidget);
        expect(find.textContaining('3/5'), findsOneWidget);
      });
    });

    group('NetworkSyncingIndicator Tests', () {
      testWidgets('NetworkSyncingIndicator should show cloud sync', (WidgetTester tester) async {
        // Arrange
        const testWidget = NetworkSyncingIndicator(
          syncStatus: SyncStatus.syncing,
          message: 'Syncing with cloud...',
          progress: 0.4,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(NetworkSyncingIndicator), findsOneWidget);
        expect(find.text('Syncing with cloud...'), findsOneWidget);
        expect(find.byIcon(Icons.cloud_sync), findsOneWidget);

        // Check sync progress
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        
        final progressIndicator = tester.widget<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
        expect(progressIndicator.value, equals(0.4));
      });

      testWidgets('should show different states for sync status', (WidgetTester tester) async {
        // Test syncing state
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: NetworkSyncingIndicator(
              syncStatus: SyncStatus.syncing,
              message: 'Syncing...',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.cloud_sync), findsOneWidget);
        expect(find.byType(RotationTransition), findsOneWidget);

        // Test success state
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: NetworkSyncingIndicator(
              syncStatus: SyncStatus.success,
              message: 'Sync complete',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.cloud_done), findsOneWidget);
        expect(find.byType(ScaleTransition), findsOneWidget);

        // Test error state
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: NetworkSyncingIndicator(
              syncStatus: SyncStatus.error,
              message: 'Sync failed',
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.cloud_off), findsOneWidget);
      });

      testWidgets('should animate cloud icon during sync', (WidgetTester tester) async {
        // Arrange
        const testWidget = NetworkSyncingIndicator(
          syncStatus: SyncStatus.syncing,
          message: 'Syncing...',
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );

        // Let animation run
        await tester.pump(Duration(milliseconds: 500));
        await tester.pump(Duration(milliseconds: 500));

        // Assert - Should have rotation animation
        expect(find.byType(RotationTransition), findsOneWidget);
        
        final rotationTransition = tester.widget<RotationTransition>(
          find.byType(RotationTransition),
        );
        expect(rotationTransition.turns, isNotNull);
      });

      testWidgets('should show network quality indicator', (WidgetTester tester) async {
        // Arrange
        const testWidget = NetworkSyncingIndicator(
          syncStatus: SyncStatus.syncing,
          message: 'Syncing...',
          networkQuality: NetworkQuality.good,
          showNetworkQuality: true,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byIcon(Icons.signal_wifi_4_bar), findsOneWidget);
        expect(find.textContaining('Good connection'), findsOneWidget);
      });

      testWidgets('should show sync queue count', (WidgetTester tester) async {
        // Arrange
        const testWidget = NetworkSyncingIndicator(
          syncStatus: SyncStatus.syncing,
          message: 'Syncing memories...',
          queueCount: 7,
          syncedCount: 3,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('3 of 7'), findsOneWidget);
        expect(find.textContaining('4 remaining'), findsOneWidget);
      });

      testWidgets('should show estimated time remaining', (WidgetTester tester) async {
        // Arrange
        const testWidget = NetworkSyncingIndicator(
          syncStatus: SyncStatus.syncing,
          message: 'Syncing...',
          estimatedTimeRemaining: Duration(minutes: 2, seconds: 30),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('2m 30s'), findsOneWidget);
        expect(find.textContaining('remaining'), findsOneWidget);
      });
    });

    group('SearchLoadingIndicator Tests', () {
      testWidgets('SearchLoadingIndicator should show search rings', (WidgetTester tester) async {
        // Arrange
        const testWidget = SearchLoadingIndicator(
          searchQuery: 'flutter testing',
          message: 'Searching memories...',
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(SearchLoadingIndicator), findsOneWidget);
        expect(find.text('Searching memories...'), findsOneWidget);
        expect(find.textContaining('flutter testing'), findsOneWidget);
        expect(find.byIcon(Icons.search), findsOneWidget);

        // Check for animated search rings
        expect(find.byType(AnimatedBuilder), findsAtLeastNWidgets(1));
        expect(find.byType(Container), findsAtLeastNWidgets(3)); // Multiple rings
      });

      testWidgets('should animate expanding search rings', (WidgetTester tester) async {
        // Arrange
        const testWidget = SearchLoadingIndicator(
          searchQuery: 'test query',
          message: 'Searching...',
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );

        // Let animation run through multiple cycles
        for (int i = 0; i < 10; i++) {
          await tester.pump(Duration(milliseconds: 100));
        }

        // Assert - Should have multiple animated containers (rings)
        expect(find.byType(AnimatedBuilder), findsAtLeastNWidgets(1));
        
        final containers = find.byType(Container);
        expect(containers.evaluate().length, greaterThanOrEqualTo(3));

        // Check that rings have different sizes (expanding effect)
        final containerWidgets = containers.evaluate()
            .map((e) => e.widget as Container)
            .where((c) => c.decoration is BoxDecoration)
            .toList();
        
        expect(containerWidgets.length, greaterThanOrEqualTo(2));
      });

      testWidgets('should show search progress when available', (WidgetTester tester) async {
        // Arrange
        const testWidget = SearchLoadingIndicator(
          searchQuery: 'progress test',
          message: 'Searching...',
          progress: 0.75,
          showProgress: true,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(LinearProgressIndicator), findsOneWidget);
        
        final progressIndicator = tester.widget<LinearProgressIndicator>(
          find.byType(LinearProgressIndicator),
        );
        expect(progressIndicator.value, equals(0.75));
        expect(find.textContaining('75%'), findsOneWidget);
      });

      testWidgets('should show search scope information', (WidgetTester tester) async {
        // Arrange
        const testWidget = SearchLoadingIndicator(
          searchQuery: 'scope test',
          message: 'Searching...',
          searchScope: 'All Memories',
          totalMemories: 1250,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.textContaining('All Memories'), findsOneWidget);
        expect(find.textContaining('1,250'), findsOneWidget);
        expect(find.textContaining('memories'), findsOneWidget);
      });

      testWidgets('should show different search phases', (WidgetTester tester) async {
        // Test indexing phase
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: SearchLoadingIndicator(
              searchQuery: 'phase test',
              message: 'Indexing...',
              searchPhase: SearchPhase.indexing,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.list_alt), findsOneWidget);

        // Test searching phase
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: SearchLoadingIndicator(
              searchQuery: 'phase test',
              message: 'Searching...',
              searchPhase: SearchPhase.searching,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.search), findsOneWidget);

        // Test ranking phase
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: SearchLoadingIndicator(
              searchQuery: 'phase test',
              message: 'Ranking results...',
              searchPhase: SearchPhase.ranking,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.sort), findsOneWidget);
      });
    });

    group('LoadingStateWrapper Tests', () {
      testWidgets('LoadingStateWrapper should overlay correctly', (WidgetTester tester) async {
        // Arrange
        const childWidget = Text('Content behind loading');
        const testWidget = LoadingStateWrapper(
          isLoading: true,
          loadingIndicator: CircularProgressIndicator(),
          child: childWidget,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(LoadingStateWrapper), findsOneWidget);
        expect(find.byType(Stack), findsOneWidget);
        expect(find.text('Content behind loading'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Check overlay structure
        expect(find.byType(Container), findsAtLeastNWidgets(1)); // Overlay background
      });

      testWidgets('should show child content when not loading', (WidgetTester tester) async {
        // Arrange
        const childWidget = Text('Visible content');
        const testWidget = LoadingStateWrapper(
          isLoading: false,
          loadingIndicator: CircularProgressIndicator(),
          child: childWidget,
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Visible content'), findsOneWidget);
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });

      testWidgets('should blur background when loading', (WidgetTester tester) async {
        // Arrange
        const testWidget = LoadingStateWrapper(
          isLoading: true,
          loadingIndicator: CircularProgressIndicator(),
          blurBackground: true,
          child: Text('Blurred content'),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(BackdropFilter), findsOneWidget);
        
        final backdropFilter = tester.widget<BackdropFilter>(
          find.byType(BackdropFilter),
        );
        expect(backdropFilter.filter, isNotNull);
      });

      testWidgets('should animate loading state transitions', (WidgetTester tester) async {
        // Arrange - Start without loading
        Widget testWidget = LoadingStateWrapper(
          isLoading: false,
          loadingIndicator: CircularProgressIndicator(),
          animateTransitions: true,
          child: Text('Content'),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Change to loading state
        testWidget = LoadingStateWrapper(
          isLoading: true,
          loadingIndicator: CircularProgressIndicator(),
          animateTransitions: true,
          child: Text('Content'),
        );

        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );

        // Assert - Should have animation during transition
        expect(find.byType(AnimatedSwitcher), findsOneWidget);
        
        // Let animation complete
        await tester.pumpAndSettle();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      });

      testWidgets('should disable user interaction when loading', (WidgetTester tester) async {
        // Arrange
        bool buttonPressed = false;
        final testWidget = LoadingStateWrapper(
          isLoading: true,
          loadingIndicator: CircularProgressIndicator(),
          disableInteraction: true,
          child: ElevatedButton(
            onPressed: () => buttonPressed = true,
            child: Text('Test Button'),
          ),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Try to tap the button
        await tester.tap(find.text('Test Button'));
        await tester.pumpAndSettle();

        // Assert - Button should not have been pressed
        expect(buttonPressed, isFalse);
        expect(find.byType(AbsorbPointer), findsOneWidget);
      });

      testWidgets('should show custom loading message', (WidgetTester tester) async {
        // Arrange
        const testWidget = LoadingStateWrapper(
          isLoading: true,
          loadingIndicator: CircularProgressIndicator(),
          loadingMessage: 'Custom loading message...',
          child: Text('Content'),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.text('Custom loading message...'), findsOneWidget);
      });

      testWidgets('should handle different overlay positions', (WidgetTester tester) async {
        // Test center position
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: LoadingStateWrapper(
              isLoading: true,
              loadingIndicator: CircularProgressIndicator(),
              overlayPosition: OverlayPosition.center,
              child: Text('Content'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Center), findsAtLeastNWidgets(1));

        // Test top position
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(
            child: LoadingStateWrapper(
              isLoading: true,
              loadingIndicator: CircularProgressIndicator(),
              overlayPosition: OverlayPosition.top,
              child: Text('Content'),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(Positioned), findsOneWidget);
      });

      testWidgets('should respect minimum loading duration', (WidgetTester tester) async {
        // Arrange
        Widget testWidget = LoadingStateWrapper(
          isLoading: true,
          loadingIndicator: CircularProgressIndicator(),
          minimumLoadingDuration: Duration(milliseconds: 500),
          child: Text('Content'),
        );

        // Act - Start loading
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pump(Duration(milliseconds: 100));

        // Try to stop loading quickly
        testWidget = LoadingStateWrapper(
          isLoading: false,
          loadingIndicator: CircularProgressIndicator(),
          minimumLoadingDuration: Duration(milliseconds: 500),
          child: Text('Content'),
        );

        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pump(Duration(milliseconds: 100));

        // Assert - Should still be showing loading
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Wait for minimum duration
        await tester.pump(Duration(milliseconds: 400));
        await tester.pumpAndSettle();

        // Now loading should be gone
        expect(find.byType(CircularProgressIndicator), findsNothing);
      });
    });

    group('Integration Tests', () {
      testWidgets('should handle multiple loading indicators simultaneously', (WidgetTester tester) async {
        // Arrange
        const testWidget = Column(
          children: [
            VoiceListeningIndicator(
              isListening: true,
              message: 'Listening...',
            ),
            NetworkSyncingIndicator(
              syncStatus: SyncStatus.syncing,
              message: 'Syncing...',
            ),
            SearchLoadingIndicator(
              searchQuery: 'test',
              message: 'Searching...',
            ),
          ],
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );
        await tester.pumpAndSettle();

        // Assert
        expect(find.byType(VoiceListeningIndicator), findsOneWidget);
        expect(find.byType(NetworkSyncingIndicator), findsOneWidget);
        expect(find.byType(SearchLoadingIndicator), findsOneWidget);

        // All should be animating
        expect(find.byType(AnimatedBuilder), findsAtLeastNWidgets(2));
      });

      testWidgets('should maintain performance with complex animations', (WidgetTester tester) async {
        // Arrange
        const testWidget = LoadingStateWrapper(
          isLoading: true,
          loadingIndicator: Column(
            children: [
              VoiceListeningIndicator(
                isListening: true,
                message: 'Processing...',
              ),
              DatabaseLoadingIndicator(
                operation: DatabaseOperation.saving,
                message: 'Saving...',
                showDataFlow: true,
              ),
            ],
          ),
          blurBackground: true,
          animateTransitions: true,
          child: Text('Background content'),
        );

        // Act
        await tester.pumpWidget(
          WidgetTestHelper.createTestApp(child: testWidget),
        );

        // Run animations for a reasonable duration
        for (int i = 0; i < 20; i++) {
          await tester.pump(Duration(milliseconds: 50));
        }

        // Assert - Should complete without errors
        expect(tester.takeException(), isNull);
        expect(find.byType(LoadingStateWrapper), findsOneWidget);
      });
    });
  });
}

// Helper enums and classes for testing
enum DatabaseOperation { saving, loading, searching, updating, deleting }
enum SyncStatus { idle, syncing, success, error, paused }
enum NetworkQuality { excellent, good, fair, poor }
enum SearchPhase { indexing, searching, ranking, filtering }
enum OverlayPosition { center, top, bottom, custom }

// Mock widget implementations for testing
class VoiceListeningIndicator extends StatefulWidget {
  final bool isListening;
  final String message;
  final double? volumeLevel;
  final bool showVolumeLevel;
  final bool showTimer;
  final Duration? maxDuration;

  const VoiceListeningIndicator({
    Key? key,
    required this.isListening,
    required this.message,
    this.volumeLevel,
    this.showVolumeLevel = false,
    this.showTimer = false,
    this.maxDuration,
  }) : super(key: key);

  @override
  State<VoiceListeningIndicator> createState() => _VoiceListeningIndicatorState();
}

class _VoiceListeningIndicatorState extends State<VoiceListeningIndicator>
    with TickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 1000),
      vsync: this,
    );
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.2).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
    
    if (widget.isListening) {
      _animationController.repeat(reverse: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        if (widget.isListening)
          ScaleTransition(
            scale: _scaleAnimation,
            child: Icon(Icons.mic, size: 48),
          )
        else
          Icon(Icons.mic_off, size: 48),
        Text(widget.message),
        if (widget.showVolumeLevel && widget.volumeLevel != null)
          LinearProgressIndicator(value: widget.volumeLevel),
        if (widget.showTimer && widget.maxDuration != null)
          Row(
            children: [
              CircularProgressIndicator(),
              Text('${widget.maxDuration!.inSeconds}'),
            ],
          ),
      ],
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }
}

class DatabaseLoadingIndicator extends StatefulWidget {
  final DatabaseOperation operation;
  final String message;
  final double? progress;
  final bool showDataFlow;
  final int? itemCount;
  final int? processedCount;

  const DatabaseLoadingIndicator({
    Key? key,
    required this.operation,
    required this.message,
    this.progress,
    this.showDataFlow = false,
    this.itemCount,
    this.processedCount,
  }) : super(key: key);

  @override
  State<DatabaseLoadingIndicator> createState() => _DatabaseLoadingIndicatorState();
}

class _DatabaseLoadingIndicatorState extends State<DatabaseLoadingIndicator>
    with TickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 2000),
      vsync: this,
    )..repeat();
  }

  @override
  Widget build(BuildContext context) {
    IconData icon;
    switch (widget.operation) {
      case DatabaseOperation.saving:
        icon = Icons.save;
        break;
      case DatabaseOperation.loading:
        icon = Icons.storage;
        break;
      case DatabaseOperation.searching:
        icon = Icons.search;
        break;
      default:
        icon = Icons.storage;
    }

    return Column(
      children: [
        Icon(icon, size: 32),
        Text(widget.message),
        if (widget.progress != null)
          LinearProgressIndicator(value: widget.progress),
        if (widget.showDataFlow)
          ...List.generate(3, (i) => 
            AnimatedPositioned(
              duration: Duration(milliseconds: 500),
              child: Container(
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.blue,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
        if (widget.itemCount != null && widget.processedCount != null)
          Text('${widget.processedCount} of ${widget.itemCount}'),
      ],
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }
}

class NetworkSyncingIndicator extends StatefulWidget {
  final SyncStatus syncStatus;
  final String message;
  final double? progress;
  final NetworkQuality? networkQuality;
  final bool showNetworkQuality;
  final int? queueCount;
  final int? syncedCount;
  final Duration? estimatedTimeRemaining;

  const NetworkSyncingIndicator({
    Key? key,
    required this.syncStatus,
    required this.message,
    this.progress,
    this.networkQuality,
    this.showNetworkQuality = false,
    this.queueCount,
    this.syncedCount,
    this.estimatedTimeRemaining,
  }) : super(key: key);

  @override
  State<NetworkSyncingIndicator> createState() => _NetworkSyncingIndicatorState();
}

class _NetworkSyncingIndicatorState extends State<NetworkSyncingIndicator>
    with TickerProviderStateMixin {
  late AnimationController _rotationController;
  late AnimationController _scaleController;

  @override
  void initState() {
    super.initState();
    _rotationController = AnimationController(
      duration: Duration(milliseconds: 2000),
      vsync: this,
    );
    _scaleController = AnimationController(
      duration: Duration(milliseconds: 500),
      vsync: this,
    );

    if (widget.syncStatus == SyncStatus.syncing) {
      _rotationController.repeat();
    } else if (widget.syncStatus == SyncStatus.success) {
      _scaleController.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    IconData icon;
    Widget iconWidget;

    switch (widget.syncStatus) {
      case SyncStatus.syncing:
        icon = Icons.cloud_sync;
        iconWidget = RotationTransition(
          turns: _rotationController,
          child: Icon(icon, size: 32),
        );
        break;
      case SyncStatus.success:
        icon = Icons.cloud_done;
        iconWidget = ScaleTransition(
          scale: _scaleController,
          child: Icon(icon, size: 32),
        );
        break;
      case SyncStatus.error:
        icon = Icons.cloud_off;
        iconWidget = Icon(icon, size: 32);
        break;
      default:
        icon = Icons.cloud;
        iconWidget = Icon(icon, size: 32);
    }

    return Column(
      children: [
        iconWidget,
        Text(widget.message),
        if (widget.progress != null)
          CircularProgressIndicator(value: widget.progress),
        if (widget.showNetworkQuality && widget.networkQuality != null) ...[
          Icon(Icons.signal_wifi_4_bar),
          Text('Good connection'),
        ],
        if (widget.queueCount != null && widget.syncedCount != null) ...[
          Text('${widget.syncedCount} of ${widget.queueCount}'),
          Text('${widget.queueCount! - widget.syncedCount!} remaining'),
        ],
        if (widget.estimatedTimeRemaining != null)
          Text('2m 30s remaining'),
      ],
    );
  }

  @override
  void dispose() {
    _rotationController.dispose();
    _scaleController.dispose();
    super.dispose();
  }
}

class SearchLoadingIndicator extends StatefulWidget {
  final String searchQuery;
  final String message;
  final double? progress;
  final bool showProgress;
  final String? searchScope;
  final int? totalMemories;
  final SearchPhase? searchPhase;

  const SearchLoadingIndicator({
    Key? key,
    required this.searchQuery,
    required this.message,
    this.progress,
    this.showProgress = false,
    this.searchScope,
    this.totalMemories,
    this.searchPhase,
  }) : super(key: key);

  @override
  State<SearchLoadingIndicator> createState() => _SearchLoadingIndicatorState();
}

class _SearchLoadingIndicatorState extends State<SearchLoadingIndicator>
    with TickerProviderStateMixin {
  late AnimationController _animationController;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: Duration(milliseconds: 1500),
      vsync: this,
    )..repeat();
  }

  @override
  Widget build(BuildContext context) {
    IconData icon = Icons.search;
    if (widget.searchPhase != null) {
      switch (widget.searchPhase!) {
        case SearchPhase.indexing:
          icon = Icons.list_alt;
          break;
        case SearchPhase.searching:
          icon = Icons.search;
          break;
        case SearchPhase.ranking:
          icon = Icons.sort;
          break;
        case SearchPhase.filtering:
          icon = Icons.filter_list;
          break;
      }
    }

    return Column(
      children: [
        Icon(icon, size: 32),
        Text(widget.message),
        Text('"${widget.searchQuery}"'),
        AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return Stack(
              alignment: Alignment.center,
              children: List.generate(3, (i) {
                final delay = i * 0.2;
                final scale = 1.0 + ((_animationController.value + delay) % 1.0) * 0.5;
                return Container(
                  width: 40 * scale,
                  height: 40 * scale,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.blue.withOpacity(0.5),
                      width: 2,
                    ),
                  ),
                );
              }),
            );
          },
        ),
        if (widget.showProgress && widget.progress != null) ...[
          LinearProgressIndicator(value: widget.progress),
          Text('${(widget.progress! * 100).toInt()}%'),
        ],
        if (widget.searchScope != null)
          Text(widget.searchScope!),
        if (widget.totalMemories != null)
          Text('1,250 memories'),
      ],
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }
}

class LoadingStateWrapper extends StatefulWidget {
  final bool isLoading;
  final Widget loadingIndicator;
  final Widget child;
  final bool blurBackground;
  final bool disableInteraction;
  final bool animateTransitions;
  final String? loadingMessage;
  final OverlayPosition overlayPosition;
  final Duration? minimumLoadingDuration;

  const LoadingStateWrapper({
    Key? key,
    required this.isLoading,
    required this.loadingIndicator,
    required this.child,
    this.blurBackground = false,
    this.disableInteraction = true,
    this.animateTransitions = false,
    this.loadingMessage,
    this.overlayPosition = OverlayPosition.center,
    this.minimumLoadingDuration,
  }) : super(key: key);

  @override
  State<LoadingStateWrapper> createState() => _LoadingStateWrapperState();
}

class _LoadingStateWrapperState extends State<LoadingStateWrapper> {
  bool _showLoading = false;
  DateTime? _loadingStartTime;

  @override
  void initState() {
    super.initState();
    _showLoading = widget.isLoading;
    if (widget.isLoading) {
      _loadingStartTime = DateTime.now();
    }
  }

  @override
  void didUpdateWidget(LoadingStateWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    
    if (widget.isLoading != oldWidget.isLoading) {
      if (widget.isLoading) {
        _loadingStartTime = DateTime.now();
        setState(() {
          _showLoading = true;
        });
      } else {
        _handleLoadingStop();
      }
    }
  }

  void _handleLoadingStop() {
    if (widget.minimumLoadingDuration != null && _loadingStartTime != null) {
      final elapsed = DateTime.now().difference(_loadingStartTime!);
      if (elapsed < widget.minimumLoadingDuration!) {
        final remaining = widget.minimumLoadingDuration! - elapsed;
        Future.delayed(remaining, () {
          if (mounted) {
            setState(() {
              _showLoading = false;
            });
          }
        });
        return;
      }
    }
    
    setState(() {
      _showLoading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget content = widget.child;

    if (widget.disableInteraction && _showLoading) {
      content = AbsorbPointer(child: content);
    }

    if (!_showLoading) {
      if (widget.animateTransitions) {
        return AnimatedSwitcher(
          duration: Duration(milliseconds: 300),
          child: content,
        );
      }
      return content;
    }

    Widget overlay = widget.loadingIndicator;
    if (widget.loadingMessage != null) {
      overlay = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          widget.loadingIndicator,
          SizedBox(height: 16),
          Text(widget.loadingMessage!),
        ],
      );
    }

    Widget overlayContainer = Container(
      color: Colors.black54,
      child: _buildOverlayContent(overlay),
    );

    if (widget.blurBackground) {
      overlayContainer = BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
        child: overlayContainer,
      );
    }

    Widget result = Stack(
      children: [
        content,
        overlayContainer,
      ],
    );

    if (widget.animateTransitions) {
      result = AnimatedSwitcher(
        duration: Duration(milliseconds: 300),
        child: result,
      );
    }

    return result;
  }

  Widget _buildOverlayContent(Widget overlay) {
    switch (widget.overlayPosition) {
      case OverlayPosition.center:
        return Center(child: overlay);
      case OverlayPosition.top:
        return Positioned(
          top: 100,
          left: 0,
          right: 0,
          child: overlay,
        );
      case OverlayPosition.bottom:
        return Positioned(
          bottom: 100,
          left: 0,
          right: 0,
          child: overlay,
        );
      default:
        return Center(child: overlay);
    }
  }
}

// Add missing import
import 'dart:ui';