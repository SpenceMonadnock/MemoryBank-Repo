import 'package:flutter/material.dart';

class ActionButtons extends StatelessWidget {
  final bool isProcessing;
  final bool isSaving;
  final bool isSearching;
  final VoidCallback? onProcessPressed;
  final VoidCallback? onSearchPressed;

  const ActionButtons({
    super.key,
    required this.isProcessing,
    required this.isSaving,
    required this.isSearching,
    required this.onProcessPressed,
    required this.onSearchPressed,
  });

  @override
  Widget build(BuildContext context) {
    final bool isLoading = isProcessing || isSaving || isSearching;

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        // Process with AI button
        Expanded(
          child: _ActionButton(
            onPressed: isLoading ? null : onProcessPressed,
            icon: isProcessing || isSaving 
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.psychology),
            label: 'Process',
            backgroundColor: Colors.blue,
            foregroundColor: Colors.white,
          ),
        ),
        
        const SizedBox(width: 12),
        
        // Search button
        Expanded(
          child: _ActionButton(
            onPressed: isLoading ? null : onSearchPressed,
            icon: isSearching
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.search),
            label: 'Search',
            backgroundColor: Colors.green,
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _ActionButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final Widget icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _ActionButton({
    required this.onPressed,
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: icon,
      label: Text(label),
      style: ElevatedButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        padding: const EdgeInsets.symmetric(vertical: 12),
      ),
    );
  }
}