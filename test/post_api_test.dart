import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/api_client.dart';
import 'package:nodeseeker/core/network/api_exception.dart';
import 'package:nodeseeker/core/network/post_api.dart';

void main() {
  group('帖子正文解析', () {
    test('优先解析帖子正文容器并移除评论和操作区', () {
      final html = PostApi.parsePostContent('''
<html>
  <body>
    <main>
      <article class="post-content">
        <div class="post-meta">Alice 2026-01-01</div>
        <p>完整帖子正文</p>
        <img src="/image.png" />
        <div class="post-actions">点赞</div>
        <section class="comment-list">
          <article class="comment-item">这是一条评论</article>
        </section>
      </article>
    </main>
  </body>
</html>
''');

      expect(html, contains('完整帖子正文'));
      expect(html, contains('<img src="/image.png"'));
      expect(html, isNot(contains('Alice 2026-01-01')));
      expect(html, isNot(contains('点赞')));
      expect(html, isNot(contains('这是一条评论')));
    });

    test('兼容 markdown 容器', () {
      final html = PostApi.parsePostContent('''
<div class="markdown-body">
  <h2>标题</h2>
  <p>Markdown 正文</p>
</div>
''');

      expect(html, contains('<h2>标题</h2>'));
      expect(html, contains('Markdown 正文'));
    });

    test('找不到正文时返回空字符串', () {
      final html = PostApi.parsePostContent('''
<nav>导航</nav>
<section class="comment-list">
  <article class="comment-item">只有评论</article>
</section>
''');

      expect(html, isEmpty);
    });
  });

  group('帖子正文请求', () {
    test('请求失败时抛出网络异常', () async {
      final api = PostApi(_failingClient());

      await expectLater(
        api.fetchPostContent('https://www.nodeseek.com/post-1-1'),
        throwsA(
          isA<NetworkException>().having(
            (error) => error.message,
            'message',
            '帖子正文请求失败，请检查网络连接',
          ),
        ),
      );
    });
  });
}

ApiClient _failingClient() {
  final dio = Dio(BaseOptions(responseType: ResponseType.plain))
    ..httpClientAdapter = _FailingAdapter();
  return ApiClient(dio, CookieJar());
}

class _FailingAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
      error: '测试网络错误',
    );
  }

  @override
  void close({bool force = false}) {}
}
