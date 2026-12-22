import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/core/models/quran_types.dart';
import 'package:quran_easy_native/core/services/local_storage_service.dart';
import 'package:quran_easy_native/providers/audio_player_provider.dart';
import 'package:quran_easy_native/providers/service_providers.dart';
import 'package:quran_easy_native/providers/settings_provider.dart';
import 'package:quran_easy_native/providers/surah_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for the phone's own player. A recording takes [opening] to open,
/// as on a phone, and lasts [length]. Those heard to their end are written down.
class FakePhone {
  static const length = Duration(milliseconds: 60);
  static const opening = Duration(milliseconds: 150);
  final List<String> heard = [];

  /// The same, each with the folder it came from: a reciter or a translation.
  final List<String> voices = [];
  final Set<String> _players = {};
  final Set<String> _playing = {};
  final Map<String, MockStreamHandlerEventSink> _events = {};
  final Map<String, String> _loaded = {};
  final Map<String, Timer> _ends = {};

  TestDefaultBinaryMessenger get _messenger => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void _say(String id, int state, {int at = 0}) => _events[id]?.success({
        'processingState': state,
        'updateTime': DateTime.now().millisecondsSinceEpoch,
        'updatePosition': at,
        'bufferedPosition': length.inMicroseconds,
        'duration': length.inMicroseconds,
        'currentIndex': 0,
      });

  void install(Directory files) {
    _messenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => files.path);
    _messenger.setMockMethodCallHandler(const MethodChannel('com.ryanheise.just_audio.methods'), (call) async {
      final id = (call.arguments as Map?)?['id'] as String?;
      if (call.method == 'init') {
        if (!_players.add(id!)) throw PlatformException(code: 'error', message: 'Platform player already exists');
        _listen(id);
      }
      if (call.method == 'disposePlayer') {
        _ends.remove(id)?.cancel();
        _players.remove(id);
        _playing.remove(id);
      }
      return <String, dynamic>{};
    });
  }

  void _start(String id) {
    _ends[id] = Timer(length, () {
      final [voice, surah, ayah] = _loaded[id]!.split('/');
      heard.add('$surah:$ayah');
      voices.add('$voice $surah:$ayah');
      _say(id, 4, at: length.inMicroseconds);
    });
  }

  void _listen(String id) {
    for (final kind in ['events', 'data']) {
      _messenger.setMockStreamHandler(
        EventChannel('com.ryanheise.just_audio.$kind.$id'),
        MockStreamHandler.inline(onListen: (_, sink) {
          if (kind == 'events') _events[id] = sink;
        }),
      );
    }
    _messenger.setMockMethodCallHandler(MethodChannel('com.ryanheise.just_audio.methods.$id'), (call) async {
      switch (call.method) {
        case 'load':
          _ends.remove(id)?.cancel();
          _loaded[id] = RegExp(r'[^/]+/\d+/\d+(?=\.mp3)').firstMatch('${call.arguments}')!.group(0)!;
          _say(id, 1);
          await Future<void>.delayed(opening);
          _say(id, 3);
          if (_playing.contains(id)) _start(id);
          return {'duration': length.inMicroseconds};
        case 'play':
          _playing.add(id);
          if (_ends[id]?.isActive ?? false) break;
          _start(id);
        case 'pause':
          _playing.remove(id);
          _ends.remove(id)?.cancel();
      }
      return <String, dynamic>{};
    });
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePhone phone;
  late Directory files;
  late ProviderContainer box;

  Future<AudioPlayerNotifier> open(int surah) async {
    SharedPreferences.setMockInitialValues({'quran-reciter': 'ar.alafasy'});
    phone = FakePhone();
    files = Directory.systemTemp.createTempSync('quran_audio_test');
    box = ProviderContainer(overrides: [
      localStorageServiceProvider.overrideWithValue(await LocalStorageService.create()),
    ]);
    phone.install(files);
    final player = box.read(audioPlayerProvider.notifier);
    final text = await box.read(surahTextProvider(surah).future);
    final reciter = box.read(audioPlayerProvider).reciter.id;
    for (final voice in [reciter, box.read(settingsProvider).language.audio!.key]) {
      for (final ayah in text.queue) {
        File('${files.path}/quran_audio/$voice/$surah/${ayah.verseKey.split(':').last}.mp3')
          ..createSync(recursive: true)
          ..writeAsBytesSync([1]);
      }
    }
    player.useSurah(text.queue, text.pageOfKey);
    return player;
  }

  tearDown(() async {
    await box.read(audioPlayerProvider.notifier).stop();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    box.dispose();
    files.deleteSync(recursive: true);
  });

  test('every ayah of a surah is recited, once and in order', () async {
    final player = await open(1);
    unawaited(player.playAyah('1:1'));
    await Future<void>.delayed(const Duration(milliseconds: 4000));
    expect(phone.heard, [for (var ayah = 1; ayah <= 7; ayah++) '1:$ayah']);
    expect(box.read(audioPlayerProvider).isPlaying, isFalse);
    expect(box.read(audioPlayerProvider).currentVerseKey, isNull);
  });

  test('so is every ayah of a mushaf page', () async {
    final player = await open(112);
    final ayahs = (await box.read(surahTextProvider(112).future)).queue;
    player.leaveSurah();
    player.setAyahs(ayahs);
    unawaited(player.playAyah('112:1'));
    await Future<void>.delayed(const Duration(milliseconds: 1900));
    expect(phone.heard, ['112:1', '112:2', '112:3', '112:4']);
  });

  test('the translation leaves no ayah out, alone or after the Arabic', () async {
    final player = await open(112);
    final translation = box.read(settingsProvider).language.audio!.key;
    final reciter = box.read(audioPlayerProvider).reciter.id;
    unawaited(player.playAyah('112:1', modeOverride: AudioMode.translation));
    await Future<void>.delayed(const Duration(milliseconds: 1900));
    expect(phone.voices, [for (var ayah = 1; ayah <= 4; ayah++) '$translation 112:$ayah']);

    phone.voices.clear();
    unawaited(player.playAyah('112:1', modeOverride: AudioMode.both));
    await Future<void>.delayed(const Duration(milliseconds: 3600));
    expect(phone.voices, [
      for (var ayah = 1; ayah <= 4; ayah++) ...['$translation 112:$ayah', '$reciter 112:$ayah'],
    ]);
  });

  test('an ayah set to repeat is the only one recited', () async {
    final player = await open(112);
    player.setRepeatMode(QuranRepeatMode.ayah);
    unawaited(player.playAyah('112:2'));
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    expect(phone.heard.length, greaterThan(2));
    expect(phone.heard.toSet(), {'112:2'});
  });

  test('the ayah chosen while another plays is the next one heard', () async {
    final player = await open(112);
    unawaited(player.playAyah('112:1'));
    // While it is still being opened.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    unawaited(player.playAyah('112:3'));
    await Future<void>.delayed(const Duration(milliseconds: 1600));
    expect(phone.heard, ['112:3', '112:4']);
  });
}
