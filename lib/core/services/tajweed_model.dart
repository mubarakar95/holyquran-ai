import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// The Quran Muaalem tajweed model (obadx/muaalem-fastconformer-base-v1,
/// QML 1.0), downloaded on first use rather than shipped in the app.
///
/// Files are pinned to one revision and checked against their SHA-256, so a
/// change upstream can never swap the model under the app.
class TajweedModel {
  static const repository = 'obadx/muaalem-fastconformer-base-v1';
  static const revision = '72a26d0765c70f8359b83972d034fbd11022acc8';

  /// Local name, upstream name, size in bytes, SHA-256.
  static const files = [
    (
      name: 'processor.tflite',
      upstream: 'fastconformer_streaming_processor_f32.tflite',
      bytes: 1187284,
      sha256: '22a1974947a1d46fb38a7d4193aa4765801f711504802456de7ae0a0544ccf2b',
    ),
    (
      name: 'model.tflite',
      upstream: 'fastconformer_streaming_int8.tflite',
      bytes: 120192384,
      sha256: '882353de75defb2fd9c28f671497da848ebd8bc0f124aa1639a09f489bca9677',
    ),
  ];

  static int get totalBytes => files.fold(0, (sum, f) => sum + f.bytes);

  static Future<Directory> directory() async {
    final base = await getApplicationSupportDirectory();
    return Directory('${base.path}/muaalem');
  }

  /// The downloaded file called [name], or null when it isn't there.
  static Future<File?> file(String name) async {
    if (!files.any((f) => f.name == name)) return null;
    final file = File('${(await directory()).path}/$name');
    return await file.exists() ? file : null;
  }

  /// True when every file is in place at its expected size. The checksum is
  /// checked once, when the file is downloaded.
  static Future<bool> installed() async {
    if (kIsWeb) return false;
    for (final f in files) {
      final file = await TajweedModel.file(f.name);
      if (file == null || await file.length() != f.bytes) return false;
    }
    return true;
  }

  /// Downloads whatever is missing. [progress] gets the share done, 0 to 1.
  static Future<void> download({required void Function(double) progress, CancelToken? cancel}) async {
    if (kIsWeb) throw const TajweedDownloadError('Tajweed hints need an iPhone or Android phone.');
    final dir = await directory();
    await dir.create(recursive: true);
    final dio = Dio();
    var done = 0;
    for (final f in files) {
      final target = File('${dir.path}/${f.name}');
      if (await target.exists() && await target.length() == f.bytes) {
        done += f.bytes;
        progress(done / totalBytes);
        continue;
      }
      final part = File('${target.path}.part');
      final base = done;
      await dio.download(
        'https://huggingface.co/$repository/resolve/$revision/${f.upstream}',
        part.path,
        cancelToken: cancel,
        onReceiveProgress: (received, _) => progress((base + received) / totalBytes),
      );
      final digest = await compute(_sha256, part.path);
      if (digest != f.sha256) {
        await part.delete();
        throw const TajweedDownloadError('The downloaded model did not match. Try again.');
      }
      await part.rename(target.path);
      done += f.bytes;
    }
    progress(1);
  }

  static Future<void> remove() async {
    final dir = await directory();
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}

Future<String> _sha256(String path) async => (await sha256.bind(File(path).openRead()).first).toString();

class TajweedDownloadError implements Exception {
  final String message;
  const TajweedDownloadError(this.message);

  @override
  String toString() => message;
}
