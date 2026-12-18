import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

IconData iconForSubject(String type) => switch (type) {
  'math' => Icons.calculate_outlined,
  'language' => Icons.menu_book_outlined,
  'world' => Icons.public_outlined,
  'computer' => Icons.computer_outlined,
  'assignment' => Icons.assignment_outlined,
  'meeting' => Icons.groups_outlined,
  'health' => Icons.health_and_safety_outlined,
  'school' => Icons.school_outlined,
  'home' => Icons.home_work_outlined,
  'message' => Icons.chat_bubble_outline,
  'news' => Icons.newspaper_outlined,
  _ => Icons.notifications_none_rounded,
};

Color colorForSubject(String type) => switch (type) {
  'math' => AppColors.purple,
  'language' => AppColors.primary,
  'world' => AppColors.info,
  'computer' => AppColors.warning,
  'meeting' => AppColors.purple,
  'health' => AppColors.success,
  _ => AppColors.primary,
};

/// Пән атауынан белгіше түрін анықтайды (сервермен алмасу үшін).
String iconTypeForSubject(String subject) {
  final value = subject.toLowerCase();
  // «информатика» құрамында «мат» бар, сондықтан алдымен тексеріледі.
  if (value.contains('информ') || value.contains('компьютер')) {
    return 'computer';
  }
  if (value.contains('алгебр') ||
      value.contains('геометр') ||
      value.contains('мат')) {
    return 'math';
  }
  if (value.contains('тіл') || value.contains('әдебиет')) return 'language';
  return 'world';
}

/// Пәннің белгішесі мен түсі.
class SubjectStyle {
  const SubjectStyle(this.icon, this.color);
  final IconData icon;
  final Color color;
}

const _teal = Color(0xFF1FA39A);
const _brown = Color(0xFF9A6B3F);
const _orange = Color(0xFFE2762F);
const _pink = Color(0xFFD1527F);
const _indigo = Color(0xFF4F5FC4);
const _lime = Color(0xFF6E9A2F);

/// Кілт сөздер бойынша: бірінші сәйкес келгені алынады, сондықтан нақтырақтары
/// жоғарырақ тұр («орыс тілі» «тіл» дегенге дейін, «информатика» «мат» дегенге дейін).
const _rules = <(List<String>, SubjectStyle)>[
  (
    ['информ', 'компьютер', 'программ', 'робот', 'informat', 'computer'],
    SubjectStyle(Icons.code_rounded, AppColors.info),
  ),
  (['геометр', 'geometr'], SubjectStyle(Icons.architecture_rounded, _indigo)),
  (
    ['алгебр', 'матем', 'math', 'есеп'],
    SubjectStyle(Icons.calculate_rounded, AppColors.purple),
  ),
  (['хим', 'chem'], SubjectStyle(Icons.science_rounded, _teal)),
  (['биолог', 'biolog'], SubjectStyle(Icons.eco_rounded, _lime)),
  (
    ['физкульт', 'дене шын', 'спорт', 'physical ed'],
    SubjectStyle(Icons.sports_soccer_rounded, AppColors.success),
  ),
  (['физик', 'physic'], SubjectStyle(Icons.electric_bolt_rounded, _orange)),
  (['географ', 'geograph'], SubjectStyle(Icons.public_rounded, AppColors.info)),
  (
    ['дүниетан', 'әлем', 'окружающ', 'жаратылыс', 'природ', 'science'],
    SubjectStyle(Icons.travel_explore_rounded, _teal),
  ),
  (
    ['тарих', 'истор', 'histor'],
    SubjectStyle(Icons.account_balance_rounded, _brown),
  ),
  (
    ['ағылшын', 'англ', 'english'],
    SubjectStyle(Icons.language_rounded, AppColors.info),
  ),
  (
    ['неміс', 'француз', 'қытай', 'түрік', 'немец', 'китай', 'иностран'],
    SubjectStyle(Icons.translate_rounded, _indigo),
  ),
  (
    ['қазақ', 'казах'],
    SubjectStyle(Icons.auto_stories_rounded, AppColors.primary),
  ),
  (
    ['орыс', 'русск', 'әдебиет', 'литератур'],
    SubjectStyle(Icons.menu_book_rounded, _pink),
  ),
  (
    ['тіл дамыт', 'сөйлеу', 'логопед', 'речи', 'речь'],
    SubjectStyle(Icons.record_voice_over_rounded, _pink),
  ),
  (
    ['оқу', 'чтение', 'сауат', 'грамот', 'read'],
    SubjectStyle(Icons.chrome_reader_mode_rounded, AppColors.primary),
  ),
  (
    ['музык', 'ән ', 'music'],
    SubjectStyle(Icons.music_note_rounded, AppColors.purple),
  ),
  (
    ['сурет', 'өнер', 'изо', 'рисов', 'искусств', 'көркем'],
    SubjectStyle(Icons.palette_rounded, _pink),
  ),
  (
    ['еңбек', 'технолог', 'труд', 'қол өнер'],
    SubjectStyle(Icons.handyman_rounded, _brown),
  ),
  (
    ['өзін-өзі', 'өзін өзі', 'самопозн', 'психолог'],
    SubjectStyle(Icons.psychology_rounded, AppColors.purple),
  ),
  (
    ['құқық', 'право', 'экономик', 'қаржы', 'финанс'],
    SubjectStyle(Icons.gavel_rounded, _brown),
  ),
  (
    ['логика', 'логик', 'шахмат'],
    SubjectStyle(Icons.extension_rounded, _orange),
  ),
  (
    ['өмір', 'обж', 'денсаулық', 'здоров'],
    SubjectStyle(Icons.health_and_safety_rounded, AppColors.success),
  ),
  (
    ['тіл', 'язык', 'language'],
    SubjectStyle(Icons.menu_book_rounded, AppColors.primary),
  ),
];

/// Пән атауы бойынша белгіше. Атау танылмаса — `null`.
SubjectStyle? subjectStyleFor(String? subject) {
  if (subject == null) return null;
  final value = subject.toLowerCase();
  for (final (keywords, style) in _rules) {
    if (keywords.any(value.contains)) return style;
  }
  return null;
}

/// Тізімдерде пән атауы бойынша белгі (әр пәннің өз белгісі бар).
SubjectStyle subjectStyle(String subject, {String? fallbackType}) =>
    subjectStyleFor(subject) ??
    SubjectStyle(
      iconForSubject(fallbackType ?? iconTypeForSubject(subject)),
      colorForSubject(fallbackType ?? iconTypeForSubject(subject)),
    );

class SubjectIcon extends StatelessWidget {
  const SubjectIcon({
    required this.type,
    this.subject,
    this.size = 44,
    super.key,
  });

  /// Атауы белгісіз болғанда (хабарландыру, үйге бару) қолданылатын түр.
  final String type;

  /// Берілсе, белгіше мен түс пән атауынан алынады.
  final String? subject;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = type == 'home' ? null : subjectStyleFor(subject);
    final color = style?.color ?? colorForSubject(type);
    final icon = style?.icon ?? iconForSubject(type);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: 0.22),
            color.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(icon, color: color, size: size * 0.55),
    );
  }
}
