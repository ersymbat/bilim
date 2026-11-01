import 'package:flutter/foundation.dart';

import '../network/api_exception.dart';

/// Пайдаланушыға техникалық ағылшынша мәтін көрсетпейді. Қазақша мәтінмен
/// [StateError] лақтырылса, сол хабар көрсетіледі.
String errorText(Object? error) {
  if (error is StateError) return error.message;
  if (error is NetworkException) return error.message;
  if (error is ApiException) {
    return error.fieldErrors.isEmpty
        ? error.message
        : error.fieldErrors.values.first;
  }
  debugPrint('HomeLearn error: $error');
  return 'Әрекет орындалмады. Қайталап көріңіз.';
}
