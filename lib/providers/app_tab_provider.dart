import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppTab { explore, practice, mushaf, ask, you }

final appTabProvider = StateProvider<AppTab>((ref) => AppTab.practice);

/// True while the reader shows the player instead of its toolbar and tab bar.
final listeningProvider = StateProvider<bool>((ref) => false);
