import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/colors.dart';
import 'widgets/scene.dart';
import 'ecrans/activites.dart';
import 'ecrans/assistant.dart';
import 'ecrans/cadre.dart';
import 'ecrans/compte.dart';
import 'ecrans/connexion.dart';
import 'ecrans/historique.dart';
import 'ecrans/position.dart';
import 'ecrans/tableau.dart';
import 'features/onboarding/language_screen.dart';
import 'session/lecteur.dart';
import 'session/session.dart';
import 'state/settings.dart';

/// Le premier onglet est la page d'accueil.
final List<(Onglet, Widget)> _onglets = [
  (
    (chemin: '/accueil', icone: Icons.home, texte: 'n_accueil'),
    const TableauEcran(),
  ),
  (
    (chemin: '/assistant', icone: Icons.forum, texte: 'n_assistant'),
    const AssistantEcran(),
  ),
  (
    (chemin: '/activites', icone: Icons.grass, texte: 'n_activites'),
    const ActivitesEcran(),
  ),
  (
    (chemin: '/historique', icone: Icons.history, texte: 'n_historique'),
    const HistoriqueEcran(),
  ),
  (
    (chemin: '/compte', icone: Icons.person, texte: 'n_reglages'),
    const CompteEcran(),
  ),
];

/// Pages d'entrée : chacune est obligatoire avant la suivante.
const _langue = '/langue';
const _chargement = '/chargement';
const _connexion = '/connexion';
const _position = '/position';

final routeurProvider = Provider<GoRouter>((ref) {
  final rafraichir = ValueNotifier<int>(0);
  ref.listen(
    settingsProvider.select((s) => s.lang),
    (_, _) => rafraichir.value++,
  );
  ref.listen(sessionProvider, (_, _) => rafraichir.value++);
  ref.onDispose(rafraichir.dispose);

  /// L'étape d'entrée qui manque encore, ou null.
  String? etape() {
    if (ref.read(settingsProvider).lang == null) return _langue;
    final session = ref.read(sessionProvider);
    if (session.isLoading) return _chargement;
    final compte = session.value;
    if (compte == null) return _connexion;
    return compte.aUneParcelle ? null : _position;
  }

  return GoRouter(
    initialLocation: _chargement,
    refreshListenable: rafraichir,
    redirect: (context, state) {
      final manque = etape();
      final ici = state.matchedLocation;
      if (manque != null) return ici == manque ? null : manque;
      final surOnglet = _onglets.any((o) => o.$1.chemin == ici);
      return surOnglet ? null : _onglets.first.$1.chemin;
    },
    routes: [
      GoRoute(path: _langue, builder: (_, _) => const PremierLancement()),
      GoRoute(
        path: _chargement,
        builder: (_, _) => const Center(child: CircularProgressIndicator()),
      ),
      GoRoute(
        path: _connexion,
        builder: (_, _) => const Canopy('dew', child: ConnexionEcran()),
      ),
      GoRoute(path: _position, builder: (_, _) => const PositionEcran()),
      ShellRoute(
        builder: (_, state, child) {
          final cadre = Cadre(
            onglets: [for (final o in _onglets) o.$1],
            chemin: state.uri.path,
            // La voix d'une page ne continue pas sur la suivante.
            auDepart: () => ref.read(lecteurProvider.notifier).arreter(),
            child: child,
          );
          if (state.uri.path == '/accueil') return Canopy('hero', child: cadre);
          return DecoratedBox(
            decoration: const BoxDecoration(
              color: SamaColors.bg,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff0b2115), SamaColors.bg, Color(0xff071c14)],
              ),
            ),
            child: cadre,
          );
        },
        routes: [
          for (final (o, ecran) in _onglets)
            GoRoute(path: o.chemin, builder: (_, _) => ecran),
        ],
      ),
    ],
  );
});
