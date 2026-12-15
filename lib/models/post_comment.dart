class PostComment {
  const PostComment({
    required this.id,
    required this.author,
    required this.contentHtml,
    required this.floor,
    required this.createdAtText,
  });

  final String id;
  final String author;
  final String contentHtml;
  final int? floor;
  final String createdAtText;
}
