import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sama/session/lecteur.dart';

import 'assistant_test.dart' show FauxHautParleur, reponseApi;
import 'outils.dart';

Map<String, dynamic> _question(int id, int conversation, String texte) => {
  'id': id,
  'conversationId': conversation,
  'auteur': 'AGRICULTEUR',
  'texte': texte,
  'langue': 'FRANCAIS',
  'audioUrl': null,
  'date': '2026-12-12T10:00:00Z',
  'recommandation': null,
};

void main() {
  late FauxServeur s;
  late FauxHautParleur h;
  setUp(() {
    h = FauxHautParleur();
    s = FauxServeur()
      ..reponses['GET /messages/2/audio'] = (200, Uint8List(8))
      ..reponses['GET /historique'] = (
        200,
        {
          'content': [
            reponseApi()['reponse'],
            _question(1, 7, 'Que planter ?'),
          ],
          'last': true,
        },
      );
  });

  Future<void> ouvrir(WidgetTester t) async {
    await lancer(
      t,
      s,
      coffre: coffreOuvert(),
      autres: [hautParleurProvider.overrideWithValue(h)],
    );
    await appuyer(t, find.byKey(const Key('onglet/historique')));
  }

  testWidgets('question au-dessus de sa réponse, voix à la demande', (t) async {
    await ouvrir(t);
    final q = t.getTopLeft(find.text('Que planter ?')).dy;
    final r = t.getTopLeft(find.text('Le blé tendre va bien.')).dy;
    expect(q, lessThan(r));
    expect(find.text('12 décembre 2026'), findsOneWidget);
    expect(h.joues, 0);
    await appuyer(t, find.text('Écouter'));
    expect(h.joues, 1);
  });

  testWidgets('vide', (t) async {
    s.reponses['GET /historique'] = (
      200,
      {'content': const <dynamic>[], 'last': true},
    );
    await ouvrir(t);
    expect(find.textContaining('pas encore posé de question'), findsOneWidget);
  });

  testWidgets('la page suivante échoue : ce qui est reçu reste', (t) async {
    s.reponses['GET /historique'] = (
      200,
      {
        'content': [reponseApi()['reponse'], _question(1, 7, 'Que planter ?')],
        'last': false,
      },
    );
    await ouvrir(t);
    s.coupe = true;
    await appuyer(t, find.byKey(const Key('suite')));
    expect(find.textContaining('Vérifiez Internet'), findsOneWidget);
    expect(find.text('Que planter ?'), findsOneWidget);
  });
}
