import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText _speechToText = SpeechToText();
  bool _speechEnabled = false;

  // Initialize speech service
  Future<bool> initialize() async {
    try {
      _speechEnabled = await _speechToText.initialize();
      return _speechEnabled;
    } catch (e) {
      _speechEnabled = false;
      return false;
    }
  }

  // Check if speech recognition is available
  bool get isAvailable => _speechEnabled;

  // Check if currently listening
  bool get isListening => _speechToText.isListening;

  // Start listening and return transcribed text
  Future<String> startListening() async {
    if (!_speechEnabled) {
      throw Exception('Speech recognition not available - please use text input instead');
    }

    String transcribedText = '';
    try {
      await _speechToText.listen(
        onResult: (result) {
          transcribedText = result.recognizedWords;
        },
        listenFor: const Duration(seconds: 10),
        pauseFor: const Duration(seconds: 3),
      );
    } catch (e) {
      throw Exception('Failed to start listening: $e');
    }

    return transcribedText;
  }

  // Stop listening
  Future<void> stopListening() async {
    try {
      await _speechToText.stop();
    } catch (e) {
      // Ignore errors when stopping
    }
  }

  // Get last transcribed text
  String getLastWords() {
    return _speechToText.lastRecognizedWords;
  }

  // Dispose of resources
  void dispose() {
    _speechToText.cancel();
  }
}