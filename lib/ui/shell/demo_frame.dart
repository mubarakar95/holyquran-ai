/// Lets the page that shows the app in a frame, https://www.holyquran.si/demo,
/// open its screens and set its theme. Does nothing outside a browser.
library;

export 'demo_frame_none.dart' if (dart.library.js_interop) 'demo_frame_web.dart';
