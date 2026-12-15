import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html/flutter_widget_from_html.dart';
import 'package:photo_view/photo_view.dart';
import 'package:url_launcher/url_launcher.dart';

class NodeSeekHtml extends StatelessWidget {
  const NodeSeekHtml({
    super.key,
    required this.html,
    this.baseUrl,
    this.textStyle,
  });

  final String html;
  final String? baseUrl;
  final TextStyle? textStyle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return HtmlWidget(
      html,
      textStyle: textStyle ?? theme.textTheme.bodyMedium?.copyWith(height: 1.6),
      customWidgetBuilder: (element) {
        if (element.localName != 'img') {
          return null;
        }

        final source = element.attributes['src']?.trim() ?? '';
        final imageUrl = _resolveUrl(source);
        if (imageUrl.isEmpty) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: _HtmlImage(imageUrl: imageUrl),
        );
      },
      onTapUrl: (url) async {
        final resolved = _resolveUrl(url);
        if (resolved.isEmpty) {
          return false;
        }

        final uri = Uri.tryParse(resolved);
        if (uri == null) {
          return false;
        }

        return launchUrl(uri, mode: LaunchMode.externalApplication);
      },
    );
  }

  String _resolveUrl(String value) {
    if (value.isEmpty) {
      return '';
    }

    final uri = Uri.tryParse(value);
    if (uri == null) {
      return '';
    }
    if (uri.hasScheme) {
      return uri.toString();
    }

    final base = Uri.tryParse(baseUrl ?? 'https://www.nodeseek.com');
    return base?.resolveUri(uri).toString() ?? value;
  }
}

class _HtmlImage extends StatelessWidget {
  const _HtmlImage({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Material(
        color: theme.colorScheme.surfaceContainerHighest,
        child: InkWell(
          onTap: () => _openPreview(context),
          child: CachedNetworkImage(
            imageUrl: imageUrl,
            fit: BoxFit.contain,
            placeholder: (context, url) => const AspectRatio(
              aspectRatio: 16 / 9,
              child: Center(child: CircularProgressIndicator()),
            ),
            errorWidget: (context, url, error) => AspectRatio(
              aspectRatio: 16 / 9,
              child: Center(
                child: Icon(
                  Icons.broken_image_outlined,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _openPreview(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => _ImagePreviewScreen(imageUrl: imageUrl),
      ),
    );
  }
}

class _ImagePreviewScreen extends StatelessWidget {
  const _ImagePreviewScreen({required this.imageUrl});

  final String imageUrl;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        foregroundColor: Colors.white,
        backgroundColor: Colors.black,
        title: const Text('图片预览'),
      ),
      body: PhotoView(
        imageProvider: CachedNetworkImageProvider(imageUrl),
        backgroundDecoration: const BoxDecoration(color: Colors.black),
        loadingBuilder: (context, event) =>
            const Center(child: CircularProgressIndicator()),
        errorBuilder: (context, error, stackTrace) => const Center(
          child: Icon(Icons.broken_image_outlined, color: Colors.white),
        ),
      ),
    );
  }
}
