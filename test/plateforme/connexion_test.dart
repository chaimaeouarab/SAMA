import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sama/ecrans/commun.dart';

import 'outils.dart';

final _valider = find.byKey(const Key('valider'));

Future<void> _remplir(WidgetTester t, {String? nom}) async {
  if (nom != null) await t.enterText(find.byKey(const Key('nom')), nom);
  await t.enterText(find.byKey(const Key('telephone')), '06 00-00 00 00');
  await t.enterText(find.byKey(const Key('motDePasse')), 'secret1');
  await appuyer(t, _valider);
}

void main() {
  testWidgets('langue, puis connexion et accès à l’inscription', (t) async {
    await lancer(t, FauxServeur(), langue: null);
    await appuyer(t, find.byKey(const Key('commencer')));
    expect(find.text('Choisissez votre langue'), findsOneWidget);
    await appuyer(t, find.text('Français'));
    expect(find.byKey(const Key('nom')), findsNothing);
    await appuyer(t, find.byKey(const Key('changer')));
    expect(find.text('Créer un compte'), findsWidgets);
  });

  testWidgets('les champs faux sont expliqués, rien n’est envoyé', (t) async {
    final s = FauxServeur();
    await lancer(t, s);
    await appuyer(t, find.byKey(const Key('changer')));
    await appuyer(t, _valider);
    expect(find.text('Écrivez votre nom'), findsOneWidget);
    expect(find.textContaining('Ce numéro n’est pas valide'), findsOneWidget);
    expect(find.textContaining('Mot de passe trop court'), findsOneWidget);
    expect(s.appels, isEmpty);
  });

  testWidgets('inscription réussie : numéro nettoyé, page quittée', (t) async {
    final s = FauxServeur()
      ..reponses['POST /auth/inscription'] = (201, compteApi);
    final coffre = CoffreMemoire();
    await lancer(t, s, coffre: coffre);
    await appuyer(t, find.byKey(const Key('changer')));
    await _remplir(t, nom: 'Test');
    expect(s.appels.first, 'POST /auth/inscription');
    expect(_valider, findsNothing);
    expect(coffre.valeur, isNotNull);
  });

  testWidgets('numéro déjà utilisé, puis mauvais mot de passe', (t) async {
    final s = FauxServeur()
      ..reponses['POST /auth/inscription'] = (409, const <String, dynamic>{})
      ..reponses['POST /auth/connexion'] = (401, const <String, dynamic>{});
    await lancer(t, s);
    await appuyer(t, find.byKey(const Key('changer')));
    await _remplir(t, nom: 'Test');
    expect(find.textContaining('a déjà un compte'), findsOneWidget);
    await appuyer(t, find.byKey(const Key('changer')));
    expect(find.byKey(const Key('nom')), findsNothing);
    await _remplir(t);
    expect(find.textContaining('mot de passe incorrect'), findsOneWidget);
    expect((s.derniere!.data as Map)['telephone'], '0600000000');
  });

  testWidgets('sans réseau : message clair et formulaire gardé', (t) async {
    await lancer(t, FauxServeur()..coupe = true);
    await appuyer(t, find.byKey(const Key('changer')));
    await _remplir(t, nom: 'Test');
    expect(find.textContaining('Vérifiez Internet'), findsOneWidget);
    expect(find.text('Test'), findsOneWidget);
  });

  testWidgets('darija : de droite à gauche', (t) async {
    await lancer(t, FauxServeur(), langue: 'dar');
    await appuyer(t, find.byKey(const Key('changer')));
    expect(find.text('دير حساب جديد'), findsWidgets);
    expect(Directionality.of(t.element(_valider)), TextDirection.rtl);
  });

  testWidgets('déconnexion : le jeton est effacé', (t) async {
    final coffre = coffreOuvert();
    await lancer(t, FauxServeur(), coffre: coffre);
    await appuyer(t, find.byKey(const Key('onglet/compte')));
    await appuyer(t, find.byKey(const Key('deconnexion')));
    await appuyer(t, find.widgetWithText(TextButton, 'Se déconnecter'));
    expect(coffre.valeur, isNull);
    expect(_valider, findsOneWidget);
  });

  testWidgets('hors ligne : le bandeau s’affiche', (t) async {
    await lancer(t, FauxServeur(), coffre: coffreOuvert(), enLigne: false);
    expect(find.textContaining('Pas d’Internet'), findsOneWidget);
  });

  test('chiffres arabes acceptés', () {
    expect(chiffresLatins('٠٦١٢'), '0612');
  });
}
