import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/network/api_exception.dart';
import '../providers/auth_provider.dart';

class LoginWebViewScreen extends ConsumerStatefulWidget {
  const LoginWebViewScreen({super.key});

  @override
  ConsumerState<LoginWebViewScreen> createState() => _LoginWebViewScreenState();
}

class _LoginWebViewScreenState extends ConsumerState<LoginWebViewScreen> {
  late final WebViewController _controller;
  bool _isLoading = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(onPageFinished: _onPageFinished),
      )
      ..loadRequest(Uri.parse('https://www.nodeseek.com/'));
  }

  Future<void> _onPageFinished(String url) async {
    if (!mounted) {
      return;
    }
    setState(() {
      _isLoading = false;
    });

    if (_isSubmitting) {
      return;
    }

    final cookieText = await _readDocumentCookie();
    await _syncReadableCookies(cookieText);
    if (_shouldAutoSubmitCookie(url, cookieText)) {
      await _submitCookie(cookieText);
    }
  }

  Future<void> _syncReadableCookies(String cookieText) async {
    if (!_hasCookiePairs(cookieText)) {
      return;
    }

    try {
      final auth = await ref.read(authRepositoryProvider.future);
      await auth.importLoginCookies(
        cookieText,
        uri: Uri.parse('https://www.nodeseek.com'),
      );
    } on Exception {
      // Cookie 同步只是为了让 Dio 复用 WebView 已通过的站点防护，不阻断登录流程。
      return;
    }
  }

  bool _shouldAutoSubmitCookie(String url, String cookieText) {
    if (!_hasCookiePairs(cookieText)) {
      return false;
    }

    final lowerUrl = url.toLowerCase();
    final lowerCookie = cookieText.toLowerCase();
    if (!lowerCookie.contains('_nodeseek_session') &&
        !lowerCookie.contains('nodeseek')) {
      return false;
    }

    return !lowerUrl.contains('/account/signin') &&
        !lowerUrl.contains('/account/login') &&
        !lowerUrl.contains('/signin') &&
        !lowerUrl.contains('/login');
  }

  Future<void> _submitCookie(String cookieText) async {
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final auth = await ref.read(authRepositoryProvider.future);
      final status = await auth.importAndValidateLoginCookies(
        cookieText,
        uri: Uri.parse('https://www.nodeseek.com'),
      );
      if (!status.isValid) {
        setState(() {
          _errorMessage =
              '${status.message}。WebView 可能无法读取 HttpOnly Cookie，请尝试手动导入完整 Cookie。';
        });
        return;
      }
      if (!mounted) {
        return;
      }
      Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.message;
        });
      }
    } on Exception catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('登录'),
        actions: [
          TextButton(
            onPressed: _isSubmitting ? null : _trySubmitCookie,
            child: const Text('完成'),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading) const Center(child: CircularProgressIndicator()),
          if (_errorMessage != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Material(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onErrorContainer,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _trySubmitCookie() async {
    final cookieText = await _readDocumentCookie();
    if (!_hasCookiePairs(cookieText)) {
      setState(() {
        _errorMessage = '未检测到登录 Cookie，请先在网页中完成登录，或改用手动导入 Cookie';
      });
      return;
    }
    await _submitCookie(cookieText);
  }

  Future<String> _readDocumentCookie() async {
    final cookies = await _controller.runJavaScriptReturningResult(
      'document.cookie',
    );
    return cookies.toString().replaceAll('"', '').trim();
  }

  bool _hasCookiePairs(String cookieText) {
    return cookieText.split(';').any((part) {
      final trimmed = part.trim();
      final index = trimmed.indexOf('=');
      return index > 0 && index < trimmed.length - 1;
    });
  }
}
