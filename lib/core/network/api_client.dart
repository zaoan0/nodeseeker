import 'dart:async';
import 'dart:io';

import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:path_provider/path_provider.dart';

class ApiClient {
  ApiClient._(this._dio);

  final Dio _dio;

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

    return ApiClient._(dio);
  }

  Dio get dio => _dio;
}
