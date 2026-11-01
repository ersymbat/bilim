import 'package:intl/intl.dart';

abstract final class DateFormatter {
  static final _date = DateFormat('dd.MM.yyyy');

  static String date(DateTime value) => _date.format(value);
}
