import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/memory_model.dart';
import '../services/storage_service.dart';
import '../services/api_service.dart';

// TODO: Add connectivity_plus dependency to pubspec.yaml:
// dependencies:
//   connectivity_plus: ^5.0.0

/// Enum for sync status tracking
enum SyncStatus {
  idle,
  syncing,
  success,
  failed,
  conflict,
}

/// Enum for conflict resolution strategies
enum ConflictResolution {
  keepLocal,    // Keep local version
  keepRemote,   // Use remote version
  merge,        // Attempt to merge both
  manual,       // Require manual resolution
}

/// Model for tracking sync operations
class SyncOperation {
  final String id;
  final ProcessedMemory memory;
  final SyncStatus status;
  final DateTime timestamp;
  final String? error;
  final int retryCount;

  SyncOperation({
    required this.id,
    required this.memory,
    required this.status,
    required this.timestamp,
    this.error,
    this.retryCount = 0,
  });

  SyncOperation copyWith({
    SyncStatus? status,
    String? error,
    int? retryCount,
  }) {
    return SyncOperation(
      id: id,
      memory: memory,
      status: status ?? this.status,
      timestamp: timestamp,
      error: error ?? this.error,
      retryCount: retryCount ?? this.retryCount,
    );
  }
}

/// Comprehensive sync service for offline-online synchronization
class SyncService {
  static final SyncService _instance = SyncService._internal();
  factory SyncService() => _instance;
  SyncService._internal();

  final StorageService _storageService = StorageService();
  final Connectivity _connectivity = Connectivity();
  
  // State management
  final StreamController<SyncStatus> _syncStatusController = StreamController<SyncStatus>.broadcast();
  final StreamController<List<SyncOperation>> _syncOperationsController = StreamController<List<SyncOperation>>.broadcast();
  
  Timer? _backgroundSyncTimer;
  bool _isInitialized = false;
  bool _isSyncing = false;
  ConnectivityResult _currentConnectivity = ConnectivityResult.none;
  
  // Sync queue and operations tracking
  final List<SyncOperation> _pendingOperations = [];
  final List<SyncOperation> _completedOperations = [];
  
  // Configuration
  static const Duration _syncInterval = Duration(minutes: 5);
  static const Duration _retryDelay = Duration(seconds: 30);
  static const int _maxRetries = 3;

  // Streams for external listening
  Stream<SyncStatus> get syncStatusStream => _syncStatusController.stream;
  Stream<List<SyncOperation>> get syncOperationsStream => _syncOperationsController.stream;
  
  // Getters
  bool get isOnline => _currentConnectivity != ConnectivityResult.none;
  bool get isSyncing => _isSyncing;
  SyncStatus get currentStatus => _isSyncing ? SyncStatus.syncing : SyncStatus.idle;
  List<SyncOperation> get pendingOperations => List.unmodifiable(_pendingOperations);
  List<SyncOperation> get completedOperations => List.unmodifiable(_completedOperations);

  /// Initialize the sync service
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Check initial connectivity
      final connectivityResults = await _connectivity.checkConnectivity();
      _currentConnectivity = connectivityResults.isNotEmpty ? connectivityResults.first : ConnectivityResult.none;
      
      // Listen for connectivity changes
      _connectivity.onConnectivityChanged.listen(_onConnectivityChanged);
      
      // Load pending sync operations from storage
      await _loadPendingOperations();
      
      // Start background sync timer
      _startBackgroundSync();
      
      _isInitialized = true;
      print('SyncService initialized successfully');
      
      // Perform initial sync if online
      if (isOnline) {
        _scheduleSync();
      }
      
    } catch (e) {
      print('Failed to initialize SyncService: $e');
    }
  }

  /// Check current connectivity status
  Future<bool> checkConnectivity() async {
    try {
      final connectivityResults = await _connectivity.checkConnectivity();
      _currentConnectivity = connectivityResults.isNotEmpty ? connectivityResults.first : ConnectivityResult.none;
      
      // Additional check by attempting to reach the backend
      if (_currentConnectivity != ConnectivityResult.none) {
        final isBackendReachable = await ApiService.checkHealth();
        return isBackendReachable;
      }
      
      return false;
    } catch (e) {
      print('Connectivity check failed: $e');
      return false;
    }
  }

  /// Sync pending memories to backend
  Future<SyncResult> syncPendingMemories() async {
    if (_isSyncing) {
      return SyncResult(
        success: false,
        message: 'Sync already in progress',
        syncedCount: 0,
        failedCount: 0,
      );
    }

    _isSyncing = true;
    _syncStatusController.add(SyncStatus.syncing);

    try {
      // Check connectivity first
      final isConnected = await checkConnectivity();
      if (!isConnected) {
        throw Exception('No internet connection available');
      }

      // Get all unsynced memories from local storage
      final unsyncedMemories = await _getUnsyncedMemories();
      
      if (unsyncedMemories.isEmpty) {
        return SyncResult(
          success: true,
          message: 'No memories to sync',
          syncedCount: 0,
          failedCount: 0,
        );
      }

      print('Starting sync of ${unsyncedMemories.length} memories');

      int syncedCount = 0;
      int failedCount = 0;
      final failedOperations = <SyncOperation>[];

      // Process each memory
      for (final memory in unsyncedMemories) {
        try {
          // Create sync operation
          final operation = SyncOperation(
            id: '${memory.id}_${DateTime.now().millisecondsSinceEpoch}',
            memory: memory,
            status: SyncStatus.syncing,
            timestamp: DateTime.now(),
          );

          _pendingOperations.add(operation);
          _syncOperationsController.add(_pendingOperations);

          // Attempt to sync memory
          final result = await ApiService.postMemory(memory);
          
          if (result['success'] == true) {
            // Mark as synced in local database
            await _markMemoryAsSynced(memory.id!, result['id']);
            
            // Update operation status
            final completedOperation = operation.copyWith(status: SyncStatus.success);
            _completedOperations.add(completedOperation);
            _pendingOperations.remove(operation);
            
            syncedCount++;
            print('Successfully synced memory ${memory.id}');
            
          } else {
            throw Exception(result['error'] ?? 'Unknown sync error');
          }
          
        } catch (e) {
          print('Failed to sync memory ${memory.id}: $e');
          
          // Create failed operation
          final failedOperation = SyncOperation(
            id: '${memory.id}_${DateTime.now().millisecondsSinceEpoch}',
            memory: memory,
            status: SyncStatus.failed,
            timestamp: DateTime.now(),
            error: e.toString(),
          );
          
          failedOperations.add(failedOperation);
          failedCount++;
        }
      }

      // Handle failed operations (schedule for retry)
      for (final failedOp in failedOperations) {
        _scheduleRetry(failedOp);
      }

      _syncOperationsController.add(_pendingOperations);

      final result = SyncResult(
        success: failedCount == 0,
        message: 'Synced $syncedCount, failed $failedCount',
        syncedCount: syncedCount,
        failedCount: failedCount,
      );

      _syncStatusController.add(failedCount == 0 ? SyncStatus.success : SyncStatus.failed);
      
      print('Sync completed: ${result.message}');
      return result;

    } catch (e) {
      print('Sync operation failed: $e');
      _syncStatusController.add(SyncStatus.failed);
      
      return SyncResult(
        success: false,
        message: 'Sync failed: ${e.toString()}',
        syncedCount: 0,
        failedCount: _pendingOperations.length,
      );
      
    } finally {
      _isSyncing = false;
    }
  }

  /// Handle conflict resolution between local and remote versions
  Future<ProcessedMemory> handleConflictResolution(
    ProcessedMemory localMemory,
    ProcessedMemory remoteMemory,
    ConflictResolution strategy,
  ) async {
    switch (strategy) {
      case ConflictResolution.keepLocal:
        print('Conflict resolved: keeping local version for memory ${localMemory.id}');
        return localMemory;
        
      case ConflictResolution.keepRemote:
        print('Conflict resolved: keeping remote version for memory ${localMemory.id}');
        await _storageService.updateMemory(localMemory.id!, remoteMemory);
        return remoteMemory;
        
      case ConflictResolution.merge:
        print('Conflict resolved: merging versions for memory ${localMemory.id}');
        return _mergeMemories(localMemory, remoteMemory);
        
      case ConflictResolution.manual:
        print('Conflict requires manual resolution for memory ${localMemory.id}');
        // In a real app, this would trigger a UI dialog
        // For now, we'll default to keeping local
        return localMemory;
    }
  }

  /// Mark memories as synced in local database
  Future<void> markMemoriesAsSynced(List<int> memoryIds) async {
    try {
      for (final id in memoryIds) {
        await _markMemoryAsSynced(id, null);
      }
      print('Marked ${memoryIds.length} memories as synced');
    } catch (e) {
      print('Failed to mark memories as synced: $e');
      throw Exception('Failed to update sync status: $e');
    }
  }

  /// Schedule background sync
  void _startBackgroundSync() {
    _backgroundSyncTimer?.cancel();
    
    _backgroundSyncTimer = Timer.periodic(_syncInterval, (timer) {
      if (isOnline && !_isSyncing) {
        print('Background sync triggered');
        _scheduleSync();
      }
    });
    
    print('Background sync scheduled every ${_syncInterval.inMinutes} minutes');
  }

  /// Stop background sync
  void stopBackgroundSync() {
    _backgroundSyncTimer?.cancel();
    _backgroundSyncTimer = null;
    print('Background sync stopped');
  }

  /// Force immediate sync
  Future<SyncResult> forcSync() async {
    print('Force sync requested');
    return await syncPendingMemories();
  }

  /// Get sync statistics
  Future<SyncStats> getSyncStats() async {
    try {
      final totalMemories = await _storageService.getMemoryCount();
      final unsyncedMemories = await _getUnsyncedMemories();
      final lastSyncTime = await _getLastSyncTime();
      
      return SyncStats(
        totalMemories: totalMemories,
        syncedMemories: totalMemories - unsyncedMemories.length,
        unsyncedMemories: unsyncedMemories.length,
        lastSyncTime: lastSyncTime,
        isOnline: isOnline,
        isSyncing: _isSyncing,
        pendingOperations: _pendingOperations.length,
      );
    } catch (e) {
      print('Failed to get sync stats: $e');
      return SyncStats(
        totalMemories: 0,
        syncedMemories: 0,
        unsyncedMemories: 0,
        lastSyncTime: null,
        isOnline: isOnline,
        isSyncing: _isSyncing,
        pendingOperations: _pendingOperations.length,
      );
    }
  }

  // Private helper methods

  void _onConnectivityChanged(List<ConnectivityResult> results) {
    final wasOnline = _currentConnectivity != ConnectivityResult.none;
    _currentConnectivity = results.isNotEmpty ? results.first : ConnectivityResult.none;
    final isNowOnline = _currentConnectivity != ConnectivityResult.none;
    
    print('Connectivity changed: $_currentConnectivity');
    
    // If just came online, trigger sync
    if (!wasOnline && isNowOnline) {
      print('Device came online - triggering sync');
      _scheduleSync();
    }
  }

  void _scheduleSync() {
    Future.delayed(const Duration(seconds: 2), () {
      if (isOnline && !_isSyncing) {
        syncPendingMemories();
      }
    });
  }

  void _scheduleRetry(SyncOperation operation) {
    if (operation.retryCount >= _maxRetries) {
      print('Max retries exceeded for operation ${operation.id}');
      return;
    }

    final retryOperation = operation.copyWith(
      retryCount: operation.retryCount + 1,
    );

    Timer(_retryDelay, () {
      if (isOnline && !_isSyncing) {
        print('Retrying sync operation ${operation.id} (attempt ${retryOperation.retryCount})');
        _pendingOperations.add(retryOperation);
        syncPendingMemories();
      }
    });
  }

  Future<List<ProcessedMemory>> _getUnsyncedMemories() async {
    // This would typically query memories where synced = false
    // For now, we'll return all memories as a placeholder
    final allMemories = await _storageService.getAllMemories();
    
    // Filter out already synced memories (you'd add a 'synced' field to your database)
    return allMemories.where((memory) => 
      memory.id != null // Only sync memories with IDs
    ).toList();
  }

  Future<void> _markMemoryAsSynced(int localId, String? remoteId) async {
    // This would update the memory record to mark it as synced
    // You'd need to add synced fields to your database schema
    print('Marking memory $localId as synced (remote ID: $remoteId)');
  }

  Future<DateTime?> _getLastSyncTime() async {
    // This would retrieve the last successful sync timestamp from storage
    // For now, return null as placeholder
    return null;
  }

  Future<void> _loadPendingOperations() async {
    // This would load any pending sync operations from persistent storage
    // For now, start with empty list
    _pendingOperations.clear();
  }

  ProcessedMemory _mergeMemories(ProcessedMemory local, ProcessedMemory remote) {
    // Merge strategy: prefer newer timestamp, combine categories and reminders
    final newerMemory = local.timestamp.isAfter(remote.timestamp) ? local : remote;
    final olderMemory = local.timestamp.isAfter(remote.timestamp) ? remote : local;
    
    return ProcessedMemory(
      id: local.id,
      rawText: newerMemory.rawText, // Use newer text
      summary: newerMemory.summary.isNotEmpty ? newerMemory.summary : olderMemory.summary,
      categories: [...local.categories, ...remote.categories].toSet().toList(), // Combine unique categories
      reminder: newerMemory.reminder.isNotEmpty ? newerMemory.reminder : olderMemory.reminder,
      reminders: [...local.reminders, ...remote.reminders], // Combine all reminders
      timestamp: newerMemory.timestamp, // Use newer timestamp
      similarityScore: (local.similarityScore + remote.similarityScore) / 2, // Average scores
      isProcessed: local.isProcessed || remote.isProcessed, // Use OR logic
    );
  }

  /// Dispose resources
  void dispose() {
    _backgroundSyncTimer?.cancel();
    _syncStatusController.close();
    _syncOperationsController.close();
    print('SyncService disposed');
  }
}

/// Result model for sync operations
class SyncResult {
  final bool success;
  final String message;
  final int syncedCount;
  final int failedCount;

  SyncResult({
    required this.success,
    required this.message,
    required this.syncedCount,
    required this.failedCount,
  });

  @override
  String toString() => 'SyncResult(success: $success, message: $message, synced: $syncedCount, failed: $failedCount)';
}

/// Statistics model for sync status
class SyncStats {
  final int totalMemories;
  final int syncedMemories;
  final int unsyncedMemories;
  final DateTime? lastSyncTime;
  final bool isOnline;
  final bool isSyncing;
  final int pendingOperations;

  SyncStats({
    required this.totalMemories,
    required this.syncedMemories,
    required this.unsyncedMemories,
    required this.lastSyncTime,
    required this.isOnline,
    required this.isSyncing,
    required this.pendingOperations,
  });

  double get syncPercentage => totalMemories > 0 ? (syncedMemories / totalMemories) * 100 : 0;

  @override
  String toString() => 'SyncStats(total: $totalMemories, synced: $syncedMemories, unsynced: $unsyncedMemories, online: $isOnline)';
}