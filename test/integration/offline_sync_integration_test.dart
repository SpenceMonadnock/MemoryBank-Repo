import 'package:flutter_test/flutter_test.dart';
import 'package:mockito/mockito.dart';
import 'package:mockito/annotations.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'dart:async';

// Import your app files
import 'package:memory_bank/controllers/memory_controller.dart';
import 'package:memory_bank/services/api_service.dart';
import 'package:memory_bank/services/storage_service.dart';
import 'package:memory_bank/services/database_helper.dart';
import 'package:memory_bank/services/network_controller.dart';
import 'package:memory_bank/services/sync_service.dart';
import 'package:memory_bank/models/memory_model.dart';

// Import test utilities
import '../utils/test_memory_factory.dart';
import '../utils/database_test_helper.dart';
import '../mocks/mock_services.dart';

// Generate mocks
@GenerateMocks([
  ApiService,
  NetworkController,
  SyncService,
])
import 'offline_sync_integration_test.mocks.dart';

void main() {
  // Setup for testing with sqflite_ffi
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Offline/Online Integration Tests', () {
    late MemoryController memoryController;
    late MockApiService mockApiService;
    late MockNetworkController mockNetworkController;
    late MockSyncService mockSyncService;
    late StorageService realStorageService;
    late DatabaseHelper realDatabaseHelper;
    late Database testDatabase;

    // Stream controllers for network state simulation
    late StreamController<bool> networkStateController;
    late StreamController<NetworkType> networkTypeController;

    setUp(() async {
      // Initialize real database components
      testDatabase = await DatabaseTestHelper.createTestDatabase();
      realDatabaseHelper = DatabaseHelper();
      realDatabaseHelper.setTestDatabase(testDatabase);
      realStorageService = StorageService();
      realStorageService.setDatabaseHelper(realDatabaseHelper);

      // Initialize mocks
      mockApiService = MockApiService();
      mockNetworkController = MockNetworkController();
      mockSyncService = MockSyncService();

      // Initialize stream controllers
      networkStateController = StreamController<bool>.broadcast();
      networkTypeController = StreamController<NetworkType>.broadcast();

      // Setup network controller mock behavior
      when(mockNetworkController.isConnected).thenReturn(true);
      when(mockNetworkController.networkType).thenReturn(NetworkType.wifi);
      when(mockNetworkController.connectionStream)
          .thenAnswer((_) => networkStateController.stream);
      when(mockNetworkController.networkTypeStream)
          .thenAnswer((_) => networkTypeController.stream);

      // Initialize controller with services
      memoryController = MemoryController();
      memoryController.setApiService(mockApiService);
      memoryController.setStorageService(realStorageService);
      memoryController.setNetworkController(mockNetworkController);
      memoryController.setSyncService(mockSyncService);
    });

    tearDown(() async {
      await networkStateController.close();
      await networkTypeController.close();
      await DatabaseTestHelper.cleanupTestDatabase();
      memoryController.dispose();
    });

    group('Offline Memory Creation and Queueing', () {
      test('should create memory offline and queue for sync', () async {
        // Arrange - Set offline state
        when(mockNetworkController.isConnected).thenReturn(false);
        when(mockSyncService.queueForSync(any)).thenAnswer((_) async {});
        when(mockSyncService.pendingSyncCount).thenReturn(1);

        final testMemory = TestMemoryFactory.createTestMemory(
          text: 'Offline memory creation test',
        );

        // Mock offline AI processing (using local/cached processing)
        when(mockApiService.processInput(any))
            .thenAnswer((_) async => testMemory);

        // Act
        memoryController.updateCurrentText('Offline memory creation test');
        await memoryController.processWithAI();
        await memoryController.saveCurrentMemory();

        // Assert
        expect(memoryController.lastOperationSuccess, isTrue);
        expect(memoryController.errorMessage, isEmpty);

        // Verify memory was saved locally
        final localMemories = await realStorageService.getAllMemories();
        expect(localMemories.length, equals(1));
        expect(localMemories.first.rawText, equals('Offline memory creation test'));

        // Verify memory was queued for sync
        verify(mockSyncService.queueForSync(any)).called(1);
        expect(mockSyncService.pendingSyncCount, equals(1));
      });

      test('should handle multiple offline memories in queue', () async {
        // Arrange - Set offline state
        when(mockNetworkController.isConnected).thenReturn(false);
        final queuedMemories = <ProcessedMemory>[];
        
        when(mockSyncService.queueForSync(any)).thenAnswer((invocation) async {
          queuedMemories.add(invocation.positionalArguments[0] as ProcessedMemory);
        });
        when(mockSyncService.pendingSyncCount).thenAnswer((_) => queuedMemories.length);

        // Create multiple memories offline
        final testMemories = TestMemoryFactory.createTestMemories(5);
        
        for (int i = 0; i < testMemories.length; i++) {
          when(mockApiService.processInput(testMemories[i].rawText))
              .thenAnswer((_) async => testMemories[i]);
        }

        // Act - Create memories while offline
        for (final memory in testMemories) {
          memoryController.updateCurrentText(memory.rawText);
          await memoryController.processWithAI();
          await memoryController.saveCurrentMemory();
        }

        // Assert
        expect(mockSyncService.pendingSyncCount, equals(5));
        
        // Verify all memories saved locally
        final localMemories = await realStorageService.getAllMemories();
        expect(localMemories.length, equals(5));
        
        // Verify all queued for sync
        verify(mockSyncService.queueForSync(any)).called(5);
      });

      test('should persist queue across app restarts', () async {
        // Arrange - Set offline state
        when(mockNetworkController.isConnected).thenReturn(false);
        final persistedQueue = <ProcessedMemory>[];
        
        when(mockSyncService.queueForSync(any)).thenAnswer((invocation) async {
          persistedQueue.add(invocation.positionalArguments[0] as ProcessedMemory);
        });
        when(mockSyncService.getPendingMemories()).thenReturn(persistedQueue);
        when(mockSyncService.pendingSyncCount).thenAnswer((_) => persistedQueue.length);

        final testMemory = TestMemoryFactory.createTestMemory(
          text: 'Persistence test memory',
        );

        when(mockApiService.processInput(any))
            .thenAnswer((_) async => testMemory);

        // Act - Create memory offline
        memoryController.updateCurrentText('Persistence test memory');
        await memoryController.processWithAI();
        await memoryController.saveCurrentMemory();

        // Simulate app restart by recreating controller
        memoryController.dispose();
        memoryController = MemoryController();
        memoryController.setSyncService(mockSyncService);
        
        // Initialize from persisted state
        await memoryController.initializeOfflineQueue();

        // Assert
        expect(mockSyncService.pendingSyncCount, equals(1));
        verify(mockSyncService.getPendingMemories()).called(1);
      });

      test('should handle offline processing with limited AI capabilities', () async {
        // Arrange - Set offline state with limited processing
        when(mockNetworkController.isConnected).thenReturn(false);
        when(mockSyncService.queueForSync(any)).thenAnswer((_) async {});

        // Mock limited offline AI processing
        when(mockApiService.processInput(any)).thenAnswer((invocation) async {
          final input = invocation.positionalArguments[0] as String;
          return ProcessedMemory(
            rawText: input,
            summary: input, // Limited processing - just copy input
            categories: ['Offline'], // Generic category
            reminder: 'Review when online',
            reminders: [],
            timestamp: DateTime.now(),
            similarityScore: 0.0,
            isProcessed: false, // Mark as needs online processing
          );
        });

        // Act
        memoryController.updateCurrentText('Complex memory needing full AI processing');
        await memoryController.processWithAI();
        await memoryController.saveCurrentMemory();

        // Assert
        final localMemories = await realStorageService.getAllMemories();
        expect(localMemories.length, equals(1));
        expect(localMemories.first.isProcessed, isFalse);
        expect(localMemories.first.categories, contains('Offline'));
        
        // Should be queued for reprocessing when online
        verify(mockSyncService.queueForSync(any)).called(1);
      });

      test('should indicate offline status to user', () async {
        // Arrange
        when(mockNetworkController.isConnected).thenReturn(false);
        when(mockSyncService.pendingSyncCount).thenReturn(3);

        // Act
        await memoryController.refreshOfflineStatus();

        // Assert
        expect(memoryController.isOffline, isTrue);
        expect(memoryController.pendingSyncCount, equals(3));
        expect(memoryController.offlineMessage, 
               equals('Working offline. 3 memories queued for sync.'));
      });
    });

    group('Online Sync of Queued Memories', () {
      test('should sync all queued memories when coming online', () async {
        // Arrange - Start offline with queued memories
        when(mockNetworkController.isConnected).thenReturn(false);
        final queuedMemories = TestMemoryFactory.createTestMemories(3);
        
        when(mockSyncService.getPendingMemories()).thenReturn(queuedMemories);
        when(mockSyncService.pendingSyncCount).thenReturn(queuedMemories.length);
        when(mockSyncService.isSyncing).thenReturn(false);

        // Setup sync success
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          // Simulate successful sync
          for (final memory in queuedMemories) {
            final processedMemory = memory.copyWith(
              summary: 'Online processed: ${memory.summary}',
              categories: ['Online', ...memory.categories],
              isProcessed: true,
            );
            
            // Mock API reprocessing
            when(mockApiService.processInput(memory.rawText))
                .thenAnswer((_) async => processedMemory);
          }
          return true;
        });

        // Act - Come online and trigger sync
        when(mockNetworkController.isConnected).thenReturn(true);
        networkStateController.add(true);
        
        await Future.delayed(Duration(milliseconds: 100)); // Allow stream processing
        await memoryController.syncPendingMemories();

        // Assert
        verify(mockSyncService.syncPendingMemories()).called(1);
        expect(memoryController.isSyncing, isFalse);
        expect(memoryController.syncError, isEmpty);
      });

      test('should handle partial sync failures gracefully', () async {
        // Arrange
        final queuedMemories = TestMemoryFactory.createTestMemories(5);
        when(mockSyncService.getPendingMemories()).thenReturn(queuedMemories);
        when(mockSyncService.pendingSyncCount).thenReturn(queuedMemories.length);

        // Mock partial failure - first 3 succeed, last 2 fail
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          // Simulate partial sync
          final failedMemories = queuedMemories.skip(3).toList();
          when(mockSyncService.getPendingMemories()).thenReturn(failedMemories);
          when(mockSyncService.pendingSyncCount).thenReturn(failedMemories.length);
          return false; // Indicates partial failure
        });

        // Act
        when(mockNetworkController.isConnected).thenReturn(true);
        await memoryController.syncPendingMemories();

        // Assert
        expect(memoryController.pendingSyncCount, equals(2)); // 2 failed
        expect(memoryController.syncError, contains('partially'));
        verify(mockSyncService.syncPendingMemories()).called(1);
      });

      test('should retry failed syncs with exponential backoff', () async {
        // Arrange
        final queuedMemories = TestMemoryFactory.createTestMemories(2);
        when(mockSyncService.getPendingMemories()).thenReturn(queuedMemories);
        when(mockSyncService.pendingSyncCount).thenReturn(queuedMemories.length);

        // Mock initial failures, then success
        when(mockSyncService.syncPendingMemories())
            .thenAnswer((_) async => false) // First attempt fails
            .thenAnswer((_) async => false) // Second attempt fails
            .thenAnswer((_) async => true);  // Third attempt succeeds

        when(mockNetworkController.isConnected).thenReturn(true);

        // Act - Trigger sync with retries
        await memoryController.syncWithRetry(maxRetries: 3);

        // Assert
        verify(mockSyncService.syncPendingMemories()).called(3);
        expect(memoryController.syncError, isEmpty);
      });

      test('should update local memories with server-processed versions', () async {
        // Arrange
        final localMemory = TestMemoryFactory.createTestMemory(
          text: 'Local memory for server processing',
        );
        await realStorageService.insertMemory(localMemory);

        final serverProcessedMemory = localMemory.copyWith(
          summary: 'Server-enhanced summary with advanced AI',
          categories: ['AI-Enhanced', 'Server-Processed'],
          reminder: 'Advanced server-generated reminder',
          reminders: [
            Reminder(
              title: 'Server-generated reminder',
              description: 'Created by advanced server AI',
              dueDate: DateTime.now().add(Duration(days: 3)),
              isCompleted: false,
            ),
          ],
          isProcessed: true,
        );

        when(mockSyncService.getPendingMemories()).thenReturn([localMemory]);
        when(mockApiService.processInput(localMemory.rawText))
            .thenAnswer((_) async => serverProcessedMemory);
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          // Update local storage with server version
          await realStorageService.updateMemory(serverProcessedMemory);
          return true;
        });

        // Act
        when(mockNetworkController.isConnected).thenReturn(true);
        await memoryController.syncPendingMemories();

        // Assert
        final updatedMemories = await realStorageService.getAllMemories();
        expect(updatedMemories.length, equals(1));
        
        final updatedMemory = updatedMemories.first;
        expect(updatedMemory.summary, equals('Server-enhanced summary with advanced AI'));
        expect(updatedMemory.categories, contains('AI-Enhanced'));
        expect(updatedMemory.isProcessed, isTrue);
      });

      test('should handle sync progress updates', () async {
        // Arrange
        final queuedMemories = TestMemoryFactory.createTestMemories(10);
        when(mockSyncService.getPendingMemories()).thenReturn(queuedMemories);
        
        final progressUpdates = <double>[];
        memoryController.onSyncProgress = (progress) {
          progressUpdates.add(progress);
        };

        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          // Simulate progress updates
          for (int i = 0; i <= 10; i++) {
            final progress = i / 10.0;
            memoryController.updateSyncProgress(progress);
            await Future.delayed(Duration(milliseconds: 10));
          }
          return true;
        });

        // Act
        when(mockNetworkController.isConnected).thenReturn(true);
        await memoryController.syncPendingMemories();

        // Assert
        expect(progressUpdates.length, greaterThan(5));
        expect(progressUpdates.first, equals(0.0));
        expect(progressUpdates.last, equals(1.0));
      });
    });

    group('Conflict Resolution During Sync', () {
      test('should resolve conflicts using server version by default', () async {
        // Arrange - Create memory that exists both locally and on server
        final originalMemory = TestMemoryFactory.createTestMemory(
          text: 'Conflict resolution test',
        );
        final memoryId = await realStorageService.insertMemory(originalMemory);

        // Local version (modified offline)
        final localVersion = originalMemory.copyWith(
          id: memoryId,
          summary: 'Local offline edit',
          categories: ['Local', 'Offline'],
        );
        await realStorageService.updateMemory(localVersion);

        // Server version (different modifications)
        final serverVersion = originalMemory.copyWith(
          id: memoryId,
          summary: 'Server online edit',
          categories: ['Server', 'Online'],
          reminder: 'Server-generated reminder',
        );

        // Mock conflict detection and resolution
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          // Simulate conflict detection
          final conflict = SyncConflict(
            localMemory: localVersion,
            serverMemory: serverVersion,
            conflictType: ConflictType.contentMismatch,
          );

          // Apply server-wins resolution
          await realStorageService.updateMemory(serverVersion);
          memoryController.recordResolvedConflict(conflict, ResolutionType.serverWins);
          return true;
        });

        // Act
        await memoryController.syncPendingMemories();

        // Assert
        final finalMemories = await realStorageService.getAllMemories();
        final resolvedMemory = finalMemories.firstWhere((m) => m.id == memoryId);
        
        expect(resolvedMemory.summary, equals('Server online edit'));
        expect(resolvedMemory.categories, contains('Server'));
        expect(memoryController.resolvedConflicts.length, equals(1));
      });

      test('should merge non-conflicting changes', () async {
        // Arrange
        final originalMemory = TestMemoryFactory.createTestMemory(
          text: 'Merge test memory',
        );
        final memoryId = await realStorageService.insertMemory(originalMemory);

        // Local changes (summary only)
        final localVersion = originalMemory.copyWith(
          id: memoryId,
          summary: 'Updated local summary',
        );

        // Server changes (categories and reminder only)
        final serverVersion = originalMemory.copyWith(
          id: memoryId,
          categories: ['Server', 'Enhanced'],
          reminder: 'Server reminder',
        );

        // Expected merged version
        final expectedMerged = originalMemory.copyWith(
          id: memoryId,
          summary: 'Updated local summary', // From local
          categories: ['Server', 'Enhanced'], // From server
          reminder: 'Server reminder', // From server
        );

        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          // Simulate intelligent merge
          await realStorageService.updateMemory(expectedMerged);
          return true;
        });

        // Act
        await realStorageService.updateMemory(localVersion);
        await memoryController.syncPendingMemories();

        // Assert
        final finalMemories = await realStorageService.getAllMemories();
        final mergedMemory = finalMemories.firstWhere((m) => m.id == memoryId);
        
        expect(mergedMemory.summary, equals('Updated local summary'));
        expect(mergedMemory.categories, containsAll(['Server', 'Enhanced']));
        expect(mergedMemory.reminder, equals('Server reminder'));
      });

      test('should handle timestamp-based conflict resolution', () async {
        // Arrange
        final baseTime = DateTime.now().subtract(Duration(hours: 2));
        
        final memory = TestMemoryFactory.createTestMemory(
          text: 'Timestamp conflict test',
        );
        final memoryId = await realStorageService.insertMemory(memory);

        // Local version (newer timestamp)
        final localVersion = memory.copyWith(
          id: memoryId,
          summary: 'Local newer edit',
          timestamp: baseTime.add(Duration(minutes: 30)),
        );

        // Server version (older timestamp)
        final serverVersion = memory.copyWith(
          id: memoryId,
          summary: 'Server older edit',
          timestamp: baseTime.add(Duration(minutes: 15)),
        );

        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          // Use timestamp-based resolution (newer wins)
          final winner = localVersion.timestamp.isAfter(serverVersion.timestamp)
              ? localVersion
              : serverVersion;
          
          await realStorageService.updateMemory(winner);
          return true;
        });

        // Act
        await memoryController.syncPendingMemories();

        // Assert
        final finalMemories = await realStorageService.getAllMemories();
        final resolvedMemory = finalMemories.firstWhere((m) => m.id == memoryId);
        
        expect(resolvedMemory.summary, equals('Local newer edit'));
      });

      test('should prompt user for manual conflict resolution when needed', () async {
        // Arrange
        final memory = TestMemoryFactory.createTestMemory();
        final memoryId = await realStorageService.insertMemory(memory);

        final localVersion = memory.copyWith(
          id: memoryId,
          summary: 'Significant local changes',
          categories: ['Important', 'Local'],
        );

        final serverVersion = memory.copyWith(
          id: memoryId,
          summary: 'Significant server changes',  
          categories: ['Critical', 'Server'],
        );

        // Mock complex conflict requiring user input
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          final conflict = SyncConflict(
            localMemory: localVersion,
            serverMemory: serverVersion,
            conflictType: ConflictType.manualResolutionRequired,
          );

          memoryController.addPendingConflict(conflict);
          return false; // Sync paused for user input
        });

        // Act
        await memoryController.syncPendingMemories();

        // Assert
        expect(memoryController.pendingConflicts.length, equals(1));
        expect(memoryController.syncStatus, equals(SyncStatus.conflictsPending));
        
        // User resolves conflict
        await memoryController.resolveConflict(
          memoryController.pendingConflicts.first,
          ResolutionType.useLocal,
        );

        expect(memoryController.pendingConflicts.length, equals(0));
      });
    });

    group('Network State Transitions', () {
      test('should handle online to offline transition', () async {
        // Arrange - Start online
        when(mockNetworkController.isConnected).thenReturn(true);
        memoryController.updateNetworkStatus(true);

        // Act - Go offline
        when(mockNetworkController.isConnected).thenReturn(false);
        networkStateController.add(false);
        
        await Future.delayed(Duration(milliseconds: 50));

        // Assert
        expect(memoryController.isOffline, isTrue);
        expect(memoryController.offlineMessage, contains('offline'));
        verify(mockSyncService.pauseSync()).called(1);
      });

      test('should handle offline to online transition', () async {
        // Arrange - Start offline
        when(mockNetworkController.isConnected).thenReturn(false);
        when(mockSyncService.pendingSyncCount).thenReturn(3);
        memoryController.updateNetworkStatus(false);

        // Mock successful sync when coming online
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async => true);

        // Act - Come online
        when(mockNetworkController.isConnected).thenReturn(true);
        networkStateController.add(true);
        
        await Future.delayed(Duration(milliseconds: 50));

        // Assert
        expect(memoryController.isOffline, isFalse);
        verify(mockSyncService.resumeSync()).called(1);
        verify(mockSyncService.syncPendingMemories()).called(1);
      });

      test('should handle network type changes (WiFi to Mobile)', () async {
        // Arrange - Start on WiFi
        when(mockNetworkController.networkType).thenReturn(NetworkType.wifi);
        when(mockSyncService.shouldSyncOnMobile()).thenReturn(false);

        // Act - Switch to mobile
        when(mockNetworkController.networkType).thenReturn(NetworkType.mobile);
        networkTypeController.add(NetworkType.mobile);
        
        await Future.delayed(Duration(milliseconds: 50));

        // Assert
        expect(memoryController.networkType, equals(NetworkType.mobile));
        verify(mockSyncService.pauseSync()).called(1); // Pause sync on mobile
      });

      test('should respect user sync preferences on mobile', () async {
        // Arrange - User allows mobile sync
        when(mockNetworkController.networkType).thenReturn(NetworkType.mobile);
        when(mockSyncService.shouldSyncOnMobile()).thenReturn(true);
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async => true);

        // Act
        networkTypeController.add(NetworkType.mobile);
        await Future.delayed(Duration(milliseconds: 50));

        // Assert
        verify(mockSyncService.syncPendingMemories()).called(1); // Should sync
      });

      test('should handle rapid network state changes', () async {
        // Arrange
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async => true);

        // Act - Rapid transitions
        for (int i = 0; i < 5; i++) {
          when(mockNetworkController.isConnected).thenReturn(i % 2 == 0);
          networkStateController.add(i % 2 == 0);
          await Future.delayed(Duration(milliseconds: 10));
        }
        
        await Future.delayed(Duration(milliseconds: 100));

        // Assert - Should stabilize and not cause issues
        expect(memoryController.isOffline, isFalse); // Should end up online
        // Sync should not be called excessively
        verify(mockSyncService.syncPendingMemories()).called(lessThan(4));
      });

      test('should detect network quality and adjust sync behavior', () async {
        // Arrange
        when(mockNetworkController.isConnected).thenReturn(true);
        when(mockNetworkController.networkType).thenReturn(NetworkType.mobile);
        when(mockNetworkController.getNetworkQuality()).thenAnswer((_) async => NetworkQuality.poor);

        // Act
        await memoryController.checkNetworkQuality();

        // Assert
        expect(memoryController.networkQuality, equals(NetworkQuality.poor));
        verify(mockSyncService.adjustSyncSettings(NetworkQuality.poor)).called(1);
      });
    });

    group('Sync Failure Recovery', () {
      test('should retry sync after network failure', () async {
        // Arrange
        when(mockSyncService.pendingSyncCount).thenReturn(2);
        
        // Mock network failure during sync
        when(mockSyncService.syncPendingMemories())
            .thenThrow(NetworkException('Connection timeout'))
            .thenAnswer((_) async => true); // Retry succeeds

        // Act
        await memoryController.syncWithRetry(maxRetries: 2);

        // Assert
        verify(mockSyncService.syncPendingMemories()).called(2);
        expect(memoryController.syncError, isEmpty);
      });

      test('should handle server error during sync', () async {
        // Arrange
        when(mockSyncService.syncPendingMemories())
            .thenThrow(ServerException('Internal server error'));

        // Act
        await memoryController.syncPendingMemories();

        // Assert
        expect(memoryController.syncError, contains('server error'));
        expect(memoryController.syncStatus, equals(SyncStatus.failed));
      });

      test('should preserve local data when sync fails', () async {
        // Arrange
        final localMemories = TestMemoryFactory.createTestMemories(3);
        for (final memory in localMemories) {
          await realStorageService.insertMemory(memory);
        }

        when(mockSyncService.syncPendingMemories())
            .thenThrow(Exception('Sync failed'));

        // Act
        await memoryController.syncPendingMemories();

        // Assert - Local data should be preserved
        final preservedMemories = await realStorageService.getAllMemories();
        expect(preservedMemories.length, equals(3));
        expect(memoryController.syncError, isNotEmpty);
      });

      test('should implement exponential backoff for retries', () async {
        // Arrange
        final retryTimes = <DateTime>[];
        
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          retryTimes.add(DateTime.now());
          throw Exception('Temporary failure');
        });

        // Act
        await memoryController.syncWithExponentialBackoff(maxRetries: 3);

        // Assert
        expect(retryTimes.length, equals(3));
        
        // Check exponential backoff timing
        if (retryTimes.length >= 2) {
          final timeBetweenRetries = retryTimes[1].difference(retryTimes[0]);
          expect(timeBetweenRetries.inMilliseconds, greaterThan(1000));
        }
      });

      test('should recover from corrupted sync state', () async {
        // Arrange - Corrupt sync state
        when(mockSyncService.getPendingMemories())
            .thenThrow(Exception('Sync state corrupted'));
        when(mockSyncService.resetSyncState()).thenAnswer((_) async {});
        when(mockSyncService.rebuildSyncQueue()).thenAnswer((_) async => 2);

        // Act
        await memoryController.recoverFromSyncCorruption();

        // Assert
        verify(mockSyncService.resetSyncState()).called(1);
        verify(mockSyncService.rebuildSyncQueue()).called(1);
        expect(memoryController.syncError, isEmpty);
      });

      test('should handle quota exceeded errors', () async {
        // Arrange
        when(mockSyncService.syncPendingMemories())
            .thenThrow(QuotaExceededException('Storage quota exceeded'));

        // Act
        await memoryController.syncPendingMemories();

        // Assert
        expect(memoryController.syncError, contains('quota exceeded'));
        expect(memoryController.syncStatus, equals(SyncStatus.quotaExceeded));
        
        // Should suggest cleanup options
        expect(memoryController.suggestedActions, contains('cleanup'));
      });

      test('should maintain sync integrity after partial failures', () async {
        // Arrange
        final queuedMemories = TestMemoryFactory.createTestMemories(5);
        when(mockSyncService.getPendingMemories()).thenReturn(queuedMemories);

        // Mock partial sync - some succeed, some fail
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async {
          // Simulate 3 out of 5 succeed
          final remainingMemories = queuedMemories.skip(3).toList();
          when(mockSyncService.getPendingMemories()).thenReturn(remainingMemories);
          when(mockSyncService.pendingSyncCount).thenReturn(remainingMemories.length);
          return false; // Indicates partial failure
        });

        // Act
        await memoryController.syncPendingMemories();

        // Assert
        expect(memoryController.pendingSyncCount, equals(2));
        expect(memoryController.syncStatus, equals(SyncStatus.partiallyFailed));
        
        // Should be able to retry remaining items
        when(mockSyncService.syncPendingMemories()).thenAnswer((_) async => true);
        await memoryController.retryFailedSyncs();
        
        expect(memoryController.pendingSyncCount, equals(0));
      });
    });
  });
}

// Additional classes for testing
enum NetworkType { wifi, mobile, ethernet }
enum NetworkQuality { excellent, good, fair, poor }
enum SyncStatus { idle, syncing, success, failed, partiallyFailed, conflictsPending, quotaExceeded }
enum ConflictType { contentMismatch, timestampConflict, manualResolutionRequired }
enum ResolutionType { useLocal, useServer, merge, serverWins }

class SyncConflict {
  final ProcessedMemory localMemory;
  final ProcessedMemory serverMemory;
  final ConflictType conflictType;

  SyncConflict({
    required this.localMemory,
    required this.serverMemory,
    required this.conflictType,
  });
}

class NetworkException implements Exception {
  final String message;
  NetworkException(this.message);
  @override
  String toString() => 'NetworkException: $message';
}

class ServerException implements Exception {
  final String message;
  ServerException(this.message);
  @override
  String toString() => 'ServerException: $message';
}

class QuotaExceededException implements Exception {
  final String message;
  QuotaExceededException(this.message);
  @override
  String toString() => 'QuotaExceededException: $message';
}