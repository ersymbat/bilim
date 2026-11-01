import 'package:flutter/material.dart';

import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/school_news.dart';
import '../../repositories/news_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';

/// Жаңалықтарды бәрі оқиды, әкімші жариялайды.
class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> with ReloadOnDataChange {
  final _repository = NewsRepository();
  late Future<List<SchoolNews>> _news = _repository.getAll();

  bool get _canManage => AuthSession.current?.role == UserRole.admin;

  @override
  void onDataChanged() => setState(() {
    _news = _repository.getAll();
  });

  Future<void> _guarded(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _edit([SchoolNews? initial]) async {
    final result = await showDialog<SchoolNews>(
      context: context,
      builder: (_) => _NewsDialog(initial: initial),
    );
    if (result != null) await _guarded(() => _repository.save(result));
  }

  Future<void> _delete(SchoolNews item) async {
    final confirmed = await confirmAction(
      context,
      message: '«${item.title}» жаңалығы жойылсын ба?',
    );
    if (confirmed) await _guarded(() => _repository.delete(item.id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: _canManage
        ? FloatingActionButton.extended(
            onPressed: _edit,
            icon: const Icon(Icons.add),
            label: const Text('Жаңалық қосу'),
          )
        : null,
    body: SafeArea(
      child: FutureBuilder<List<SchoolNews>>(
        future: _news,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(error: snapshot.error, onRetry: onDataChanged);
          }
          if (!snapshot.hasData) return const LoadingView();
          final items = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPadding,
              AppSizes.screenPadding,
              AppSizes.screenPadding,
              90,
            ),
            children: [
              const AppHeader(title: 'Жаңалықтар'),
              const SizedBox(height: 14),
              if (items.isEmpty)
                const EmptyView(
                  icon: Icons.campaign_outlined,
                  message: 'Жаңалықтар әзірге жоқ',
                ),
              for (final item in items) ...[
                _card(item),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    ),
  );

  Widget _card(SchoolNews item) => AppCard(
    onTap: _canManage ? () => _edit(item) : null,
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(item.title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text(item.body),
            ],
          ),
        ),
        if (_canManage)
          IconButton(
            tooltip: 'Жою',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => _delete(item),
          ),
      ],
    ),
  );
}

class _NewsDialog extends StatefulWidget {
  const _NewsDialog({this.initial});
  final SchoolNews? initial;
  @override
  State<_NewsDialog> createState() => _NewsDialogState();
}

class _NewsDialogState extends State<_NewsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.initial?.title);
  late final _body = TextEditingController(text: widget.initial?.body);

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Өрісті толтырыңыз' : null;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.initial == null ? 'Жаңалық қосу' : 'Жаңалықты өзгерту'),
    content: Form(
      key: _formKey,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _title,
              validator: _required,
              decoration: const InputDecoration(labelText: 'Тақырып'),
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _body,
              validator: _required,
              minLines: 3,
              maxLines: 8,
              decoration: const InputDecoration(
                labelText: 'Мәтін',
                alignLabelWithHint: true,
              ),
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Бас тарту'),
      ),
      FilledButton(
        onPressed: () {
          if (!_formKey.currentState!.validate()) return;
          Navigator.pop(
            context,
            SchoolNews(
              id: widget.initial?.id ?? '',
              title: _title.text.trim(),
              body: _body.text.trim(),
              publishedAt: widget.initial?.publishedAt ?? DateTime.now(),
            ),
          );
        },
        child: const Text('Сақтау'),
      ),
    ],
  );
}
