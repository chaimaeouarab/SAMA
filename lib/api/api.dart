import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/strings.dart';
import '../session/session.dart';
import 'modeles.dart';

/// Adresse du backend : `--dart-define=SAMA_API_URL=https://…`.
/// Par défaut, le PC de développement vu depuis l'émulateur Android.
const adresseApi = String.fromEnvironment(
  'SAMA_API_URL',
  defaultValue: 'http://10.0.2.2:8080',
);

/// Ce que l'écran doit expliquer. Les messages du backend sont en français seulement :
/// l'application affiche les siens, dans la langue choisie (clés `err_…`).
enum Panne {
  reseau,
  identifiants,
  session,
  conflit,
  invalide,
  indisponible,
  autre,
}

class ApiErreur implements Exception {
  const ApiErreur(this.panne);
  final Panne panne;
  @override
  String toString() => 'ApiErreur(${panne.name})';
}

Panne panneDe(Object e) => e is ApiErreur ? e.panne : Panne.autre;

class Api {
  Api(this._dio, {required this.jeton, required this.sessionExpiree});

  final Dio _dio;
  final String? Function() jeton;
  final void Function() sessionExpiree;

  static const _v1 = '/api/v1';

  Future<T> _appel<T>(
    String methode,
    String chemin, {
    Object? corps,
    Map<String, dynamic>? parametres,
    ResponseType reponse = ResponseType.json,
    Duration? attente,
  }) async {
    final j = jeton();
    try {
      final r = await _dio.request<T>(
        chemin,
        data: corps,
        queryParameters: parametres,
        options: Options(
          method: methode,
          responseType: reponse,
          receiveTimeout: attente,
          headers: {if (j != null) 'Authorization': 'Bearer $j'},
        ),
      );
      return r.data as T;
    } on DioException catch (e) {
      final panne = _panne(e, avecJeton: j != null);
      if (panne == Panne.session) sessionExpiree();
      throw ApiErreur(panne);
    }
  }

  static Panne _panne(DioException e, {required bool avecJeton}) {
    if (e.type == DioExceptionType.receiveTimeout) return Panne.indisponible;
    final code = e.response?.statusCode;
    return switch (code) {
      null => Panne.reseau,
      401 || 403 => avecJeton ? Panne.session : Panne.identifiants,
      409 => Panne.conflit,
      400 || 422 => Panne.invalide,
      >= 500 => Panne.indisponible,
      _ => Panne.autre,
    };
  }

  Future<Compte> inscrire({
    required String nom,
    required String telephone,
    required String motDePasse,
    required AppLang langue,
  }) async => Compte.depuisApi(
    await _appel<Json>(
      'POST',
      '$_v1/auth/inscription',
      corps: {
        'nom': nom,
        'telephone': telephone,
        'motDePasse': motDePasse,
        'langue': codeLangue(langue),
      },
    ),
  );

  Future<Compte> connecter(String telephone, String motDePasse) async =>
      Compte.depuisApi(
        await _appel<Json>(
          'POST',
          '$_v1/auth/connexion',
          corps: {'telephone': telephone, 'motDePasse': motDePasse},
        ),
      );

  Future<bool> aUneParcelle() async =>
      (await _appel<List<dynamic>>('GET', '$_v1/parcelles')).isNotEmpty;

  /// Charge aussi les données NASA depuis 1984 : le serveur peut attendre NASA 3 minutes.
  Future<void> creerParcelle(double latitude, double longitude) => _appel<Json>(
    'POST',
    '$_v1/parcelles',
    corps: {'latitude': latitude, 'longitude': longitude},
    attente: const Duration(seconds: 190),
  );

  Future<Tableau> tableau() async =>
      Tableau.depuisApi(await _appel<Json>('GET', '$_v1/tableau-de-bord'));

  /// [suggestions] : questions à proposer en boutons quand SAMA doute ; jamais dans l'historique.
  Future<({int conversation, MessageVue reponse, List<String> suggestions})>
  demander(String texte, int? conversation) async {
    final j = await _appel<Json>(
      'POST',
      '$_v1/questions',
      corps: {'texte': texte, 'conversationId': conversation},
      // Le serveur attend le service IA 120 secondes au plus.
      attente: const Duration(seconds: 130),
    );
    return (
      conversation: j['conversationId'] as int,
      reponse: MessageVue.depuisApi(j['reponse'] as Json),
      suggestions: [...?(j['suggestions'] as List?)?.cast<String>()],
    );
  }

  Future<PageDe<MessageVue>> historique(int page) async => PageDe.depuisApi(
    await _appel<Json>(
      'GET',
      '$_v1/historique',
      parametres: {'page': page, 'taille': 20},
    ),
    MessageVue.depuisApi,
  );

  Future<PageDe<Activite>> activites(int page) async => PageDe.depuisApi(
    await _appel<Json>(
      'GET',
      '$_v1/activites',
      parametres: {'page': page, 'taille': 50},
    ),
    Activite.depuisApi,
  );

  Future<void> ajouterActivite(Activite a) =>
      _appel<Json>('POST', '$_v1/activites', corps: a.versApi());

  Future<Uint8List> audio(String chemin) async => Uint8List.fromList(
    await _appel<List<int>>('GET', chemin, reponse: ResponseType.bytes),
  );
}

final dioProvider = Provider<Dio>(
  (ref) => Dio(
    BaseOptions(
      baseUrl: adresseApi,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 60),
    ),
  ),
);

final apiProvider = Provider<Api>(
  (ref) => Api(
    ref.watch(dioProvider),
    jeton: () => ref.read(sessionProvider).value?.jeton,
    sessionExpiree: () => ref.read(sessionProvider.notifier).expirer(),
  ),
);
