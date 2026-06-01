import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nodeseeker/main.dart';
import 'package:nodeseeker/models/rss_feed.dart';
import 'package:nodeseeker/models/rss_post.dart';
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
          description: '帖子摘要',
          author: '作者',
          category: 'daily',
          pubDate: null,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [rssFeedProvider.overrideWith((ref) async => fakeFeed)],
        child: const NodeSeekerApp(),
      ),
    );

    await tester.pumpAndSettle();

    expect(find.text('NodeSeeker'), findsOneWidget);
    expect(find.text('测试帖子'), findsOneWidget);
    expect(find.text('作者'), findsOneWidget);
  });
}
