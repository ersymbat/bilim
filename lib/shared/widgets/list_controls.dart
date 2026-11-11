import 'package:flutter/material.dart';

/// Сұрыптау түрі: [key] серверге `sort` параметрі болып кетеді.
class SortOption {
  const SortOption(this.key, this.label);

  final String key;
  final String label;
}

/// Тізімдерге ортақ сұрыптау түрлері.
abstract final class Sorts {
  static const nameAsc = SortOption('name_asc', 'Аты бойынша А–Я');
  static const nameDesc = SortOption('name_desc', 'Аты бойынша Я–А');
  static const newest = SortOption('newest', 'Алдымен жаңалары');
  static const oldest = SortOption('oldest', 'Алдымен ескілері');
  static const byClass = SortOption('class', 'Сынып бойынша');
  static const title = SortOption('title', 'Атауы бойынша');

  static const people = [nameAsc, nameDesc, newest, oldest];
  static const students = [nameAsc, nameDesc, byClass, newest, oldest];
}

/// Тізім үстіндегі жолақ: сүзгі чиптері және сұрыптау батырмасы.
/// Тар экранда көлденең айналады, бет көлденеңінен шықпайды.
class ListToolbar extends StatelessWidget {
  const ListToolbar({
    this.filters = const [],
    this.sort,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 4),
    super.key,
  });

  final List<Widget> filters;
  final Widget? sort;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in filters) ...[
                  filter,
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
        ),
        ?sort,
      ],
    ),
  );
}

/// Сұрыптау мәзірі. Таңдалғаны белгіленеді.
class SortMenu extends StatelessWidget {
  const SortMenu({
    required this.value,
    required this.options,
    required this.onChanged,
    super.key,
  });

  final String value;
  final List<SortOption> options;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<String>(
    tooltip: 'Сұрыптау',
    initialValue: value,
    onSelected: onChanged,
    icon: const Icon(Icons.sort_rounded),
    itemBuilder: (_) => [
      for (final option in options)
        CheckedPopupMenuItem(
          value: option.key,
          checked: option.key == value,
          child: Text(option.label),
        ),
    ],
  );
}

/// Бір мәнді сүзгі чипі: басқанда тізім ашылады, «Барлығы» сүзгіні алады.
class FilterMenuChip<T> extends StatelessWidget {
  const FilterMenuChip({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.icon,
    this.allLabel = 'Барлығы',
    super.key,
  });

  /// Сүзгі таңдалмағанда көрінетін атау, мысалы «Пән».
  final String label;
  final T? value;
  final List<(T, String)> options;
  final ValueChanged<T?> onChanged;
  final IconData? icon;
  final String allLabel;

  String? get _selectedLabel {
    for (final (key, text) in options) {
      if (key == value) return text;
    }
    return null;
  }

  Future<void> _pick(BuildContext context) async {
    final picked = await showModalBottomSheet<(bool, T?)>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              ListTile(
                title: Text(allLabel),
                trailing: value == null ? const Icon(Icons.check) : null,
                onTap: () => Navigator.pop(context, (true, null)),
              ),
              for (final (key, text) in options)
                ListTile(
                  title: Text(text),
                  trailing: key == value ? const Icon(Icons.check) : null,
                  onTap: () => Navigator.pop(context, (true, key)),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && picked.$2 != value) onChanged(picked.$2);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selectedLabel;
    return FilterChip(
      avatar: icon == null ? null : Icon(icon, size: 18),
      label: Text(selected == null ? label : '$label: $selected'),
      selected: selected != null,
      showCheckmark: false,
      onSelected: (_) => _pick(context),
    );
  }
}

/// Кішкентай тізімдерді (сыныптар, пәндер) клиентте сұрыптау.
List<T> sortedByName<T>(
  Iterable<T> items,
  String Function(T) name, {
  bool descending = false,
}) {
  final result = items.toList()
    ..sort((a, b) => name(a).toLowerCase().compareTo(name(b).toLowerCase()));
  return descending ? result.reversed.toList() : result;
}
