# NodeSeeker

> **开发记录**　2026 年 6 月 1 日从 Flutter 工程初始化开始，依次实现 RSS、帖子详情、评论、登录、搜索与签到。可查看 [12 条开发提交](https://github.com/zaoan0/nodeseeker/commits/81cd96e79449e828e7d9277ef4bfd7b0c928f8a1/)。12 月 15 日整理发布，补齐工作区中的 WebView、网络层与测试。早期历史保留原时间与说明，改用隐私邮箱，并移除本机工作说明和工具元数据。

NodeSeeker 是面向 Android 优先体验的 NodeSeek 论坛第三方 Flutter 客户端。

## 当前能力

- 浏览 NodeSeek RSS 最新帖子列表。
- 查看帖子详情，优先加载完整正文并渲染 HTML 内容。
- 导入登录 Cookie 或通过 WebView 辅助登录，并校验真实登录态。
- 展示评论列表，发表评论或回复后会校验提交结果。
- 支持搜索、签到和图片预览的早期适配。
- 签到提交后会解析响应或重拉页面确认结果。
- RSS、Cookie、帖子正文、评论、搜索、登录态、签到和评论提交链路已有单元测试覆盖。
- 首页刷新会合并新旧 RSS 列表，减少只返回最新窗口导致的已见帖子丢失。

## 技术栈

- Flutter + Dart
- Riverpod 状态管理
- Dio + CookieJar 网络与 Cookie 持久化
- flutter_widget_from_html HTML 渲染
- WebView 登录辅助

## 开发验证

```bash
flutter pub get
flutter analyze
flutter test
```

2026-12-15 在独立源码副本验证，`flutter analyze` 无问题，`flutter test` 通过 42 个测试。

## 说明

本项目与 NodeSeek 官方无隶属关系。评论、搜索、签到等功能仍依赖页面结构和抓包适配。当前已为启发式解析和提交校验补充测试，但页面变化可能导致功能失效。测试使用模拟数据，请勿提交登录信息。
