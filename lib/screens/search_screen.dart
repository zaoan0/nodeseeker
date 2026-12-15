import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/rss_post.dart';
import '../providers/rss_provider.dart';
import '../widgets/post_card.dart';
import 'post_detail_screen.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final TextEditingController _keywordController = TextEditingController();
  String _keyword = '';

  @override
  void dispose() {
    _keywordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = _keyword.isEmpty
        ? null
        : ref.watch(searchProvider(_keyword));

    return Scaffold(
      appBar: AppBar(title: const Text('搜索')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: _keywordController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: '搜索帖子关键词',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _keywordController.text.isEmpty
                    ? null
                    : IconButton(
                        onPressed: _clearKeyword,
                        icon: const Icon(Icons.clear),
                      ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: _submitKeyword,
            ),
          ),
          Expanded(
            child: _keyword.isEmpty
                ? _SearchPlaceholder(theme: theme)
                : results!.when(
                    data: (items) => _SearchResultList(
                      keyword: _keyword,
                      items: items,
                      onRefresh: () =>
                          ref.refresh(searchProvider(_keyword).future),
                    ),
                    error: (error, stackTrace) => _SearchErrorView(
                      message: error.toString(),
                      onRetry: () => ref.invalidate(searchProvider(_keyword)),
                    ),
                    loading: () =>
                        const Center(child: CircularProgressIndicator()),
                  ),
          ),
        ],
      ),
    );
  }

  void _submitKeyword(String value) {
    final keyword = value.trim();
    if (keyword.isEmpty) {
      setState(() => _keyword = '');
      return;
    }

    setState(() => _keyword = keyword);
  }

  void _clearKeyword() {
    _keywordController.clear();
    setState(() => _keyword = '');
  }
}

class _SearchPlaceholder extends StatelessWidget {
  const _SearchPlaceholder({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Text(
          '输入关键词后按键盘搜索',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _SearchResultList extends StatelessWidget {
  const _SearchResultList({
    required this.keyword,
    required this.items,
    required this.onRefresh,
  });

  final String keyword;
  final List<RssPost> items;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            const SizedBox(height: 160),
            Center(child: Text('未找到与“$keyword”相关的帖子')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        itemCount: items.length,
        separatorBuilder: (context, index) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final post = items[index];
          return PostCard(post: post, onTap: () => _openPost(context, post));
        },
      ),
    );
  }

  void _openPost(BuildContext context, RssPost post) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => PostDetailScreen(post: post),
      ),
    );
  }
}

class _SearchErrorView extends StatelessWidget {
  const _SearchErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('搜索失败', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('重试')),
          ],
        ),
      ),
    );
  }
}
