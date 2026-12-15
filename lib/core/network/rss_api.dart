import 'package:dio/dio.dart';
import 'package:xml/xml.dart';

import '../../models/rss_feed.dart';
import '../../models/rss_post.dart';
import 'api_exception.dart';
import 'api_client.dart';

class RssApi {
  RssApi(this._client);

  static final Uri feedUri = Uri.https('rss.nodeseek.com', '/');

  final ApiClient _client;

  Future<RssFeed> fetchFeed() async {
    try {
      final response = await _client.dio.getUri(
        feedUri,
        options: _client.noCacheOptions(
          extraAccept: 'application/xml, text/xml, */*',
        ),
      );
      final data = response.data;
      if (data is! String) {
        throw ParseException('RSS 响应格式错误');
      }
      return parseFeedXml(data);
    } on DioException catch (error) {
      throw networkExceptionFor('RSS 请求', error);
    } on ApiException {
      rethrow;
    } on Exception catch (error) {
      throw ParseException('RSS 加载失败', cause: error);
    }
  }

  static RssFeed parseFeedXml(String xmlText) {
    try {
      final document = XmlDocument.parse(xmlText);
      final channels = document.findAllElements('channel');
      if (channels.isEmpty) {
        throw ParseException('RSS 缺少频道信息');
      }
      final channel = channels.first;

      return RssFeed(
        title: _textOf(channel, 'title'),
        description: _textOf(channel, 'description'),
        link: _textOf(channel, 'link'),
        language: _textOf(channel, 'language'),
        lastBuildDate: _parseDate(_textOf(channel, 'lastBuildDate')),
        items: channel
            .findElements('item')
            .map(_parsePost)
            .toList(growable: false),
      );
    } on ApiException {
      rethrow;
    } on XmlParserException catch (error) {
      throw ParseException('RSS XML 解析失败', cause: error);
    } on Exception catch (error) {
      throw ParseException('RSS 解析失败', cause: error);
    }
  }

  static RssFeed mergeFeeds(RssFeed? previous, RssFeed latest) {
    if (previous == null) {
      return latest;
    }

    final posts = <String, RssPost>{};
    for (final post in latest.items) {
      posts[_postKey(post)] = post;
    }
    for (final post in previous.items) {
      posts.putIfAbsent(_postKey(post), () => post);
    }

    final items = posts.values.toList()
      ..sort((a, b) {
        final dateCompare = _dateSortValue(b).compareTo(_dateSortValue(a));
        if (dateCompare != 0) {
          return dateCompare;
        }
        return _idSortValue(b).compareTo(_idSortValue(a));
      });

    return latest.copyWith(items: items);
  }

  static String _postKey(RssPost post) {
    final guid = post.guid.trim();
    if (guid.isNotEmpty) {
      return 'guid:$guid';
    }
    final link = post.link.trim();
    if (link.isNotEmpty) {
      return 'link:$link';
    }
    return 'title:${post.title.trim()}';
  }

  static int _dateSortValue(RssPost post) {
    return post.pubDate?.millisecondsSinceEpoch ?? 0;
  }

  static int _idSortValue(RssPost post) {
    final source = post.guid.isNotEmpty ? post.guid : post.link;
    return int.tryParse(RegExp(r'\d+').firstMatch(source)?.group(0) ?? '') ?? 0;
  }

  static RssPost _parsePost(XmlElement element) {
    return RssPost(
      title: _textOf(element, 'title'),
      link: _textOf(element, 'link'),
      guid: _textOf(element, 'guid'),
      description: _textOf(element, 'description'),
      author: _textOf(element, 'dc:creator'),
      category: _textOf(element, 'category'),
      pubDate: _parseDate(_textOf(element, 'pubDate')),
    );
  }

  static String _textOf(XmlElement element, String name) {
    final values = element.findElements(name);
    if (values.isEmpty) {
      return '';
    }
    return values.first.innerText.trim();
  }

  static DateTime? _parseDate(String value) {
    if (value.isEmpty) {
      return null;
    }
    return parseHttpDate(value);
  }
}
