import 'package:flutter/material.dart';

class LoadingIndicator extends StatelessWidget {
  final String? message;
  final bool isVisible;
  final Color? color;

  const LoadingIndicator({
    super.key,
    this.message,
    required this.isVisible,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVisible) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                color ?? Theme.of(context).primaryColor,
              ),
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 8),
            Text(
              message!,
              style: TextStyle(
                fontSize: 12,
                color: color ?? Theme.of(context).primaryColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class StatusIndicator extends StatelessWidget {
  final String message;
  final Color color;
  final IconData? icon;
  final bool isVisible;

  const StatusIndicator({
    super.key,
    required this.message,
    required this.color,
    this.icon,
    required this.isVisible,
  });

  factory StatusIndicator.saving() {
    return const StatusIndicator(
      message: 'Saving to database...',
      color: Colors.blue,
      icon: Icons.save,
      isVisible: true,
    );
  }

  factory StatusIndicator.processing() {
    return const StatusIndicator(
      message: 'Processing with AI...',
      color: Colors.purple,
      icon: Icons.psychology,
      isVisible: true,
    );
  }

  factory StatusIndicator.searching() {
    return const StatusIndicator(
      message: 'Searching memories...',
      color: Colors.green,
      icon: Icons.search,
      isVisible: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!isVisible) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: color, size: 16),
            const SizedBox(width: 8),
          ],
          Text(
            message,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}