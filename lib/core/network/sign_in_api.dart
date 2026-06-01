import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'api_client.dart';

class SignInApi {
  const SignInApi(this._client);

  final ApiClient _client;

  Future<SignInResult> signIn() async {
    // TODO: NodeSeek 未提供公开签到 API，这里先按站内签到页面和表单做启发式适配。
    final pageUri = Uri.https('www.nodeseek.com', '/mission/daily');
    final pageResponse = await _client.dio.getUri(pageUri);
    final document = html_parser.parse(pageResponse.data as String);

    if (_alreadySigned(document)) {
      return const SignInResult(message: '今日已签到', alreadySigned: true);
    }

    final form = _signInForm(document);
    if (form == null) {
      throw const SignInException('未找到签到入口，请确认已登录或等待适配真实接口');
    }

    final fields = _formFields(form);
    final action = form.attributes['action']?.trim() ?? '';
    final method = (form.attributes['method'] ?? 'post').toLowerCase();
    final targetUri = pageUri.resolve(action);
    final options = Options(
      contentType: Headers.formUrlEncodedContentType,
      headers: {
        'Origin': '${pageUri.scheme}://${pageUri.host}',
        'Referer': pageUri.toString(),
        'X-Requested-With': 'XMLHttpRequest',
      },
    );

    if (method == 'get') {
      await _client.dio.getUri(
        targetUri.replace(
          queryParameters: {...targetUri.queryParameters, ...fields},
        ),
        options: options,
      );
    } else {
      await _client.dio.postUri(targetUri, data: fields, options: options);
    }

    return const SignInResult(message: '签到请求已提交');
  }

  bool _alreadySigned(Document document) {
    final text = document.body?.text.replaceAll(RegExp(r'\s+'), ' ') ?? '';
    return text.contains('已签到') ||
        text.contains('今日已签') ||
        text.contains('明天再来');
  }

  Element? _signInForm(Document document) {
    final selectors = [
      'form[action*="mission"]',
      'form[action*="daily"]',
      'form[action*="sign"]',
      'form[id*="mission"]',
      'form[id*="daily"]',
      'form[id*="sign"]',
      'form[class*="mission"]',
      'form[class*="daily"]',
      'form[class*="sign"]',
    ];

    for (final selector in selectors) {
      final form = document.querySelector(selector);
      if (form != null) {
        return form;
      }
    }

    for (final form in document.querySelectorAll('form')) {
      final text = form.text.toLowerCase();
      final action = (form.attributes['action'] ?? '').toLowerCase();
      if (text.contains('签到') ||
          text.contains('sign') ||
          action.contains('mission') ||
          action.contains('daily') ||
          action.contains('sign')) {
        return form;
      }
    }

    return null;
  }

  Map<String, String> _formFields(Element form) {
    final fields = <String, String>{};
    for (final input in form.querySelectorAll('input')) {
      final name = input.attributes['name']?.trim() ?? '';
      if (name.isEmpty) {
        continue;
      }

      final type = (input.attributes['type'] ?? 'text').toLowerCase();
      if (type == 'submit' || type == 'button' || type == 'file') {
        continue;
      }
      if ((type == 'checkbox' || type == 'radio') &&
          !input.attributes.containsKey('checked')) {
        continue;
      }

      fields[name] = input.attributes['value'] ?? '';
    }

    for (final textarea in form.querySelectorAll('textarea')) {
      final name = textarea.attributes['name']?.trim() ?? '';
      if (name.isNotEmpty) {
        fields[name] = textarea.text.trim();
      }
    }

    return fields;
  }
}

class SignInResult {
  const SignInResult({required this.message, this.alreadySigned = false});

  final String message;
  final bool alreadySigned;
}

class SignInException implements Exception {
  const SignInException(this.message);

  final String message;

  @override
  String toString() => message;
}
