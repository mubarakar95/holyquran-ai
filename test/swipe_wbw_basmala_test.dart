import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_easy_native/ui/mushaf/swipe_wbw_view.dart';

void main() {
  // All Arabic here comes from the bundled Quran text.
  final quran = jsonDecode(File('assets/data/quran-text.json').readAsStringSync()) as List<dynamic>;
  String verse(int surah, int ayah) => quran[surah - 1]['verses'][ayah - 1]['text'] as String;
  final basmala = verse(1, 1);

  test('the Basmala in front of ayah 1 is not paired with word meanings', () {
    final ayah = verse(50, 1);
    expect(textWithoutBasmala('$basmala $ayah', '50:1'), ayah);

    final groups = groupAyahWords(textWithoutBasmala('$basmala $ayah', '50:1'), ['a', 'b', 'c']);
    expect(groups.first.arabicWords.first, ayah.split(' ').first);
    expect(groups.first.wordIndices.first, 0);
  });

  test('text is left alone where the Basmala belongs or is absent', () {
    expect(textWithoutBasmala(basmala, '1:1'), basmala);
    expect(textWithoutBasmala(verse(9, 1), '9:1'), verse(9, 1));
    expect(textWithoutBasmala(verse(50, 1), '50:1'), verse(50, 1));
    expect(textWithoutBasmala('$basmala ${verse(50, 2)}', '50:2'), '$basmala ${verse(50, 2)}');
  });
}
