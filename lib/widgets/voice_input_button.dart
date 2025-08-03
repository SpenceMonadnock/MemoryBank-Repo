import 'package:flutter/material.dart';

class VoiceInputButton extends StatelessWidget {
  final bool isListening;
  final VoidCallback? onPressed;

  const VoiceInputButton({
    super.key,
    required this.isListening,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        IconButton(
          onPressed: onPressed,
          icon: Icon(
            isListening ? Icons.mic : Icons.mic_none,
            color: isListening ? Colors.red : null,
          ),
          iconSize: 48,
        ),
        if (isListening)
          const Padding(
            padding: EdgeInsets.only(top: 8.0),
            child: Text(
              'Listening...',
              style: TextStyle(
                color: Colors.red,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}