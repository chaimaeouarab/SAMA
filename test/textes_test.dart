import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sama/core/strings.dart';
import 'package:sama/state/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'plateforme/outils.dart';

void main() {
  test('chaque texte existe dans les quatre langues', () {
    var differents = 0;
    for (final k in allStringKeys) {
      final v = rawString(k)!;
      expect(v.length, 4, reason: k);
      expect(v.every((s) => s.trim().isNotEmpty), isTrue, reason: k);
      if (v[0] != v[1]) differents++;
    }
    expect(differents, greaterThan(allStringKeys.length ~/ 2));
  });

  test('le mobile a les mêmes textes que textes/interface.json', () {
    final source = jsonDecode(
      File('textes/interface.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(
      {for (final k in allStringKeys) k: rawString(k)},
      {
        for (final e in source.entries)
          e.key: [for (final l in AppLang.values) e.value[l.code]],
      },
      reason: 'lancer python scripts/generer_textes.py',
    );
  });

  test('chaque clé utilisée dans lib/ existe', () {
    final re = RegExp(
      r"""\bt\('([a-zA-Z0-9_]+)'\)|\btrf?\('([a-zA-Z0-9_]+)'|trOf\(ref\)\('([a-zA-Z0-9_]+)'""",
    );
    final manquantes = {
      for (final f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>())
        if (f.path.endsWith('.dart'))
          for (final m in re.allMatches(f.readAsStringSync()))
            m.group(1) ?? m.group(2) ?? m.group(3)!,
    }.where((k) => rawString(k) == null);
    expect(manquantes, isEmpty);
  });

  test('trf remplit les blancs dans l’ordre', () {
    expect(
      trf('tb_seche', AppLang.fr, ['1994-1995', 120]),
      'La plus sèche : 1994-1995 (120 mm)',
    );
  });

  testWidgets('premier lancement : quatre langues, puis la connexion', (
    t,
  ) async {
    await lancer(t, FauxServeur(), langue: null);
    await appuyer(t, find.byKey(const Key('commencer')));
    for (final l in AppLang.values) {
      expect(find.text(l.label), findsOneWidget);
    }
    await appuyer(t, find.text('Français'));
    expect(find.byKey(const Key('telephone')), findsOneWidget);
  });

  test(
    'un ancien choix `ar` (darija dans la version 1) devient `dar`',
    () async {
      SharedPreferences.setMockInitialValues({'lang': 'ar'});
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(
        overrides: [prefsProvider.overrideWithValue(prefs)],
      );
      addTearDown(c.dispose);
      expect(c.read(settingsProvider).lang, AppLang.dar);
    },
  );

  testWidgets('la darija s’écrit de droite à gauche', (t) async {
    final c = await lancer(t, FauxServeur(), langue: 'dar');
    expect(c.read(settingsProvider).lang, AppLang.dar);
    expect(
      Directionality.of(t.element(find.byType(Scaffold).first)),
      TextDirection.rtl,
    );
  });
}
