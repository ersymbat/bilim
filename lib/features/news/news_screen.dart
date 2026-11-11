import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/date_formatter.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../models/school_news.dart';
import '../../repositories/news_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/list_controls.dart';
import '../../shared/widgets/authorized_image.dart';
import '../../shared/widgets/state_views.dart';

/// Жаңалықтар мен хабарландырулар. Әкімші жобаны дайындап, жариялайды
/// немесе жариялаудан алады; қалғандары тек жарияланғанын көреді.
class NewsScreen extends StatefulWidget {
  const NewsScreen({super.key});

  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> with ReloadOnDataChange {
  final _repository = NewsRepository();
  NewsStatus? _status;
  String _sort = Sorts.newest.key;
  late Future<List<SchoolNews>> _news = _load();

  bool get _canManage => AuthSession.current?.role == UserRole.admin;

  Future<List<SchoolNews>> _load() =>
      _repository.getAll(status: _status, sort: _sort);

  @override
  void onDataChanged() => setState(() {
    _news = _load();
  });

  Future<void> _guarded(Future<void> Function() action, [String? done]) async {
    try {
      await action();
      if (mounted && done != null) showMessage(context, done);
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    }
  }

  Future<void> _create() async {
    final result = await showDialog<_NewsDraft>(
      context: context,
      builder: (_) => const _NewsDialog(),
    );
    if (result == null) return;
    await _guarded(
      () => _repository.create(
        title: result.title,
        body: result.body,
        publish: result.publish,
      ),
      result.publish ? 'Хабарландыру жарияланды.' : 'Жоба сақталды.',
    );
  }

  Future<void> _edit(SchoolNews item) async {
    final result = await showDialog<_NewsDraft>(
      context: context,
      builder: (_) => _NewsDialog(initial: item),
    );
    if (result == null) return;
    await _guarded(
      () => _repository.update(item.id, title: result.title, body: result.body),
      'Сақталды.',
    );
  }

  Future<void> _addPhoto(SchoolNews item) async {
    final XFile? photo;
    try {
      photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 85,
      );
    } catch (_) {
      if (mounted) {
        showMessage(
          context,
          'Суретті таңдау мүмкін болмады. Галереяға рұқсатты тексеріңіз.',
        );
      }
      return;
    }
    if (photo == null) return;
    await _guarded(
      () => _repository.addPhoto(item.id, photo!.path),
      'Сурет қосылды.',
    );
  }

  Future<void> _removePhoto(SchoolNews item, NewsAttachment photo) async {
    final confirmed = await confirmAction(
      context,
      message: 'Сурет жойылсын ба?',
    );
    if (confirmed) {
      await _guarded(() => _repository.removePhoto(item.id, photo.id));
    }
  }

  Future<void> _delete(SchoolNews item) async {
    final confirmed = await confirmAction(
      context,
      message:
          '«${item.title}» хабарландыруы толық жойылсын ба? Оны қайтару мүмкін емес.',
    );
    if (confirmed) await _guarded(() => _repository.delete(item.id));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    floatingActionButton: _canManage
        ? FloatingActionButton.extended(
            onPressed: _create,
            icon: const Icon(Icons.add),
            label: const Text('Хабарландыру қосу'),
          )
        : null,
    body: SafeArea(
      child: FutureBuilder<List<SchoolNews>>(
        future: _news,
        builder: (context, snapshot) {
          final header = <Widget>[
            const AppHeader(title: 'Жаңалықтар'),
            const SizedBox(height: 8),
            ListToolbar(
              padding: EdgeInsets.zero,
              filters: [if (_canManage) _statusFilter()],
              sort: SortMenu(
                value: _sort,
                options: const [Sorts.newest, Sorts.oldest, Sorts.title],
                onChanged: (value) => setState(() {
                  _sort = value;
                  _news = _load();
                }),
              ),
            ),
            const SizedBox(height: 8),
          ];
          final Widget body;
          if (snapshot.hasError) {
            body = ErrorView(error: snapshot.error, onRetry: onDataChanged);
          } else if (!snapshot.hasData) {
            body = const Padding(
              padding: EdgeInsets.only(top: 40),
              child: LoadingView(),
            );
          } else if (snapshot.data!.isEmpty) {
            body = const EmptyView(
              icon: Icons.campaign_outlined,
              message: 'Хабарландырулар әзірге жоқ',
            );
          } else {
            body = Column(
              children: [
                for (final item in snapshot.data!) ...[
                  _card(item),
                  const SizedBox(height: 10),
                ],
              ],
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSizes.screenPadding,
              AppSizes.screenPadding,
              AppSizes.screenPadding,
              90,
            ),
            children: [...header, body],
          );
        },
      ),
    ),
  );

  Widget _statusFilter() => Row(
    children: [
      for (final (label, status) in const <(String, NewsStatus?)>[
        ('Барлығы', null),
        ('Жобалар', NewsStatus.draft),
        ('Жарияланған', NewsStatus.published),
        ('Жарияланбаған', NewsStatus.unpublished),
      ])
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: ChoiceChip(
            label: Text(label),
            selected: _status == status,
            onSelected: (_) => setState(() {
              _status = status;
              _news = _load();
            }),
          ),
        ),
    ],
  );

  Widget _card(SchoolNews item) {
    final theme = Theme.of(context);
    final date = item.publishedAt ?? item.updatedAt ?? item.createdAt;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(item.title, style: theme.textTheme.titleMedium),
              ),
              if (_canManage) ...[
                _StatusChip(status: item.status),
                _menu(item),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Text(item.body),
          if (item.attachments.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final photo in item.attachments)
                  GestureDetector(
                    onTap: () => _open(photo),
                    onLongPress: _canManage
                        ? () => _removePhoto(item, photo)
                        : null,
                    child: AuthorizedImage(url: photo.url),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Text(
            [
              if (_canManage && item.authorName != null) item.authorName!,
              if (date != null) DateFormatter.date(date),
            ].join(' · '),
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }

  void _open(NewsAttachment photo) => showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      child: InteractiveViewer(
        child: AuthorizedImage(url: photo.url, size: 360, fit: BoxFit.contain),
      ),
    ),
  );

  Widget _menu(SchoolNews item) => PopupMenuButton<String>(
    tooltip: 'Әрекеттер',
    onSelected: (value) => switch (value) {
      'edit' => _edit(item),
      'publish' => _guarded(
        () => _repository.publish(item.id),
        'Хабарландыру жарияланды.',
      ),
      'unpublish' => _guarded(
        () => _repository.unpublish(item.id),
        'Жариялаудан алынды.',
      ),
      'photo' => _addPhoto(item),
      _ => _delete(item),
    },
    itemBuilder: (_) => [
      const PopupMenuItem(value: 'edit', child: Text('Өзгерту')),
      if (item.status == NewsStatus.published)
        const PopupMenuItem(value: 'unpublish', child: Text('Жариялаудан алу'))
      else
        const PopupMenuItem(value: 'publish', child: Text('Жариялау')),
      const PopupMenuItem(value: 'photo', child: Text('Сурет қосу')),
      const PopupMenuItem(value: 'delete', child: Text('Жою')),
    ],
  );
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.status});
  final NewsStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      NewsStatus.published => AppColors.success,
      NewsStatus.draft => AppColors.warning,
      NewsStatus.unpublished => AppColors.secondaryText,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

typedef _NewsDraft = ({String title, String body, bool publish});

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

  void _finish(bool publish) {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop<_NewsDraft>(context, (
      title: _title.text.trim(),
      body: _body.text.trim(),
      publish: publish,
    ));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(
      widget.initial == null ? 'Хабарландыру қосу' : 'Хабарландыруды өзгерту',
    ),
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
            if (widget.initial == null) ...[
              const SizedBox(height: 8),
              Text(
                'Суретті сақтағаннан кейін «Сурет қосу» арқылы тіркеуге болады.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Бас тарту'),
      ),
      if (widget.initial == null) ...[
        OutlinedButton(
          onPressed: () => _finish(false),
          child: const Text('Жоба'),
        ),
        FilledButton(
          onPressed: () => _finish(true),
          child: const Text('Жариялау'),
        ),
      ] else
        FilledButton(
          onPressed: () => _finish(false),
          child: const Text('Сақтау'),
        ),
    ],
  );
}
