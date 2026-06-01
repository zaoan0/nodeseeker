import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';

import '../core/network/comment_api.dart';
import '../models/post_comment.dart';
import '../models/rss_post.dart';
import '../providers/rss_provider.dart';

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
            if (widget.post.description.isNotEmpty)
              HtmlWidget(
                widget.post.description,
                textStyle: theme.textTheme.bodyLarge?.copyWith(height: 1.6),
              )
            else
              Text(
                '暂无正文摘要',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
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
            _CommentSection(comments: comments),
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
      await api.submitComment(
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
        ).showSnackBar(const SnackBar(content: Text('评论已提交')));
      }
    } on CommentSubmitException catch (error) {
      if (mounted) {
        setState(() => _submitError = error.message);
      }
    } catch (error) {
      if (mounted) {
        setState(() => _submitError = error.toString());
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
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
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('发表评论', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            if (replyTarget != null) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '回复：${replyTarget!.author.isNotEmpty ? replyTarget!.author : '匿名用户'}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: onCancelReply,
                    child: const Text('取消回复'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            TextField(
              controller: controller,
              minLines: 3,
              maxLines: 8,
              decoration: const InputDecoration(
                hintText: '请输入评论内容',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            if (submitError != null) ...[
              Text(
                submitError!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isSubmitting
                        ? null
                        : () => _showReplyPicker(context),
                    child: const Text('选择回复对象'),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton(
                  onPressed: isSubmitting ? null : onSubmit,
                  child: isSubmitting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('发送'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showReplyPicker(BuildContext context) {
    final commentsList = comments.when(
      data: (value) => value,
      error: (error, stackTrace) => const <PostComment>[],
      loading: () => const <PostComment>[],
    );
    if (commentsList.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('暂无可回复的评论')));
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            itemCount: commentsList.length,
            separatorBuilder: (context, index) => const Divider(height: 1),
            itemBuilder: (context, index) {
              final comment = commentsList[index];
              return ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  comment.author.isNotEmpty ? comment.author : '匿名用户',
                ),
                subtitle: Text(
                  comment.contentHtml.replaceAll(RegExp(r'<[^>]+>'), ' '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () {
                  Navigator.of(context).pop();
                  onPickReplyTarget(comment);
                },
              );
            },
          ),
        );
      },
    );
  }
}

class _CommentSection extends StatelessWidget {
  const _CommentSection({required this.comments});

  final AsyncValue<List<PostComment>> comments;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('评论', style: theme.textTheme.titleMedium),
        const SizedBox(height: 12),
        comments.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, stackTrace) =>
              _CommentState(message: error.toString()),
          data: (comments) {
            if (comments.isEmpty) {
              return const _CommentState(message: '暂无评论');
            }

            return Column(
              children: [
                for (final comment in comments) ...[
                  _CommentCard(comment: comment),
                  const SizedBox(height: 12),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.comment});

  final PostComment comment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    comment.author.isNotEmpty ? comment.author : '匿名用户',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (comment.floor != null)
                  Text(
                    '#${comment.floor}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            if (comment.createdAtText.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                comment.createdAtText,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 12),
            HtmlWidget(
              comment.contentHtml,
              textStyle: theme.textTheme.bodyMedium?.copyWith(height: 1.55),
            ),
          ],
        ),
      ),
    );
  }
}

class _CommentState extends StatelessWidget {
  const _CommentState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Text(
        message,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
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
    final theme = Theme.of(context);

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
            backgroundColor: theme.colorScheme.secondaryContainer,
            labelStyle: theme.textTheme.labelMedium?.copyWith(
              color: theme.colorScheme.onSecondaryContainer,
            ),
            side: BorderSide.none,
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
          style: theme.textTheme.labelLarge?.copyWith(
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

    if (link.isEmpty) {
      return const SizedBox.shrink();
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '原帖链接',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 4),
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
