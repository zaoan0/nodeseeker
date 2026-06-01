import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nodeseeker/main.dart';
import 'package:nodeseeker/models/post_comment.dart';
import 'package:nodeseeker/models/rss_feed.dart';
import 'package:nodeseeker/models/rss_post.dart';
import 'package:nodeseeker/providers/auth_provider.dart';
import 'package:nodeseeker/providers/rss_provider.dart';

void main() {
  testWidgets('显示首页列表', (WidgetTester tester) async {
    final fakeFeed = RssFeed(
      title: 'NodeSeek',
      description: '描述',
      link: 'https://www.nodeseek.com',
      language: 'zh-cn',
      lastBuildDate: DateTime(2026, 6, 1),
      items: const [
        RssPost(
          title: '测试帖子',
          link: 'https://www.nodeseek.com/post/1',
          guid: '1',
          description: '<p>帖子摘要</p>',
          author: '作者',
          category: 'daily',
          pubDate: null,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          rssFeedProvider.overrideWith((ref) async => fakeFeed),
          loginCookieProvider.overrideWith((ref) async => false),
          commentProvider.overrideWith((ref, postUrl) async {
            return const [
              PostComment(
                id: 'comment-1',
                author: '评论者',
                contentHtml: '<p>评论内容</p>',
                floor: 1,
                createdAtText: '刚刚',
              ),
            ];
          }),
        ],
        child: const NodeSeekerApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('NodeSeek'), findsOneWidget);
    expect(find.text('测试帖子'), findsOneWidget);
    expect(find.text('作者'), findsOneWidget);
    expect(find.text('帖子摘要'), findsOneWidget);
    expect(find.text('共 1 条帖子，继续下拉可刷新'), findsOneWidget);

    await tester.tap(find.text('测试帖子'));
    await tester.pumpAndSettle();

    expect(find.text('帖子详情'), findsOneWidget);
    expect(find.text('原帖链接'), findsOneWidget);
    expect(find.text('https://www.nodeseek.com/post/1'), findsOneWidget);
    expect(find.text('发表评论'), findsOneWidget);
    expect(find.text('发送'), findsOneWidget);
    expect(find.text('评论者'), findsOneWidget);
  });
}
