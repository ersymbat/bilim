import 'package:flutter/material.dart';

import '../../app/routes.dart';
import '../../core/constants/app_sizes.dart';
import '../../core/utils/error_text.dart';
import '../../models/app_user.dart';
import '../../repositories/message_repository.dart';
import '../../repositories/student_repository.dart';
import '../../repositories/teacher_repository.dart';
import '../../services/auth_session.dart';
import '../../services/data_events.dart';
import '../../shared/widgets/app_card.dart';
import '../../shared/widgets/app_header.dart';
import '../../shared/widgets/state_views.dart';

/// Хабарламаның алдын ала таңдалған алушысы.
class MessageTarget {
  const MessageTarget({this.teacherId, this.studentId});
  final String? teacherId;
  final String? studentId;
}

class MessageHistoryScreen extends StatefulWidget {
  const MessageHistoryScreen({super.key});
  @override
  State<MessageHistoryScreen> createState() => _MessageHistoryScreenState();
}

class _MessageHistoryScreenState extends State<MessageHistoryScreen>
    with ReloadOnDataChange {
  final _repository = MessageRepository();
  late Future<List<ChatMessage>> _messages = _load();

  /// Әркім тек өз хат алмасуын көреді.
  Future<List<ChatMessage>> _load() async {
    final user = AuthSession.current;
    if (user?.teacherId != null) {
      return _repository.getForTeacher(user!.teacherId!);
    }
    if (user?.studentId != null) {
      return _repository.getForStudent(user!.studentId!);
    }
    return const <ChatMessage>[];
  }

  @override
  void onDataChanged() => setState(() {
    _messages = _load();
  });

  @override
  Widget build(BuildContext context) {
    final isTeacher = AuthSession.current?.role == UserRole.teacher;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.pushNamed(context, AppRoutes.messageCompose),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Жаңа хабарлама'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<ChatMessage>>(
          future: _messages,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return ErrorView(error: snapshot.error, onRetry: onDataChanged);
            }
            if (!snapshot.hasData) return const LoadingView();
            final messages = snapshot.data!;
            return Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.screenPadding,
                AppSizes.screenPadding,
                AppSizes.screenPadding,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppHeader(title: 'Хабарламалар'),
                  const SizedBox(height: 12),
                  Expanded(
                    child: messages.isEmpty
                        ? const EmptyView(
                            icon: Icons.chat_bubble_outline,
                            message: 'Хабарламалар әзірге жоқ',
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.only(bottom: 90),
                            itemCount: messages.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 10),
                            itemBuilder: (context, index) =>
                                _bubble(context, messages[index], isTeacher),
                          ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _bubble(BuildContext context, ChatMessage message, bool isTeacher) {
    // is_outgoing оқушы тарапынан сақталады.
    final mine = isTeacher ? !message.isOutgoing : message.isOutgoing;
    final other = isTeacher
        ? (message.studentName ?? 'Оқушы')
        : message.teacherName;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            mine ? 'Мен → $other' : other,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(message.body),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(
                  message.createdAt.toLocal().toString().substring(0, 16),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              if (!mine)
                TextButton(
                  onPressed: () => Navigator.pushNamed(
                    context,
                    AppRoutes.messageCompose,
                    arguments: MessageTarget(
                      teacherId: message.teacherId,
                      studentId: message.studentId,
                    ),
                  ),
                  child: const Text('Жауап беру'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class MessageComposeScreen extends StatefulWidget {
  const MessageComposeScreen({this.target, super.key});
  final MessageTarget? target;
  @override
  State<MessageComposeScreen> createState() => _MessageComposeScreenState();
}

class _MessageComposeScreenState extends State<MessageComposeScreen> {
  final _text = TextEditingController();
  late Future<List<(String, String)>> _recipients = _load();
  late String? _recipientId = _isTeacher
      ? widget.target?.studentId
      : widget.target?.teacherId;
  bool _sending = false;

  bool get _isTeacher => AuthSession.current?.role == UserRole.teacher;

  /// Алушылар тек тағайындалғандар: мұғалім — өз оқушылары, оқушы — өз мұғалімдері.
  Future<List<(String, String)>> _load() async {
    final user = AuthSession.current;
    if (user?.teacherId != null) {
      final students = await StudentRepository().getForTeacher(
        user!.teacherId!,
      );
      return [for (final item in students) (item.id, item.fullName)];
    }
    if (user?.studentId != null) {
      final teachers = await TeacherRepository().getForStudent(
        user!.studentId!,
      );
      return [for (final item in teachers) (item.id, item.fullName)];
    }
    return const [];
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final user = AuthSession.current;
    final recipient = _recipientId;
    if (user == null || recipient == null) {
      showMessage(context, 'Алушыны таңдаңыз.');
      return;
    }
    setState(() => _sending = true);
    try {
      await MessageRepository().send(
        text: _text.text,
        teacherId: _isTeacher ? user.teacherId! : recipient,
        studentId: _isTeacher ? recipient : user.studentId!,
        fromStudent: !_isTeacher,
      );
      if (mounted) {
        showMessage(context, 'Хабарлама жіберілді.');
        Navigator.pop(context);
      }
    } catch (error) {
      if (mounted) showMessage(context, errorText(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<List<(String, String)>>(
        future: _recipients,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return ErrorView(
              error: snapshot.error,
              onRetry: () => setState(() {
                _recipients = _load();
              }),
            );
          }
          if (!snapshot.hasData) return const LoadingView();
          final recipients = snapshot.data!;
          return ListView(
            padding: const EdgeInsets.all(AppSizes.screenPadding),
            children: [
              const AppHeader(title: 'Хабарлама жазу'),
              const SizedBox(height: 16),
              if (recipients.isEmpty)
                Text(
                  _isTeacher
                      ? 'Сізге әлі оқушы тағайындалмаған.'
                      : 'Сізге әлі мұғалім тағайындалмаған.',
                )
              else ...[
                DropdownButtonFormField<String>(
                  initialValue:
                      recipients.any((item) => item.$1 == _recipientId)
                      ? _recipientId
                      : null,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: _isTeacher ? 'Оқушы' : 'Мұғалім',
                  ),
                  items: [
                    for (final (id, name) in recipients)
                      DropdownMenuItem(
                        value: id,
                        child: Text(name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (value) => setState(() => _recipientId = value),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _text,
                  maxLines: 5,
                  decoration: const InputDecoration(
                    labelText: 'Хабарлама мәтіні',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _sending ? null : _send,
                  icon: const Icon(Icons.send_outlined),
                  label: const Text('Жіберу'),
                ),
              ],
            ],
          );
        },
      ),
    ),
  );
}
