import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../core/network/comment_api.dart';
import '../core/network/rss_api.dart';
import '../models/post_comment.dart';
import '../models/rss_feed.dart';

final apiClientProvider = FutureProvider<ApiClient>((ref) async {
  return ApiClient.create();
});

final rssApiProvider = FutureProvider<RssApi>((ref) async {
  final client = await ref.watch(apiClientProvider.future);
  return RssApi(client);
});

final rssFeedProvider = FutureProvider<RssFeed>((ref) async {
  final api = await ref.watch(rssApiProvider.future);
  return api.fetchFeed();
});

final commentApiProvider = FutureProvider<CommentApi>((ref) async {
  final client = await ref.watch(apiClientProvider.future);
  return CommentApi(client);
});

final commentProvider = FutureProvider.family<List<PostComment>, String>((
  ref,
  postUrl,
) async {
  final api = await ref.watch(commentApiProvider.future);
  return api.fetchComments(postUrl);
});
