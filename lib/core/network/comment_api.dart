import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

import '../../models/post_comment.dart';
import 'api_client.dart';

class CommentApi {
  CommentApi(this._client);

  final ApiClient _client;

  Future<List<PostComment>> fetchComments(String postUrl) async {
    if (postUrl.isEmpty) {
      return const [];
    }

    final response = await _client.dio.getUri(Uri.parse(postUrl));
    return parseComments(response.data as String);
  }

  List<PostComment> parseComments(String html) {
    final document = html_parser.parse(html);
    final candidates = _commentCandidates(document);

    return candidates
        .map(_parseComment)
        .where((comment) => comment.contentHtml.trim().isNotEmpty)
        .toList(growable: false);
  }

  List<Element> _commentCandidates(Document document) {
    final selectors = [
      '[class*="comment"]',
      '[class*="reply"]',
      '[id*="comment"]',
      '[id*="reply"]',
    ];
    final seen = <Element>{};
    final result = <Element>[];

    for (final selector in selectors) {
      for (final element in document.querySelectorAll(selector)) {
        if (seen.add(element) && _looksLikeComment(element)) {
          result.add(element);
        }
      }
    }

    return result;
  }

  bool _looksLikeComment(Element element) {
    final text = element.text.trim();
    if (text.length < 2) {
      return false;
    }

    final className = element.className.toLowerCase();
    final id = element.id.toLowerCase();
    return className.contains('comment') ||
        className.contains('reply') ||
        id.contains('comment') ||
        id.contains('reply');
  }

  PostComment _parseComment(Element element) {
    final content = _firstHtml(element, const [
      '[class*="content"]',
      '[class*="message"]',
      '[class*="markdown"]',
      '[class*="body"]',
      'article',
    ]);
    final author = _firstText(element, const [
      '[class*="author"]',
      '[class*="username"]',
      '[class*="user"] a',
      'a[href*="user"]',
    ]);
    final createdAt = _firstDateText(element);

    return PostComment(
      id: element.id,
      author: author,
      contentHtml: content.isNotEmpty ? content : element.innerHtml.trim(),
      floor: _parseFloor(element),
      createdAtText: createdAt,
    );
  }

  String _firstText(Element element, List<String> selectors) {
    for (final selector in selectors) {
      final match = element.querySelector(selector);
      final text = match?.text.trim() ?? '';
      if (text.isNotEmpty) {
        return text;
      }
    }
    return '';
  }

  String _firstHtml(Element element, List<String> selectors) {
    for (final selector in selectors) {
      final match = element.querySelector(selector);
      final html = match?.innerHtml.trim() ?? '';
      if (html.isNotEmpty) {
        return html;
      }
    }
    return '';
  }

  String _firstDateText(Element element) {
    final time = element.querySelector('time');
    if (time == null) {
      return '';
    }

    final title = time.attributes['title']?.trim() ?? '';
    if (title.isNotEmpty) {
      return title;
    }

    final dateTime = time.attributes['datetime']?.trim() ?? '';
    if (dateTime.isNotEmpty) {
      return dateTime;
    }

    return time.text.trim();
  }

  int? _parseFloor(Element element) {
    final text = element.text;
    final match = RegExp(r'#(\d+)').firstMatch(text);
    if (match == null) {
      return null;
    }
    return int.tryParse(match.group(1) ?? '');
  }
}
