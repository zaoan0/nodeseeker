import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/network/api_client.dart';
import '../core/network/comment_api.dart';
import '../core/network/post_api.dart';
import '../core/network/rss_api.dart';
import '../core/network/search_api.dart';
import '../core/network/sign_in_api.dart';
import '../models/post_comment.dart';
import '../models/rss_feed.dart';
import '../models/rss_post.dart';

final apiClientProvider = FutureProvider<ApiClient>((ref) async {
  return ApiClient.create();
});

final rssApiProvider = FutureProvider<RssApi>((ref) async {
  final client = await ref.watch(apiClientProvider.future);
  return RssApi(client);
});

final rssFeedCacheProvider = NotifierProvider<RssFeedCache, RssFeed?>(
  RssFeedCache.new,
);

class RssFeedCache extends Notifier<RssFeed?> {
  @override
  RssFeed? build() => null;

  void update(RssFeed feed) {
    state = feed;
  }
}

final rssFeedProvider = FutureProvider<RssFeed>((ref) async {
  final api = await ref.watch(rssApiProvider.future);
  final latest = await api.fetchFeed();
  final merged = RssApi.mergeFeeds(ref.read(rssFeedCacheProvider), latest);
  ref.read(rssFeedCacheProvider.notifier).update(merged);
  return merged;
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

final postApiProvider = FutureProvider<PostApi>((ref) async {
  final client = await ref.watch(apiClientProvider.future);
  return PostApi(client);
});

final postContentProvider = FutureProvider.family<String, String>((
  ref,
  postUrl,
) async {
  final api = await ref.watch(postApiProvider.future);
  return api.fetchPostContent(postUrl);
});

final searchApiProvider = FutureProvider<SearchApi>((ref) async {
  final client = await ref.watch(apiClientProvider.future);
  return SearchApi(client);
});

final searchProvider = FutureProvider.family<List<RssPost>, String>((
  ref,
  keyword,
) async {
  final api = await ref.watch(searchApiProvider.future);
  return api.searchPosts(keyword);
});

final signInApiProvider = FutureProvider<SignInApi>((ref) async {
  final client = await ref.watch(apiClientProvider.future);
  return SignInApi(client);
});
