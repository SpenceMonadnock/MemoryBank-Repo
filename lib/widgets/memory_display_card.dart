import 'package:flutter/material.dart';
import '../models/memory_model.dart';

class MemoryDisplayCard extends StatelessWidget {
  final ProcessedMemory memory;

  const MemoryDisplayCard({
    super.key,
    required this.memory,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Column(
        children: [
          // Summary Card
          _InfoCard(
            title: 'AI Summary',
            content: memory.summary,
            icon: Icons.auto_awesome,
            color: Colors.blue,
          ),
          
          // Categories Card
          if (memory.categories.isNotEmpty) ...[
            const SizedBox(height: 10),
            _CategoriesCard(categories: memory.categories),
          ],
          
          // Reminder Card
          if (memory.reminder.isNotEmpty) ...[
            const SizedBox(height: 10),
            _InfoCard(
              title: 'Reminder',
              content: memory.reminder,
              icon: Icons.notification_important,
              color: Colors.orange,
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String title;
  final String content;
  final IconData icon;
  final Color color;

  const _InfoCard({
    required this.title,
    required this.content,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: color,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              content,
              style: const TextStyle(fontSize: 15, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoriesCard extends StatelessWidget {
  final List<String> categories;

  const _CategoriesCard({
    required this.categories,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.category, color: Colors.purple, size: 20),
                SizedBox(width: 8),
                Text(
                  'Categories',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.purple,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: categories.map((category) => 
                _CategoryChip(category: category),
              ).toList(),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String category;

  const _CategoryChip({
    required this.category,
  });

  @override
  Widget build(BuildContext context) {
    Color chipColor = _getCategoryColor(category);
    
    return Chip(
      label: Text(
        category,
        style: const TextStyle(
          fontWeight: FontWeight.w500,
          fontSize: 12,
        ),
      ),
      backgroundColor: chipColor.withOpacity(0.1),
      side: BorderSide(color: chipColor, width: 1),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    );
  }

  Color _getCategoryColor(String category) {
    switch (category.toLowerCase()) {
      case 'task':
        return Colors.red;
      case 'business_idea':
      case 'business':
        return Colors.green;
      case 'meeting':
        return Colors.blue;
      case 'note':
        return Colors.grey;
      case 'reminder':
        return Colors.orange;
      case 'productivity':
        return Colors.indigo;
      default:
        return Colors.blueGrey;
    }
  }
}