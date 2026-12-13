import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api.dart';
import '../api/modeles.dart';
import 'session.dart';

/// Gardé en mémoire jusqu'à une question, une activité ou un rafraîchissement à la main.
final tableauProvider = FutureProvider<Tableau>((ref) async {
  ref.watch(jetonProvider);
  try {
    return await ref.read(apiProvider).tableau();
  } on ApiErreur catch (e) {
    // 409 : le serveur n'a pas de parcelle ; le routeur redemande la position.
    if (e.panne == Panne.conflit) {
      unawaited(ref.read(sessionProvider.notifier).marquerParcelle(false));
    }
    rethrow;
  }
});

/// Une liste reçue page par page.
class Liste<T> {
  const Liste(this.elements, {required this.complete, this.panne});
  final List<T> elements;
  final bool complete;

  /// La page suivante a échoué : les éléments déjà reçus restent affichés.
  final Panne? panne;
}

abstract class ListeNotifier<T> extends AsyncNotifier<Liste<T>> {
  Future<PageDe<T>> charger(Api api, int page);

  int _page = 0;
  bool _enCours = false;

  @override
  Future<Liste<T>> build() async {
    ref.watch(jetonProvider);
    _page = 0;
    _enCours = false;
    final p = await charger(ref.read(apiProvider), 0);
    return Liste(p.elements, complete: p.derniere);
  }

  Future<void> suite() async {
    final avant = state.value;
    if (avant == null || avant.complete || _enCours) return;
    _enCours = true;
    Liste<T> apres;
    try {
      final p = await charger(ref.read(apiProvider), _page + 1);
      apres = Liste([...avant.elements, ...p.elements], complete: p.derniere);
    } on Object catch (e) {
      apres = Liste(avant.elements, complete: false, panne: panneDe(e));
    }
    // La liste a été rechargée ou le compte a changé pendant l'attente.
    if (!ref.mounted || !identical(state.value, avant)) return;
    if (apres.panne == null) _page++;
    _enCours = false;
    state = AsyncData(apres);
  }
}

class ActivitesNotifier extends ListeNotifier<Activite> {
  @override
  Future<PageDe<Activite>> charger(Api api, int page) => api.activites(page);
}

class HistoriqueNotifier extends ListeNotifier<MessageVue> {
  @override
  Future<PageDe<MessageVue>> charger(Api api, int page) => api.historique(page);
}

final activitesProvider =
    AsyncNotifierProvider<ActivitesNotifier, Liste<Activite>>(
      ActivitesNotifier.new,
    );

final historiqueProvider =
    AsyncNotifierProvider<HistoriqueNotifier, Liste<MessageVue>>(
      HistoriqueNotifier.new,
    );
