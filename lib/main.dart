import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/app_state.dart';
import 'core/catalog.dart';
import 'core/minds.dart';
import 'core/remote_catalog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Color(0xFF131116),
    ),
  );
  final results = await Future.wait([
    SharedPreferences.getInstance(),
    Catalog.load(),
    Minds.load(),
  ]);
  final prefs = results[0] as SharedPreferences;
  final remote = RemoteCatalog(prefs);
  final state = AppState(prefs, remote.cachedOr(results[1] as Catalog));
  runApp(LeDarkApp(state: state));

  // Keep the weekly reminder pointing at the coming week's titles.
  state.planWeeklyReminder().ignore();

  // Fresh data from the backend, without blocking start-up.
  debugPrint(
    'Catalogue: ${state.catalog.works.length} titles on device, stale=${remote.isStale}',
  );
  if (remote.isStale) {
    final fresh = await remote.fetch(state.catalog);
    if (fresh != null) state.replaceCatalog(fresh);
  }
}
