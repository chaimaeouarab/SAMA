import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../api/api.dart';
import '../api/modeles.dart';
import '../state/settings.dart';

/// Où le téléphone garde le jeton : stockage chiffré, jamais les préférences en clair.
abstract class Coffre {
  Future<String?> lire();
  Future<void> ecrire(String valeur);
  Future<void> effacer();
}

class CoffreChiffre implements Coffre {
  static const _cle = 'compte';
  static const _s = FlutterSecureStorage();
  @override
  Future<String?> lire() => _s.read(key: _cle);
  @override
  Future<void> ecrire(String valeur) => _s.write(key: _cle, value: valeur);
  @override
  Future<void> effacer() => _s.delete(key: _cle);
}

final coffreProvider = Provider<Coffre>((ref) => CoffreChiffre());

/// Vrai quand le serveur a refusé un ancien jeton : l'écran de connexion l'explique.
class SessionExpiree extends Notifier<bool> {
  @override
  bool build() => false;
  void mettre(bool v) => state = v;
}

final sessionExpireeProvider = NotifierProvider<SessionExpiree, bool>(
  SessionExpiree.new,
);

/// Le compte connecté, ou null. Reste disponible hors ligne.
class SessionNotifier extends AsyncNotifier<Compte?> {
  Coffre get _coffre => ref.read(coffreProvider);

  @override
  Future<Compte?> build() async {
    try {
      final v = await _coffre.lire();
      return v == null ? null : Compte.depuisTelephone(jsonDecode(v) as Json);
    } on Object {
      // Coffre illisible (téléphone restauré, par exemple) : on redemande la connexion.
      return null;
    }
  }

  Future<void> _ouvrir(Compte c) async {
    await _coffre.ecrire(jsonEncode(c.versTelephone()));
    ref.read(sessionExpireeProvider.notifier).mettre(false);
    state = AsyncData(c);
  }

  Future<void> inscrire(
    String nom,
    String telephone,
    String motDePasse,
  ) async => _ouvrir(
    await ref
        .read(apiProvider)
        .inscrire(
          nom: nom,
          telephone: telephone,
          motDePasse: motDePasse,
          langue: ref.read(langProvider),
        ),
  );

  Future<void> connecter(String telephone, String motDePasse) async =>
      _ouvrir(await ref.read(apiProvider).connecter(telephone, motDePasse));

  Future<void> marquerParcelle(bool v) async {
    final c = state.value;
    if (c != null && c.aUneParcelle != v) await _ouvrir(c.avecParcelle(v));
  }

  Future<void> fermer() async {
    state = const AsyncData(null);
    await _coffre.effacer();
  }

  Future<void> expirer() async {
    if (state.value == null) return;
    ref.read(sessionExpireeProvider.notifier).mettre(true);
    await fermer();
  }
}

final sessionProvider = AsyncNotifierProvider<SessionNotifier, Compte?>(
  SessionNotifier.new,
);

/// À observer par toute donnée personnelle : elle est oubliée quand le compte change.
final jetonProvider = Provider<String?>(
  (ref) => ref.watch(sessionProvider).value?.jeton,
);
