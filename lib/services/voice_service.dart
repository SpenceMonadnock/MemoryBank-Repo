import 'package:speech_to_text/speech_to_text.dart';

// TODO: Add speech_to_text dependency to pubspec.yaml:
// dependencies:
//   speech_to_text: ^6.3.0

// TODO: Future upgrade - replace local transcription with Flask backend using Whisper
// for improved accuracy and language support

class VoiceService {
  final SpeechToText _speechToText = SpeechToText();
  bool _speechEnabled = false;

  // Initialize speech service
  Future<bool> initialize() async {
    _speechEnabled = await _speechToText.initialize();
    return _speechEnabled;
  }

  // Check if speech recognition is available
  bool get isAvailable => _speechEnabled;

  // Check if currently listening
  bool get isListening => _speechToText.isListening;

  // Start listening and return transcribed text
  Future<String> startListening() async {
    if (!_speechEnabled) {
      throw Exception('Speech recognition not available');
    }

    String transcribedText = '';
    
    await _speechToText.listen(
      onResult: (result) {
        transcribedText = result.recognizedWords;
      },
      listenFor: const Duration(seconds: 10),
      pauseFor: const Duration(seconds: 3),
    );

    return transcribedText;
  }

  // Stop listening
  Future<void> stopListening() async {
    await _speechToText.stop();
  }

  // Get last transcribed text
  String getLastWords() {
    return _speechToText.lastRecognizedWords;
  }
}