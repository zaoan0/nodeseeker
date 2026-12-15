import 'package:flutter_test/flutter_test.dart';
import 'package:nodeseeker/core/network/comment_api.dart';

void main() {
  group('评论解析', () {
    test('解析评论作者、正文、楼层和时间', () {
      final comments = CommentApi.parseComments('''
<html>
  <body>
    <section class="comment-list">
      <article id="comment-123" class="comment-item">
        <a class="author" href="/user/alice">Alice</a>
        <span class="floor">#1</span>
        <time title="2026-06-01 10:00">刚刚</time>
        <div class="comment-content"><p>第一条评论</p></div>
      </article>
    </section>
  </body>
</html>
''');

      expect(comments, hasLength(1));
      expect(comments.single.id, 'comment-123');
      expect(comments.single.author, 'Alice');
      expect(comments.single.floor, 1);
      expect(comments.single.createdAtText, '2026-06-01 10:00');
      expect(comments.single.contentHtml, contains('第一条评论'));
    });

    test('支持回复列表和 data ID', () {
      final comments = CommentApi.parseComments('''
<div class="reply-list">
  <div class="reply-item" data-reply-id="456">
    <span class="username">Bob</span>
    <time datetime="2026-06-01T10:05:00Z">5 分钟前</time>
    <div class="message">回复内容</div>
  </div>
</div>
''');

      expect(comments, hasLength(1));
      expect(comments.single.id, '456');
      expect(comments.single.author, 'Bob');
      expect(comments.single.createdAtText, '2026-06-01T10:05:00Z');
      expect(comments.single.contentHtml, '回复内容');
    });

    test('忽略评论表单和空评论', () {
      final comments = CommentApi.parseComments('''
<section class="comments">
  <form class="comment-form">
    <textarea name="content"></textarea>
    <button>发送</button>
  </form>
  <div id="comment-empty" class="comment-item"></div>
  <div id="comment-valid" class="comment-item">
    <a class="author">Carol</a>
    <div class="content">有效评论</div>
  </div>
</section>
''');

      expect(comments, hasLength(1));
      expect(comments.single.id, 'comment-valid');
      expect(comments.single.author, 'Carol');
      expect(comments.single.contentHtml, '有效评论');
    });

    test('同一条评论的内部正文节点不会重复解析', () {
      final comments = CommentApi.parseComments('''
<section class="comment-list">
  <article id="comment-1" class="comment-item">
    <a class="author">Alice</a>
    <div class="comment-content">正文节点也包含 comment 类名</div>
  </article>
</section>
''');

      expect(comments, hasLength(1));
      expect(comments.single.id, 'comment-1');
      expect(comments.single.contentHtml, '正文节点也包含 comment 类名');
    });
  });
}
