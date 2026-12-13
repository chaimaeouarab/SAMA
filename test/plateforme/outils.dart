import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:sama/api/api.dart';
import 'package:sama/data/crops_catalog.dart';
import 'package:sama/ecrans/reponse.dart';
import 'package:sama/main.dart';
import 'package:sama/session/session.dart';
import 'package:sama/state/results_provider.dart';
import 'package:sama/state/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Backend SIMULÉ : ces tests ne prouvent pas que le vrai serveur répond ainsi.
/// Réponses par « MÉTHODE chemin » ; à défaut, [statut] et [corps].
class FauxServeur implements HttpClientAdapter {
  int statut = 200;
  Object corps = const <String, dynamic>{};
  final reponses = <String, (int, Object)>{};
  final appels = <String>[];
  bool coupe = false;
  RequestOptions? derniere;
  Map<dynamic, dynamic>? derniereQuestion;
  Map<dynamic, dynamic>? derniereActivite;

  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<Uint8List>? s,
    Future<void>? c,
  ) async {
    derniere = o;
    final cle = '${o.method} ${o.path.replaceFirst('/api/v1', '')}';
    appels.add(cle);
    if (cle == 'POST /activites') derniereActivite = o.data as Map;
    if (cle == 'POST /questions') derniereQuestion = o.data as Map;
    if (coupe) {
      throw DioException.connectionError(requestOptions: o, reason: 'coupé');
    }
    final (code, contenu) = reponses[cle] ?? (statut, corps);
    if (contenu is Uint8List) return ResponseBody.fromBytes(contenu, code);
    return ResponseBody.fromString(
      jsonEncode(contenu),
      code,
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

const compteApi = {
  'jeton': 'jeton-de-test',
  'agriculteur': {
    'id': 1,
    'nom': 'Test',
    'telephone': '0600000000',
    'langue': 'DARIJA',
  },
  'aUneParcelle': false,
};

/// Un compte déjà ouvert, tel que le téléphone le garde.
CoffreMemoire coffreOuvert({bool parcelle = true}) => CoffreMemoire()
  ..valeur = jsonEncode({
    'jeton': 'jeton-de-test',
    'nom': 'Test',
    'telephone': '0600000000',
    'aUneParcelle': parcelle,
  });

/// Le vrai catalogue, lu directement : l'horloge des tests ne sait pas attendre un fichier.
final _cultures = {
  for (final c
      in jsonDecode(File('assets/data/crops.json').readAsStringSync()) as List)
    c['id'] as String: Crop.fromJson(c as Map<String, dynamic>),
};

/// Lance la vraie application avec un serveur simulé, sur un petit téléphone.
Future<ProviderContainer> lancer(
  WidgetTester tester,
  FauxServeur serveur, {
  CoffreMemoire? coffre,
  String? langue = 'fr',
  bool enLigne = true,
  List<dynamic> autres = const [],
}) async {
  await initializeDateFormatting();
  SharedPreferences.setMockInitialValues({
    'lang': ?langue,
    'langMigrated2': true,
  });
  final prefs = await SharedPreferences.getInstance();
  tester.view
    ..physicalSize = const Size(380, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final c = ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      prefsProvider.overrideWithValue(prefs),
      coffreProvider.overrideWithValue(coffre ?? CoffreMemoire()),
      dioProvider.overrideWithValue(
        Dio(BaseOptions(baseUrl: 'http://test'))..httpClientAdapter = serveur,
      ),
      onlineProvider.overrideWith((ref) => Stream.value(enLigne)),
      culturesProvider.overrideWith((ref) async => _cultures),
      ...autres.cast(),
    ],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(container: c, child: const SamaApp()),
  );
  await tester.pumpAndSettle();
  return c;
}

/// Fait défiler jusqu'à l'élément puis appuie.
Future<void> appuyer(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}
