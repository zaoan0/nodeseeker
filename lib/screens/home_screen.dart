import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_exception.dart';
import '../models/rss_feed.dart';
import '../providers/auth_provider.dart';
import '../providers/rss_provider.dart';
import '../screens/login_cookie_sheet.dart';
import '../screens/login_webview_screen.dart';
import '../screens/post_detail_screen.dart';
import '../screens/search_screen.dart';
import '../widgets/post_card.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  bool _isSigningIn = false;

  Future<void> _signIn() async {
    setState(() {
      _isSigningIn = true;
    });

    try {
      final api = await ref.read(signInApiProvider.future);
      final result = await api.signIn();
      ref.invalidate(loginSessionProvider);
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(result.message)));
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.message)));
      }
    } on Exception catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSigningIn = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final feed = ref.watch(rssFeedProvider);
    final cachedFeed = ref.watch(rssFeedCacheProvider);
    final loginSession = ref.watch(loginSessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('NodeSeeker'),
        actions: [
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (context) => const SearchScreen(),
                ),
              );
            },
            icon: const Icon(Icons.search),
            tooltip: '搜索',
          ),
          loginSession.when(
            data: (session) => session.isValid
                ? IconButton(
                    onPressed: _isSigningIn ? null : _signIn,
                    icon: _isSigningIn
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.event_available),
                    tooltip: '签到',
                  )
                : const SizedBox.shrink(),
            loading: () => const SizedBox.shrink(),
            error: (error, stackTrace) => const SizedBox.shrink(),
          ),
          loginSession.when(
            data: (session) => session.hasCookies
                ? PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    onSelected: (value) async {
                      if (value == 'login') {
                        final result = await showModalBottomSheet<bool>(
                          context: context,
                          isScrollControlled: true,
                          builder: (context) => const LoginCookieSheet(),
                        );
                        if (result == true) {
                          ref.invalidate(loginSessionProvider);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('登录 Cookie 已保存，正在校验登录态'),
                              ),
                            );
                          }
                        }
                      } else if (value == 'web-login') {
                        await _openWebLogin();
                      } else if (value == 'clear') {
                        final auth = await ref.read(
                          authRepositoryProvider.future,
                        );
                        await auth.clearLoginCookies();
                        ref.invalidate(loginSessionProvider);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('登录 Cookie 已清除')),
                          );
                        }
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'login',
                        child: Text(
                          session.isValid ? '更新 Cookie' : '重新导入 Cookie',
                        ),
                      ),
                      PopupMenuItem(
                        enabled: false,
                        child: Text(session.message),
                      ),
                      const PopupMenuItem(
                        value: 'web-login',
                        child: Text('网页登录'),
                      ),
                      const PopupMenuItem(
                        value: 'clear',
                        child: Text('清除 Cookie'),
                      ),
                    ],
                  )
                : PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert),
                    onSelected: (value) async {
                      if (value == 'login') {
                        final result = await showModalBottomSheet<bool>(
                          context: context,
                          isScrollControlled: true,
                          builder: (context) => const LoginCookieSheet(),
                        );
                        if (result == true) {
                          ref.invalidate(loginSessionProvider);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('登录 Cookie 已保存，正在校验登录态'),
                              ),
                            );
                          }
                        }
                      } else if (value == 'web-login') {
                        await _openWebLogin();
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(value: 'login', child: Text('导入 Cookie')),
                      PopupMenuItem(value: 'web-login', child: Text('网页登录')),
                    ],
                  ),
            loading: () => const Padding(
              padding: EdgeInsets.only(right: 16),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
            error: (error, stackTrace) => const SizedBox.shrink(),
          ),
        ],
      ),
      body: feed.when(
        data: (data) {
          if (data.items.isEmpty) {
            return RefreshIndicator(
              onRefresh: () => ref.refresh(rssFeedProvider.future),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 160),
                  Center(child: Text('暂无帖子')),
                ],
              ),
            );
          }

          return _PostList(feed: data, onRefresh: _refreshFeed);
        },
        error: (error, stackTrace) => cachedFeed == null
            ? _ErrorView(
                message: error.toString(),
                onRetry: () => ref.invalidate(rssFeedProvider),
              )
            : _PostList(
                feed: cachedFeed,
                errorMessage: error.toString(),
                onRefresh: _refreshFeed,
              ),
        loading: () => cachedFeed == null
            ? const Center(child: CircularProgressIndicator())
            : _PostList(
                feed: cachedFeed,
                isRefreshing: true,
                onRefresh: _refreshFeed,
              ),
      ),
    );
  }

  Future<void> _refreshFeed() {
    return ref.refresh(rssFeedProvider.future);
  }

  Future<void> _openWebLogin() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (context) => const LoginWebViewScreen()),
    );
    if (result == true) {
      ref.invalidate(loginSessionProvider);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('网页登录完成，正在校验登录态')));
      }
    }
  }
}

class _PostList extends StatelessWidget {
  const _PostList({
    required this.feed,
    required this.onRefresh,
    this.isRefreshing = false,
    this.errorMessage,
  });

  final RssFeed feed;
  final Future<void> Function() onRefresh;
  final bool isRefreshing;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    feed.title.isNotEmpty ? feed.title : '最新帖子',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (isRefreshing) ...[
                    const SizedBox(height: 8),
                    const LinearProgressIndicator(),
                  ],
                  if (errorMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      '刷新失败，已保留本地列表：$errorMessage',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            sliver: SliverList.separated(
              itemCount: feed.items.length + 1,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                if (index == feed.items.length) {
                  return _ListFooter(totalCount: feed.items.length);
                }

                final post = feed.items[index];
                return PostCard(
                  post: post,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => PostDetailScreen(post: post),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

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
            Text('加载失败', style: theme.textTheme.titleMedium),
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

class _ListFooter extends StatelessWidget {
  const _ListFooter({required this.totalCount});

  final int totalCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Center(
        child: Text(
          '共 $totalCount 条帖子，继续下拉可刷新',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
