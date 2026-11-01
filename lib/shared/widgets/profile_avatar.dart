import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/network/api_client.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    this.path,
    this.radius = 42,
    this.icon = Icons.person,
    super.key,
  });

  final String? path;
  final double radius;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final url = path;
    if (url != null && url.isNotEmpty) {
      return _RemoteAvatar(url: url, radius: radius, icon: icon);
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: AppColors.banner,
      foregroundColor: AppColors.primary,
      child: Icon(icon, size: radius),
    );
  }
}

/// Сервердегі фото токенмен қорғалған, сондықтан API-клиент арқылы жүктеледі.
/// Файл аты жаңа фотомен бірге өзгереді, сондықтан кэш ескірмейді.
class _RemoteAvatar extends StatefulWidget {
  const _RemoteAvatar({
    required this.url,
    required this.radius,
    required this.icon,
  });

  final String url;
  final double radius;
  final IconData icon;

  static final Map<String, Future<Uint8List>> _cache = {};

  @override
  State<_RemoteAvatar> createState() => _RemoteAvatarState();
}

class _RemoteAvatarState extends State<_RemoteAvatar> {
  late Future<Uint8List> _bytes = _load();

  Future<Uint8List> _load() => _RemoteAvatar._cache[widget.url] ??= ApiClient
      .instance
      .getBytes(widget.url)
      .catchError((Object error) {
        // Желі қалпына келгенде фото қайта сұралады.
        _RemoteAvatar._cache.remove(widget.url);
        throw error;
      });

  @override
  void didUpdateWidget(_RemoteAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) _bytes = _load();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List>(
    future: _bytes,
    builder: (context, snapshot) {
      final data = snapshot.data;
      return CircleAvatar(
        radius: widget.radius,
        backgroundColor: AppColors.banner,
        foregroundColor: AppColors.primary,
        backgroundImage: data == null ? null : MemoryImage(data),
        onBackgroundImageError: data == null ? null : (_, _) {},
        child: data == null ? Icon(widget.icon, size: widget.radius) : null,
      );
    },
  );
}
