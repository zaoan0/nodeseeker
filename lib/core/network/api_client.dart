import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

class ApiClient {
  ApiClient._(this._dio, this._cookieJar);

  final Dio _dio;
  final PersistCookieJar _cookieJar;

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
          HttpHeaders.userAgentHeader: 'NodeSeeker/1.0 (+https://nodeseek.com)',
        },
      ),
    );

    dio.interceptors.add(CookieManager(cookieJar));

    return ApiClient._(dio, cookieJar);
  }

  Dio get dio => _dio;

  Future<void> saveCookies(Uri uri, List<Cookie> cookies) {
    return _cookieJar.saveFromResponse(uri, cookies);
  }

  Future<void> saveCookieString(Uri uri, String cookieHeader) async {
    final cookies = <Cookie>[];
    for (final part in cookieHeader.split(';')) {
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
      if (name.isEmpty) {
        continue;
      }

      cookies.add(
        Cookie(name, value)
          ..domain = uri.host
          ..path = '/',
      );
    }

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
}
