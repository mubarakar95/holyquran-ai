import 'dart:io';

import 'package:flutter/services.dart';

const _folder = 'assets/recite';

const _types = {
  'index.html': 'text/html; charset=utf-8',
  'recite.js': 'text/javascript; charset=utf-8',
  'ort-wasm-simd-threaded.mjs': 'text/javascript; charset=utf-8',
  'ort-wasm-simd-threaded.wasm': 'application/wasm',
  'model.onnx': 'application/octet-stream',
};

/// Serves the bundled checker to the web view over the loopback interface,
/// which is never reachable from another device.
class ReciteServer {
  HttpServer? _server;

  /// False when `tool/fetch_recite_assets.sh` was not run before the build.
  static Future<bool> installed() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final assets = manifest.listAssets();
    return _types.keys.every((name) => assets.contains('$_folder/$name'));
  }

  Future<Uri> start() async {
    final server = _server ??= await _bind();
    return Uri.parse('http://127.0.0.1:${server.port}/index.html');
  }

  Future<HttpServer> _bind() async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen(_serve);
    return server;
  }

  Future<void> _serve(HttpRequest request) async {
    final name = request.uri.pathSegments.isEmpty ? 'index.html' : request.uri.pathSegments.last;
    final response = request.response;
    final type = _types[name];
    if (request.method != 'GET' || type == null) {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }
    final data = await rootBundle.load('$_folder/$name');
    response.headers.set(HttpHeaders.contentTypeHeader, type);
    response.contentLength = data.lengthInBytes;
    response.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
    await response.close();
  }

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }
}
