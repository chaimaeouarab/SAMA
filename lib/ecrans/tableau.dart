import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../api/modeles.dart';
import '../core/colors.dart';
import '../core/strings.dart';
import '../session/donnees.dart';
import '../session/session.dart';
import '../state/settings.dart';
import '../widgets/common.dart';
import '../widgets/scene.dart';
import 'activite_ligne.dart';
import 'commun.dart';
import 'reponse.dart';

/// Accueil : parcelle, saison en cours, climat depuis 1984, activités, derniers conseils.
class TableauEcran extends ConsumerWidget {
  const TableauEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final donnees = ref.watch(tableauProvider);
    final nom = ref.watch(sessionProvider).value?.nom ?? '';
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(tableauProvider);
        try {
          await ref.read(tableauProvider.future);
        } on Object {
          // La panne est affichée par la page.
        }
      },
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 158),
            if (donnees.value case final d?)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: SamaColors.green,
                      size: 20,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        d.parcelle,
                        style: const TextStyle(
                          shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Salutation(nom),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: FilledButton.icon(
                key: const Key('versAssistant'),
                onPressed: () => context.go('/assistant'),
                iconAlignment: IconAlignment.end,
                icon: const DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xff081e13),
                    borderRadius: BorderRadius.all(Radius.circular(11)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(7),
                    child: Icon(Icons.north_east, color: Color(0xffffdb92)),
                  ),
                ),
                label: Text(trOf(ref)('tb_question')),
              ),
            ),
            const SizedBox(height: 14),
            VueAsync(
              valeur: donnees,
              reessayer: () => ref.invalidate(tableauProvider),
              contenu: (t) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18),
                child: _Contenu(t),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Contenu extends ConsumerWidget {
  const _Contenu(this.tableau);
  final Tableau tableau;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    final l = ref.watch(langProvider);
    final d = tableau;
    Widget titre(String cle) => Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Semantics(
        header: true,
        child: Text(t(cle), style: Theme.of(context).textTheme.titleMedium),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Saison(d.enCours),
        if (d.jusquAu != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              trf('tb_jusquau', l, [dateLongue(d.jusquAu!, l)]),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        titre('tb_conseils'),
        if (d.conseils.isEmpty)
          Avis(t('tb_conseils_vide'))
        else
          for (final c in d.conseils.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: ConseilCarte(c),
            ),
        if (d.saisons.isNotEmpty) ...[const SizedBox(height: 12), _Climat(d)],
        titre('ac_titre'),
        if (d.activites.isEmpty)
          Avis(t('ac_vide'))
        else
          SamaCard(
            child: Column(
              children: [for (final a in d.activites.take(3)) ActiviteLigne(a)],
            ),
          ),
        const SizedBox(height: 16),
        Text(t('source_court')),
        Text(t('tb_source'), style: const TextStyle(fontSize: 14)),
      ],
    );
  }
}

class _Saison extends ConsumerWidget {
  const _Saison(this.saison);
  final SaisonEnCours? saison;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    final l = ref.watch(langProvider);
    final s = saison;
    if (s == null) {
      return Avis(t('tb_pas_saison'), icone: Icons.water_drop_outlined);
    }
    final ecart = s.ecart?.round();
    final (icone, texte) = switch (ecart) {
      null => (null, null),
      0 => (Icons.drag_handle, t('tb_pareil')),
      < 0 => (Icons.trending_down, trf('tb_moins', l, [-ecart])),
      _ => (Icons.trending_up, trf('tb_plus', l, [ecart])),
    };
    return SamaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Illustration('rain', taille: 76),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  t('tb_saison'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          Text(
            '${s.pluie.round()} ${t('mm')}',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontSize: 36),
          ),
          Text(trf('tb_normale', l, [s.normale?.round() ?? '—'])),
          if (texte != null)
            Row(
              children: [
                Icon(icone, color: SamaColors.ink),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    texte,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _Climat extends ConsumerWidget {
  const _Climat(this.tableau);
  final Tableau tableau;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(langProvider);
    final s = tableau.saisons;
    final moyenne = tableau.pluieMoyenne;
    final seche = s.reduce((a, b) => b.pluie < a.pluie ? b : a);
    final humide = s.reduce((a, b) => b.pluie > a.pluie ? b : a);
    const petit = TextStyle(fontSize: 14, color: SamaColors.ink);
    return SamaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            trf('tb_climat', l, [s.first.annee]),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          if (moyenne != null)
            Text(
              trf('tb_climat_aide', l, [moyenne.round()]),
              style: const TextStyle(fontSize: 16),
            ),
          const SizedBox(height: 12),
          // Le temps se lit de gauche à droite, comme sur les autres graphiques de l'application.
          // Les phrases sous le graphique disent la même chose à un lecteur d'écran.
          ExcludeSemantics(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                children: [
                  SizedBox(
                    height: 130,
                    width: double.infinity,
                    child: CustomPaint(painter: _Barres(s, moyenne)),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(nomSaison(s.first.annee, l), style: petit),
                        Text(nomSaison(s.last.annee, l), style: petit),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            trf('tb_seche', l, [
              nomSaison(seche.annee, l),
              seche.pluie.round(),
            ]),
          ),
          Text(
            trf('tb_humide', l, [
              nomSaison(humide.annee, l),
              humide.pluie.round(),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Une barre par saison et un trait pour la moyenne.
class _Barres extends CustomPainter {
  _Barres(this.saisons, this.moyenne);
  final List<SaisonPluie> saisons;
  final double? moyenne;

  @override
  void paint(Canvas canvas, Size size) {
    final haut = saisons.map((s) => s.pluie).reduce(math.max);
    if (haut <= 0) return;
    final pas = size.width / saisons.length;
    final eau = Paint()..color = SamaColors.water;
    for (final (i, s) in saisons.indexed) {
      final h = size.height * s.pluie / haut;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(i * pas + pas * 0.15, size.height - h, pas * 0.7, h),
          topLeft: const Radius.circular(3),
          topRight: const Radius.circular(3),
        ),
        eau,
      );
    }
    if (moyenne != null) {
      final y = size.height * (1 - moyenne! / haut);
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = SamaColors.ink
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_Barres o) => o.saisons != saisons || o.moyenne != moyenne;
}
