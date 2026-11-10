import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';

/// Сервердегі сурет токенмен қорғалған, сондықтан API-клиент арқылы жүктеледі.
class AuthorizedImage extends StatefulWidget {
  const AuthorizedImage({
    required this.url,
    this.size = 96,
    this.fit = BoxFit.cover,
    super.key,
  });

  final String url;
  final double size;
  final BoxFit fit;

  static final Map<String, Future<Uint8List>> _cache = {};

  @override
  State<AuthorizedImage> createState() => _AuthorizedImageState();
}

class _AuthorizedImageState extends State<AuthorizedImage> {
  late Future<Uint8List> _bytes = _load();

  Future<Uint8List> _load() => AuthorizedImage._cache[widget.url] ??= ApiClient
      .instance
      .getBytes(widget.url)
      .catchError((Object error) {
        AuthorizedImage._cache.remove(widget.url);
        throw error;
      });

  @override
  void didUpdateWidget(AuthorizedImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _bytes = _load();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      width: widget.size,
      height: widget.size,
      child: FutureBuilder<Uint8List>(
        future: _bytes,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data != null) {
            return Image.memory(data, fit: widget.fit, gaplessPlayback: true);
          }
          return ColoredBox(
            color: AppColors.banner,
            child: Icon(
              snapshot.hasError
                  ? Icons.broken_image_outlined
                  : Icons.image_outlined,
              color: AppColors.secondaryText,
            ),
          );
        },
      ),
    ),
  );
}
