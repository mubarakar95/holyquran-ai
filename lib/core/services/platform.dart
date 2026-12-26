import 'package:flutter/foundation.dart';

/// Sent with every request. A browser says who it is by itself.
const Map<String, String> clientHeaders = kIsWeb ? {} : {"User-Agent": "HolyQuranAI/1.0"};

/// The locale of the device, such as `en_AE`.
String get deviceLocale => PlatformDispatcher.instance.locale.toString();
