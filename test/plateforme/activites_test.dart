import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sama/api/modeles.dart';
import 'package:sama/ecrans/activites.dart';

import 'outils.dart';

Map<String, dynamic> _activite(String type, String date) => {
  'id': 1,
  'type': type,
  'cultureCode': 'softwheat',
  'date': date,
  'quantite': null,
  'note': null,
};

Map<String, dynamic> _page(List<dynamic> l, {bool derniere = true}) => {
  'content': l,
  'last': derniere,
};

void main() {
  late FauxServeur s;
  setUp(
    () => s = FauxServeur()
      ..reponses['GET /activites'] = (200, _page(const []))
      ..reponses['POST /activites'] = (201, _activite('SEMIS', '2026-11-20')),
  );

  Future<void> ouvrir(WidgetTester t) async {
    await lancer(t, s, coffre: coffreOuvert());
    await appuyer(t, find.byKey(const Key('onglet/activites')));
  }

  Future<void> choisirBle(WidgetTester t) async {
    await appuyer(t, find.byKey(const Key('culture')));
    await appuyer(t, find.text('Blé tendre'));
  }

  Map<dynamic, dynamic> envoyee() => s.derniereActivite!;

  testWidgets('vide, puis ajout d’un semis', (t) async {
    await ouvrir(t);
    expect(find.textContaining('Rien d’enregistré'), findsOneWidget);
    await appuyer(t, find.byKey(const Key('ajouter')));
    await appuyer(t, find.byKey(const Key('enregistrer')));
    expect(find.text('Choisissez d’abord une culture'), findsOneWidget);
    expect(s.derniereActivite, isNull);

    await choisirBle(t);
    await t.enterText(find.byKey(const Key('quantite')), '120,5');
    s.reponses['GET /activites'] = (
      200,
      _page([_activite('SEMIS', '2026-11-20')]),
    );
    await appuyer(t, find.byKey(const Key('enregistrer')));
    expect(envoyee()['type'], 'SEMIS');
    expect(envoyee()['cultureCode'], 'softwheat');
    expect(envoyee()['quantite'], 120.5);
    expect(envoyee()['date'], dateIso(DateTime.now()));
    expect(find.text('Semis · Blé tendre'), findsOneWidget);
    expect(find.text('Enregistré'), findsOneWidget);
  });

  testWidgets('quantité illisible refusée ; pas de quantité en traitement', (
    t,
  ) async {
    await ouvrir(t);
    await appuyer(t, find.byKey(const Key('ajouter')));
    await choisirBle(t);
    await t.enterText(find.byKey(const Key('quantite')), 'beaucoup');
    await appuyer(t, find.byKey(const Key('enregistrer')));
    expect(find.textContaining('Écrivez un nombre'), findsOneWidget);
    await appuyer(t, find.byKey(const Key('TRAITEMENT')));
    expect(find.byKey(const Key('quantite')), findsNothing);
    await appuyer(t, find.byKey(const Key('enregistrer')));
    expect(envoyee()['quantite'], isNull);
  });

  testWidgets('panne à l’enregistrement : la saisie est gardée', (t) async {
    s.reponses['POST /activites'] = (503, const <String, dynamic>{});
    await ouvrir(t);
    await appuyer(t, find.byKey(const Key('ajouter')));
    await choisirBle(t);
    await appuyer(t, find.byKey(const Key('enregistrer')));
    expect(find.textContaining('n’est pas disponible'), findsOneWidget);
    expect(find.text('Blé tendre'), findsOneWidget);
  });

  testWidgets('rangées par saison, puis page suivante', (t) async {
    s.reponses['GET /activites'] = (
      200,
      _page([
        _activite('SEMIS', '2026-11-20'),
        _activite('RECOLTE', '2026-06-10'),
      ], derniere: false),
    );
    await ouvrir(t);
    expect(find.textContaining('2026-2027'), findsOneWidget);
    expect(find.textContaining('2025-2026'), findsOneWidget);
    s.reponses['GET /activites'] = (
      200,
      _page([_activite('SEMIS', '2025-11-12')]),
    );
    await appuyer(t, find.byKey(const Key('suite')));
    expect(s.derniere!.queryParameters['page'], 1);
    expect(find.textContaining('2025-2026'), findsOneWidget);
    expect(find.text('Semis · Blé tendre'), findsNWidgets(2));
    expect(find.byKey(const Key('suite')), findsNothing);
  });

  test('année agricole : du 1er octobre au 30 septembre', () {
    expect(anneeAgricole(DateTime(2026, 9, 30)), 2025);
    expect(anneeAgricole(DateTime(2026, 10)), 2026);
  });
}
