import 'package:flutter/material.dart';
import '../services/voice_service.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';
import '../screens/results_screen.dart' as results;

// TODO: Add sqflite and path packages for local database storage
// TODO: Future search integration with stored memories
// TODO: Add memory list view to display saved memories

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _textController = TextEditingController();
  final VoiceService _voiceService = VoiceService();
  bool _isListening = false;
  bool _isProcessing = false;
  bool _isSaving = false;
  bool _isSearching = false;
  ProcessedMemory? _processedMemory;

  @override
  void initState() {
    super.initState();
    _initializeVoiceService();
  }

  Future<void> _initializeVoiceService() async {
    await _voiceService.initialize();
  }

  Future<void> _startVoiceInput() async {
    if (!_voiceService.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Speech recognition not available')),
      );
      return;
    }

    setState(() {
      _isListening = true;
    });

    try {
      final transcribed = await _voiceService.startListening();
      setState(() {
        _textController.text = transcribed;
        _isListening = false;
      });
      
      // Process with AI after voice input
      if (transcribed.isNotEmpty) {
        await _processWithAI(transcribed);
      }
    } catch (e) {
      setState(() {
        _isListening = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: ${e.toString()}')),
      );
    }
  }

  Future<void> _processWithAI(String text) async {
    setState(() {
      _isProcessing = true;
    });

    try {
      final processed = await ApiService.processInput(text);
      setState(() {
        _processedMemory = processed;
        _isProcessing = false;
      });
      
      // Save to local database after AI processing
      await _saveMemoryToDatabase(processed);
      
    } catch (e) {
      setState(() {
        _isProcessing = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('AI processing failed: ${e.toString()}')),
      );
    }
  }

  Future<void> _saveMemoryToDatabase(ProcessedMemory memory) async {
    setState(() {
      _isSaving = true;
    });

    try {
      final id = await StorageService.saveMemory(memory);
      
      setState(() {
        _isSaving = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Memory saved successfully! (ID: $id)'),
          backgroundColor: Colors.green,
        ),
      );
      
    } catch (e) {
      setState(() {
        _isSaving = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save memory: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _onSearchPressed() async {
    final text = _textController.text.trim();
    if (text.isNotEmpty) {
      await _searchMemories(text);
    }
  }

  Future<void> _searchMemories(String query) async {
    setState(() {
      _isSearching = true;
    });

    try {
      final searchResults = await ApiService.searchMemories(query);
      
      setState(() {
        _isSearching = false;
      });
      
      // Navigate to results screen
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => results.ResultsScreen(
            results: searchResults.map((result) => results.SearchResult(
              id: result.id,
              rawText: result.rawText,
              summary: result.summary,
              timestamp: result.timestamp,
              similarityScore: result.similarityScore,
            )).toList(),
            searchQuery: query,
          ),
        ),
      );
      
    } catch (e) {
      setState(() {
        _isSearching = false;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Search failed: ${e.toString()}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MemoryBank'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            // Voice input button
            IconButton(
              onPressed: _isListening ? null : _startVoiceInput,
              icon: Icon(
                _isListening ? Icons.mic : Icons.mic_none,
                color: _isListening ? Colors.red : null,
              ),
              iconSize: 48,
            ),
            if (_isListening)
              const Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text(
                  'Listening...',
                  style: TextStyle(color: Colors.red),
                ),
              ),
            const SizedBox(height: 20),
            
            // Manual text input
            TextField(
              controller: _textController,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'Enter your memory or search query',
                hintText: 'Type here...',
              ),
            ),
            const SizedBox(height: 20),
            
            // Action buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Process with AI button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: (_isProcessing || _isSaving) ? null : () async {
                      final text = _textController.text.trim();
                      if (text.isNotEmpty) {
                        await _processWithAI(text);
                      }
                    },
                    icon: (_isProcessing || _isSaving)
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.psychology),
                    label: const Text('Process'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                
                const SizedBox(width: 12),
                
                // Search button
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _isSearching ? null : _onSearchPressed,
                    icon: _isSearching
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.search),
                    label: const Text('Search'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            
            // Saving status indicator
            if (_isSaving)
              const Padding(
                padding: EdgeInsets.only(top: 8.0),
                child: Text(
                  'Saving to database...',
                  style: TextStyle(color: Colors.blue, fontSize: 12),
                ),
              ),
            
            // AI Processing Results
            if (_processedMemory != null) ...[
              const SizedBox(height: 30),
              const Divider(),
              const SizedBox(height: 10),
              
              // Summary
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'AI Summary',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      Text(_processedMemory!.summary),
                    ],
                  ),
                ),
              ),
              
              // Categories
              if (_processedMemory!.categories.isNotEmpty) ...[
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Categories',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: _processedMemory!.categories.map((category) => 
                            Chip(
                              label: Text(category),
                              backgroundColor: Colors.blue.shade100,
                            ),
                          ).toList(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              
              // Reminder
              if (_processedMemory!.reminder.isNotEmpty) ...[
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Reminder',
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _processedMemory!.reminder,
                          style: const TextStyle(color: Colors.orange),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }
}