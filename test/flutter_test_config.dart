import 'dart:async';

import 'package:quran_easy_native/ui/common/light.dart';

/// Screens never settle while their light drifts, so tests hold it still.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  Ambient.still = true;
  await testMain();
}
