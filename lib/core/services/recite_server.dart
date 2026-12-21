import 'dart:io';

import 'package:flutter/services.dart';

import 'tajweed_model.dart';

const _folder = 'assets/recite';

const _types = {
  'index.html': 'text/html; charset=utf-8',
  'recite.js': 'text/javascript; charset=utf-8',
  'ort-wasm-simd-threaded.mjs': 'text/javascript; charset=utf-8',
  'ort-wasm-simd-threaded.wasm': 'application/wasm',
  'model.onnx': 'application/octet-stream',
  'litert_wasm_internal.js': 'text/javascript; charset=utf-8',
  'litert_wasm_internal.wasm': 'application/wasm',
  'litert_wasm_compat_internal.js': 'text/javascript; charset=utf-8',
  'litert_wasm_compat_internal.wasm': 'application/wasm',
};

/// Served from elsewhere: the tajweed model's letters, bundled, and the model
/// itself, downloaded into the app's support folder.
const _tajweedVocab = 'assets/tajweed/vocab.json';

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
    final segments = request.uri.pathSegments;
    final name = segments.isEmpty ? 'index.html' : segments.last;
    final response = request.response;
    if (request.method == 'GET' && segments.length == 2 && segments.first == 'muaalem') {
      final file = await TajweedModel.file(name);
      if (file != null) {
        response.headers.set(HttpHeaders.contentTypeHeader, 'application/octet-stream');
        response.contentLength = await file.length();
        await response.addStream(file.openRead());
        await response.close();
        return;
      }
    }
    if (request.method == 'GET' && name == 'vocab.json') {
      final data = await rootBundle.load(_tajweedVocab);
      response.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      response.add(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      await response.close();
      return;
    }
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
