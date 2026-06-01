import 'package:xml/xml.dart';

import '../../models/rss_feed.dart';
import '../../models/rss_post.dart';
import 'api_client.dart';

class RssApi {
  RssApi(this._client);

  final ApiClient _client;

  Future<RssFeed> fetchFeed() async {
    final response = await _client.dio.get('/');
    final document = XmlDocument.parse(response.data as String);
    final channel = document.findAllElements('channel').first;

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
  }

  RssPost _parsePost(XmlElement element) {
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

  String _textOf(XmlElement element, String name) {
    final values = element.findElements(name);
    if (values.isEmpty) {
      return '';
    }
    return values.first.innerText.trim();
  }

  DateTime? _parseDate(String value) {
    if (value.isEmpty) {
      return null;
    }
    try {
      return DateTime.parse(value);
    } on FormatException {
      return null;
    }
  }
}
