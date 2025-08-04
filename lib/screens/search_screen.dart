import 'package:flutter/material.dart';
import '../controllers/memory_controller.dart';
import '../widgets/voice_input_button.dart';
import '../widgets/memory_input_field.dart';
import '../widgets/error_dialog.dart';
import '../models/memory_model.dart';
import 'memory_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _searchController = TextEditingController();
  final MemoryController _memoryController = MemoryController();
  
  ProcessedMemory? _searchResult;
  String _currentQuery = '';
  bool _hasSearched = false;

  @override
  void initState() {
    super.initState();
    _memoryController.initialize();
    _memoryController.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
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
        message: 'Voice search failed. Please check your microphone permissions and try again.',
        technicalDetails: errorMessage,
        onRetry: () => _onVoicePressed(),
      );
      
    } else if (errorMessage.toLowerCase().contains('search') ||
               errorMessage.toLowerCase().contains('database')) {
      
      await context.showDatabaseError(
        message: 'Search failed. Please try again.',
        technicalDetails: errorMessage,
        onRetry: () => _performSearch(_currentQuery),
      );
      
    } else {
      // Generic error dialog
      await context.showErrorDialog(
        title: 'Search Error',
        message: 'Something went wrong while searching. Please try again.',
        technicalDetails: errorMessage,
        onRetry: () => _performSearch(_currentQuery),
      );
    }
  }

  // Voice input handling
  Future<void> _onVoicePressed() async {
    try {
      final transcribed = await _memoryController.startVoiceInput();
      if (transcribed != null && transcribed.isNotEmpty) {
        _searchController.text = transcribed;
        await _performSearch(transcribed);
      }
    } catch (e) {
      print('Voice search error caught in UI: $e');
    }
  }

  // Perform search operation
  Future<void> _performSearch(String query) async {
    if (query.trim().isEmpty) {
      return;
    }

    setState(() {
      _currentQuery = query.trim();
      _hasSearched = true;
      _searchResult = null;
    });

    try {
      final results = await _memoryController.searchMemories(query.trim());
      
      setState(() {
        // Get the best result (first one, as they're sorted by relevance)
        _searchResult = results.isNotEmpty ? results.first : null;
      });
      
    } catch (e) {
      print('Search error caught in UI: $e');
    }
  }

  // Navigate to full memory view
  void _viewFullMemory(ProcessedMemory memory) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => MemoryDetailScreen(memory: memory),
      ),
    );
  }

  // Build the search result display
  Widget _buildSearchResult() {
    if (_memoryController.isSearching) {
      return Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            CircularProgressIndicator(
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'Searching your memories...',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
      );
    }

    if (!_hasSearched) {
      return const SizedBox.shrink();
    }

    if (_searchResult == null) {
      return _buildNoResultsFound();
    }

    return _buildSingleResult(_searchResult!);
  }

  // Build the no results found state with clarification
  Widget _buildNoResultsFound() {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          Icon(
            Icons.search_off,
            size: 48,
            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'I couldn\'t find anything about that.',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            'Can you help me search better?',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          
          // Clarification prompts
          Card(
            elevation: 2,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Try being more specific:',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _buildClarificationItem(
                    Icons.schedule,
                    'When',
                    'yesterday, last week, this month',
                  ),
                  const SizedBox(height: 8),
                  _buildClarificationItem(
                    Icons.topic,
                    'What',
                    'meeting, idea, reminder, note',
                  ),
                  const SizedBox(height: 8),
                  _buildClarificationItem(
                    Icons.person,
                    'Who',
                    'John, Sarah, team, client',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Build clarification item
  Widget _buildClarificationItem(IconData icon, String label, String examples) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 16,
          color: Theme.of(context).colorScheme.primary,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: Theme.of(context).textTheme.bodySmall,
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: examples),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // Build single search result in ChatGPT style
  Widget _buildSingleResult(ProcessedMemory memory) {
    return Container(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // The Answer Section
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.chat_bubble_outline,
                      size: 20,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Found this:',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  memory.summary.isNotEmpty ? memory.summary : memory.rawText,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.5,
                  ),
                ),
                
                // Show categories if available
                if (memory.categories.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 8,
                    children: memory.categories.take(3).map((category) {
                      return Chip(
                        label: Text(
                          category,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        backgroundColor: Theme.of(context).colorScheme.surface,
                        side: BorderSide(
                          color: Theme.of(context).colorScheme.outline.withOpacity(0.5),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Source Section
          InkWell(
            onTap: () => _viewFullMemory(memory),
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.outline.withOpacity(0.3),
                ),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.description,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Source Memory',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _formatTimestamp(memory.timestamp),
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          memory.rawText.length > 60 
                              ? '${memory.rawText.substring(0, 60)}...'
                              : memory.rawText,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.arrow_forward_ios,
                    size: 16,
                    color: Theme.of(context).colorScheme.onSurface.withOpacity(0.4),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Format timestamp for display
  String _formatTimestamp(DateTime timestamp) {
    final now = DateTime.now();
    final difference = now.difference(timestamp);
    
    if (difference.inDays == 0) {
      return 'Today ${timestamp.hour.toString().padLeft(2, '0')}:${timestamp.minute.toString().padLeft(2, '0')}';
    } else if (difference.inDays == 1) {
      return 'Yesterday';
    } else if (difference.inDays < 7) {
      return '${difference.inDays} days ago';
    } else {
      return '${timestamp.day}/${timestamp.month}/${timestamp.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Search'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        centerTitle: true,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Input Section (similar to HomeScreen)
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  // Welcome message for search
                  if (!_hasSearched && !_memoryController.isLoading)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Column(
                        children: [
                          Icon(
                            Icons.search,
                            size: 48,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Find your thoughts',
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Speak or type to search your memories',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  
                  const SizedBox(height: 20),
                  
                  // Voice input button
                  VoiceInputButton(
                    isListening: _memoryController.isListening,
                    onPressed: _memoryController.isLoading ? null : _onVoicePressed,
                  ),
                  
                  const SizedBox(height: 20),
                  
                                     // Search input field
                   MemoryInputField(
                     controller: _searchController,
                     hintText: 'Search your memories...',
                     onSubmitted: () => _performSearch(_searchController.text),
                   ),
                ],
              ),
            ),
            
            // Results Section
            Expanded(
              child: SingleChildScrollView(
                child: _buildSearchResult(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}