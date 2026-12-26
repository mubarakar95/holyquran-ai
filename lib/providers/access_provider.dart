import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/access/free_access.dart';
import '../core/services/platform.dart';
import 'service_providers.dart';

const _declaredKey = 'free-access-declared';

/// Whether this person gets paid features free, and why. See
/// `core/access/free_access.dart`.
class FreeAccessNotifier extends StateNotifier<FreeAccessReason> {
  final SharedPreferences _prefs;
  final String? _region;

  FreeAccessNotifier(this._prefs, this._region)
      : super(freeAccessFor(region: _region, declared: _prefs.getBool(_declaredKey) ?? false));

  /// The person says they can't afford Plus. Nothing is checked.
  void declare() {
    _prefs.setBool(_declaredKey, true);
    state = freeAccessFor(region: _region, declared: true);
  }
}

/// The device's region, read in good faith from its locale, as the licence allows.
final deviceRegionProvider = Provider<String?>((ref) => regionOf(deviceLocale));

final freeAccessProvider = StateNotifierProvider<FreeAccessNotifier, FreeAccessReason>((ref) {
  return FreeAccessNotifier(
    ref.watch(localStorageServiceProvider).prefs,
    ref.watch(deviceRegionProvider),
  );
});
