import 'package:flutter/widgets.dart';

/// Деректер өзгергенде ашық тұрған экрандар (IndexedStack ішіндегілер де)
/// бірдей дереккөзден қайта жүктелуі үшін.
abstract final class DataEvents {
  static final ValueNotifier<int> version = ValueNotifier<int>(0);

  static void changed() => version.value++;
}

mixin ReloadOnDataChange<T extends StatefulWidget> on State<T> {
  void onDataChanged();

  void _listener() {
    if (mounted) onDataChanged();
  }

  @override
  void initState() {
    super.initState();
    DataEvents.version.addListener(_listener);
  }

  @override
  void dispose() {
    DataEvents.version.removeListener(_listener);
    super.dispose();
  }
}
