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

/// Keys, for tests.
Iterable<String> get allStringKeys => textes.keys;
List<String>? rawString(String key) => textes[key];
