import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:record/record.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../core/models/recitation.dart';
import '../core/services/recite_server.dart';

/// 100 ms of 16 kHz 16-bit audio: how much is gathered before it is sent on.
const _chunkBytes = 3200;

/// Owns the microphone and the hidden web view that runs the checker.
class ReciteController extends StateNotifier<RecitationState> {
  ReciteController() : super(const RecitationState());

  final ReciteServer _server = ReciteServer();
  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _audio;
  final BytesBuilder _pending = BytesBuilder(copy: false);

  /// Set once the checker's page exists; it must be in the widget tree to run.
  final ValueNotifier<WebViewController?> view = ValueNotifier(null);
  Completer<void>? _loaded;
  int _take = 0;

  static bool get supported => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  /// Listens from [fromAyah] to [toAyah]. With [tajweed] the tajweed model
  /// listens too; it must be downloaded first.
  Future<void> start({
    required int surah,
    required int fromAyah,
    required int toAyah,
    ReciteSource source = ReciteSource.reader,
    bool tajweed = false,
  }) async {
    final take = ++_take;
    await _stopAudio();
    state = RecitationState(
      status: ReciteStatus.loading,
      from: WordRef(surah, fromAyah, 1),
      hideText: state.hideText,
      source: source,
      toAyah: toAyah,
      tajweed: tajweed ? TajweedStatus.listening : TajweedStatus.off,
    );
    try {
      if (!supported) throw const _ReciteError('Recitation check needs an iPhone or Android phone.');
      if (!await ReciteServer.installed()) {
        throw const _ReciteError('The recitation checker is not part of this build.');
      }
      final recorder = _recorder ??= AudioRecorder();
      await _ensureView();
      if (take != _take) return;
      if (!await recorder.hasPermission()) {
        throw const _ReciteError('Allow the microphone in Settings to check your recitation.');
      }
      await _run('window.recite.start($surah, $fromAyah, $toAyah, $tajweed)');
      final stream = await recorder.startStream(
        const RecordConfig(encoder: AudioEncoder.pcm16bits, sampleRate: 16000, numChannels: 1),
      );
      if (take != _take) {
        await recorder.stop();
        return;
      }
      _audio = stream.listen(_hear);
    } catch (e) {
      if (take != _take) return;
      debugPrint('Recite: $e');
      state = state.copyWith(
        status: ReciteStatus.failed,
        error: e is _ReciteError ? e.message : 'The recitation checker could not start.',
      );
    }
  }

  Future<void> _ensureView() async {
    if (view.value != null) return _loaded!.future;
    final loaded = _loaded = Completer<void>();
    final url = await _server.start();
    final controller = WebViewController();
    await controller.setJavaScriptMode(JavaScriptMode.unrestricted);
    await controller.setNavigationDelegate(NavigationDelegate(
      // The page is ours and goes nowhere else.
      onNavigationRequest: (request) =>
          Uri.parse(request.url).host == url.host ? NavigationDecision.navigate : NavigationDecision.prevent,
    ));
    await controller.addJavaScriptChannel('Recite', onMessageReceived: (m) => receive(m.message));
    await controller.setOnConsoleMessage((m) => debugPrint('Recite page: ${m.message}'));
    view.value = controller;
    await controller.loadRequest(url);
    return loaded.future.timeout(const Duration(seconds: 30), onTimeout: () {
      view.value = null;
      throw const _ReciteError('The recitation checker did not load. It needs iOS 16.4 or later.');
    });
  }

  @visibleForTesting
  void receive(String raw) {
    final message = jsonDecode(raw) as Map<String, dynamic>;
    if (message['type'] == 'loaded') {
      if (!(_loaded?.isCompleted ?? true)) _loaded!.complete();
      return;
    }
    state = state.apply(message);
    if (state.status == ReciteStatus.failed) _stopAudio();
  }

  Future<void> _run(String script) async => view.value?.runJavaScript(script);

  void _hear(Uint8List bytes) {
    _pending.add(bytes);
    if (_pending.length < _chunkBytes) return;
    final chunk = _pending.takeBytes();
    _run("window.recite.push('${base64Encode(chunk)}')");
  }

  Future<void> _stopAudio() async {
    await _audio?.cancel();
    _audio = null;
    _pending.clear();
    if (await _recorder?.isRecording() ?? false) await _recorder!.stop();
  }

  /// Ends the take and waits for the checker's verdict.
  Future<void> stop() async {
    if (!state.active) return;
    final wasLoading = state.status == ReciteStatus.loading;
    _take++;
    await _stopAudio();
    if (wasLoading) {
      close();
      return;
    }
    state = state.copyWith(status: ReciteStatus.finishing);
    await _run('window.recite.stop()');
  }

  /// Clears the marks from the page.
  void close() {
    _take++;
    _stopAudio();
    state = RecitationState(hideText: state.hideText);
  }

  /// Clears the take only if [source] started it, so leaving a lesson never
  /// ends a take the reader owns.
  void closeIf(ReciteSource source) {
    if (state.source == source && state.status != ReciteStatus.off) close();
  }

  void toggleHideText() => state = state.copyWith(hideText: !state.hideText);

  @override
  void dispose() {
    _audio?.cancel();
    _recorder?.dispose();
    _server.close();
    view.dispose();
    super.dispose();
  }
}

class _ReciteError implements Exception {
  final String message;
  const _ReciteError(this.message);

  @override
  String toString() => message;
}

final reciteProvider = StateNotifierProvider<ReciteController, RecitationState>((ref) => ReciteController());

/// The take as the Mushaf reader sees it. A Journey lesson's take reads as
/// "off" here, so the reader (kept alive behind the tabs) never turns pages,
/// marks words or opens its review sheet for a lesson.
final readerRecitationProvider = Provider<RecitationState>((ref) {
  final state = ref.watch(reciteProvider);
  return state.source == ReciteSource.reader ? state : RecitationState(hideText: state.hideText);
});
