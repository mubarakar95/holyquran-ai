/// The AI advisory notice the Quran Muaalem License (QML 1.0, section 2.1)
/// requires before first use of the tajweed model and afterwards from the
/// app's menus: in every language the app is offered in, and always in Arabic.
///
/// The text comes word for word from the model's NOTICE file
/// (assets/tajweed/NOTICE), which has the licensor's own translations.
/// Malayalam is not among them, so this app adds its own, keeping the four
/// points the licence asks for. Where versions differ, the Arabic controls.
library;

class NoticeText {
  /// Language as the NOTICE file names it, e.g. `Français`.
  final String language;

  /// ISO 639-1 code, e.g. `fr`.
  final String code;
  final String text;
  final bool official;

  const NoticeText({required this.language, required this.code, required this.text, this.official = true});

  bool get rightToLeft => const {'ar', 'fa', 'ur'}.contains(code);
}

const _codes = {
  'English': 'en',
  'العربية': 'ar',
  'বাংলা': 'bn',
  'Nederlands': 'nl',
  'Français': 'fr',
  'Deutsch': 'de',
  'Hausa': 'ha',
  'हिन्दी': 'hi',
  'Bahasa Indonesia': 'id',
  'Italiano': 'it',
  '日本語': 'ja',
  '한국어': 'ko',
  'Bahasa Melayu': 'ms',
  'فارسی': 'fa',
  'Português': 'pt',
  'Русский': 'ru',
  '中文': 'zh',
  '中文（简体）': 'zh',
  'Español': 'es',
  'Kiswahili': 'sw',
  'Türkçe': 'tr',
  'اردو': 'ur',
  'Tiếng Việt': 'vi',
};

/// This app's own Malayalam rendering, not the licensor's.
const malayalamNotice = NoticeText(
  language: 'മലയാളം',
  code: 'ml',
  official: false,
  text: 'ഈ ഖുർആൻ അധ്യാപകൻ തെറ്റുകൾ വരുത്താൻ സാധ്യതയുള്ള ഒരു നിർമ്മിത ബുദ്ധി (AI) മോഡലാണ്. '
      'ഇത് സഹായത്തിന് മാത്രമുള്ളതാണ്; ഇതിനെ ആശ്രയിക്കരുത്. ഖുർആൻ വാമൊഴിയായി (മുശാഫഹ) മാത്രമേ '
      'സ്വീകരിക്കപ്പെടുന്നുള്ളൂ എന്നതിനാൽ, ഇത് പ്രാവീണ്യവും അനുമതിയുമുള്ള (ഇജാസ) ഒരു അധ്യാപകന് പകരമല്ല.',
);

/// Reads the notice in each language from the NOTICE file, then adds Malayalam.
List<NoticeText> parseNotice(String notice) {
  final start = notice.indexOf('AI Advisory Notice');
  final end = notice.indexOf('\nNote:');
  final body = notice.substring(start < 0 ? 0 : start, end < 0 ? notice.length : end);
  final texts = <NoticeText>[];
  String? language;
  final lines = <String>[];

  void flush() {
    final code = language == null ? null : _codes[language];
    if (code != null && lines.isNotEmpty) {
      texts.add(NoticeText(language: language!, code: code, text: lines.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim()));
    }
    lines.clear();
  }

  for (final raw in body.split('\n').skip(1)) {
    final line = raw.trim();
    if (line.endsWith(':') && _codes.containsKey(line.substring(0, line.length - 1))) {
      flush();
      language = line.substring(0, line.length - 1);
    } else if (line.isNotEmpty) {
      lines.add(line);
    }
  }
  flush();
  return [...texts, malayalamNotice];
}

/// The versions to show first: the phone's language if there is one, then
/// English, the app's language, and Arabic, which is always shown.
List<NoticeText> noticesFor(List<NoticeText> all, List<String> languageCodes) {
  final picked = <NoticeText>[];
  for (final code in [...languageCodes, 'en', 'ar']) {
    for (final n in all) {
      if (n.code == code && !picked.contains(n)) picked.add(n);
    }
  }
  return picked;
}
