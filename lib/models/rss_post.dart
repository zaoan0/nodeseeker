class RssPost {
  const RssPost({
    required this.title,
    required this.link,
    required this.guid,
    required this.description,
    required this.author,
    required this.category,
    required this.pubDate,
  });

  final String title;
  final String link;
  final String guid;
  final String description;
  final String author;
  final String category;
  final DateTime? pubDate;
}
