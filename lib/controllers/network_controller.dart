import 'dart:async';
import 'package:flutter/material.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import '../models/memory_model.dart';
import '../services/api_service.dart';
import '../services/sync_service.dart';

// TODO: Add connectivity_plus dependency to pubspec.yaml:
// dependencies:
//   connectivity_plus: ^5.0.0

/// Enum for network connection types
enum NetworkType {
  wifi,
  mobile,
  ethernet,
  none,
  unknown,
}

/// Enum for network quality levels
enum NetworkQuality {
  excellent,  // Fast, reliable connection
  good,       // Normal connection
  poor,       // Slow or unstable
  offline,    // No connection
}

/// Model for network status information
class NetworkStatus {
  final bool isOnline;
  final NetworkType type;
  final NetworkQuality quality;
  final DateTime lastChecked;
  final bool backendReachable;
  final int? latency; // in milliseconds

  NetworkStatus({
    required this.isOnline,
    required this.type,
    required this.quality,
    required this.lastChecked,
    required this.backendReachable,
    this.latency,
  });

  @override
  String toString() => 'NetworkStatus(online: $isOnline, type: $type, quality: $quality, backend: $backendReachable)';
}

/// Model for queued operations
class QueuedOperation {
  final String id;
  final String type;
  final Map<String, dynamic> data;
  final DateTime timestamp;
  final int retryCount;
  final int maxRetries;
  final Duration retryDelay;

  QueuedOperation({
    required this.id,
    required this.type,
    required this.data,
    required this.timestamp,
    this.retryCount = 0,
    this.maxRetries = 3,
    this.retryDelay = const Duration(seconds: 30),
  });

  QueuedOperation copyWith({
    int? retryCount,
    Duration? retryDelay,
  }) {
    return QueuedOperation(
      id: id,
      type: type,
      data: data,
      timestamp: timestamp,
      retryCount: retryCount ?? this.retryCount,
      maxRetries: maxRetries,
      retryDelay: retryDelay ?? this.retryDelay,
    );
  }

  bool get canRetry => retryCount < maxRetries;
  bool get isExpired => DateTime.now().difference(timestamp).inHours > 24;
}

/// Comprehensive network state management controller
class NetworkController extends ChangeNotifier {
  static final NetworkController _instance = NetworkController._internal();
  factory NetworkController() => _instance;
  NetworkController._internal();

  final Connectivity _connectivity = Connectivity();
  final SyncService _syncService = SyncService();

  // State management
  NetworkStatus _currentStatus = NetworkStatus(
    isOnline: false,
    type: NetworkType.none,
    quality: NetworkQuality.offline,
    lastChecked: DateTime.now(),
    backendReachable: false,
  );

  final List<QueuedOperation> _operationQueue = [];
  Timer? _connectivityTimer;
  Timer? _retryTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  bool _isInitialized = false;
  bool _isProcessingQueue = false;

  // Configuration
  static const Duration _connectivityCheckInterval = Duration(seconds: 10);
  static const Duration _retryInterval = Duration(seconds: 30);
  static const int _maxQueueSize = 100;

  // Getters
  NetworkStatus get currentStatus => _currentStatus;
  bool get isOnline => _currentStatus.isOnline;
  bool get isBackendReachable => _currentStatus.backendReachable;
  NetworkType get networkType => _currentStatus.type;
  NetworkQuality get networkQuality => _currentStatus.quality;
  List<QueuedOperation> get queuedOperations => List.unmodifiable(_operationQueue);
  int get queueSize => _operationQueue.length;
  bool get isProcessingQueue => _isProcessingQueue;

  /// Initialize the network controller
  Future<void> initialize() async {
    if (_isInitialized) return;

    try {
      // Initial connectivity check
      await _performConnectivityCheck();

      // Start listening to connectivity changes
      _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
        _onConnectivityChanged,
        onError: (error) {
          print('Connectivity stream error: $error');
        },
      );

      // Start periodic connectivity checks
      _startPeriodicChecks();

      // Start retry timer for failed operations
      _startRetryTimer();

      // Initialize sync service
      await _syncService.initialize();

      _isInitialized = true;
      print('NetworkController initialized successfully');

    } catch (e) {
      print('Failed to initialize NetworkController: $e');
      throw Exception('NetworkController initialization failed: $e');
    }
  }

  /// Monitor connectivity status continuously
  void startConnectivityMonitoring() {
    if (!_isInitialized) {
      throw Exception('NetworkController must be initialized first');
    }

    print('Started continuous connectivity monitoring');
    _performConnectivityCheck();
  }

  /// Stop connectivity monitoring
  void stopConnectivityMonitoring() {
    _connectivityTimer?.cancel();
    _retryTimer?.cancel();
    print('Stopped connectivity monitoring');
  }

  /// Manage online/offline state transitions
  Future<void> _onConnectivityChanged(List<ConnectivityResult> results) async {
    final result = results.isNotEmpty ? results.first : ConnectivityResult.none;
    print('Connectivity changed to: $result');

    final wasOnline = _currentStatus.isOnline;
    await _performConnectivityCheck();
    final isNowOnline = _currentStatus.isOnline;

    // Handle state transitions
    if (!wasOnline && isNowOnline) {
      print('Device came online - processing queued operations');
      await _onDeviceCameOnline();
    } else if (wasOnline && !isNowOnline) {
      print('Device went offline');
      await _onDeviceWentOffline();
    }

    notifyListeners();
  }

  /// Queue operations for offline execution
  Future<String> queueOperation({
    required String type,
    required Map<String, dynamic> data,
    int maxRetries = 3,
    Duration retryDelay = const Duration(seconds: 30),
  }) async {
    // Clean up expired operations first
    _cleanupExpiredOperations();

    // Check queue size limits
    if (_operationQueue.length >= _maxQueueSize) {
      throw Exception('Operation queue is full (${_maxQueueSize} operations)');
    }

    final operation = QueuedOperation(
      id: '${type}_${DateTime.now().millisecondsSinceEpoch}',
      type: type,
      data: data,
      timestamp: DateTime.now(),
      maxRetries: maxRetries,
      retryDelay: retryDelay,
    );

    _operationQueue.add(operation);
    print('Queued operation: ${operation.type} (${operation.id})');

    // Try to process immediately if online
    if (isOnline && !_isProcessingQueue) {
      _processQueue();
    }

    notifyListeners();
    return operation.id;
  }

  /// Process queued operations with automatic retry
  Future<void> _processQueue() async {
    if (_isProcessingQueue || _operationQueue.isEmpty) return;

    _isProcessingQueue = true;
    print('Processing operation queue (${_operationQueue.length} operations)');

    final operationsToProcess = List<QueuedOperation>.from(_operationQueue);
    final successfulOperations = <QueuedOperation>[];
    final failedOperations = <QueuedOperation>[];

    for (final operation in operationsToProcess) {
      try {
        final success = await _executeOperation(operation);
        
        if (success) {
          successfulOperations.add(operation);
          print('Operation ${operation.id} executed successfully');
        } else {
          if (operation.canRetry) {
            final retryOperation = operation.copyWith(
              retryCount: operation.retryCount + 1,
              retryDelay: Duration(
                milliseconds: (operation.retryDelay.inMilliseconds * 1.5).round(),
              ),
            );
            failedOperations.add(retryOperation);
            print('Operation ${operation.id} failed, will retry (${retryOperation.retryCount}/${retryOperation.maxRetries})');
          } else {
            print('Operation ${operation.id} failed permanently (max retries exceeded)');
          }
        }
      } catch (e) {
        print('Error executing operation ${operation.id}: $e');
        if (operation.canRetry) {
          failedOperations.add(operation.copyWith(retryCount: operation.retryCount + 1));
        }
      }
    }

    // Update queue
    _operationQueue.clear();
    _operationQueue.addAll(failedOperations);

    print('Queue processed: ${successfulOperations.length} successful, ${failedOperations.length} failed/retrying');

    _isProcessingQueue = false;
    notifyListeners();
  }

  /// Execute a single operation
  Future<bool> _executeOperation(QueuedOperation operation) async {
    try {
      switch (operation.type) {
        case 'save_memory':
          return await _executeSaveMemory(operation.data);
        case 'sync_memory':
          return await _executeSyncMemory(operation.data);
        case 'search_query':
          return await _executeSearchQuery(operation.data);
        default:
          print('Unknown operation type: ${operation.type}');
          return false;
      }
    } catch (e) {
      print('Operation execution failed: $e');
      return false;
    }
  }

  /// Get network statistics and diagnostics
  Future<NetworkDiagnostics> getDiagnostics() async {
    final queueStats = _getQueueStats();
    final connectivityHistory = await _getConnectivityHistory();

    return NetworkDiagnostics(
      currentStatus: _currentStatus,
      queueStats: queueStats,
      connectivityHistory: connectivityHistory,
      lastSyncTime: await _getLastSyncTime(),
      averageLatency: await _calculateAverageLatency(),
    );
  }

  /// Force immediate connectivity check
  Future<NetworkStatus> forceConnectivityCheck() async {
    print('Forcing connectivity check...');
    await _performConnectivityCheck();
    notifyListeners();
    return _currentStatus;
  }

  /// Clear operation queue (use with caution)
  void clearQueue() {
    final count = _operationQueue.length;
    _operationQueue.clear();
    print('Cleared operation queue ($count operations removed)');
    notifyListeners();
  }

  // Private helper methods

  Future<void> _performConnectivityCheck() async {
    try {
      // Check basic connectivity
      final connectivityResults = await _connectivity.checkConnectivity();
      final connectivityResult = connectivityResults.isNotEmpty ? connectivityResults.first : ConnectivityResult.none;
      final networkType = _mapConnectivityResult(connectivityResult);
      
      bool isOnline = networkType != NetworkType.none;
      bool backendReachable = false;
      int? latency;
      
      if (isOnline) {
        // Test backend reachability and measure latency
        try {
          final backendStartTime = DateTime.now();
          backendReachable = await ApiService.checkHealth();
          latency = DateTime.now().difference(backendStartTime).inMilliseconds;
        } catch (e) {
          print('Backend health check failed: $e');
          backendReachable = false;
        }
      }

      final quality = _determineNetworkQuality(isOnline, latency);

      _currentStatus = NetworkStatus(
        isOnline: isOnline,
        type: networkType,
        quality: quality,
        lastChecked: DateTime.now(),
        backendReachable: backendReachable,
        latency: latency,
      );

      print('Connectivity check completed: $_currentStatus');

    } catch (e) {
      print('Connectivity check failed: $e');
      _currentStatus = NetworkStatus(
        isOnline: false,
        type: NetworkType.unknown,
        quality: NetworkQuality.offline,
        lastChecked: DateTime.now(),
        backendReachable: false,
      );
    }
  }

  NetworkType _mapConnectivityResult(ConnectivityResult result) {
    switch (result) {
      case ConnectivityResult.wifi:
        return NetworkType.wifi;
      case ConnectivityResult.mobile:
        return NetworkType.mobile;
      case ConnectivityResult.ethernet:
        return NetworkType.ethernet;
      case ConnectivityResult.none:
        return NetworkType.none;
      default:
        return NetworkType.unknown;
    }
  }

  NetworkQuality _determineNetworkQuality(bool isOnline, int? latency) {
    if (!isOnline) return NetworkQuality.offline;
    if (latency == null) return NetworkQuality.good;
    
    if (latency < 100) return NetworkQuality.excellent;
    if (latency < 500) return NetworkQuality.good;
    return NetworkQuality.poor;
  }

  void _startPeriodicChecks() {
    _connectivityTimer?.cancel();
    _connectivityTimer = Timer.periodic(_connectivityCheckInterval, (timer) {
      _performConnectivityCheck().then((_) => notifyListeners());
    });
  }

  void _startRetryTimer() {
    _retryTimer?.cancel();
    _retryTimer = Timer.periodic(_retryInterval, (timer) {
      if (isOnline && _operationQueue.isNotEmpty && !_isProcessingQueue) {
        _processQueue();
      }
    });
  }

  Future<void> _onDeviceCameOnline() async {
    // Trigger sync service
    _syncService.syncPendingMemories();
    
    // Process queued operations
    if (_operationQueue.isNotEmpty) {
      _processQueue();
    }
  }

  Future<void> _onDeviceWentOffline() async {
    // Stop any ongoing sync operations
    // Note: SyncService will handle this internally
  }

  void _cleanupExpiredOperations() {
    final initialCount = _operationQueue.length;
    _operationQueue.removeWhere((op) => op.isExpired);
    final removedCount = initialCount - _operationQueue.length;
    
    if (removedCount > 0) {
      print('Removed $removedCount expired operations from queue');
    }
  }

  // Operation execution methods
  Future<bool> _executeSaveMemory(Map<String, dynamic> data) async {
    try {
      final memory = ProcessedMemory.fromJson(data);
      final result = await ApiService.postMemory(memory);
      return result['success'] == true;
    } catch (e) {
      print('Failed to execute save memory operation: $e');
      return false;
    }
  }

  Future<bool> _executeSyncMemory(Map<String, dynamic> data) async {
    try {
      final result = await _syncService.syncPendingMemories();
      return result.success;
    } catch (e) {
      print('Failed to execute sync memory operation: $e');
      return false;
    }
  }

  Future<bool> _executeSearchQuery(Map<String, dynamic> data) async {
    try {
      final query = data['query'] as String;
      final results = await ApiService.getSearchResults(query);
      return results.isNotEmpty;
    } catch (e) {
      print('Failed to execute search query operation: $e');
      return false;
    }
  }

  // Diagnostic helper methods
  Map<String, int> _getQueueStats() {
    final stats = <String, int>{};
    for (final operation in _operationQueue) {
      stats[operation.type] = (stats[operation.type] ?? 0) + 1;
    }
    return stats;
  }

  Future<List<ConnectivityEvent>> _getConnectivityHistory() async {
    // This would typically load from persistent storage
    // For now, return empty list
    return [];
  }

  Future<DateTime?> _getLastSyncTime() async {
    // This would get the last sync time from sync service
    return null;
  }

  Future<double?> _calculateAverageLatency() async {
    // This would calculate average latency from stored measurements
    return _currentStatus.latency?.toDouble();
  }

  @override
  void dispose() {
    _connectivityTimer?.cancel();
    _retryTimer?.cancel();
    _connectivitySubscription?.cancel();
    super.dispose();
    print('NetworkController disposed');
  }
}

/// Model for network diagnostics information
class NetworkDiagnostics {
  final NetworkStatus currentStatus;
  final Map<String, int> queueStats;
  final List<ConnectivityEvent> connectivityHistory;
  final DateTime? lastSyncTime;
  final double? averageLatency;

  NetworkDiagnostics({
    required this.currentStatus,
    required this.queueStats,
    required this.connectivityHistory,
    this.lastSyncTime,
    this.averageLatency,
  });
}

/// Model for tracking connectivity events
class ConnectivityEvent {
  final DateTime timestamp;
  final NetworkType fromType;
  final NetworkType toType;
  final Duration? duration;

  ConnectivityEvent({
    required this.timestamp,
    required this.fromType,
    required this.toType,
    this.duration,
  });
}