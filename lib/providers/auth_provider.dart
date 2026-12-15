import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import 'rss_provider.dart';

final authRepositoryProvider = FutureProvider<AuthRepository>((ref) async {
  final client = await ref.watch(apiClientProvider.future);
  return AuthRepository(client);
});

final loginSessionProvider = FutureProvider<LoginSessionStatus>((ref) async {
  final auth = await ref.watch(authRepositoryProvider.future);
  return auth.validateSession();
});

class AuthRepository {
  const AuthRepository(this._client);

  static final Uri nodeSeekUri = Uri.parse('https://www.nodeseek.com');
  static final Uri rssUri = Uri.parse('https://rss.nodeseek.com');

  final ApiClient _client;

  Future<bool> hasLoginCookies() async {
    final rootCookies = await _client.loadCookies(nodeSeekUri);
    if (rootCookies.isNotEmpty) {
      return true;
    }

    final rssCookies = await _client.loadCookies(rssUri);
    return rssCookies.isNotEmpty;
  }

  Future<LoginSessionStatus> validateSession() async {
    if (!await hasLoginCookies()) {
      return const LoginSessionStatus.noCookies();
    }

    final Response<String> response;
    try {
      response = await _client.dio.getUri<String>(
        nodeSeekUri,
        options: _client.noCacheOptions(),
      );
    } on DioException catch (error) {
      return LoginSessionStatus.validationUnavailable(
        message: _validationFailureMessage(error),
      );
    }

    try {
      return parseSessionHtml(response.data as String);
    } on ApiException {
      rethrow;
    } on Object catch (error) {
      throw ParseException('登录态页面解析失败', cause: error);
    }
  }

  static LoginSessionStatus parseSessionHtml(String html) {
    final document = html_parser.parse(html);
    if (_looksLoggedIn(document)) {
      return const LoginSessionStatus.valid();
    }
    if (_looksLoggedOut(document)) {
      return const LoginSessionStatus.invalid();
    }
    return const LoginSessionStatus.invalid(message: '无法确认登录态，请重新导入 Cookie');
  }

  static String _validationFailureMessage(DioException error) {
    final statusCode = error.response?.statusCode;
    if (statusCode == 401 || statusCode == 403) {
      return '登录态校验被站点防护拦截，Cookie 已保留，请稍后重试或改用浏览器复制完整 Cookie';
    }
    return '无法连接 NodeSeek 校验登录态，Cookie 已保留，请检查网络后重试';
  }

  static bool _looksLoggedIn(Document document) {
    final html = document.outerHtml.toLowerCase();
    return html.contains('/account/signout') ||
        html.contains('/account/logout') ||
        html.contains('logout') ||
        html.contains('退出登录');
  }

  static bool _looksLoggedOut(Document document) {
    for (final link in document.querySelectorAll('a[href]')) {
      final href = (link.attributes['href'] ?? '').toLowerCase();
      if (href.contains('/account/signin') ||
          href.contains('/account/login') ||
          href.contains('/login')) {
        return true;
      }
    }

    final text = document.body?.text.replaceAll(RegExp(r'\s+'), ' ') ?? '';
    return text.contains('登录') || text.toLowerCase().contains('sign in');
  }

  Future<void> importLoginCookies(String cookieHeader, {Uri? uri}) {
    return _client.saveCookieString(uri ?? nodeSeekUri, cookieHeader);
  }

  Future<LoginSessionStatus> importAndValidateLoginCookies(
    String cookieHeader, {
    Uri? uri,
  }) async {
    await importLoginCookies(cookieHeader, uri: uri);
    final status = await validateSession();
    if (!status.isValid && status.shouldClearCookies) {
      await clearLoginCookies();
    }
    return status;
  }

  Future<void> clearLoginCookies() {
    return _client.clearCookies();
  }
}

class LoginSessionStatus {
  const LoginSessionStatus._({
    required this.hasCookies,
    required this.isValid,
    required this.message,
    required this.shouldClearCookies,
  });

  const LoginSessionStatus.noCookies()
    : this._(
        hasCookies: false,
        isValid: false,
        message: '未登录',
        shouldClearCookies: false,
      );

  const LoginSessionStatus.valid()
    : this._(
        hasCookies: true,
        isValid: true,
        message: '登录态有效',
        shouldClearCookies: false,
      );

  const LoginSessionStatus.invalid({String message = '登录 Cookie 已失效'})
    : this._(
        hasCookies: true,
        isValid: false,
        message: message,
        shouldClearCookies: true,
      );

  const LoginSessionStatus.validationUnavailable({required String message})
    : this._(
        hasCookies: true,
        isValid: false,
        message: message,
        shouldClearCookies: false,
      );

  final bool hasCookies;
  final bool isValid;
  final String message;
  final bool shouldClearCookies;
}
