import 'package:nodeseeker/core/network/sign_in_api.dart';
import 'package:flutter/material.dart';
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
          description: '<p>帖子摘要</p><img src="https://example.com/a.png" />',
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
          loginSessionProvider.overrideWith(
            (ref) async => const LoginSessionStatus.valid(),
          ),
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
          searchProvider.overrideWith((ref, keyword) async {
            return const [
              RssPost(
                title: '搜索结果',
                link: 'https://www.nodeseek.com/post/2',
                guid: '2',
                description: '<p>搜索摘要</p>',
                author: '搜索作者',
                category: 'search',
                pubDate: null,
              ),
            ];
          }),
          signInApiProvider.overrideWith((ref) async => const _FakeSignInApi()),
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

    final signInButton = find.byTooltip('签到');
    expect(signInButton, findsOneWidget);

    final searchButton = find.byTooltip('搜索');
    await tester.tap(searchButton);
    await tester.pumpAndSettle();

    expect(find.text('搜索'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '测试');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();

    expect(find.text('搜索结果'), findsOneWidget);
  });
}

class _FakeSignInApi implements SignInApi {
  const _FakeSignInApi();

  @override
  Future<SignInResult> signIn() async {
    return const SignInResult(message: '签到成功');
  }
}
