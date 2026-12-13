import 'textes.dart';

/// Four UI languages, each shown in its own script. All Darija and Arabic text is a DRAFT:
/// reviewed:false until a native speaker approves it (docs/ui_strings_review.csv). Nothing is shown as "approved".
enum AppLang {
  dar('dar', 'الدارجة', 'ar'),
  ar('ar', 'العربية', 'ar'),
  en('en', 'English', 'en'),
  fr('fr', 'Français', 'fr');

  const AppLang(this.code, this.label, this.localeCode);

  /// Stored value and the key of crop-name tables.
  final String code;
  final String label;

  /// Flutter locale: both Darija and Arabic use `ar` (RTL).
  final String localeCode;
  bool get rtl => localeCode == 'ar';

  static AppLang? fromCode(String? c) {
    for (final l in values) {
      if (l.code == c) return l;
    }
    return null;
  }
}

/// Each entry: [Darija, Arabic (MSA), English, French].
const Map<String, List<String>> _s = {
  'lang_sub_dar': [
    'دارجة مغربية',
    'اللهجة المغربية',
    'Moroccan Darija',
    'Darija marocaine',
  ],
  'lang_sub_ar': [
    'عربية فصحى',
    'العربية الفصحى',
    'Modern Standard Arabic',
    'Arabe standard',
  ],
  'lang_sub_en': ['إنجليزية', 'الإنجليزية', 'International', 'Anglais'],
  'lang_sub_fr': ['فرنسية', 'الفرنسية', 'French', 'Français'],
  'language': ['اللغة', 'اللغة', 'Language', 'Langue'],
  'volume': ['حجم الصوت', 'مستوى الصوت', 'Volume', 'Volume'],
  'speed': ['سرعة الصوت', 'سرعة الصوت', 'Voice speed', 'Vitesse de la voix'],
  'change_language': [
    'بدل اللغة',
    'غيّر اللغة',
    'Change language',
    'Changer de langue',
  ],
  'retry': ['عاود', 'أعد المحاولة', 'Retry', 'Réessayer'],
  'cancel': ['إلغاء', 'إلغاء', 'Cancel', 'Annuler'],
  'mm': ['مم', 'مم', 'mm', 'mm'],
};

String tr(String key, AppLang lang) {
  final v = rawString(key);
  if (v == null) return key;
  return v[lang.index];
}

/// Fill "%s" placeholders in order.
String trf(String key, AppLang lang, List<Object> args) {
  var s = tr(key, lang);
  for (final a in args) {
    s = s.replaceFirst('%s', '$a');
  }
  return s;
}

/// Keys, for the review CSV script and tests.
Iterable<String> get allStringKeys => _s.keys.followedBy(textes.keys);
List<String>? rawString(String key) => textes[key] ?? _s[key];
