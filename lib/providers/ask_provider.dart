import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/ask_service.dart';
import 'service_providers.dart';
import 'settings_provider.dart';

final askServiceProvider = Provider<AskService>((ref) => AskService());

/// A question that was answered.
@immutable
class Asked {
  final String question;
  final AskAnswer answer;
  final DateTime at;

  const Asked({required this.question, required this.answer, required this.at});

  Map<String, dynamic> toJson() => {
        'question': question,
        'answer': answer.toJson(),
        'at': at.toIso8601String(),
      };

  factory Asked.fromJson(Map<String, dynamic> json) => Asked(
        question: json['question'] as String,
        answer: AskAnswer.fromJson(json['answer'] as Map<String, dynamic>),
        at: DateTime.parse(json['at'] as String),
      );
}

const _askedKey = 'quran-asked';

/// Answers already had, the latest first. They stay on this device, and opening
/// one again costs nothing.
class AskedNotifier extends StateNotifier<List<Asked>> {
  static const most = 30;
  final SharedPreferences _prefs;

  AskedNotifier(this._prefs) : super(_load(_prefs));

  static List<Asked> _load(SharedPreferences prefs) {
    try {
      final saved = jsonDecode(prefs.getString(_askedKey) ?? '[]') as List;
      return [for (final one in saved) Asked.fromJson(one as Map<String, dynamic>)];
    } catch (e) {
      debugPrint('Earlier answers could not be read: $e');
      return const [];
    }
  }

  void keep(Asked asked) {
    final others = state.where((one) => one.question.toLowerCase() != asked.question.toLowerCase());
    put([asked, ...others.take(most - 1)]);
  }

  void put(List<Asked> all) {
    state = all;
    all.isEmpty ? _prefs.remove(_askedKey) : _prefs.setString(_askedKey, jsonEncode(all));
  }
}

final askedProvider = StateNotifierProvider<AskedNotifier, List<Asked>>(
  (ref) => AskedNotifier(ref.watch(localStorageServiceProvider).prefs),
);

/// The question on the screen and how far it has come.
@immutable
class AskState {
  /// Null when nothing has been asked.
  final String? question;

  /// What has been searched for so far.
  final List<String> searches;
  final AskAnswer? answer;
  final String? error;

  const AskState({this.question, this.searches = const [], this.answer, this.error});

  bool get running => question != null && answer == null && error == null;
}

class AskNotifier extends StateNotifier<AskState> {
  final Ref _ref;
  StreamSubscription<AskEvent>? _events;

  AskNotifier(this._ref) : super(const AskState());

  static const shortest = 3;

  void ask(String text) {
    final question = text.trim();
    if (question.length < shortest || state.running) return;
    final settings = _ref.read(settingsProvider);
    state = AskState(question: question);
    _events =
        _ref.read(askServiceProvider).ask(question, settings.geminiApiKey, language: settings.language.code).listen(
      (event) {
        switch (event) {
          case AskSearching(:final query):
            if (query.isEmpty || state.searches.contains(query)) return;
            state = AskState(question: question, searches: [...state.searches, query]);
          case AskAnswer():
            state = AskState(question: question, answer: event);
            if (event.found) {
              _ref.read(askedProvider.notifier).keep(Asked(question: question, answer: event, at: DateTime.now()));
            }
        }
      },
      onError: (Object error) => state = AskState(
        question: question,
        error: error is AskException ? error.message : 'Something went wrong. Please try again.',
      ),
      cancelOnError: true,
    );
  }

  /// Asks the same again, after it failed.
  void again() {
    final question = state.question;
    if (question == null || state.running) return;
    state = const AskState();
    ask(question);
  }

  void open(Asked asked) {
    _events?.cancel();
    state = AskState(question: asked.question, answer: asked.answer);
  }

  /// Back to an empty page, stopping a question under way.
  void clear() {
    _events?.cancel();
    state = const AskState();
  }

  @override
  void dispose() {
    _events?.cancel();
    super.dispose();
  }
}

final askProvider = StateNotifierProvider<AskNotifier, AskState>((ref) => AskNotifier(ref));
