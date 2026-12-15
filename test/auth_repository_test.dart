import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/api_client.dart';
import 'package:nodeseeker/providers/auth_provider.dart';

void main() {
  group('登录态解析', () {
    test('包含退出入口时识别为有效登录态', () {
      final status = AuthRepository.parseSessionHtml('''
<html>
  <body>
    <nav>
      <a href="/user/alice">Alice</a>
      <a href="/account/signout">退出登录</a>
    </nav>
  </body>
</html>
''');

      expect(status.hasCookies, isTrue);
      expect(status.isValid, isTrue);
      expect(status.message, '登录态有效');
    });

    test('包含登录入口时识别为失效 Cookie', () {
      final status = AuthRepository.parseSessionHtml('''
<html>
  <body>
    <a href="/account/signin">登录</a>
  </body>
</html>
''');

      expect(status.hasCookies, isTrue);
      expect(status.isValid, isFalse);
      expect(status.message, '登录 Cookie 已失效');
    });

    test('无法确认时提示重新导入 Cookie', () {
      final status = AuthRepository.parseSessionHtml('''
<html>
  <body>
    <main>NodeSeek</main>
  </body>
</html>
''');

      expect(status.hasCookies, isTrue);
      expect(status.isValid, isFalse);
      expect(status.message, '无法确认登录态，请重新导入 Cookie');
    });
  });

  group('Cookie 导入校验', () {
    test('导入后登录态无效时清理 Cookie', () async {
      final cookieJar = CookieJar();
      final dio = Dio(BaseOptions(responseType: ResponseType.plain))
        ..httpClientAdapter = _HtmlAdapter('''
<html>
  <body>
    <a href="/account/signin">登录</a>
  </body>
</html>
''');
      final auth = AuthRepository(ApiClient(dio, cookieJar));

      final status = await auth.importAndValidateLoginCookies(
        'foo=bar',
        uri: AuthRepository.nodeSeekUri,
      );

      expect(status.isValid, isFalse);
      expect(
        await cookieJar.loadForRequest(AuthRepository.nodeSeekUri),
        isEmpty,
      );
    });

    test('校验被站点防护拦截时保留 Cookie', () async {
      final cookieJar = CookieJar();
      final dio = Dio(BaseOptions(responseType: ResponseType.plain))
        ..httpClientAdapter = _CloudflareChallengeAdapter();
      final auth = AuthRepository(ApiClient(dio, cookieJar));

      final status = await auth.importAndValidateLoginCookies(
        'foo=bar',
        uri: AuthRepository.nodeSeekUri,
      );

      expect(status.isValid, isFalse);
      expect(status.shouldClearCookies, isFalse);
      expect(status.message, contains('站点防护'));
      expect(
        await cookieJar.loadForRequest(AuthRepository.nodeSeekUri),
        isNotEmpty,
      );
    });
  });
}

class _HtmlAdapter implements HttpClientAdapter {
  const _HtmlAdapter(this.html);

  final String html;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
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

class _CloudflareChallengeAdapter implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      '<html><body>cloudflare challenge-platform</body></html>',
      403,
      headers: {
        HttpHeaders.serverHeader: ['cloudflare'],
        'cf-mitigated': ['challenge'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
