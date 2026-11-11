import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../core/config/app_config.dart';

/// Барлық карталарға ортақ негіз: тайлдар және міндетті авторлық белгі.
abstract final class MapBase {
  static final center = LatLng(
    AppConfig.mapCenterLatitude,
    AppConfig.mapCenterLongitude,
  );

  static Widget tiles() => TileLayer(
    urlTemplate: AppConfig.mapTileUrl,
    // OpenStreetMap ережесі: қолданба өзін атауы керек.
    userAgentPackageName: 'kz.homelearn.app',
    maxZoom: 19,
  );

  static Widget attribution() =>
      const SimpleAttributionWidget(source: Text(AppConfig.mapAttribution));
}
