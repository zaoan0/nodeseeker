import 'rss_post.dart';

class RssFeed {
  const RssFeed({
    required this.title,
    required this.description,
    required this.link,
    required this.language,
    required this.lastBuildDate,
    required this.items,
  });

  final String title;
  final String description;
  final String link;
  final String language;
  final DateTime? lastBuildDate;
  final List<RssPost> items;
}
