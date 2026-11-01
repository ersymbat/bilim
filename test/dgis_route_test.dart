import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:home_learn/services/dgis_route_service.dart';

void main() {
  test('маршрут сілтемесінде алдымен бойлық, сосын ендік', () {
    expect(
      DgisRouteService.appRouteUri(43.237899, 76.959039).toString(),
      'dgis://2gis.ru/routeSearch/rsType/car/to/76.959039,43.237899',
    );
    expect(
      DgisRouteService.webRouteUri(43.237899, 76.959039).toString(),
      'https://2gis.kz/directions/points/%7C76.959039%2C43.237899',
    );
  });

  test('қолданба болмаса веб-нұсқасы ашылады', () async {
    final opened = <Uri>[];
    final service = DgisRouteService(
      opener: (uri) async {
        opened.add(uri);
        if (uri.scheme == 'dgis') throw PlatformException(code: 'none');
        return true;
      },
    );
    final result = await service.openRoute(
      address: 'Алматы',
      latitude: 43.2,
      longitude: 76.9,
    );
    expect(result, RouteOpenResult.web);
    expect(opened.map((uri) => uri.scheme), ['dgis', 'https']);
  });

  test('координатасыз мекенжай кодталып іздеуге беріледі', () async {
    final opened = <Uri>[];
    final service = DgisRouteService(
      opener: (uri) async {
        opened.add(uri);
        return true;
      },
    );
    final result = await service.openRoute(address: 'Алматы, Абай 10/2');
    expect(result, RouteOpenResult.app);
    expect(opened.single.toString(), startsWith('dgis://2gis.ru/search/'));
    expect(
      Uri.decodeComponent(opened.single.path),
      contains('Алматы, Абай 10/2'),
    );
  });

  test('бос мекенжай ештеңе ашпайды, қате координата қабылданбайды', () async {
    final service = DgisRouteService(
      opener: (_) async => fail('ашылмауы керек'),
    );
    expect(await service.openRoute(address: ' '), RouteOpenResult.failed);
    expect(DgisRouteService.validCoordinates(95, 76), isFalse);
    expect(DgisRouteService.validCoordinates(0, 0), isFalse);
    expect(DgisRouteService.validCoordinates(null, 76), isFalse);
    expect(DgisRouteService.validCoordinates(43.2, 76.9), isTrue);
  });

  test('екі нұсқа да ашылмаса failed қайтарады', () async {
    final service = DgisRouteService(opener: (_) async => false);
    expect(
      await service.openRoute(address: 'А', latitude: 43, longitude: 76),
      RouteOpenResult.failed,
    );
  });
}
