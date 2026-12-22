import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'service_providers.dart';

const _key = 'quran-welcomed';

/// Whether the opening screen has been seen.
class WelcomedNotifier extends StateNotifier<bool> {
  final SharedPreferences _prefs;

  WelcomedNotifier(this._prefs) : super(_prefs.getBool(_key) ?? false);

  void finish() {
    state = true;
    _prefs.setBool(_key, true);
  }
}

final welcomedProvider = StateNotifierProvider<WelcomedNotifier, bool>(
  (ref) => WelcomedNotifier(ref.watch(localStorageServiceProvider).prefs),
);
