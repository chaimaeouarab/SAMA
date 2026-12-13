import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sama/api/api.dart';
import 'package:sama/session/session.dart';
import 'package:sama/state/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Backend SIMULÉ : ces tests ne prouvent pas que le vrai serveur répond ainsi.
class FauxServeur implements HttpClientAdapter {
  int statut = 200;
  Object corps = const <String, dynamic>{};
  bool coupe = false;
  RequestOptions? derniere;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    derniere = o;
    if (coupe) {
      throw DioException.connectionError(requestOptions: o, reason: 'coupé');
    }
    return ResponseBody.fromString(
      jsonEncode(corps),
      statut,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class CoffreMemoire implements Coffre {
  String? valeur;
  @override
  Future<String?> lire() async => valeur;
  @override
  Future<void> ecrire(String v) async => valeur = v;
  @override
  Future<void> effacer() async => valeur = null;
}

const _compte = {
  'jeton': 'jeton-de-test',
  'agriculteur': {
    'id': 1,
    'nom': 'Test',
    'telephone': '0600000000',
    'langue': 'DARIJA',
  },
  'aUneParcelle': false,
};

Matcher _panne(Panne p) =>
    throwsA(isA<ApiErreur>().having((e) => e.panne, 'panne', p));

void main() {
  late FauxServeur serveur;
  late CoffreMemoire coffre;
  late ProviderContainer c;

  setUp(() async {
    SharedPreferences.setMockInitialValues({'lang': 'dar'});
    final prefs = await SharedPreferences.getInstance();
    serveur = FauxServeur();
    coffre = CoffreMemoire();
    c = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        prefsProvider.overrideWithValue(prefs),
        coffreProvider.overrideWithValue(coffre),
        dioProvider.overrideWithValue(
          Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = serveur,
        ),
      ],
    );
    addTearDown(c.dispose);
    await c.read(sessionProvider.future);
  });

  SessionNotifier session() => c.read(sessionProvider.notifier);

  test('inscription : envoie la langue, garde le compte et le jeton', () async {
    serveur
      ..statut = 201
      ..corps = _compte;
    await session().inscrire('Test', '0600000000', 'secret1');
    expect((serveur.derniere!.data as Map)['langue'], 'DARIJA');
    expect(serveur.derniere!.headers.containsKey('Authorization'), isFalse);
    expect(c.read(jetonProvider), 'jeton-de-test');
    expect(coffre.valeur, contains('jeton-de-test'));
    expect(coffre.valeur, isNot(contains('secret1')));
  });

  test('401 à la connexion : identifiants faux, aucun compte ouvert', () async {
    serveur.statut = 401;
    await expectLater(
      session().connecter('0600000000', 'mauvais'),
      _panne(Panne.identifiants),
    );
    expect(c.read(jetonProvider), isNull);
  });

  test('401 avec un jeton : la session est fermée et effacée', () async {
    serveur.corps = _compte;
    await session().connecter('0600000000', 'secret1');
    serveur.statut = 401;
    await expectLater(c.read(apiProvider).tableau(), _panne(Panne.session));
    expect(serveur.derniere!.headers['Authorization'], 'Bearer jeton-de-test');
    await pumpEventQueue();
    expect(c.read(jetonProvider), isNull);
    expect(c.read(sessionExpireeProvider), isTrue);
    expect(coffre.valeur, isNull);
  });

  test('chaque panne est distinguée', () async {
    final api = c.read(apiProvider);
    for (final (statut, panne) in [
      (409, Panne.conflit),
      (400, Panne.invalide),
      (503, Panne.indisponible),
    ]) {
      serveur.statut = statut;
      await expectLater(api.tableau(), _panne(panne));
    }
    serveur.coupe = true;
    await expectLater(api.tableau(), _panne(Panne.reseau));
  });

  test('une réponse sans voix ni conseil reste lisible', () async {
    serveur.corps = {
      'conversationId': 7,
      'reponse': {
        'id': 2,
        'conversationId': 7,
        'auteur': 'IA',
        'texte': 'Bonjour',
        'langue': 'FRANCAIS',
        'audioUrl': null,
        'date': '2026-12-12T10:00:00Z',
        'recommandation': null,
      },
    };
    final r = await c.read(apiProvider).demander('Que planter ?', null);
    expect(r.conversation, 7);
    expect(r.reponse.texte, 'Bonjour');
    expect(r.reponse.audioUrl, isNull);
    expect(r.reponse.conseil, isNull);
  });
}
