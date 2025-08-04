import 'package:flutter/material.dart';

class MemoryInputField extends StatelessWidget {
  final TextEditingController controller;
  final String? hintText;
  final String? labelText;
  final int? maxLines;
  final VoidCallback? onSubmitted;

  const MemoryInputField({
    super.key,
    required this.controller,
    this.hintText = 'Type here...',
    this.labelText = 'Enter your memory or search query',
    this.maxLines = 3,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        border: const OutlineInputBorder(),
        labelText: labelText,
        hintText: hintText,
        contentPadding: const EdgeInsets.all(16),
        suffixIcon: controller.text.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.clear),
                onPressed: () => controller.clear(),
              )
            : null,
      ),
      onSubmitted: (_) => onSubmitted?.call(),
      textCapitalization: TextCapitalization.sentences,
    );
  }
}