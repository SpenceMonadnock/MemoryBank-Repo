import 'package:flutter/material.dart';
import '../controllers/memory_controller.dart';
import '../widgets/voice_input_button.dart';
import '../widgets/memory_input_field.dart';
import '../widgets/error_dialog.dart';
import '../screens/search_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _textController = TextEditingController();
  final MemoryController _memoryController = MemoryController();

  @override
  void initState() {
    super.initState();
    _memoryController.initialize();
    _memoryController.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _textController.dispose();
    _memoryController.removeListener(_onControllerChanged);
    _memoryController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (mounted) {
      setState(() {});
      
      // Handle error messages with proper error dialogs
      if (_memoryController.errorMessage.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showErrorDialog(_memoryController.errorMessage);
        });
      }

      // Show success message for completed operations
      if (_memoryController.lastOperationSuccess) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showSuccessMessage();
        });
      }
    }
  }

  // Show appropriate error dialog based on error content
  Future<void> _showErrorDialog(String errorMessage) async {
    // Clear the error from controller first
    _memoryController.clearError();

    // Determine error type and show appropriate dialog
    if (errorMessage.toLowerCase().contains('voice') || 
        errorMessage.toLowerCase().contains('speech') ||
        errorMessage.toLowerCase().contains('microphone')) {
      
      await context.showVoiceError(
        message: _getFriendlyErrorMessage(errorMessage),
        technicalDetails: errorMessage,
        onRetry: () => _onVoicePressed(),
      );
      
    } else if (errorMessage.toLowerCase().contains('database') || 
               errorMessage.toLowerCase().contains('storage') ||
               errorMessage.toLowerCase().contains('save')) {
      
      await context.showDatabaseError(
        message: _getFriendlyErrorMessage(errorMessage),
        technicalDetails: errorMessage,
        onRetry: () => _retryLastOperation(),
      );
      
    } else if (errorMessage.toLowerCase().contains('network') || 
               errorMessage.toLowerCase().contains('connection') ||
               errorMessage.toLowerCase().contains('api')) {
      
      await context.showNetworkError(
        message: _getFriendlyErrorMessage(errorMessage),
        technicalDetails: errorMessage,
        onRetry: () => _retryLastOperation(),
      );
      
    } else {
      // Generic error dialog
      await context.showErrorDialog(
        title: 'Something went wrong',
        message: _getFriendlyErrorMessage(errorMessage),
        technicalDetails: errorMessage,
        onRetry: () => _retryLastOperation(),
      );
    }
  }

  // Convert technical error messages to user-friendly ones
  String _getFriendlyErrorMessage(String technicalError) {
    if (technicalError.toLowerCase().contains('voice') || 
        technicalError.toLowerCase().contains('speech')) {
      return 'Voice input failed. Please check your microphone permissions and try again.';
    } else if (technicalError.toLowerCase().contains('database') || 
               technicalError.toLowerCase().contains('storage')) {
      return 'Unable to save your memory. Please try again.';
    } else if (technicalError.toLowerCase().contains('network') || 
               technicalError.toLowerCase().contains('connection')) {
      return 'Cannot connect to the AI service. Please check your internet connection.';
    } else if (technicalError.toLowerCase().contains('processing')) {
      return 'Failed to process your memory with AI. Please try again.';
    } else {
      return 'An unexpected error occurred. Please try again.';
    }
  }

  // Retry the last operation based on current state
  void _retryLastOperation() {
    final text = _textController.text.trim();
    if (text.isNotEmpty) {
      _processAndSaveMemory(text);
    }
  }

  // Show success message
  void _showSuccessMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.check_circle,
              color: Colors.white,
              size: 20,
            ),
            const SizedBox(width: 8),
            const Text('Memory saved successfully! 🧠'),
          ],
        ),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 2),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        action: SnackBarAction(
          label: 'Great!',
          textColor: Colors.white,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );
  }

  // Voice input handling with proper error handling
  Future<void> _onVoicePressed() async {
    try {
      final transcribed = await _memoryController.startVoiceInput();
      if (transcribed != null && transcribed.isNotEmpty) {
        _textController.text = transcribed;
        // Auto-process after voice input for seamless UX
        await _processAndSaveMemory(transcribed);
      }
    } catch (e) {
      // Error will be handled by controller listener
      print('Voice input error caught in UI: $e');
    }
  }

  // Process text and save to database with error handling
  Future<void> _onProcessPressed() async {
    final text = _textController.text.trim();
    if (text.isNotEmpty) {
      await _processAndSaveMemory(text);
    } else {
      // Show gentle reminder for empty input
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(
                Icons.info_outline,
                color: Colors.white,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Text('Please enter some text or use voice input'),
            ],
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
      );
    }
  }

  // Combined process and save operation with comprehensive error handling
  Future<void> _processAndSaveMemory(String text) async {
    try {
      // Process with AI
      await _memoryController.processWithAI(text);
      
      // Save to database
      await _memoryController.saveCurrentMemory();
      
      // Clear input after successful save
      if (_memoryController.lastOperationSuccess) {
        _textController.clear();
      }
      
    } catch (e) {
      // Error will be handled by controller listener
      print('Process and save error caught in UI: $e');
    }
  }

  // Handle swipe gesture to search screen
  void _onHorizontalDragEnd(DragEndDetails details) {
    // If the user swiped from right to left (negative velocity)
    if (details.primaryVelocity != null && details.primaryVelocity! < -500) {
      Navigator.push(
        context,
        PageRouteBuilder(
          pageBuilder: (context, animation, secondaryAnimation) => const SearchScreen(),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            const begin = Offset(1.0, 0.0);
            const end = Offset.zero;
            const curve = Curves.ease;

            var tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));

            return SlideTransition(
              position: animation.drive(tween),
              child: child,
            );
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onHorizontalDragEnd: _onHorizontalDragEnd,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('MemoryBank'),
          backgroundColor: Theme.of(context).colorScheme.inversePrimary,
          centerTitle: true,
          elevation: 0,
          actions: [
            // Search icon as alternative way to access search
            IconButton(
              icon: const Icon(Icons.search),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => const SearchScreen(),
                  ),
                );
              },
              tooltip: 'Search memories',
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              children: [
                // Welcome message for clean, friendly UX
                if (!_memoryController.isLoading)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Column(
                      children: [
                        Icon(
                          Icons.psychology,
                          size: 48,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Capture your thoughts',
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Speak or type to save your memories',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                          ),
                          textAlign: TextAlign.center,
                        ),
                        // Subtle hint about swipe gesture
                        const SizedBox(height: 8),
                        Text(
                          'Swipe left to search →',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                            fontSize: 12,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                
                const Spacer(),
                
                // Voice input button - primary action
                VoiceInputButton(
                  isListening: _memoryController.isListening,
                  onPressed: _memoryController.isLoading ? null : _onVoicePressed,
                ),
                
                const SizedBox(height: 32),
                
                // Text input field
                MemoryInputField(
                  controller: _textController,
                ),
                
                const SizedBox(height: 24),
                
                // Single Process Button
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _memoryController.isLoading ? null : _onProcessPressed,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      foregroundColor: Theme.of(context).colorScheme.onPrimary,
                      elevation: 2,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _memoryController.isProcessing || _memoryController.isSaving
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  color: Theme.of(context).colorScheme.onPrimary,
                                  strokeWidth: 2,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                _memoryController.isProcessing 
                                    ? 'Processing...' 
                                    : 'Saving...',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.save,
                                size: 20,
                                color: Theme.of(context).colorScheme.onPrimary,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Save Memory',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
                
                // Loading indicator when processing
                if (_memoryController.isLoading)
                  Container(
                    padding: const EdgeInsets.only(top: 20),
                    child: Column(
                      children: [
                        Text(
                          _getLoadingMessage(),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                
                const Spacer(),
                
                // Subtle hint text at bottom
                if (!_memoryController.isLoading)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Text(
                      'Your memories are saved securely on device',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
                        fontSize: 12,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Get appropriate loading message based on current state
  String _getLoadingMessage() {
    if (_memoryController.isListening) {
      return 'Listening...';
    } else if (_memoryController.isProcessing) {
      return 'Processing with AI...';
    } else if (_memoryController.isSaving) {
      return 'Saving memory...';
    } else if (_memoryController.isSearching) {
      return 'Searching...';
    }
    return 'Processing...';
  }
}