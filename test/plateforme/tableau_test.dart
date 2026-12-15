import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'outils.dart';

Map<String, dynamic> tableauApi({double? ecart = -32.4, bool vide = false}) => {
  'agriculteur': <String, dynamic>{},
  'parcelle': {
    'id': 1,
    'nom': 'Ma parcelle',
    'latitude': 33.95,
    'longitude': -5.25,
  },
  'climat': {
    'premiereSaison': 1984,
    'derniereSaison': 1986,
    'nombreSaisons': 3,
    'pluieMoyenneSaison': 400.2,
    'saisons': [
      {'anneeDebut': 1984, 'pluie': 300.0},
      {'anneeDebut': 1985, 'pluie': 250.4},
      {'anneeDebut': 1986, 'pluie': 650.0},
    ],
  },
  'saisonEnCours': vide
      ? null
      : {
          'anneeDebut': 2026,
          'jusquAu': '2026-12-08',
          'jours': 69,
          'pluieCumulee': 70.6,
          'normale': 104.4,
          'ecartPourcent': ecart,
        },
  'activitesRecentes': vide
      ? const <dynamic>[]
      : [
          {
            'id': 1,
            'type': 'SEMIS',
            'cultureCode': 'softwheat',
            'date': '2026-11-20',
            'quantite': 120.0,
            'note': null,
          },
        ],
  'dernieresRecommandations': vide
      ? const <dynamic>[]
      : [
          {
            'cultureConseillee': 'barley',
            'dateSemis': '2026-11-15',
            'besoinEau': 400.0,
            'risques': null,
            'confiance': 0.7,
          },
        ],
  'donneesJusquAu': '2026-12-08',
};

void main() {
  late FauxServeur s;
  setUp(
    () =>
        s = FauxServeur()
          ..reponses['GET /tableau-de-bord'] = (200, tableauApi()),
  );

  testWidgets('c’est l’accueil ; saison comparée à la normale et source', (
    t,
  ) async {
    await lancer(t, s, coffre: coffreOuvert());
    expect(find.text('Salam, Test'), findsOneWidget);
    expect(find.textContaining('jusqu’au 8 décembre 2026'), findsOneWidget);
    expect(find.text('71 mm'), findsOneWidget);
    expect(find.text('Normale à cette date : 104 mm'), findsOneWidget);
    expect(find.text('32% de moins que la normale'), findsOneWidget);
    expect(find.text('La plus sèche : 1985-1986 (250 mm)'), findsOneWidget);
    expect(find.textContaining('1986-1987 (650 mm)'), findsOneWidget);
    expect(find.text('Orge'), findsOneWidget);
    expect(find.text('Semis · Blé tendre'), findsOneWidget);
    expect(find.textContaining('120 kg'), findsOneWidget);
    expect(find.textContaining('NASA POWER'), findsNWidgets(2));
    expect(find.textContaining('50 km'), findsOneWidget);
    expect(find.textContaining('pas une garantie'), findsNWidgets(2));
    expect(find.textContaining('saisons passées'), findsOneWidget);
  });

  testWidgets('compte neuf et été : états vides expliqués', (t) async {
    s.reponses['GET /tableau-de-bord'] = (200, tableauApi(vide: true));
    await lancer(t, s, coffre: coffreOuvert());
    expect(find.textContaining('n’a pas commencé'), findsOneWidget);
    expect(find.textContaining('Pas encore de conseil'), findsOneWidget);
    expect(find.textContaining('Rien d’enregistré'), findsOneWidget);
  });

  testWidgets('panne puis réessayer', (t) async {
    s.coupe = true;
    await lancer(t, s, coffre: coffreOuvert());
    expect(find.textContaining('Vérifiez Internet'), findsOneWidget);
    s.coupe = false;
    await appuyer(t, find.text('Réessayer'));
    expect(find.text('71 mm'), findsOneWidget);
  });

  testWidgets('409 : la position est redemandée', (t) async {
    s.reponses['GET /tableau-de-bord'] = (409, const <String, dynamic>{});
    await lancer(t, s, coffre: coffreOuvert());
    expect(find.byKey(const Key('position')), findsOneWidget);
  });

  testWidgets('401 : la connexion est redemandée avec une explication', (
    t,
  ) async {
    s.reponses['GET /tableau-de-bord'] = (401, const <String, dynamic>{});
    await lancer(t, s, coffre: coffreOuvert());
    expect(find.textContaining('Reconnectez-vous'), findsOneWidget);
  });

  testWidgets('arabe et grands caractères : rien ne déborde', (t) async {
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await lancer(t, s, coffre: coffreOuvert(), langue: 'ar');
    expect(find.textContaining('دجنبر 2026'), findsOneWidget);
    // Années isolées : sinon l'arabe les inverse.
    expect(find.textContaining('\u20661985-1986\u2069'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
