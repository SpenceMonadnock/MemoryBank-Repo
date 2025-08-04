import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Enum for different types of errors to customize dialog appearance
enum ErrorType {
  database,
  network,
  voice,
  general,
  permission,
  storage,
}

/// Reusable error dialog widget for consistent error handling across the app
class ErrorDialog extends StatelessWidget {
  final String title;
  final String message;
  final ErrorType errorType;
  final String? technicalDetails;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;
  final bool showCopyButton;

  const ErrorDialog({
    super.key,
    required this.title,
    required this.message,
    this.errorType = ErrorType.general,
    this.technicalDetails,
    this.onRetry,
    this.onDismiss,
    this.showCopyButton = false,
  });

  /// Factory constructor for database errors
  factory ErrorDialog.database({
    String? title,
    required String message,
    String? technicalDetails,
    VoidCallback? onRetry,
    VoidCallback? onDismiss,
  }) {
    return ErrorDialog(
      title: title ?? 'Database Error',
      message: message,
      errorType: ErrorType.database,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
      onDismiss: onDismiss,
      showCopyButton: true,
    );
  }

  /// Factory constructor for network errors
  factory ErrorDialog.network({
    String? title,
    required String message,
    String? technicalDetails,
    VoidCallback? onRetry,
    VoidCallback? onDismiss,
  }) {
    return ErrorDialog(
      title: title ?? 'Connection Error',
      message: message,
      errorType: ErrorType.network,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
      onDismiss: onDismiss,
      showCopyButton: true,
    );
  }

  /// Factory constructor for voice/speech errors
  factory ErrorDialog.voice({
    String? title,
    required String message,
    String? technicalDetails,
    VoidCallback? onRetry,
    VoidCallback? onDismiss,
  }) {
    return ErrorDialog(
      title: title ?? 'Voice Input Error',
      message: message,
      errorType: ErrorType.voice,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
      onDismiss: onDismiss,
    );
  }

  /// Factory constructor for permission errors
  factory ErrorDialog.permission({
    String? title,
    required String message,
    String? technicalDetails,
    VoidCallback? onRetry,
    VoidCallback? onDismiss,
  }) {
    return ErrorDialog(
      title: title ?? 'Permission Required',
      message: message,
      errorType: ErrorType.permission,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
      onDismiss: onDismiss,
    );
  }

  /// Factory constructor for storage errors
  factory ErrorDialog.storage({
    String? title,
    required String message,
    String? technicalDetails,
    VoidCallback? onRetry,
    VoidCallback? onDismiss,
  }) {
    return ErrorDialog(
      title: title ?? 'Storage Error',
      message: message,
      errorType: ErrorType.storage,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
      onDismiss: onDismiss,
      showCopyButton: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      title: Row(
        children: [
          Icon(
            _getErrorIcon(),
            color: _getErrorColor(context),
            size: 24,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                color: _getErrorColor(context),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (technicalDetails != null) ...[
            const SizedBox(height: 16),
            ExpansionTile(
              title: const Text(
                'Technical Details',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
              ),
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    technicalDetails!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                if (showCopyButton)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => _copyToClipboard(context),
                      icon: const Icon(Icons.copy, size: 16),
                      label: const Text('Copy'),
                      style: TextButton.styleFrom(
                        textStyle: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        if (onDismiss != null)
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              onDismiss?.call();
            },
            child: const Text('Dismiss'),
          ),
        if (onRetry != null)
          ElevatedButton(
            onPressed: () {
              Navigator.of(context).pop();
              onRetry?.call();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _getErrorColor(context),
              foregroundColor: Colors.white,
            ),
            child: const Text('Retry'),
          ),
        if (onRetry == null && onDismiss == null)
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
      ],
    );
  }

  /// Get appropriate icon for error type
  IconData _getErrorIcon() {
    switch (errorType) {
      case ErrorType.database:
        return Icons.storage;
      case ErrorType.network:
        return Icons.wifi_off;
      case ErrorType.voice:
        return Icons.mic_off;
      case ErrorType.permission:
        return Icons.security;
      case ErrorType.storage:
        return Icons.folder_off;
      case ErrorType.general:
        return Icons.error_outline;
    }
  }

  /// Get appropriate color for error type
  Color _getErrorColor(BuildContext context) {
    switch (errorType) {
      case ErrorType.database:
        return Colors.orange;
      case ErrorType.network:
        return Colors.blue;
      case ErrorType.voice:
        return Colors.purple;
      case ErrorType.permission:
        return Colors.amber;
      case ErrorType.storage:
        return Colors.brown;
      case ErrorType.general:
        return Theme.of(context).colorScheme.error;
    }
  }

  /// Copy technical details to clipboard
  void _copyToClipboard(BuildContext context) async {
    if (technicalDetails != null) {
      await Clipboard.setData(ClipboardData(text: technicalDetails!));
      
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Error details copied to clipboard'),
            duration: Duration(seconds: 2),
          ),
        );
      }
    }
  }
}

/// Utility class for showing error dialogs easily
class ErrorDialogHelper {
  /// Show a generic error dialog
  static Future<void> show(
    BuildContext context, {
    required String title,
    required String message,
    ErrorType errorType = ErrorType.general,
    String? technicalDetails,
    VoidCallback? onRetry,
    VoidCallback? onDismiss,
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => ErrorDialog(
        title: title,
        message: message,
        errorType: errorType,
        technicalDetails: technicalDetails,
        onRetry: onRetry,
        onDismiss: onDismiss,
      ),
    );
  }

  /// Show database error dialog
  static Future<void> showDatabaseError(
    BuildContext context, {
    required String message,
    String? technicalDetails,
    VoidCallback? onRetry,
  }) async {
    return show(
      context,
      title: 'Database Error',
      message: message,
      errorType: ErrorType.database,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
    );
  }

  /// Show network error dialog
  static Future<void> showNetworkError(
    BuildContext context, {
    String? message,
    String? technicalDetails,
    VoidCallback? onRetry,
  }) async {
    return show(
      context,
      title: 'Connection Error',
      message: message ?? 'Please check your internet connection and try again.',
      errorType: ErrorType.network,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
    );
  }

  /// Show voice input error dialog
  static Future<void> showVoiceError(
    BuildContext context, {
    String? message,
    String? technicalDetails,
    VoidCallback? onRetry,
  }) async {
    return show(
      context,
      title: 'Voice Input Error',
      message: message ?? 'Voice input is not available. Please check microphone permissions.',
      errorType: ErrorType.voice,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
    );
  }

  /// Show permission error dialog
  static Future<void> showPermissionError(
    BuildContext context, {
    required String permission,
    String? message,
    VoidCallback? onRetry,
  }) async {
    return show(
      context,
      title: 'Permission Required',
      message: message ?? '$permission permission is required for this feature to work.',
      errorType: ErrorType.permission,
      onRetry: onRetry,
    );
  }

  /// Show storage error dialog
  static Future<void> showStorageError(
    BuildContext context, {
    required String message,
    String? technicalDetails,
    VoidCallback? onRetry,
  }) async {
    return show(
      context,
      title: 'Storage Error',
      message: message,
      errorType: ErrorType.storage,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
    );
  }

  /// Show memory operation error (save/load/delete)
  static Future<void> showMemoryError(
    BuildContext context, {
    required String operation,
    String? technicalDetails,
    VoidCallback? onRetry,
  }) async {
    return show(
      context,
      title: 'Memory $operation Failed',
      message: 'Failed to $operation memory. Please try again.',
      errorType: ErrorType.database,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
    );
  }
}

/// Extension on BuildContext for easy error dialog access
extension ErrorDialogExtension on BuildContext {
  /// Show error dialog from context
  Future<void> showErrorDialog({
    required String title,
    required String message,
    ErrorType errorType = ErrorType.general,
    String? technicalDetails,
    VoidCallback? onRetry,
    VoidCallback? onDismiss,
  }) {
    return ErrorDialogHelper.show(
      this,
      title: title,
      message: message,
      errorType: errorType,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
      onDismiss: onDismiss,
    );
  }

  /// Show database error from context
  Future<void> showDatabaseError({
    required String message,
    String? technicalDetails,
    VoidCallback? onRetry,
  }) {
    return ErrorDialogHelper.showDatabaseError(
      this,
      message: message,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
    );
  }

  /// Show network error from context
  Future<void> showNetworkError({
    String? message,
    String? technicalDetails,
    VoidCallback? onRetry,
  }) {
    return ErrorDialogHelper.showNetworkError(
      this,
      message: message,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
    );
  }

  /// Show voice error from context
  Future<void> showVoiceError({
    String? message,
    String? technicalDetails,
    VoidCallback? onRetry,
  }) {
    return ErrorDialogHelper.showVoiceError(
      this,
      message: message,
      technicalDetails: technicalDetails,
      onRetry: onRetry,
    );
  }
}
