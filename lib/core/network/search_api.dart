import 'package:dio/dio.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../../models/rss_post.dart';
import 'api_client.dart';
import 'api_exception.dart';

class SearchApi {
  const SearchApi(this._client);

  final ApiClient _client;

  Future<List<RssPost>> searchPosts(String keyword) async {
    final trimmedKeyword = keyword.trim();
    if (trimmedKeyword.isEmpty) {
      return const [];
    }

    // TODO: NodeSeek 暂无公开搜索 API，这里先适配站内搜索页的 HTML 结果。
    final uri = Uri.https('www.nodeseek.com', '/search', {'q': trimmedKeyword});
    final Response<String> response;
    try {
      response = await _client.dio.getUri<String>(
        uri,
        options: _client.noCacheOptions(),
      );
    } on DioException catch (error) {
      throw networkExceptionFor('搜索请求', error);
    }

    return SearchApi.parseSearchResults(response.data as String, uri);
  }

  static List<RssPost> parseSearchResults(String html, Uri pageUri) {
    try {
      final document = html_parser.parse(html);
      final candidates = _resultCandidates(document);
      final seenLinks = <String>{};
      final results = <RssPost>[];

      for (final element in candidates) {
        final post = _parseResult(element, pageUri);
        if (post == null) {
          continue;
        }
        if (seenLinks.add(post.link)) {
          results.add(post);
        }
      }

      return results;
    } on ApiException {
      rethrow;
    } on Object catch (error) {
      throw ParseException('搜索结果解析失败', cause: error);
    }
  }

  static List<Element> _resultCandidates(Document document) {
    final selectors = [
      'article',
      '[class*="post"]',
      '[class*="topic"]',
      '[class*="thread"]',
      '[class*="item"]',
      'a[href*="/post/"]',
      'a[href*="/post-"]',
    ];
    final seen = <Element>{};
    final result = <Element>[];

    for (final selector in selectors) {
      for (final element in document.querySelectorAll(selector)) {
        final candidate = element.localName == 'a' ? element : element;
        if (seen.add(candidate) &&
            !_hasSelectedAncestor(candidate, result) &&
            _looksLikePostResult(candidate)) {
          result.add(candidate);
        }
      }
    }

    return result;
  }

  static bool _hasSelectedAncestor(Element element, List<Element> selected) {
    var parent = element.parentNode;
    while (parent != null) {
      if (parent is Element && selected.contains(parent)) {
        return true;
      }
      parent = parent.parentNode;
    }
    return false;
  }

  static bool _looksLikePostResult(Element element) {
    final className = element.className.toLowerCase();
    if (className.contains('list') ||
        className.contains('results') ||
        className.contains('container') ||
        className.contains('wrapper')) {
      return false;
    }

    final link = _postLinkElement(element);
    if (link == null) {
      return false;
    }

    final title = _titleOf(element, link);
    return title.length >= 2;
  }

  static RssPost? _parseResult(Element element, Uri pageUri) {
    final linkElement = _postLinkElement(element);
    if (linkElement == null) {
      return null;
    }

    final href = linkElement.attributes['href']?.trim() ?? '';
    if (href.isEmpty) {
      return null;
    }

    final link = pageUri.resolve(href).toString();
    final title = _titleOf(element, linkElement);
    if (title.isEmpty) {
      return null;
    }

    return RssPost(
      title: title,
      link: link,
      guid: link,
      description: _descriptionOf(element, title),
      author: _firstText(element, const [
        '[class*="author"]',
        '[class*="username"]',
        '[class*="user"]',
        'a[href*="/user/"]',
      ]),
      category: _firstText(element, const [
        '[class*="category"]',
        '[class*="tag"]',
        '[class*="badge"]',
      ]),
      pubDate: null,
    );
  }

  static Element? _postLinkElement(Element element) {
    if (element.localName == 'a' && _isPostHref(element.attributes['href'])) {
      return element;
    }

    for (final link in element.querySelectorAll('a[href]')) {
      if (_isPostHref(link.attributes['href'])) {
        return link;
      }
    }
    return null;
  }

  static bool _isPostHref(String? href) {
    final value = href?.trim() ?? '';
    return value.contains('/post/') || value.contains('/post-');
  }

  static String _titleOf(Element element, Element linkElement) {
    final title = _firstText(element, const [
      '[class*="title"]',
      'h1',
      'h2',
      'h3',
    ]);
    if (title.isNotEmpty) {
      return title;
    }
    return linkElement.text.trim();
  }

  static String _descriptionOf(Element element, String title) {
    final description = _firstText(element, const [
      '[class*="excerpt"]',
      '[class*="summary"]',
      '[class*="description"]',
      '[class*="content"]',
      'p',
    ]);
    if (description.isNotEmpty && description != title) {
      return description;
    }

    final text = element.text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text == title) {
      return '';
    }
    return text;
  }

  static String _firstText(Element element, List<String> selectors) {
    for (final selector in selectors) {
      final match = element.querySelector(selector);
      final text = match?.text.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
      if (text.isNotEmpty) {
        return text;
      }
    }
    return '';
  }
}
