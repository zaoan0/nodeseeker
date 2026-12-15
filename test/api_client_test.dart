import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/api_client.dart';

void main() {
  group('Cookie 解析', () {
    final uri = Uri.parse('https://www.nodeseek.com');

    test('解析普通 Cookie 请求头', () {
      final cookies = ApiClient.parseCookieHeader(
        uri,
        'Cookie: foo=bar; token=abc',
      );

      expect(cookies, hasLength(2));
      expect(cookies[0].name, 'foo');
      expect(cookies[0].value, 'bar');
      expect(cookies[0].domain, 'www.nodeseek.com');
      expect(cookies[0].path, '/');
      expect(cookies[1].name, 'token');
      expect(cookies[1].value, 'abc');
    });

    test('过滤 Set-Cookie 属性', () {
      final cookies = ApiClient.parseCookieHeader(
        uri,
        'Set-Cookie: session=abc; Path=/; HttpOnly; Secure; SameSite=Lax; Max-Age=3600',
      );

      expect(cookies, hasLength(1));
      expect(cookies.single.name, 'session');
      expect(cookies.single.value, 'abc');
    });

    test('忽略重复 Cookie 名称', () {
      final cookies = ApiClient.parseCookieHeader(
        uri,
        'foo=bar; Foo=baz; token=abc',
      );

      expect(cookies.map((cookie) => cookie.name), ['foo', 'token']);
      expect(cookies.first.value, 'bar');
    });

    test('忽略空片段和无效片段', () {
      final cookies = ApiClient.parseCookieHeader(
        uri,
        '; ; no_equal; =empty; valid=value',
      );

      expect(cookies, hasLength(1));
      expect(cookies.single.name, 'valid');
      expect(cookies.single.value, 'value');
    });
  });
}
