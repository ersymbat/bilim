import 'package:home_learn/core/utils/validators.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Validators', () {
    test('requires a phone number', () {
      expect(Validators.phone(' '), 'Телефон нөмірін толтыру қажет');
    });

    test('accepts a basic international phone number', () {
      expect(Validators.phone('+7 777 123 45 67'), isNull);
    });

    test('checks password length', () {
      expect(
        Validators.password('123'),
        'Құпия сөз кемінде 6 таңба болуы керек',
      );
      expect(Validators.password('secret1'), isNull);
    });

    test('8 and +7 prefixes map to one phone', () {
      expect(Validators.normalizePhone('8 747 036 25 32'), '77470362532');
      expect(Validators.normalizePhone('+7 747 036 25 32'), '77470362532');
    });

    test('coordinates are both empty or both valid', () {
      expect(Validators.coordinates('', ''), isNull);
      expect(Validators.coordinates('43,23', '76.95'), isNull);
      expect(Validators.coordinates('43.23', ''), isNotNull);
      expect(Validators.coordinates('95', '76'), isNotNull);
    });
  });
}
