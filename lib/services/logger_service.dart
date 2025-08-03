import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:collection';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:package_info_plus/package_info_plus.dart';

// TODO: Add dependencies to pubspec.yaml:
// dependencies:
//   path_provider: ^2.1.1
//   device_info_plus: ^9.1.0
//   package_info_plus: ^4.2.0

/// Enum for log levels with priority ordering
enum LogLevel {
  debug(0, 'DEBUG'),
  info(1, 'INFO'),
  warning(2, 'WARNING'),
  error(3, 'ERROR'),
  fatal(4, 'FATAL');

  const LogLevel(this.priority, this.name);
  final int priority;
  final String name;
}

/// Model for structured log entries
class LogEntry {
  final DateTime timestamp;
  final LogLevel level;
  final String message;
  final Map<String, dynamic>? metadata;
  final String? error;
  final String? stackTrace;
  final String? operation;
  final double? duration;
  final Map<String, dynamic> deviceInfo;

  LogEntry({
    required this.timestamp,
    required this.level,
    required this.message,
    this.metadata,
    this.error,
    this.stackTrace,
    this.operation,
    this.duration,
    required this.deviceInfo,
  });

  /// Convert log entry to JSON for storage/transmission
  Map<String, dynamic> toJson() {
    return {
      'timestamp': timestamp.toIso8601String(),
      'level': level.name,
      'message': message,
      'metadata': metadata,
      'error': error,
      'stackTrace': stackTrace,
      'operation': operation,
      'duration': duration,
      'deviceInfo': deviceInfo,
    };
  }

  /// Create log entry from JSON
  factory LogEntry.fromJson(Map<String, dynamic> json) {
    return LogEntry(
      timestamp: DateTime.parse(json['timestamp']),
      level: LogLevel.values.firstWhere((l) => l.name == json['level']),
      message: json['message'],
      metadata: json['metadata']?.cast<String, dynamic>(),
      error: json['error'],
      stackTrace: json['stackTrace'],
      operation: json['operation'],
      duration: json['duration']?.toDouble(),
      deviceInfo: json['deviceInfo']?.cast<String, dynamic>() ?? {},
    );
  }

  /// Format log entry for console output
  String toFormattedString() {
    final buffer = StringBuffer();
    buffer.write('[${timestamp.toIso8601String()}] ');
    buffer.write('[${level.name}] ');
    
    if (operation != null && duration != null) {
      buffer.write('[${operation}:${duration!.toStringAsFixed(2)}ms] ');
    } else if (operation != null) {
      buffer.write('[${operation}] ');
    }
    
    buffer.write(message);
    
    if (metadata != null && metadata!.isNotEmpty) {
      buffer.write(' | ${jsonEncode(metadata)}');
    }
    
    if (error != null) {
      buffer.write('\nError: $error');
    }
    
    if (stackTrace != null && kDebugMode) {
      buffer.write('\nStack Trace:\n$stackTrace');
    }
    
    return buffer.toString();
  }
}

/// Configuration for logger service
class LoggerConfig {
  final LogLevel minLevel;
  final bool enableFileLogging;
  final bool enableRemoteLogging;
  final bool enableConsoleLogging;
  final int maxLogBufferSize;
  final int maxLogFileSize;
  final int maxLogFiles;
  final Duration flushInterval;
  final String? remoteEndpoint;

  const LoggerConfig({
    this.minLevel = LogLevel.debug,
    this.enableFileLogging = true,
    this.enableRemoteLogging = false,
    this.enableConsoleLogging = true,
    this.maxLogBufferSize = 1000,
    this.maxLogFileSize = 5 * 1024 * 1024, // 5MB
    this.maxLogFiles = 5,
    this.flushInterval = const Duration(seconds: 30),
    this.remoteEndpoint,
  });
}

/// Centralized logging service for Memory Bank app
class LoggerService {
  static final LoggerService _instance = LoggerService._internal();
  factory LoggerService() => _instance;
  LoggerService._internal();

  // Configuration and state
  LoggerConfig _config = const LoggerConfig();
  bool _isInitialized = false;
  Map<String, dynamic> _deviceInfo = {};
  String? _appVersion;
  
  // Log storage
  final Queue<LogEntry> _logBuffer = Queue<LogEntry>();
  File? _currentLogFile;
  Timer? _flushTimer;
  
  // Performance monitoring
  final Map<String, Stopwatch> _activeTimers = {};
  final Map<String, List<double>> _performanceMetrics = {};

  /// Initialize the logger service
  Future<void> initialize({LoggerConfig? config}) async {
    if (_isInitialized) return;

    _config = config ?? const LoggerConfig();
    
    try {
      // Gather device information
      await _initializeDeviceInfo();
      
      // Setup file logging if enabled
      if (_config.enableFileLogging) {
        await _initializeFileLogging();
      }
      
      // Start periodic flush timer
      _startFlushTimer();
      
      _isInitialized = true;
      
      info('LoggerService initialized successfully', metadata: {
        'config': {
          'minLevel': _config.minLevel.name,
          'fileLogging': _config.enableFileLogging,
          'remoteLogging': _config.enableRemoteLogging,
          'bufferSize': _config.maxLogBufferSize,
        }
      });
      
    } catch (e, stackTrace) {
      // Fallback to console logging if initialization fails
      debugPrint('Logger initialization failed: $e');
      debugPrint('Stack trace: $stackTrace');
    }
  }

  /// Log debug message
  static void debug(String message, {Map<String, dynamic>? metadata}) {
    _instance._log(LogLevel.debug, message, metadata: metadata);
  }

  /// Log info message
  static void info(String message, {Map<String, dynamic>? metadata}) {
    _instance._log(LogLevel.info, message, metadata: metadata);
  }

  /// Log warning message
  static void warning(String message, {Map<String, dynamic>? metadata}) {
    _instance._log(LogLevel.warning, message, metadata: metadata);
  }

  /// Log error message
  static void error(String message, {Object? error, StackTrace? stackTrace, Map<String, dynamic>? metadata}) {
    _instance._log(
      LogLevel.error, 
      message, 
      metadata: metadata,
      error: error?.toString(),
      stackTrace: stackTrace?.toString(),
    );
  }

  /// Log fatal error message
  static void fatal(String message, {Object? error, StackTrace? stackTrace, Map<String, dynamic>? metadata}) {
    _instance._log(
      LogLevel.fatal, 
      message, 
      metadata: metadata,
      error: error?.toString(),
      stackTrace: stackTrace?.toString(),
    );
  }

  /// Start performance timer
  static Stopwatch startTimer(String operation) {
    final stopwatch = Stopwatch()..start();
    _instance._activeTimers[operation] = stopwatch;
    
    debug('Started timer for operation: $operation');
    return stopwatch;
  }

  /// End performance timer and log duration
  static void endTimer(Stopwatch timer, String operation) {
    timer.stop();
    final duration = timer.elapsedMilliseconds.toDouble();
    
    // Remove from active timers
    _instance._activeTimers.remove(operation);
    
    // Store performance metric
    _instance._performanceMetrics.putIfAbsent(operation, () => []).add(duration);
    
    // Log the performance
    _instance._log(
      LogLevel.info,
      'Operation completed',
      operation: operation,
      duration: duration,
      metadata: {
        'operation': operation,
        'duration_ms': duration,
        'duration_readable': '${duration.toStringAsFixed(2)}ms',
      },
    );
  }

  /// Track analytics event
  static void trackEvent(String event, Map<String, dynamic> properties) {
    _instance._log(
      LogLevel.info,
      'Analytics event: $event',
      metadata: {
        'event_type': 'analytics',
        'event_name': event,
        'properties': properties,
        'timestamp': DateTime.now().toIso8601String(),
      },
    );
  }

  /// Log app lifecycle events
  static void lifecycle(String event, {Map<String, dynamic>? metadata}) {
    _instance._log(
      LogLevel.info,
      'App lifecycle: $event',
      metadata: {
        'event_type': 'lifecycle',
        'lifecycle_event': event,
        ...?metadata,
      },
    );
  }

  /// Log user actions
  static void userAction(String action, {Map<String, dynamic>? metadata}) {
    _instance._log(
      LogLevel.info,
      'User action: $action',
      metadata: {
        'event_type': 'user_action',
        'action': action,
        ...?metadata,
      },
    );
  }

  /// Flush logs to storage/remote
  static Future<void> flushLogs() async {
    await _instance._flushLogs();
  }

  /// Get recent logs
  static Future<List<String>> getRecentLogs({int? limit}) async {
    return _instance._getRecentLogs(limit: limit);
  }

  /// Get performance metrics
  static Map<String, dynamic> getPerformanceMetrics() {
    return _instance._getPerformanceMetrics();
  }

  /// Clear all logs
  static Future<void> clearLogs() async {
    await _instance._clearLogs();
  }

  /// Export logs for support/debugging
  static Future<String> exportLogs() async {
    return _instance._exportLogs();
  }

  // Private implementation methods

  void _log(
    LogLevel level,
    String message, {
    Map<String, dynamic>? metadata,
    String? error,
    String? stackTrace,
    String? operation,
    double? duration,
  }) {
    // Check if logging is enabled for this level
    if (!_isInitialized || level.priority < _config.minLevel.priority) {
      return;
    }

    final logEntry = LogEntry(
      timestamp: DateTime.now(),
      level: level,
      message: message,
      metadata: metadata,
      error: error,
      stackTrace: stackTrace,
      operation: operation,
      duration: duration,
      deviceInfo: _deviceInfo,
    );

    // Add to buffer
    _logBuffer.add(logEntry);

    // Maintain buffer size
    while (_logBuffer.length > _config.maxLogBufferSize) {
      _logBuffer.removeFirst();
    }

    // Console logging
    if (_config.enableConsoleLogging) {
      if (kDebugMode) {
        debugPrint(logEntry.toFormattedString());
      }
    }

    // Immediate flush for fatal errors
    if (level == LogLevel.fatal) {
      _flushLogs();
    }
  }

  Future<void> _initializeDeviceInfo() async {
    try {
      final deviceInfoPlugin = DeviceInfoPlugin();
      final packageInfo = await PackageInfo.fromPlatform();
      
      _appVersion = packageInfo.version;
      
      if (Platform.isAndroid) {
        final androidInfo = await deviceInfoPlugin.androidInfo;
        _deviceInfo = {
          'platform': 'android',
          'model': androidInfo.model,
          'manufacturer': androidInfo.manufacturer,
          'version': androidInfo.version.release,
          'sdk': androidInfo.version.sdkInt,
          'app_version': _appVersion,
        };
      } else if (Platform.isIOS) {
        final iosInfo = await deviceInfoPlugin.iosInfo;
        _deviceInfo = {
          'platform': 'ios',
          'model': iosInfo.model,
          'name': iosInfo.name,
          'version': iosInfo.systemVersion,
          'app_version': _appVersion,
        };
      } else {
        _deviceInfo = {
          'platform': Platform.operatingSystem,
          'app_version': _appVersion,
        };
      }
    } catch (e) {
      _deviceInfo = {
        'platform': 'unknown',
        'error': e.toString(),
        'app_version': _appVersion ?? 'unknown',
      };
    }
  }

  Future<void> _initializeFileLogging() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final logsDir = Directory('${directory.path}/logs');
      
      if (!await logsDir.exists()) {
        await logsDir.create(recursive: true);
      }
      
      // Create new log file with timestamp
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      _currentLogFile = File('${logsDir.path}/memory_bank_$timestamp.log');
      
      // Clean up old log files
      await _cleanupOldLogFiles(logsDir);
      
    } catch (e) {
      debugPrint('Failed to initialize file logging: $e');
    }
  }

  Future<void> _cleanupOldLogFiles(Directory logsDir) async {
    try {
      final files = await logsDir.list().where((entity) => entity is File).cast<File>().toList();
      
      // Sort by modification time (newest first)
      files.sort((a, b) => b.lastModifiedSync().compareTo(a.lastModifiedSync()));
      
      // Keep only the newest files up to maxLogFiles
      if (files.length > _config.maxLogFiles) {
        for (int i = _config.maxLogFiles; i < files.length; i++) {
          try {
            await files[i].delete();
          } catch (e) {
            debugPrint('Failed to delete old log file: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('Failed to cleanup old log files: $e');
    }
  }

  void _startFlushTimer() {
    _flushTimer?.cancel();
    _flushTimer = Timer.periodic(_config.flushInterval, (_) {
      _flushLogs();
    });
  }

  Future<void> _flushLogs() async {
    if (_logBuffer.isEmpty) return;

    final logsToFlush = List<LogEntry>.from(_logBuffer);
    _logBuffer.clear();

    // Write to file
    if (_config.enableFileLogging && _currentLogFile != null) {
      await _writeLogsToFile(logsToFlush);
    }

    // Send to remote endpoint
    if (_config.enableRemoteLogging && _config.remoteEndpoint != null) {
      await _sendLogsToRemote(logsToFlush);
    }
  }

  Future<void> _writeLogsToFile(List<LogEntry> logs) async {
    try {
      if (_currentLogFile == null) return;

      // Check file size and rotate if necessary
      if (await _currentLogFile!.exists()) {
        final fileSize = await _currentLogFile!.length();
        if (fileSize > _config.maxLogFileSize) {
          await _rotateLogFile();
        }
      }

      // Write logs
      final sink = _currentLogFile!.openWrite(mode: FileMode.append);
      for (final log in logs) {
        sink.writeln(jsonEncode(log.toJson()));
      }
      await sink.close();

    } catch (e) {
      debugPrint('Failed to write logs to file: $e');
    }
  }

  Future<void> _rotateLogFile() async {
    try {
      final directory = await getApplicationDocumentsDirectory();
      final logsDir = Directory('${directory.path}/logs');
      
      final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
      _currentLogFile = File('${logsDir.path}/memory_bank_$timestamp.log');
      
      await _cleanupOldLogFiles(logsDir);
    } catch (e) {
      debugPrint('Failed to rotate log file: $e');
    }
  }

  Future<void> _sendLogsToRemote(List<LogEntry> logs) async {
    try {
      // This would implement remote logging to your backend
      // For now, just a placeholder
      debugPrint('Would send ${logs.length} logs to remote endpoint');
    } catch (e) {
      debugPrint('Failed to send logs to remote: $e');
    }
  }

  Future<List<String>> _getRecentLogs({int? limit}) async {
    final logs = _logBuffer.toList();
    final recentLogs = limit != null ? logs.take(limit) : logs;
    return recentLogs.map((log) => log.toFormattedString()).toList();
  }

  Map<String, dynamic> _getPerformanceMetrics() {
    final metrics = <String, dynamic>{};
    
    for (final entry in _performanceMetrics.entries) {
      final durations = entry.value;
      if (durations.isNotEmpty) {
        metrics[entry.key] = {
          'count': durations.length,
          'avg': durations.reduce((a, b) => a + b) / durations.length,
          'min': durations.reduce((a, b) => a < b ? a : b),
          'max': durations.reduce((a, b) => a > b ? a : b),
          'recent': durations.take(10).toList(),
        };
      }
    }
    
    return metrics;
  }

  Future<void> _clearLogs() async {
    _logBuffer.clear();
    _performanceMetrics.clear();
    _activeTimers.clear();
  }

  Future<String> _exportLogs() async {
    try {
      final allLogs = <LogEntry>[];
      
      // Add buffer logs
      allLogs.addAll(_logBuffer);
      
      // Add file logs if available
      if (_config.enableFileLogging && _currentLogFile != null && await _currentLogFile!.exists()) {
        final lines = await _currentLogFile!.readAsLines();
        for (final line in lines) {
          try {
            final json = jsonDecode(line) as Map<String, dynamic>;
            allLogs.add(LogEntry.fromJson(json));
          } catch (e) {
            // Skip invalid log entries
          }
        }
      }
      
      // Sort by timestamp
      allLogs.sort((a, b) => a.timestamp.compareTo(b.timestamp));
      
      // Convert to JSON
      final exportData = {
        'export_timestamp': DateTime.now().toIso8601String(),
        'app_version': _appVersion,
        'device_info': _deviceInfo,
        'performance_metrics': _getPerformanceMetrics(),
        'logs': allLogs.map((log) => log.toJson()).toList(),
      };
      
      return jsonEncode(exportData);
      
    } catch (e) {
      throw Exception('Failed to export logs: $e');
    }
  }

  /// Dispose logger service
  static Future<void> dispose() async {
    _instance._flushTimer?.cancel();
    await _instance._flushLogs();
    _instance._activeTimers.clear();
    _instance._performanceMetrics.clear();
    _instance._isInitialized = false;
  }
}