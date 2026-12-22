/// A language the Quran's meaning can be read, heard and practised in.
///
/// Ayah translations and most translation audio come from alquran.cloud, word
/// meanings from Quran.com. Malayalam words ship with the app.
class MeaningLanguage {
  final String code;

  /// The language in its own script, as its speakers look for it.
  final String name;
  final String englishName;

  /// The alquran.cloud edition, and who translated it.
  final String edition;
  final String translator;

  /// Whether each word has a meaning in this language. Where it has not, word
  /// meanings are shown in English.
  final bool hasWords;
  final bool rightToLeft;

  /// Voice used to read a meaning aloud.
  final String voice;

  /// Where recorded translation audio lives, or null when there is none.
  final TranslationAudio? audio;

  const MeaningLanguage({
    required this.code,
    required this.name,
    required this.englishName,
    required this.edition,
    required this.translator,
    required this.voice,
    this.hasWords = false,
    this.rightToLeft = false,
    this.audio,
  });

  /// The language word meanings are shown in.
  MeaningLanguage get wordLanguage => hasWords ? this : english;

  static MeaningLanguage get english => byCode('en');

  static MeaningLanguage byCode(String code) =>
      meaningLanguages.firstWhere((l) => l.code == code, orElse: () => meaningLanguages.first);

  /// The phone's language when there is a translation for it, else English.
  static MeaningLanguage forLocale(String localeName) =>
      byCode(localeName.split(RegExp('[-_.]')).first.toLowerCase());
}

/// One recorded translation, an mp3 for each ayah.
class TranslationAudio {
  final String reader;

  /// Folder the files are kept in on this phone.
  final String key;
  final String _base;

  /// Files numbered 1 to 6236 through the mushaf, rather than by surah.
  final bool _numberedThrough;

  const TranslationAudio.cloud(this.reader, String edition, int bitrate)
      : key = 'translation-$edition',
        _base = 'https://cdn.islamic.network/quran/audio/$bitrate/$edition',
        _numberedThrough = true;

  const TranslationAudio.lalithasaram()
      : reader = 'Lalithasaram',
        key = 'malayalam',
        _base = 'https://lalithasaram.net/audio/qtaud/transl',
        _numberedThrough = false;

  String url(int surah, int ayah, {required int numberInQuran}) {
    if (_numberedThrough) return '$_base/$numberInQuran.mp3';
    String pad(int n) => n.toString().padLeft(3, '0');
    return '$_base/${pad(surah)}_${pad(ayah)}.mp3';
  }
}

/// English first, as the fallback; the rest by their English names.
const List<MeaningLanguage> meaningLanguages = [
  MeaningLanguage(
    code: 'en', name: 'English', englishName: 'English', edition: 'en.sahih',
    translator: 'Saheeh International', voice: 'en-US', hasWords: true,
    audio: TranslationAudio.cloud('Ibrahim Walk', 'en.walk', 192),
  ),
  MeaningLanguage(
    code: 'sq', name: 'Shqip', englishName: 'Albanian', edition: 'sq.ahmeti',
    translator: 'Sherif Ahmeti', voice: 'sq-AL',
  ),
  MeaningLanguage(
    code: 'bn', name: 'বাংলা', englishName: 'Bengali', edition: 'bn.bengali',
    translator: 'Muhiuddin Khan', voice: 'bn-IN', hasWords: true,
  ),
  MeaningLanguage(
    code: 'bs', name: 'Bosanski', englishName: 'Bosnian', edition: 'bs.korkut',
    translator: 'Besim Korkut', voice: 'bs-BA',
  ),
  MeaningLanguage(
    code: 'zh', name: '中文', englishName: 'Chinese', edition: 'zh.jian',
    translator: 'Ma Jian', voice: 'zh-CN',
    audio: TranslationAudio.cloud('Chinese recording', 'zh.chinese', 128),
  ),
  MeaningLanguage(
    code: 'nl', name: 'Nederlands', englishName: 'Dutch', edition: 'nl.siregar',
    translator: 'Sofian Siregar', voice: 'nl-NL',
  ),
  MeaningLanguage(
    code: 'fr', name: 'Français', englishName: 'French', edition: 'fr.hamidullah',
    translator: 'Muhammad Hamidullah', voice: 'fr-FR',
    audio: TranslationAudio.cloud('Youssouf Leclerc', 'fr.leclerc', 128),
  ),
  MeaningLanguage(
    code: 'de', name: 'Deutsch', englishName: 'German', edition: 'de.bubenheim',
    translator: 'Bubenheim and Elyas', voice: 'de-DE',
  ),
  MeaningLanguage(
    code: 'ha', name: 'Hausa', englishName: 'Hausa', edition: 'ha.gumi',
    translator: 'Abubakar Mahmoud Gumi', voice: 'ha-NG',
  ),
  MeaningLanguage(
    code: 'hi', name: 'हिन्दी', englishName: 'Hindi', edition: 'hi.hindi',
    translator: 'Suhel Farooq Khan and Saifur Rahman Nadwi', voice: 'hi-IN', hasWords: true,
  ),
  MeaningLanguage(
    code: 'id', name: 'Bahasa Indonesia', englishName: 'Indonesian', edition: 'id.indonesian',
    translator: 'alquran.cloud, translator not named', voice: 'id-ID', hasWords: true,
  ),
  MeaningLanguage(
    code: 'it', name: 'Italiano', englishName: 'Italian', edition: 'it.piccardo',
    translator: 'Hamza Roberto Piccardo', voice: 'it-IT',
  ),
  MeaningLanguage(
    code: 'ms', name: 'Bahasa Melayu', englishName: 'Malay', edition: 'ms.basmeih',
    translator: 'Abdullah Muhammad Basmeih', voice: 'ms-MY',
  ),
  MeaningLanguage(
    code: 'ml', name: 'മലയാളം', englishName: 'Malayalam', edition: 'ml.karakunnu',
    translator: 'Karakunnu and Elayavoor', voice: 'ml-IN', hasWords: true,
    audio: TranslationAudio.lalithasaram(),
  ),
  MeaningLanguage(
    code: 'ps', name: 'پښتو', englishName: 'Pashto', edition: 'ps.abdulwali',
    translator: 'Abdul Wali', voice: 'ps-AF', rightToLeft: true,
  ),
  MeaningLanguage(
    code: 'fa', name: 'فارسی', englishName: 'Persian', edition: 'fa.fooladvand',
    translator: 'Mohammad Mahdi Fooladvand', voice: 'fa-IR', hasWords: true, rightToLeft: true,
    audio: TranslationAudio.cloud('Hedayatfar', 'fa.hedayatfarfooladvand', 40),
  ),
  MeaningLanguage(
    code: 'pt', name: 'Português', englishName: 'Portuguese', edition: 'pt.elhayek',
    translator: 'Samir El-Hayek', voice: 'pt-BR',
  ),
  MeaningLanguage(
    code: 'ru', name: 'Русский', englishName: 'Russian', edition: 'ru.kuliev',
    translator: 'Elmir Kuliev', voice: 'ru-RU',
    audio: TranslationAudio.cloud('1MuslimApp', 'ru.kuliev-audio', 128),
  ),
  MeaningLanguage(
    code: 'so', name: 'Soomaali', englishName: 'Somali', edition: 'so.abduh',
    translator: 'Mahmud Muhammad Abduh', voice: 'so-SO',
  ),
  MeaningLanguage(
    code: 'es', name: 'Español', englishName: 'Spanish', edition: 'es.garcia',
    translator: 'Isa García', voice: 'es-ES',
  ),
  MeaningLanguage(
    code: 'sw', name: 'Kiswahili', englishName: 'Swahili', edition: 'sw.barwani',
    translator: 'Ali Muhsin Al-Barwani', voice: 'sw-KE',
  ),
  MeaningLanguage(
    code: 'ta', name: 'தமிழ்', englishName: 'Tamil', edition: 'ta.tamil',
    translator: 'Jan Trust Foundation', voice: 'ta-IN', hasWords: true,
  ),
  MeaningLanguage(
    code: 'tr', name: 'Türkçe', englishName: 'Turkish', edition: 'tr.diyanet',
    translator: 'Diyanet İşleri', voice: 'tr-TR', hasWords: true,
    audio: TranslationAudio.cloud('Diyanet Vakfı', 'tr.vakfi-audio', 128),
  ),
  MeaningLanguage(
    code: 'ur', name: 'اردو', englishName: 'Urdu', edition: 'ur.jalandhry',
    translator: 'Fateh Muhammad Jalandhry', voice: 'ur-PK', hasWords: true, rightToLeft: true,
    audio: TranslationAudio.cloud('Shamshad Ali Khan', 'ur.khan', 64),
  ),
  MeaningLanguage(
    code: 'uz', name: 'Oʻzbekcha', englishName: 'Uzbek', edition: 'uz.sodik',
    translator: 'Muhammad Sodik Muhammad Yusuf', voice: 'uz-UZ',
    audio: TranslationAudio.cloud('Muhammad Sodik Muhammad Yusuf', 'uz.sodik-audio', 128),
  ),
];
