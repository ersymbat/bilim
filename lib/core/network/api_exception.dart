/// Сервер қайтарған қате. [message] қазақша, пайдаланушыға көрсетуге дайын.
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.code,
    required this.message,
    this.fieldErrors = const {},
    this.details = const {},
  });

  final int statusCode;
  final String code;
  final String message;

  /// Өріс аты бойынша тексеру хабарлары.
  final Map<String, String> fieldErrors;

  /// Жауаптың толық мазмұны, мысалы `actualRole` немесе `distanceM`.
  final Map<String, Object?> details;

  @override
  String toString() => 'ApiException($statusCode, $code)';
}

/// Серверге жету мүмкін болмады: интернет жоқ, сервер өшірулі немесе уақыт бітті.
class NetworkException implements Exception {
  const NetworkException();

  String get message =>
      'Серверге қосылу мүмкін болмады. Интернетті тексеріп, қайталап көріңіз.';

  @override
  String toString() => 'NetworkException';
}
