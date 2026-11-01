import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

enum RouteOpenResult { app, web, failed }

typedef UrlOpener = Future<bool> Function(Uri uri);

/// Маршрут 2GIS қолданбасында, ол жоқ болса веб-нұсқасында ашылады.
/// Формат: dgis://2gis.ru/routeSearch/rsType/car/to/<бойлық>,<ендік>
/// (бойлық бірінші). Бастапқы нүкте ретінде 2GIS құрылғы орнын алады.
class DgisRouteService {
  DgisRouteService({UrlOpener? opener}) : _open = opener ?? _launch;

  final UrlOpener _open;

  static Future<bool> _launch(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  static bool validCoordinates(double? latitude, double? longitude) =>
      latitude != null &&
      longitude != null &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180 &&
      !(latitude == 0 && longitude == 0);

  static String _point(double latitude, double longitude) =>
      '${longitude.toStringAsFixed(6)},${latitude.toStringAsFixed(6)}';

  static Uri appRouteUri(double latitude, double longitude) => Uri.parse(
    'dgis://2gis.ru/routeSearch/rsType/car/to/${_point(latitude, longitude)}',
  );

  /// Веб-нұсқада routeSearch форматы жай картаға бағыттайды, маршрут құрмайды.
  /// Бастапқы нүкте бос: 2GIS «Менің орным» ұсынады.
  static Uri webRouteUri(double latitude, double longitude) {
    final point = _point(latitude, longitude).replaceAll(',', '%2C');
    return Uri.parse('https://2gis.kz/directions/points/%7C$point');
  }

  static Uri appSearchUri(String address) =>
      Uri.parse('dgis://2gis.ru/search/${Uri.encodeComponent(address.trim())}');

  static Uri webSearchUri(String address) => Uri.parse(
    'https://2gis.kz/search/${Uri.encodeComponent(address.trim())}',
  );

  /// Координата бар болса — дайын маршрут. Тек мекенжай болса — 2GIS іздеуі
  /// ашылады, маршрутты сол жерде бір батырмамен құруға болады.
  Future<RouteOpenResult> openRoute({
    required String address,
    double? latitude,
    double? longitude,
  }) {
    if (validCoordinates(latitude, longitude)) {
      return _openFirst(
        appRouteUri(latitude!, longitude!),
        webRouteUri(latitude, longitude),
      );
    }
    return openSearch(address);
  }

  Future<RouteOpenResult> openSearch(String address) {
    if (address.trim().isEmpty) return Future.value(RouteOpenResult.failed);
    return _openFirst(appSearchUri(address), webSearchUri(address));
  }

  Future<RouteOpenResult> _openFirst(Uri app, Uri web) async {
    try {
      if (await _open(app)) return RouteOpenResult.app;
    } on PlatformException {
      // 2GIS орнатылмаған: веб-нұсқасын ашамыз.
    }
    try {
      if (await _open(web)) return RouteOpenResult.web;
    } on PlatformException {
      return RouteOpenResult.failed;
    }
    return RouteOpenResult.failed;
  }
}
