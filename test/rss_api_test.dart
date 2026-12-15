import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/api_exception.dart';
import 'package:nodeseeker/core/network/rss_api.dart';
import 'package:nodeseeker/models/rss_feed.dart';
import 'package:nodeseeker/models/rss_post.dart';

void main() {
  group('RSS 解析', () {
    test('解析 NodeSeek RSS 基本字段和 HTTP 日期', () {
      final feed = RssApi.parseFeedXml('''
<?xml version="1.0" encoding="UTF-8"?>
<rss xmlns:dc="http://purl.org/dc/elements/1.1/" version="2.0">
  <channel>
    <title><![CDATA[NodeSeek]]></title>
    <description><![CDATA[论坛 RSS]]></description>
    <link>https://www.nodeseek.com</link>
    <language>zh-cn</language>
    <lastBuildDate>Mon, 01 Jun 2026 10:58:24 GMT</lastBuildDate>
    <item>
      <title><![CDATA[测试帖子]]></title>
      <description><![CDATA[帖子摘要]]></description>
      <link>https://www.nodeseek.com/post-1-1</link>
      <guid isPermaLink="false">1</guid>
      <category><![CDATA[daily]]></category>
      <dc:creator><![CDATA[作者]]></dc:creator>
      <pubDate>Mon, 01 Jun 2026 10:58:25 GMT</pubDate>
    </item>
  </channel>
</rss>
''');

      expect(feed.title, 'NodeSeek');
      expect(feed.description, '论坛 RSS');
      expect(feed.link, 'https://www.nodeseek.com');
      expect(feed.language, 'zh-cn');
      expect(feed.lastBuildDate, DateTime.utc(2026, 6, 1, 10, 58, 24));
      expect(feed.items, hasLength(1));

      final post = feed.items.single;
      expect(post.title, '测试帖子');
      expect(post.description, '帖子摘要');
      expect(post.link, 'https://www.nodeseek.com/post-1-1');
      expect(post.guid, '1');
      expect(post.category, 'daily');
      expect(post.author, '作者');
      expect(post.pubDate, DateTime.utc(2026, 6, 1, 10, 58, 25));
    });

    test('缺少 channel 时抛出解析异常', () {
      expect(
        () => RssApi.parseFeedXml('<rss version="2.0"></rss>'),
        throwsA(isA<ParseException>()),
      );
    });

    test('非法 XML 时抛出解析异常', () {
      expect(
        () => RssApi.parseFeedXml('<rss><channel></rss>'),
        throwsA(isA<ParseException>()),
      );
    });
  });

  group('HTTP 日期解析', () {
    test('兼容 RSS HTTP 日期格式', () {
      expect(
        parseHttpDate('Mon, 01 Jun 2026 10:58:25 GMT'),
        DateTime.utc(2026, 6, 1, 10, 58, 25),
      );
    });

    test('兼容 ISO 日期格式', () {
      expect(
        parseHttpDate('2026-06-01T10:58:25Z'),
        DateTime.utc(2026, 6, 1, 10, 58, 25),
      );
    });

    test('非法日期返回 null', () {
      expect(parseHttpDate('不是日期'), isNull);
    });
  });

  group('RSS 列表合并', () {
    test('刷新时保留旧帖子并把新帖子排在前面', () {
      final oldPost = _post(
        guid: '1',
        title: '旧帖子',
        pubDate: DateTime.utc(2026, 6, 1, 10),
      );
      final latestPost = _post(
        guid: '2',
        title: '新帖子',
        pubDate: DateTime.utc(2026, 6, 1, 11),
      );

      final merged = RssApi.mergeFeeds(_feed([oldPost]), _feed([latestPost]));

      expect(merged.items.map((post) => post.title), ['新帖子', '旧帖子']);
    });

    test('刷新时按 guid 去重并使用最新内容', () {
      final merged = RssApi.mergeFeeds(
        _feed([
          _post(guid: '1', title: '旧标题', pubDate: DateTime.utc(2026, 6, 1)),
        ]),
        _feed([
          _post(guid: '1', title: '新标题', pubDate: DateTime.utc(2026, 6, 2)),
        ]),
      );

      expect(merged.items, hasLength(1));
      expect(merged.items.single.title, '新标题');
    });
  });
}

RssFeed _feed(List<RssPost> items) {
  return RssFeed(
    title: 'NodeSeek',
    description: '',
    link: 'https://www.nodeseek.com',
    language: 'zh-cn',
    lastBuildDate: null,
    items: items,
  );
}

RssPost _post({
  required String guid,
  required String title,
  DateTime? pubDate,
}) {
  return RssPost(
    title: title,
    link: 'https://www.nodeseek.com/post-$guid-1',
    guid: guid,
    description: '',
    author: '',
    category: 'daily',
    pubDate: pubDate,
  );
}
