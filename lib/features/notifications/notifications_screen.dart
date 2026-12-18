import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../models/notification_item.dart';
import '../../repositories/notification_repository.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/notification_tile.dart';
import '../../shared/widgets/state_views.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    required this.repository,
    this.showBack = true,
    super.key,
  });

  final NotificationRepository repository;
  final bool showBack;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _unread = false;
  String _sort = Sorts.newest.key;

  /// Әдепкі көріністе белгішенің тізімі қолданылады, сүзгіде сервер сұралады.
  Future<List<NotificationItem>>? _filtered;

  bool get _isDefault => !_unread && _sort == Sorts.newest.key;

  void _reload() => setState(() {
    _filtered = _isDefault
        ? null
        : widget.repository.fetch(unread: _unread, sort: _sort);
  });

  Future<void> _open(NotificationItem item) async {
    try {
      await widget.repository.markRead(item.id);
      if (!_isDefault) _reload();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(AppSizes.screenPadding),
      child: Column(
        children: [
          AppHeader(title: 'Хабарландырулар', showBack: widget.showBack),
          const SizedBox(height: 8),
          ListToolbar(
            padding: const EdgeInsets.only(bottom: 8),
            filters: [
              FilterChip(
                label: const Text('Оқылмағандар'),
                avatar: const Icon(Icons.mark_email_unread_outlined, size: 18),
                selected: _unread,
                showCheckmark: false,
                onSelected: (value) {
                  _unread = value;
                  _reload();
                },
              ),
            ],
            sort: SortMenu(
              value: _sort,
              options: const [Sorts.newest, Sorts.oldest],
              onChanged: (value) {
                _sort = value;
                _reload();
              },
            ),
          ),
          Expanded(
            child: _filtered == null
                ? AnimatedBuilder(
                    animation: widget.repository,
                    builder: (context, _) => _list(
                      widget.repository.items,
                      widget.repository.loadError,
                      widget.repository.load,
                    ),
                  )
                : FutureBuilder<List<NotificationItem>>(
                    future: _filtered,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return ErrorView(
                          error: snapshot.error,
                          onRetry: _reload,
                        );
                      }
                      if (!snapshot.hasData) return const LoadingView();
                      return _list(snapshot.data!, null, _reload);
                    },
                  ),
          ),
        ],
      ),
    ),
  );

  Widget _list(
    List<NotificationItem> items,
    Object? error,
    VoidCallback retry,
  ) {
    if (items.isEmpty && error != null) {
      return ErrorView(error: error, onRetry: retry);
    }
    if (items.isEmpty) {
      return EmptyView(
        icon: Icons.notifications_none_rounded,
        message: _unread
            ? 'Оқылмаған хабарландыру жоқ'
            : 'Хабарландырулар әзірге жоқ',
      );
    }
    return RefreshIndicator(
      onRefresh: () async => retry(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) => NotificationTile(
          item: items[index],
          onTap: () => _open(items[index]),
        ),
      ),
    );
  }
}
