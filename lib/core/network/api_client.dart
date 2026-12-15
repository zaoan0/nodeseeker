import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

class ApiClient {
  ApiClient(this._dio, this._cookieJar);

  final Dio _dio;
  final CookieJar _cookieJar;

  static Future<ApiClient> create() async {
    final directory = await getApplicationDocumentsDirectory();
    final cookieJar = PersistCookieJar(
      storage: FileStorage('${directory.path}/cookies'),
    );

    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://rss.nodeseek.com',
        connectTimeout: const Duration(seconds: 15),
        receiveTimeout: const Duration(seconds: 15),
        sendTimeout: const Duration(seconds: 15),
        responseType: ResponseType.plain,
        headers: {
          HttpHeaders.acceptHeader: 'application/xml, text/xml, */*',
          HttpHeaders.userAgentHeader: _browserUserAgent,
        },
      ),
    );

    dio.interceptors.add(CookieManager(cookieJar));

    return ApiClient(dio, cookieJar);
  }

  Dio get dio => _dio;

  Options noCacheOptions({String? extraAccept}) {
    return Options(
      headers: {
        HttpHeaders.cacheControlHeader: 'no-cache, no-store, must-revalidate',
        HttpHeaders.pragmaHeader: 'no-cache',
        HttpHeaders.acceptHeader: extraAccept ?? 'text/html, */*',
        HttpHeaders.acceptLanguageHeader: 'zh-CN,zh;q=0.9,en;q=0.8',
        HttpHeaders.userAgentHeader: _browserUserAgent,
      },
    );
  }

  Future<void> saveCookies(Uri uri, List<Cookie> cookies) {
    return _cookieJar.saveFromResponse(uri, cookies);
  }

  Future<void> saveCookieString(Uri uri, String cookieHeader) async {
    final cookies = parseCookieHeader(uri, cookieHeader);
    if (cookies.isNotEmpty) {
      await saveCookies(uri, cookies);
    }
  }

  Future<void> clearCookies() {
    return _cookieJar.deleteAll();
  }

  Future<List<Cookie>> loadCookies(Uri uri) {
    return _cookieJar.loadForRequest(uri);
  }

  Future<bool> hasCookies(Uri uri) async {
    return (await loadCookies(uri)).isNotEmpty;
  }

  static List<Cookie> parseCookieHeader(Uri uri, String cookieHeader) {
    final cookies = <Cookie>[];
    final seenNames = <String>{};
    final normalizedHeader = cookieHeader
        .replaceFirst(RegExp('^cookie:', caseSensitive: false), '')
        .replaceFirst(RegExp('^set-cookie:', caseSensitive: false), '');

    for (final part in normalizedHeader.split(';')) {
      final trimmed = part.trim();
      if (trimmed.isEmpty) {
        continue;
      }

      final index = trimmed.indexOf('=');
      if (index <= 0) {
        continue;
      }

      final name = trimmed.substring(0, index).trim();
      final value = trimmed.substring(index + 1).trim();
      final lowerName = name.toLowerCase();
      if (name.isEmpty || _cookieAttributeNames.contains(lowerName)) {
        continue;
      }
      if (!seenNames.add(lowerName)) {
        continue;
      }

      cookies.add(
        Cookie(name, value)
          ..domain = uri.host
          ..path = '/',
      );
    }
    return cookies;
  }

  static const Set<String> _cookieAttributeNames = {
    'domain',
    'expires',
    'httponly',
    'max-age',
    'path',
    'samesite',
    'secure',
  };

  static const String _browserUserAgent =
      'Mozilla/5.0 (Linux; Android 12; Mobile) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0 Mobile Safari/537.36 NodeSeeker/1.0';
}
