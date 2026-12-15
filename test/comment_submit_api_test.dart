import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/api_client.dart';
import 'package:nodeseeker/core/network/comment_api.dart';

void main() {
  group('评论提交结果校验', () {
    test('提交响应包含成功文本时返回成功', () async {
      final api = CommentApi(
        _sequentialClient([_formHtml(), '<html><body>评论成功</body></html>']),
      );

      final result = await api.submitComment(
        postUrl: 'https://www.nodeseek.com/post-1-1',
        content: '新的评论',
      );

      expect(result.message, '评论已提交');
    });

    test('提交响应不明确时重拉页面确认评论内容', () async {
      final api = CommentApi(
        _sequentialClient([
          _formHtml(),
          '<html><body>没有明确结果</body></html>',
          '''
<html>
  <body>
    <section class="comment-list">
      <article id="comment-1" class="comment-item">
        <a class="author">Alice</a>
        <div class="comment-content">新的评论</div>
      </article>
    </section>
  </body>
</html>
''',
        ]),
      );

      final result = await api.submitComment(
        postUrl: 'https://www.nodeseek.com/post-1-1',
        content: '新的评论',
      );

      expect(result.message, '评论已提交');
    });

    test('提交响应包含失败文本时抛出评论异常', () async {
      final api = CommentApi(
        _sequentialClient([_formHtml(), '<html><body>请先登录后再评论</body></html>']),
      );

      await expectLater(
        api.submitComment(
          postUrl: 'https://www.nodeseek.com/post-1-1',
          content: '新的评论',
        ),
        throwsA(isA<CommentSubmitException>()),
      );
    });

    test('提交和重拉页面都无法确认时抛出评论异常', () async {
      final api = CommentApi(
        _sequentialClient([
          _formHtml(),
          '<html><body>没有明确结果</body></html>',
          '<html><body>仍然没有评论</body></html>',
        ]),
      );

      await expectLater(
        api.submitComment(
          postUrl: 'https://www.nodeseek.com/post-1-1',
          content: '新的评论',
        ),
        throwsA(
          isA<CommentSubmitException>().having(
            (error) => error.message,
            'message',
            '评论结果未能确认，请稍后刷新页面查看',
          ),
        ),
      );
    });
  });
}

String _formHtml() {
  return '''
<html>
  <body>
    <form action="/comment" method="post">
      <input name="csrf" value="1" />
      <textarea name="content"></textarea>
    </form>
  </body>
</html>
''';
}

ApiClient _sequentialClient(List<String> responses) {
  final dio = Dio(BaseOptions(responseType: ResponseType.plain))
    ..httpClientAdapter = _SequentialHtmlAdapter(responses);
  return ApiClient(dio, CookieJar());
}

class _SequentialHtmlAdapter implements HttpClientAdapter {
  _SequentialHtmlAdapter(List<String> responses) : _responses = responses;

  final List<String> _responses;
  var _index = 0;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final html =
        _responses[_index < _responses.length ? _index : _responses.length - 1];
    _index++;
    return ResponseBody.fromString(
      html,
      200,
      headers: {
        Headers.contentTypeHeader: ['text/html'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
