import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/api_client.dart';
import 'package:nodeseeker/core/network/api_exception.dart';
import 'package:nodeseeker/core/network/comment_api.dart';
import 'package:nodeseeker/core/network/post_api.dart';
import 'package:nodeseeker/core/network/search_api.dart';
import 'package:nodeseeker/core/network/sign_in_api.dart';

void main() {
  group('网络异常映射', () {
    test('搜索请求失败时抛出 NetworkException', () async {
      final api = SearchApi(_failingClient());

      await expectLater(
        api.searchPosts('flutter'),
        throwsA(
          isA<NetworkException>().having(
            (error) => error.message,
            'message',
            '搜索请求失败，请检查网络连接',
          ),
        ),
      );
    });

    test('评论请求失败时抛出 NetworkException', () async {
      final api = CommentApi(_failingClient());

      await expectLater(
        api.fetchComments('https://www.nodeseek.com/post-1-1'),
        throwsA(
          isA<NetworkException>().having(
            (error) => error.message,
            'message',
            '评论请求失败，请检查网络连接',
          ),
        ),
      );
    });

    test('帖子正文请求失败时抛出 NetworkException', () async {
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

    test('签到页面请求失败时抛出 NetworkException', () async {
      final api = SignInApi(_failingClient());

      await expectLater(
        api.signIn(),
        throwsA(
          isA<NetworkException>().having(
            (error) => error.message,
            'message',
            '签到页面请求失败，请检查网络连接',
          ),
        ),
      );
    });

    test('Cloudflare 防护拦截时给出明确提示', () async {
      final api = PostApi(_cloudflareChallengeClient());

      await expectLater(
        api.fetchPostContent('https://www.nodeseek.com/post-1-1'),
        throwsA(
          isA<NetworkException>().having(
            (error) => error.message,
            'message',
            '帖子正文请求被站点防护拦截，请先用内置网页登录或手动导入浏览器 Cookie 后重试',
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

ApiClient _cloudflareChallengeClient() {
  final dio = Dio(BaseOptions(responseType: ResponseType.plain))
    ..httpClientAdapter = _CloudflareChallengeAdapter();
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
