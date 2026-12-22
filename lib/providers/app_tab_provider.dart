import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'service_providers.dart';

enum AppTab { practice, explore, mushaf, ask, you }

final appTabProvider = StateProvider<AppTab>((ref) => AppTab.practice);

/// True while the reader shows the player instead of its toolbar and tab bar.
final listeningProvider = StateProvider<bool>((ref) => false);

enum ReaderTask { reciteHidden, listenRepeat, listen }

/// Something to begin as soon as the reader opens, from [verseKey] if given,
/// else from the open page.
typedef ReaderIntent = ({ReaderTask task, String? verseKey});

final readerIntentProvider = StateProvider<ReaderIntent?>((ref) => null);

const _placeKey = 'quran-reading-place';

/// The page to come back to after a drill took the reader elsewhere.
class ReadingPlaceNotifier extends StateNotifier<int?> {
  final SharedPreferences _prefs;

  ReadingPlaceNotifier(this._prefs) : super(_prefs.getInt(_placeKey));

  /// Remembers [page], unless an earlier drill already left a place.
  void keep(int page) {
    if (state != null) return;
    state = page;
    _prefs.setInt(_placeKey, page);
  }

  void clear() {
    state = null;
    _prefs.remove(_placeKey);
  }
}

final readingPlaceProvider = StateNotifierProvider<ReadingPlaceNotifier, int?>(
  (ref) => ReadingPlaceNotifier(ref.watch(localStorageServiceProvider).prefs),
);
