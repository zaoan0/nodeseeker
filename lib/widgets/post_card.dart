import 'package:flutter/material.dart';

import '../models/rss_post.dart';

class PostCard extends StatelessWidget {
  const PostCard({super.key, required this.post});

  final RssPost post;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeText = _formatDate(post.pubDate);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(theme, timeText),
            const SizedBox(height: 8),
            Text(
              post.title,
              style: theme.textTheme.titleMedium,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            if (post.description.isNotEmpty)
              Text(
                post.description,
                style: theme.textTheme.bodyMedium,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(ThemeData theme, String timeText) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (post.category.isNotEmpty)
          Chip(
            label: Text(post.category),
            visualDensity: VisualDensity.compact,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        if (post.author.isNotEmpty)
          Text(post.author, style: theme.textTheme.labelMedium),
        if (timeText.isNotEmpty)
          Text(timeText, style: theme.textTheme.labelMedium),
      ],
    );
  }

  String _formatDate(DateTime? dateTime) {
    if (dateTime == null) {
      return '';
    }
    return '${dateTime.year.toString().padLeft(4, '0')}-'
        '${dateTime.month.toString().padLeft(2, '0')}-'
        '${dateTime.day.toString().padLeft(2, '0')} '
        '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}';
  }
}
