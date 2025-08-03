import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import '../models/memory_model.dart';
import '../controllers/memory_controller.dart';
import '../widgets/error_dialog.dart';

// TODO: Add share_plus dependency to pubspec.yaml:
// dependencies:
//   share_plus: ^7.2.0

class MemoryDetailScreen extends StatefulWidget {
  final ProcessedMemory memory;

  const MemoryDetailScreen({
    super.key,
    required this.memory,
  });

  @override
  State<MemoryDetailScreen> createState() => _MemoryDetailScreenState();
}

class _MemoryDetailScreenState extends State<MemoryDetailScreen> {
  final MemoryController _memoryController = MemoryController();
  late ProcessedMemory _currentMemory;
  bool _isEditing = false;
  bool _hasUnsavedChanges = false;

  // Editing controllers
  late TextEditingController _textController;
  late TextEditingController _summaryController;
  late TextEditingController _reminderController;
  final List<TextEditingController> _categoryControllers = [];

  @override
  void initState() {
    super.initState();
    _currentMemory = widget.memory;
    _initializeControllers();
    _memoryController.addListener(_onMemoryControllerChanged);
  }

  @override
  void dispose() {
    _textController.dispose();
    _summaryController.dispose();
    _reminderController.dispose();
    for (final controller in _categoryControllers) {
      controller.dispose();
    }
    _memoryController.removeListener(_onMemoryControllerChanged);
    _memoryController.dispose();
    super.dispose();
  }

  void _initializeControllers() {
    _textController = TextEditingController(text: _currentMemory.rawText);
    _summaryController = TextEditingController(text: _currentMemory.summary);
    _reminderController = TextEditingController(text: _currentMemory.reminder);
    
    // Initialize category controllers
    _categoryControllers.clear();
    for (final category in _currentMemory.categories) {
      _categoryControllers.add(TextEditingController(text: category));
    }
    
    // Add listeners for unsaved changes
    _textController.addListener(_onTextChanged);
    _summaryController.addListener(_onTextChanged);
    _reminderController.addListener(_onTextChanged);
    for (final controller in _categoryControllers) {
      controller.addListener(_onTextChanged);
    }
  }

  void _onTextChanged() {
    if (!_hasUnsavedChanges) {
      setState(() {
        _hasUnsavedChanges = true;
      });
    }
  }

  void _onMemoryControllerChanged() {
    if (mounted) {
      setState(() {});
      
      // Handle errors
      if (_memoryController.errorMessage.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showErrorDialog(_memoryController.errorMessage);
        });
      }

      // Handle successful operations
      if (_memoryController.lastOperationSuccess) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showSuccessMessage();
        });
      }
    }
  }

  Future<void> _showErrorDialog(String errorMessage) async {
    _memoryController.clearError();
    
    await context.showDatabaseError(
      message: 'Operation failed. Please try again.',
      technicalDetails: errorMessage,
      onRetry: () => _saveChanges(),
    );
  }

  void _showSuccessMessage() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            const Text('Memory updated successfully!'),
          ],
        ),
        backgroundColor: Colors.green,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // Edit functionality
  void _toggleEditMode() {
    if (_isEditing && _hasUnsavedChanges) {
      _showUnsavedChangesDialog();
    } else {
      setState(() {
        _isEditing = !_isEditing;
        if (!_isEditing) {
          _hasUnsavedChanges = false;
          _initializeControllers(); // Reset controllers
        }
      });
    }
  }

  Future<void> _showUnsavedChangesDialog() async {
    final shouldSave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unsaved Changes'),
        content: const Text('You have unsaved changes. What would you like to do?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Discard'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (shouldSave == true) {
      await _saveChanges();
    } else if (shouldSave == false) {
      setState(() {
        _isEditing = false;
        _hasUnsavedChanges = false;
        _initializeControllers();
      });
    }
  }

  Future<void> _saveChanges() async {
    if (!_hasUnsavedChanges) return;

    try {
      // Create updated memory
      final updatedMemory = ProcessedMemory(
        id: _currentMemory.id,
        rawText: _textController.text.trim(),
        summary: _summaryController.text.trim(),
        categories: _categoryControllers
            .map((controller) => controller.text.trim())
            .where((text) => text.isNotEmpty)
            .toList(),
        reminder: _reminderController.text.trim(),
        reminders: _currentMemory.reminders, // Keep existing reminders
        timestamp: _currentMemory.timestamp,
        similarityScore: _currentMemory.similarityScore,
        isProcessed: _currentMemory.isProcessed,
      );

      // Update via controller
      if (_currentMemory.id != null) {
        final success = await _memoryController.updateMemory(_currentMemory.id!, updatedMemory);
        
        if (success) {
          setState(() {
            _currentMemory = updatedMemory;
            _isEditing = false;
            _hasUnsavedChanges = false;
          });
        }
      }
    } catch (e) {
      await context.showDatabaseError(
        message: 'Failed to save changes. Please try again.',
        technicalDetails: e.toString(),
      );
    }
  }

  void _addCategory() {
    setState(() {
      final controller = TextEditingController();
      controller.addListener(_onTextChanged);
      _categoryControllers.add(controller);
    });
  }

  void _removeCategory(int index) {
    if (_categoryControllers.length > 1) {
      setState(() {
        _categoryControllers[index].dispose();
        _categoryControllers.removeAt(index);
        _onTextChanged();
      });
    }
  }

  // Delete functionality
  Future<void> _deleteMemory() async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Memory'),
        content: const Text(
          'Are you sure you want to delete this memory? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (shouldDelete == true && _currentMemory.id != null) {
      try {
        final success = await _memoryController.deleteMemory(_currentMemory.id!);
        
        if (success) {
          if (mounted) {
            Navigator.of(context).pop(); // Return to previous screen
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Memory deleted successfully'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        }
      } catch (e) {
        await context.showDatabaseError(
          message: 'Failed to delete memory. Please try again.',
          technicalDetails: e.toString(),
        );
      }
    }
  }

  // Share functionality
  Future<void> _shareMemory() async {
    try {
      final shareText = _formatMemoryForSharing();
      
      await Share.share(
        shareText,
        subject: 'Memory from MemoryBank',
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Memory shared successfully'),
            backgroundColor: Colors.blue,
          ),
        );
      }
    } catch (e) {
      await context.showErrorDialog(
        title: 'Share Failed',
        message: 'Unable to share memory. Please try again.',
        technicalDetails: e.toString(),
      );
    }
  }

  String _formatMemoryForSharing() {
    final buffer = StringBuffer();
    buffer.writeln('📝 Memory from MemoryBank');
    buffer.writeln();
    buffer.writeln('${_currentMemory.rawText}');
    
    if (_currentMemory.summary.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('💡 Summary: ${_currentMemory.summary}');
    }
    
    if (_currentMemory.categories.isNotEmpty) {
      buffer.writeln();
      buffer.writeln('🏷️ Tags: ${_currentMemory.categories.join(', ')}');
    }
    
    buffer.writeln();
    buffer.writeln('📅 ${_formatFullTimestamp(_currentMemory.timestamp)}');
    
    return buffer.toString();
  }

  // Copy functionality (enhanced)
  void _copyMemoryToClipboard() async {
    final textToCopy = _formatMemoryForSharing();
    await Clipboard.setData(ClipboardData(text: textToCopy));
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              const Text('Memory copied to clipboard'),
            ],
          ),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Memory' : 'Memory Details'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        elevation: 0,
        actions: [
          // Edit/Save button
          if (_isEditing) ...[
            if (_hasUnsavedChanges)
              TextButton(
                onPressed: _memoryController.isLoading ? null : _saveChanges,
                child: _memoryController.isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save'),
              ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _toggleEditMode,
              tooltip: 'Cancel editing',
            ),
          ] else ...[
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: _toggleEditMode,
              tooltip: 'Edit memory',
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                switch (value) {
                  case 'copy':
                    _copyMemoryToClipboard();
                    break;
                  case 'share':
                    _shareMemory();
                    break;
                  case 'delete':
                    _deleteMemory();
                    break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(
                  value: 'copy',
                  child: ListTile(
                    leading: Icon(Icons.copy),
                    title: Text('Copy'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'share',
                  child: ListTile(
                    leading: Icon(Icons.share),
                    title: Text('Share'),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: ListTile(
                    leading: Icon(Icons.delete, color: Colors.red),
                    title: Text('Delete', style: TextStyle(color: Colors.red)),
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Timestamp Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.access_time,
                      size: 20,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _formatFullTimestamp(_currentMemory.timestamp),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    if (_hasUnsavedChanges)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.orange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Unsaved',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              
              const SizedBox(height: 24),
              
              // Original Text Section
              _buildEditableSection(
                context,
                title: 'What you said:',
                icon: Icons.record_voice_over,
                controller: _textController,
                maxLines: null,
              ),
              
              const SizedBox(height: 24),
              
              // AI Summary Section
              _buildEditableSection(
                context,
                title: 'AI Summary:',
                icon: Icons.psychology,
                controller: _summaryController,
                maxLines: 3,
              ),
              
              const SizedBox(height: 24),
              
              // Categories Section
              _buildCategoriesSection(context),
              
              const SizedBox(height: 24),
              
              // Reminder Section
              _buildEditableSection(
                context,
                title: 'Reminder:',
                icon: Icons.notification_important,
                controller: _reminderController,
                maxLines: 2,
              ),
              
              const SizedBox(height: 24),
              
              // Reminders Section (read-only for now)
              if (_currentMemory.reminders.isNotEmpty) ...[
                _buildRemindersSection(context),
                const SizedBox(height: 24),
              ],
              
              // Memory Stats Section
              _buildStatsSection(context),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEditableSection(
    BuildContext context, {
    required String title,
    required IconData icon,
    required TextEditingController controller,
    int? maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: _isEditing 
                ? Theme.of(context).colorScheme.surface
                : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(12),
            border: _isEditing 
                ? Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.5))
                : Border.all(color: Theme.of(context).colorScheme.outline.withOpacity(0.2)),
          ),
          child: _isEditing
              ? TextField(
                  controller: controller,
                  maxLines: maxLines,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(16),
                  ),
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(height: 1.6),
                )
              : Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    controller.text.isEmpty ? 'No ${title.toLowerCase()}' : controller.text,
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      height: 1.6,
                      color: controller.text.isEmpty 
                          ? Theme.of(context).colorScheme.onSurface.withOpacity(0.5)
                          : null,
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _buildCategoriesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.label,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Categories:',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            if (_isEditing) ...[
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.add),
                onPressed: _addCategory,
                iconSize: 20,
                tooltip: 'Add category',
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (_isEditing) ...[
          ..._categoryControllers.asMap().entries.map((entry) {
            final index = entry.key;
            final controller = entry.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: controller,
                      decoration: InputDecoration(
                        hintText: 'Category ${index + 1}',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                    ),
                  ),
                  if (_categoryControllers.length > 1) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.remove_circle, color: Colors.red),
                      onPressed: () => _removeCategory(index),
                      iconSize: 20,
                    ),
                  ],
                ],
              ),
            );
          }).toList(),
        ] else ...[
          if (_currentMemory.categories.isEmpty)
            Text(
              'No categories',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurface.withOpacity(0.5),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _currentMemory.categories.map((category) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    category,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ],
    );
  }

  Widget _buildRemindersSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.notifications,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Reminders:',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ..._currentMemory.reminders.map((reminder) {
          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.tertiaryContainer,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.alarm,
                  size: 16,
                  color: Theme.of(context).colorScheme.onTertiaryContainer,
                ),
                const SizedBox(width: 8),
                                 Expanded(
                   child: Column(
                     crossAxisAlignment: CrossAxisAlignment.start,
                     children: [
                       Text(
                         reminder.title,
                         style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                           color: Theme.of(context).colorScheme.onTertiaryContainer,
                           fontWeight: FontWeight.w600,
                         ),
                       ),
                       if (reminder.description.isNotEmpty) ...[
                         const SizedBox(height: 4),
                         Text(
                           reminder.description,
                           style: Theme.of(context).textTheme.bodySmall?.copyWith(
                             color: Theme.of(context).colorScheme.onTertiaryContainer.withOpacity(0.8),
                           ),
                         ),
                       ],
                     ],
                   ),
                 ),
              ],
            ),
          );
        }).toList(),
      ],
    );
  }

  Widget _buildStatsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              Icons.analytics,
              size: 20,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              'Memory Stats:',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceVariant,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: [
              _buildStatRow(context, 'Word Count:', '${_currentMemory.rawText.split(' ').length} words'),
              const SizedBox(height: 8),
              _buildStatRow(context, 'Character Count:', '${_currentMemory.rawText.length} characters'),
              const SizedBox(height: 8),
              _buildStatRow(context, 'Processing Status:', _currentMemory.isProcessed ? 'AI Processed' : 'Raw Input'),
              if (_currentMemory.similarityScore > 0) ...[
                const SizedBox(height: 8),
                _buildStatRow(context, 'Relevance Score:', '${(_currentMemory.similarityScore * 100).toStringAsFixed(1)}%'),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStatRow(BuildContext context, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  String _formatFullTimestamp(DateTime timestamp) {
    final weekdays = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
    final months = [
      'January', 'February', 'March', 'April', 'May', 'June',
      'July', 'August', 'September', 'October', 'November', 'December'
    ];

    final weekday = weekdays[timestamp.weekday - 1];
    final month = months[timestamp.month - 1];
    final day = timestamp.day;
    final year = timestamp.year;
    final hour = timestamp.hour.toString().padLeft(2, '0');
    final minute = timestamp.minute.toString().padLeft(2, '0');

    return '$weekday, $month $day, $year at $hour:$minute';
  }
}