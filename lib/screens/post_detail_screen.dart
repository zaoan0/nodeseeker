import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_exception.dart';
import '../models/post_comment.dart';
import '../models/rss_post.dart';
import '../providers/rss_provider.dart';
import '../widgets/nodeseek_html.dart';

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.post});

  final RssPost post;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final TextEditingController _commentController = TextEditingController();
  bool _isSubmitting = false;
  String? _submitError;
  PostComment? _replyTarget;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final timeText = _formatDate(widget.post.pubDate);
    final postContent = ref.watch(postContentProvider(widget.post.link));
    final comments = ref.watch(commentProvider(widget.post.link));

    return Scaffold(
      appBar: AppBar(title: const Text('帖子详情')),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _PostMeta(post: widget.post, timeText: timeText),
            const SizedBox(height: 12),
            Text(
              widget.post.title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 16),
            _PostContent(
              content: postContent,
              fallbackHtml: widget.post.description,
              baseUrl: widget.post.link,
              onRefresh: () =>
                  ref.invalidate(postContentProvider(widget.post.link)),
            ),
            const SizedBox(height: 24),
            _SourceLink(link: widget.post.link),
            const SizedBox(height: 24),
            _CommentComposer(
              controller: _commentController,
              replyTarget: _replyTarget,
              comments: comments,
              isSubmitting: _isSubmitting,
              submitError: _submitError,
              onPickReplyTarget: _pickReplyTarget,
              onCancelReply: _cancelReply,
              onSubmit: _submitComment,
            ),
            const SizedBox(height: 24),
            _CommentSection(
              comments: comments,
              baseUrl: widget.post.link,
              onRefresh: () =>
                  ref.invalidate(commentProvider(widget.post.link)),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty) {
      setState(() => _submitError = '评论内容不能为空');
      return;
    }

    setState(() {
      _isSubmitting = true;
      _submitError = null;
    });

    try {
      final api = await ref.read(commentApiProvider.future);
      final result = await api.submitComment(
        postUrl: widget.post.link,
        content: content,
        replyToCommentId: _replyTarget?.id,
      );
      _commentController.clear();
      _cancelReply();
      ref.invalidate(commentProvider(widget.post.link));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(result.message)));
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() => _submitError = error.message);
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _submitError = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  void _pickReplyTarget(PostComment comment) {
    setState(() {
      _replyTarget = comment;
    });
  }

  void _cancelReply() {
    setState(() {
      _replyTarget = null;
    });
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

class _PostContent extends StatelessWidget {
  const _PostContent({
    required this.content,
    required this.fallbackHtml,
    required this.baseUrl,
    required this.onRefresh,
  });

  final AsyncValue<String> content;
  final String fallbackHtml;
  final String baseUrl;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return content.when(
      data: (html) {
        if (html.trim().isNotEmpty) {
          return NodeSeekHtml(
            html: html,
            baseUrl: baseUrl,
            textStyle: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
          );
        }
        return _PostSummaryFallback(html: fallbackHtml, baseUrl: baseUrl);
      },
      loading: () {
        if (fallbackHtml.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _PostSummaryFallback(html: fallbackHtml, baseUrl: baseUrl),
            const SizedBox(height: 12),
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              '正在加载完整正文...',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
      error: (error, stackTrace) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PostSummaryFallback(html: fallbackHtml, baseUrl: baseUrl),
          const SizedBox(height: 12),
          Text(
            '完整正文加载失败：$error',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
            label: const Text('重试加载正文'),
          ),
        ],
      ),
    );
  }
}

class _PostSummaryFallback extends StatelessWidget {
  const _PostSummaryFallback({required this.html, required this.baseUrl});

  final String html;
  final String baseUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (html.isEmpty) {
      return Text(
        '暂无正文摘要',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      );
    }

    return NodeSeekHtml(
      html: html,
      baseUrl: baseUrl,
      textStyle: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
    );
  }
}

class _CommentComposer extends StatelessWidget {
  const _CommentComposer({
    required this.controller,
    required this.replyTarget,
    required this.comments,
    required this.isSubmitting,
    required this.submitError,
    required this.onPickReplyTarget,
    required this.onCancelReply,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final PostComment? replyTarget;
  final AsyncValue<List<PostComment>> comments;
  final bool isSubmitting;
  final String? submitError;
  final ValueChanged<PostComment> onPickReplyTarget;
  final VoidCallback onCancelReply;
  final Future<void> Function() onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final commentsList = comments.when(
      data: (value) => value,
      error: (error, stackTrace) => const <PostComment>[],
      loading: () => const <PostComment>[],
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '发表评论',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                if (commentsList.isNotEmpty)
                  TextButton.icon(
                    onPressed: isSubmitting
                        ? null
                        : () => _showReplyPicker(context, commentsList),
                    icon: const Icon(Icons.reply, size: 18),
                    label: const Text('选择回复'),
                  ),
              ],
            ),
            if (replyTarget != null) ...[
              const SizedBox(height: 8),
              InputChip(
                label: Text(
                  '回复 ${replyTarget!.author.isEmpty ? replyTarget!.id : replyTarget!.author}',
                ),
                onDeleted: isSubmitting ? null : onCancelReply,
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              enabled: !isSubmitting,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: '写下你的评论',
                border: OutlineInputBorder(),
              ),
            ),
            if (submitError != null) ...[
              const SizedBox(height: 8),
              Text(
                submitError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: isSubmitting ? null : onSubmit,
                icon: isSubmitting
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send),
                label: const Text('发送'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showReplyPicker(
    BuildContext context,
    List<PostComment> commentsList,
  ) async {
    final selected = await showModalBottomSheet<PostComment>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView.separated(
          shrinkWrap: true,
          itemCount: commentsList.length,
          separatorBuilder: (context, index) => const Divider(height: 1),
          itemBuilder: (context, index) {
            final comment = commentsList[index];
            final title = comment.author.isNotEmpty ? comment.author : '匿名用户';
            final subtitle = comment.contentHtml.replaceAll(
              RegExp('<[^>]+>'),
              ' ',
            );
            return ListTile(
              title: Text(title),
              subtitle: Text(
                subtitle.trim(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              onTap: () => Navigator.of(context).pop(comment),
            );
          },
        ),
      ),
    );

    if (selected != null) {
      onPickReplyTarget(selected);
    }
  }
}

class _CommentSection extends StatelessWidget {
  const _CommentSection({
    required this.comments,
    required this.baseUrl,
    required this.onRefresh,
  });

  final AsyncValue<List<PostComment>> comments;
  final String baseUrl;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              '评论',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            TextButton.icon(
              onPressed: onRefresh,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('刷新评论'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        comments.when(
          data: (items) {
            if (items.isEmpty) {
              return Text(
                '暂无评论',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              );
            }

            return Column(
              children: [
                for (final comment in items) ...[
                  _CommentCard(comment: comment, baseUrl: baseUrl),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
          error: (error, stackTrace) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '评论加载失败：$error',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onRefresh,
                icon: const Icon(Icons.refresh),
                label: const Text('重试加载评论'),
              ),
            ],
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
        ),
      ],
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.comment, required this.baseUrl});

  final PostComment comment;
  final String baseUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final floorText = comment.floor == null ? '' : '#${comment.floor}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    comment.author.isNotEmpty ? comment.author : '匿名用户',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (floorText.isNotEmpty)
                  Text(
                    floorText,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            if (comment.createdAtText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                comment.createdAtText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            NodeSeekHtml(
              html: comment.contentHtml,
              baseUrl: baseUrl,
              textStyle: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _PostMeta extends StatelessWidget {
  const _PostMeta({required this.post, required this.timeText});

  final RssPost post;
  final String timeText;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (post.category.isNotEmpty)
          Chip(
            label: Text(post.category),
            visualDensity: VisualDensity.compact,
          ),
        if (post.author.isNotEmpty)
          _MetaText(icon: Icons.person_outline, text: post.author),
        if (timeText.isNotEmpty)
          _MetaText(icon: Icons.schedule, text: timeText),
      ],
    );
  }
}

class _MetaText extends StatelessWidget {
  const _MetaText({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: theme.colorScheme.onSurfaceVariant),
        const SizedBox(width: 4),
        Text(
          text,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SourceLink extends StatelessWidget {
  const _SourceLink({required this.link});

  final String link;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '原帖链接',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              link,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
