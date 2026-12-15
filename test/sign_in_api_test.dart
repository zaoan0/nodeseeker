import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/api_client.dart';
import 'package:nodeseeker/core/network/sign_in_api.dart';

void main() {
  group('签到结果校验', () {
    test('页面已显示已签到时直接返回已签到', () async {
      final api = SignInApi(
        _singleResponseClient('''
<html>
  <body>
    <div>今日已签到</div>
  </body>
</html>
'''),
      );

      final result = await api.signIn();

      expect(result.alreadySigned, isTrue);
      expect(result.message, '今日已签到');
    });

    test('提交响应包含成功文本时返回签到成功', () async {
      final api = SignInApi(
        _sequentialClient([
          '<html><body><form action="/mission/daily" method="post"><input name="csrf" value="1" /><textarea name="content"></textarea></form></body></html>',
          '<html><body>签到成功，获得 10 积分</body></html>',
        ]),
      );

      final result = await api.signIn();

      expect(result.alreadySigned, isTrue);
      expect(result.message, '签到成功');
    });

    test('无法确认结果时抛出签到异常', () async {
      final api = SignInApi(
        _sequentialClient([
          '<html><body><form action="/mission/daily" method="post"><input name="csrf" value="1" /><textarea name="content"></textarea></form></body></html>',
          '<html><body>页面没有明确结果</body></html>',
          '<html><body>页面依然没有明确结果</body></html>',
        ]),
      );

      await expectLater(
        api.signIn(),
        throwsA(
          isA<SignInException>().having(
            (error) => error.message,
            'message',
            '签到结果未能确认，请稍后刷新页面查看',
          ),
        ),
      );
    });
  });
}

ApiClient _singleResponseClient(String html) {
  return _sequentialClient([html]);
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
