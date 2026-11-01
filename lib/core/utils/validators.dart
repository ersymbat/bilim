abstract final class Validators {
  static String? requiredValue(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName толтыру қажет';
    }
    return null;
  }

  static String? phone(String? value) {
    final required = requiredValue(value, 'Телефон нөмірін');
    if (required != null) return required;
    final digits = value!.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 10 || digits.length > 15) {
      return 'Телефон нөмірін дұрыс енгізіңіз';
    }
    return null;
  }

  static String? password(String? value) {
    final required = requiredValue(value, 'Құпия сөзді');
    if (required != null) return required;
    if (value!.length < 6) return 'Құпия сөз кемінде 6 таңба болуы керек';
    return null;
  }

  /// Жаңа құпия сөзге сервердің талабы: кемінде 8 таңба.
  static String? newPassword(String? value) {
    final required = requiredValue(value, 'Құпия сөзді');
    if (required != null) return required;
    if (value!.length < 8) return 'Құпия сөз кемінде 8 таңба болуы керек';
    return null;
  }

  /// Қазақстан нөмірлері бір түрде сақталады: 8 747… және +7 747… — бір аккаунт.
  static String normalizePhone(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    return digits.length == 11 && digits.startsWith('8')
        ? '7${digits.substring(1)}'
        : digits;
  }

  static String? time(String? value) {
    final text = value?.trim() ?? '';
    final match = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(text);
    if (match == null ||
        int.parse(match.group(1)!) > 23 ||
        int.parse(match.group(2)!) > 59) {
      return 'Уақытты СС:ММ түрінде жазыңыз';
    }
    return null;
  }

  static double? parseCoordinate(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  /// Ендік пен бойлық не екеуі де бос, не екеуі де дұрыс болуы керек.
  static String? coordinates(String latitude, String longitude) {
    final hasLatitude = latitude.trim().isNotEmpty;
    final hasLongitude = longitude.trim().isNotEmpty;
    if (!hasLatitude && !hasLongitude) return null;
    final lat = parseCoordinate(latitude);
    final lon = parseCoordinate(longitude);
    if (lat == null || lon == null || lat.abs() > 90 || lon.abs() > 180) {
      return 'Координаталар қате: ендік −90…90, бойлық −180…180 болуы керек';
    }
    return null;
  }
}
