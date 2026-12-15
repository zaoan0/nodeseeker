import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import 'api_client.dart';
import 'api_exception.dart';

class PostApi {
  PostApi(this._client);

  final ApiClient _client;

  Future<String> fetchPostContent(String postUrl) async {
    if (postUrl.isEmpty) {
      return '';
    }

    final Response<String> response;
    try {
      response = await _client.dio.getUri<String>(
        Uri.parse(postUrl),
        options: _client.noCacheOptions(),
      );
    } on DioException catch (error) {
      throw networkExceptionFor('帖子正文请求', error);
    }

    return parsePostContent(response.data ?? '');
  }

  static String parsePostContent(String html) {
    try {
      final document = html_parser.parse(html);
      final element = _postContentElement(document);
      if (element == null) {
        return '';
      }

      _removeNonContentNodes(element);
      return element.innerHtml.trim();
    } on ApiException {
      rethrow;
    } on Object catch (error) {
      throw ParseException('帖子正文解析失败', cause: error);
    }
  }

  static Element? _postContentElement(Document document) {
    const selectors = [
      '[class*="post-content"]',
      '[class*="topic-content"]',
      '[class*="thread-content"]',
      '[class*="article-content"]',
      '[id*="post-content"]',
      '[id*="topic-content"]',
      '[class*="markdown-body"]',
      '[class*="markdown"]',
      'article [class*="content"]',
      'main [class*="content"]',
      'main article',
      'article',
    ];

    for (final selector in selectors) {
      final matches = document.querySelectorAll(selector);
      for (final element in matches) {
        if (_looksLikePostContent(element)) {
          return element;
        }
      }
    }
    return null;
  }

  static bool _looksLikePostContent(Element element) {
    final text = element.text.trim();
    if (text.length < 2) {
      return false;
    }

    final marker = '${element.className} ${element.id}'.toLowerCase();
    if (marker.contains('comment') ||
        marker.contains('reply') ||
        marker.contains('search') ||
        marker.contains('list') ||
        marker.contains('nav') ||
        marker.contains('footer')) {
      return false;
    }

    if (element.localName == 'form' ||
        element.querySelector('textarea') != null) {
      return false;
    }

    return true;
  }

  static void _removeNonContentNodes(Element element) {
    const selectors = [
      'script',
      'style',
      'noscript',
      'form',
      'nav',
      'aside',
      'footer',
      '[class*="comment"]',
      '[class*="reply"]',
      '[id*="comment"]',
      '[id*="reply"]',
      '[class*="action"]',
      '[class*="toolbar"]',
      '[class*="meta"]',
      '[class*="pagination"]',
    ];

    for (final selector in selectors) {
      for (final node in element.querySelectorAll(selector).toList()) {
        node.remove();
      }
    }
  }
}
