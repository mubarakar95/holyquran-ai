import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'service_providers.dart';

const _key = 'quran-ribbon-page';

/// The page the mushaf's ribbon lies in, as in a printed one: a single place,
/// kept until it is moved.
class RibbonNotifier extends StateNotifier<int?> {
  final SharedPreferences _prefs;

  RibbonNotifier(this._prefs) : super(_prefs.getInt(_key));

  /// Lays it in [page], or takes it out for null.
  void lay(int? page) {
    state = page;
    page == null ? _prefs.remove(_key) : _prefs.setInt(_key, page);
  }
}

final ribbonProvider = StateNotifierProvider<RibbonNotifier, int?>(
  (ref) => RibbonNotifier(ref.watch(localStorageServiceProvider).prefs),
);
