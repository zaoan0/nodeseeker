import 'package:dio/dio.dart';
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

  Future<void> submitComment({
    required String postUrl,
    required String content,
    String? replyToCommentId,
  }) async {
    final trimmedContent = content.trim();
    if (postUrl.isEmpty || trimmedContent.isEmpty) {
      throw const CommentSubmitException('评论内容不能为空');
    }

    final pageResponse = await _client.dio.getUri(Uri.parse(postUrl));
    final document = html_parser.parse(pageResponse.data as String);
    final form = _commentForm(document);
    if (form == null) {
      throw const CommentSubmitException('未找到评论表单，请确认已登录');
    }

    final fields = _formFields(form);
    final contentField = _contentFieldName(form);
    if (contentField.isEmpty) {
      throw const CommentSubmitException('未找到评论输入框');
    }

    fields[contentField] = trimmedContent;
    if (replyToCommentId != null && replyToCommentId.isNotEmpty) {
      fields['reply_to'] = replyToCommentId;
    }

    final action = form.attributes['action']?.trim() ?? '';
    final method = (form.attributes['method'] ?? 'post').toLowerCase();
    final targetUri = _resolveAction(postUrl, action);

    if (method == 'get') {
      await _client.dio.getUri(targetUri.replace(queryParameters: fields));
      return;
    }

    await _client.dio.postUri(
      targetUri,
      data: FormData.fromMap(fields),
      options: Options(contentType: Headers.formUrlEncodedContentType),
    );
  }

  List<PostComment> parseComments(String html) {
    final document = html_parser.parse(html);
    final candidates = _commentCandidates(document);

    return candidates
        .map(_parseComment)
        .where((comment) => comment.contentHtml.trim().isNotEmpty)
        .toList(growable: false);
  }

  Element? _commentForm(Document document) {
    final forms = document.querySelectorAll('form');
    for (final form in forms) {
      final textArea = form.querySelector('textarea');
      final action = form.attributes['action']?.toLowerCase() ?? '';
      final id = form.id.toLowerCase();
      final className = form.className.toLowerCase();
      if (textArea != null &&
          (action.contains('comment') ||
              action.contains('reply') ||
              id.contains('comment') ||
              id.contains('reply') ||
              className.contains('comment') ||
              className.contains('reply'))) {
        return form;
      }
    }

    for (final form in forms) {
      if (form.querySelector('textarea') != null) {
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

  String _contentFieldName(Element form) {
    final names = ['content', 'comment', 'message', 'body', 'text'];
    for (final name in names) {
      final match = form.querySelector('textarea[name="$name"]');
      if (match != null) {
        return name;
      }
    }

    final textarea = form.querySelector('textarea[name]');
    return textarea?.attributes['name']?.trim() ?? '';
  }

  Uri _resolveAction(String postUrl, String action) {
    final baseUri = Uri.parse(postUrl);
    if (action.isEmpty) {
      return baseUri;
    }
    return baseUri.resolve(action);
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

class CommentSubmitException implements Exception {
  const CommentSubmitException(this.message);

  final String message;

  @override
  String toString() => message;
}
