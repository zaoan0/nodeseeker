import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'api_client.dart';
import 'api_exception.dart';

class SignInApi {
  const SignInApi(this._client);

  final ApiClient _client;

  Future<SignInResult> signIn() async {
    // TODO: NodeSeek 未提供公开签到 API，这里先按站内签到页面和表单做启发式适配。
    final pageUri = Uri.https('www.nodeseek.com', '/mission/daily');
    final Response<String> pageResponse;
    try {
      pageResponse = await _client.dio.getUri<String>(
        pageUri,
        options: _client.noCacheOptions(),
      );
    } on DioException catch (error) {
      throw networkExceptionFor('签到页面请求', error);
    }

    final Document document;
    try {
      document = html_parser.parse(pageResponse.data as String);
    } on Object catch (error) {
      throw ParseException('签到页面解析失败', cause: error);
    }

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

    Response<String>? submitResponse;
    if (method == 'get') {
      try {
        submitResponse = await _client.dio.getUri<String>(
          targetUri.replace(
            queryParameters: {...targetUri.queryParameters, ...fields},
          ),
          options: options,
        );
      } on DioException catch (error) {
        throw networkExceptionFor('签到请求', error);
      }
    } else {
      try {
        submitResponse = await _client.dio.postUri<String>(
          targetUri,
          data: fields,
          options: options,
        );
      } on DioException catch (error) {
        throw networkExceptionFor('签到请求', error);
      }
    }

    final submitOutcome = _parseOutcome(submitResponse.data);
    if (submitOutcome != null) {
      return submitOutcome;
    }

    final verifyResponse = await _fetchSignInPage(pageUri);
    final verifyDocument = html_parser.parse(verifyResponse.data as String);
    final verifyOutcome = _parseOutcome(verifyResponse.data as String);
    if (verifyOutcome != null) {
      return verifyOutcome;
    }

    if (_alreadySigned(verifyDocument)) {
      return const SignInResult(message: '签到成功', alreadySigned: true);
    }

    throw const SignInException('签到结果未能确认，请稍后刷新页面查看');
  }

  Future<Response<String>> _fetchSignInPage(Uri pageUri) async {
    try {
      return await _client.dio.getUri<String>(
        pageUri,
        options: _client.noCacheOptions(),
      );
    } on DioException catch (error) {
      throw networkExceptionFor('签到结果校验', error);
    }
  }

  SignInResult? _parseOutcome(String? html) {
    final text = (html ?? '').replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.isEmpty) {
      return null;
    }

    if (text.contains('已签到') ||
        text.contains('今日已签') ||
        text.contains('明天再来')) {
      return const SignInResult(message: '今日已签到', alreadySigned: true);
    }

    if (text.contains('签到成功') ||
        text.contains('签到完成') ||
        text.contains('获得') ||
        text.contains('奖励')) {
      return const SignInResult(message: '签到成功', alreadySigned: true);
    }

    if (text.contains('签到失败') ||
        text.contains('重复签到') ||
        text.contains('未登录') ||
        text.contains('请先登录')) {
      throw SignInException(text);
    }

    return null;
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

class SignInException extends ApiException {
  const SignInException(super.message, {super.cause});
}
