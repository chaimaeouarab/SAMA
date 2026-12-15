import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sama/session/lecteur.dart';

import 'outils.dart';

/// Haut-parleur simulé : le son dure jusqu'à [fini].
class FauxHautParleur implements HautParleur {
  int joues = 0;
  int arrets = 0;
  bool casse = false;
  Completer<void>? fini;

  @override
  Future<void> jouer(
    Uint8List son, {
    required double volume,
    required double vitesse,
  }) {
    if (casse) throw Exception('format');
    joues++;
    return (fini = Completer<void>()).future;
  }

  @override
  Future<void> arreter() async {
    arrets++;
    if (!(fini?.isCompleted ?? true)) fini!.complete();
  }

  @override
  Future<void> fermer() async {}
}

Map<String, dynamic> reponseApi({
  String? audio = '/api/v1/messages/2/audio',
  String texte = 'Le blé tendre va bien.',
  String langue = 'FRANCAIS',
}) => {
  'conversationId': 7,
  'langue': langue,
  'question': <String, dynamic>{},
  'reponse': {
    'id': 2,
    'conversationId': 7,
    'auteur': 'IA',
    'texte': texte,
    'langue': langue,
    'audioUrl': audio,
    'date': '2026-12-12T10:00:00Z',
    'recommandation': {
      'cultureConseillee': 'softwheat',
      'dateSemis': '2026-11-15',
      'besoinEau': 455.4,
      'risques': 'Sécheresse',
      'confiance': 0.62,
    },
  },
};

Future<void> _demander(WidgetTester t, String q) async {
  await t.enterText(find.byKey(const Key('question')), q);
  await t.tap(find.byKey(const Key('envoyer')));
  await t.pumpAndSettle();
}

void main() {
  late FauxServeur s;
  late FauxHautParleur h;

  setUp(() {
    h = FauxHautParleur();
    s = FauxServeur()
      ..reponses['POST /questions'] = (200, reponseApi())
      ..reponses['GET /messages/2/audio'] = (200, Uint8List(8));
  });

  Future<void> ouvrir(WidgetTester t, {String langue = 'fr'}) async {
    await lancer(
      t,
      s,
      coffre: coffreOuvert(),
      langue: langue,
      autres: [hautParleurProvider.overrideWithValue(h)],
    );
    await appuyer(t, find.byKey(const Key('onglet/assistant')));
  }

  testWidgets('réponse en texte et en voix, avec le conseil provisoire', (
    t,
  ) async {
    await ouvrir(t);
    await _demander(t, 'Que planter ?');
    expect(find.text('Que planter ?'), findsOneWidget);
    expect(find.text('Le blé tendre va bien.'), findsOneWidget);
    expect(h.joues, 1);
    expect(find.byKey(const Key('stop')), findsOneWidget);
    expect(find.text('Blé tendre'), findsOneWidget);
    expect(find.textContaining('455 mm'), findsOneWidget);
    expect(find.textContaining('vers le 15 novembre 2026'), findsOneWidget);
    expect(find.textContaining('6 sur 10'), findsOneWidget);
    expect(find.textContaining('pas une garantie'), findsNWidgets(2));
    expect(find.textContaining('saisons passées'), findsOneWidget);
    // Texte foncé sur fond doré : ce bouton a déjà été illisible.
    final texte = t.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byKey(const Key('voix/api/v1/messages/2/audio')),
        matching: find.text('Arrêter la voix'),
      ),
    );
    expect(texte.text.style!.color!.computeLuminance(), lessThan(0.08));
    await appuyer(t, find.byKey(const Key('stop')));
    expect(find.byKey(const Key('stop')), findsNothing);
    expect(h.arrets, 1);
    expect(find.text('Écouter'), findsOneWidget);
  });

  testWidgets('Stop reste visible sous une longue réponse, et le lecteur '
      'd’écran le lit', (t) async {
    s.reponses['POST /questions'] = (200, reponseApi(texte: 'Long. ' * 400));
    await ouvrir(t);
    await _demander(t, 'Que planter ?');
    final stop = find.byKey(const Key('stop'));
    expect(stop.hitTestable(), findsOneWidget);
    expect(t.getSize(stop).height, greaterThanOrEqualTo(56));
    expect(find.bySemanticsLabel('Arrêter la voix'), findsWidgets);
    await t.tap(stop);
    await t.pumpAndSettle();
    expect(h.arrets, 1);
    expect(stop, findsNothing);
  });

  testWidgets('date de semis passée : la carte le dit', (t) async {
    final r = reponseApi();
    ((r['reponse'] as Map)['recommandation'] as Map)['saisonSuivante'] = true;
    s.reponses['POST /questions'] = (200, r);
    await ouvrir(t);
    await _demander(t, 'Que planter ?');
    expect(find.textContaining('est passée'), findsOneWidget);
  });

  testWidgets('pas compris : des questions en boutons, une seule fois', (
    t,
  ) async {
    s.reponses['POST /questions'] = (
      200,
      {
        ...reponseApi(texte: 'ما فهمتش', langue: 'DARIJA', audio: null),
        'suggestions': ['شنو نزرع هاد العام؟', 'وقتاش نزرع؟'],
      },
    );
    await ouvrir(t);
    await _demander(t, 'euh');
    final bouton = find.byKey(const Key('suggestion1'));
    expect(t.getSize(bouton).height, greaterThanOrEqualTo(56));
    expect(
      Directionality.of(t.element(find.text('وقتاش نزرع؟'))),
      TextDirection.rtl,
    );
    s.reponses['POST /questions'] = (200, reponseApi(audio: null));
    await appuyer(t, bouton);
    expect(s.derniereQuestion, {'texte': 'وقتاش نزرع؟', 'conversationId': 7});
    expect(find.byKey(const Key('suggestion0')), findsNothing);
  });

  testWidgets('la deuxième question garde la conversation', (t) async {
    await ouvrir(t);
    await _demander(t, 'Que planter ?');
    expect((s.derniereQuestion!)['conversationId'], isNull);
    await _demander(t, 'Et combien d’eau ?');
    expect((s.derniereQuestion!)['conversationId'], 7);
    await appuyer(t, find.byKey(const Key('nouvelle')));
    expect(find.text('Que planter ?'), findsNothing);
    await appuyer(t, find.byKey(const Key('q_ex1')));
    expect((s.derniereQuestion!)['conversationId'], isNull);
  });

  testWidgets('voix absente ou en panne : le texte reste', (t) async {
    s.reponses['POST /questions'] = (200, reponseApi(audio: null));
    await ouvrir(t);
    await _demander(t, 'Que planter ?');
    expect(find.text('Réponse écrite, sans voix.'), findsOneWidget);
    s.reponses['POST /questions'] = (200, reponseApi());
    h.casse = true;
    await _demander(t, 'Que planter encore ?');
    expect(find.text('Le blé tendre va bien.'), findsNWidgets(2));
    expect(find.textContaining('Le son n’est pas disponible'), findsOneWidget);
  });

  testWidgets('IA indisponible : réessayer sans retaper', (t) async {
    s.reponses['POST /questions'] = (503, const <String, dynamic>{});
    await ouvrir(t);
    await _demander(t, 'Que planter ?');
    expect(find.textContaining('n’est pas disponible'), findsOneWidget);
    s.reponses['POST /questions'] = (200, reponseApi());
    await appuyer(t, find.text('Réessayer'));
    expect(find.text('Que planter ?'), findsOneWidget);
    expect(find.text('Le blé tendre va bien.'), findsOneWidget);
  });

  testWidgets('pas de parcelle : retour à la position', (t) async {
    s.reponses['POST /questions'] = (409, const <String, dynamic>{});
    await ouvrir(t);
    await _demander(t, 'Que planter ?');
    expect(find.byKey(const Key('position')), findsOneWidget);
  });

  testWidgets('réponse en darija dans une application en français', (t) async {
    s.reponses['POST /questions'] = (
      200,
      reponseApi(texte: 'القمح مزيان', langue: 'DARIJA'),
    );
    await ouvrir(t);
    await _demander(t, 'شنو نزرع؟');
    expect(
      Directionality.of(t.element(find.text('القمح مزيان'))),
      TextDirection.rtl,
    );
  });

  testWidgets('quitter la page arrête la voix', (t) async {
    await ouvrir(t);
    await _demander(t, 'Que planter ?');
    await appuyer(t, find.byKey(const Key('onglet/compte')));
    expect(h.arrets, 1);
  });

  test('les codes des cultures sont ceux du backend', () {
    Set<String> codes(String chemin, String cle) => {
      for (final c in jsonDecode(File(chemin).readAsStringSync()) as List)
        (c as Map)[cle] as String,
    };
    expect(
      codes('assets/data/crops.json', 'id'),
      codes('backend/src/main/resources/cultures.json', 'code'),
    );
  });
}
