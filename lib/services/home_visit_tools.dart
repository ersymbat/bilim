import 'package:geolocator/geolocator.dart';

import '../models/home_visit.dart';
import 'dgis_route_service.dart';

class HomeVisitTools {
  Future<bool> open2Gis(HomeVisit visit) async {
    final result = await DgisRouteService().openRoute(
      address: visit.address,
      latitude: visit.latitude,
      longitude: visit.longitude,
    );
    return result != RouteOpenResult.failed;
  }

  /// Қашықтық мұғалімге бірден түсінікті жауап беру үшін тексеріледі.
  /// Шешімді сервер осы координаттар бойынша өзі қабылдайды.
  Future<({double distance, double latitude, double longitude})> verifyArrival(
    HomeVisit visit,
  ) async {
    if (!DgisRouteService.validCoordinates(visit.latitude, visit.longitude)) {
      throw StateError(
        'Бұл барудың координаталары жоқ. Келгенді GPS-сыз белгілеңіз.',
      );
    }
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw StateError('Құрылғы баптауларында геолокация өшірулі.');
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      throw StateError(
        'Геолокацияға рұқсат берілмеді. Келгенді қолмен белгілеуге болады.',
      );
    }
    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 20),
      ),
    );
    final distance = Geolocator.distanceBetween(
      position.latitude,
      position.longitude,
      visit.latitude!,
      visit.longitude!,
    );
    if (distance > homeVisitArrivalRadiusMeters) {
      throw StateError(
        'Құрылғы бару мекенжайынан ${distance.round()} м қашықта. GPS арқылы растау үшін ${homeVisitArrivalRadiusMeters.round()} м шегінде болу керек.',
      );
    }
    return (
      distance: distance,
      latitude: position.latitude,
      longitude: position.longitude,
    );
  }
}
