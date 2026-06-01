import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import 'rss_provider.dart';

final authRepositoryProvider = FutureProvider<AuthRepository>((ref) async {
  final client = await ref.watch(apiClientProvider.future);
  return AuthRepository(client);
});

final loginCookieProvider = FutureProvider<bool>((ref) async {
  final auth = await ref.watch(authRepositoryProvider.future);
  return auth.hasLoginCookies();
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

  Future<void> importLoginCookies(String cookieHeader, {Uri? uri}) {
    return _client.saveCookieString(uri ?? nodeSeekUri, cookieHeader);
  }

  Future<void> clearLoginCookies() {
    return _client.clearCookies();
  }
}
