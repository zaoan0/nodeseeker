import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/search_api.dart';

void main() {
  group('搜索解析', () {
    final pageUri = Uri.parse('https://www.nodeseek.com/search?q=flutter');

    test('解析帖子标题、链接、摘要、作者和分类', () {
      final results = SearchApi.parseSearchResults('''
<main class="search-results">
  <article class="topic-item">
    <a class="topic-title" href="/post-123-1">Flutter 客户端开发</a>
    <a class="author" href="/user/alice">Alice</a>
    <span class="category">dev</span>
    <p class="summary">这是搜索结果摘要</p>
  </article>
</main>
''', pageUri);

      expect(results, hasLength(1));
      expect(results.single.title, 'Flutter 客户端开发');
      expect(results.single.link, 'https://www.nodeseek.com/post-123-1');
      expect(results.single.guid, 'https://www.nodeseek.com/post-123-1');
      expect(results.single.description, '这是搜索结果摘要');
      expect(results.single.author, 'Alice');
      expect(results.single.category, 'dev');
      expect(results.single.pubDate, isNull);
    });

    test('兼容 /post/ 路径并解析相对链接', () {
      final results = SearchApi.parseSearchResults('''
<div class="thread-item">
  <h2><a href="/post/456">路径格式帖子</a></h2>
  <div class="content">路径格式摘要</div>
</div>
''', pageUri);

      expect(results, hasLength(1));
      expect(results.single.title, '路径格式帖子');
      expect(results.single.link, 'https://www.nodeseek.com/post/456');
      expect(results.single.description, '路径格式摘要');
    });

    test('按帖子链接去重并忽略搜索容器', () {
      final results = SearchApi.parseSearchResults('''
<section class="search-results">
  <div class="post-item">
    <a class="title" href="/post-1-1">同一帖子</a>
    <p class="summary">第一条摘要</p>
  </div>
  <a href="/post-1-1">同一帖子</a>
</section>
''', pageUri);

      expect(results, hasLength(1));
      expect(results.single.title, '同一帖子');
      expect(results.single.description, '第一条摘要');
    });

    test('忽略非帖子链接和空标题结果', () {
      final results = SearchApi.parseSearchResults('''
<div class="topic-item">
  <a href="/user/alice">Alice</a>
</div>
<div class="post-item">
  <a href="/post-2-1"> </a>
</div>
''', pageUri);

      expect(results, isEmpty);
    });
  });
}
