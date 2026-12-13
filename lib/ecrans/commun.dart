import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../api/api.dart';
import '../core/colors.dart';
import '../core/strings.dart';
import '../session/donnees.dart';
import '../state/results_provider.dart';
import '../widgets/common.dart';

/// Le paquet intl n'a pas les mois utilisés au Maroc (il donne ceux du Moyen-Orient).
const _moisMaroc = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'ماي', 'يونيو', //
  'يوليوز', 'غشت', 'شتنبر', 'أكتوبر', 'نونبر', 'دجنبر',
];

String dateLongue(DateTime d, AppLang l) => l.rtl
    ? '${d.day} ${_moisMaroc[d.month - 1]} ${d.year}'
    : DateFormat('d MMMM y', l.code).format(d);

/// Certains claviers arabes écrivent ٠١٢ : le serveur attend 012.
String chiffresLatins(String s) => s.replaceAllMapped(
  RegExp('[٠-٩]'),
  (m) => '${m[0]!.codeUnitAt(0) - 0x0660}',
);

/// Saison écrite « 2025-2026 » à partir de l'année d'octobre.
/// En arabe, sans ces marques invisibles, elle s'afficherait « 2026-2025 ».
String nomSaison(int annee, AppLang l) {
  final s = '$annee-${annee + 1}';
  return l.rtl ? '\u2066$s\u2069' : s;
}

/// Icône + texte : jamais la couleur seule.
class Avis extends StatelessWidget {
  const Avis(
    this.texte, {
    super.key,
    this.icone = Icons.info_outline,
    this.alerte = false,
  });
  final String texte;
  final IconData icone;
  final bool alerte;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: alerte,
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: alerte ? const Color(0xFFFBEDE4) : SamaColors.greenTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icone, color: alerte ? SamaColors.danger : SamaColors.green),
          const SizedBox(width: 10),
          Expanded(child: Text(texte, style: const TextStyle(fontSize: 16))),
        ],
      ),
    ),
  );
}

class BandeauHorsLigne extends ConsumerWidget {
  const BandeauHorsLigne({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(onlineProvider).value ?? true) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
      child: Avis(
        trOf(ref)('hors_ligne'),
        icone: Icons.cloud_off,
        alerte: true,
      ),
    );
  }
}

/// Une panne expliquée, avec « réessayer ».
class PanneVue extends ConsumerWidget {
  const PanneVue(this.panne, {super.key, required this.reessayer});
  final Panne panne;
  final VoidCallback reessayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    return Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        children: [
          Avis(
            t('err_${panne.name}'),
            icone: Icons.error_outline,
            alerte: true,
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: reessayer,
            icon: const Icon(Icons.refresh),
            label: Text(t('retry')),
          ),
        ],
      ),
    );
  }
}

/// Chargement, panne, puis contenu.
class VueAsync<T> extends ConsumerWidget {
  const VueAsync({
    super.key,
    required this.valeur,
    required this.reessayer,
    required this.contenu,
  });
  final AsyncValue<T> valeur;
  final VoidCallback reessayer;
  final Widget Function(T) contenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) => valeur.when(
    skipLoadingOnReload: true,
    data: contenu,
    error: (e, _) => PanneVue(panneDe(e), reessayer: reessayer),
    loading: () => Semantics(
      label: trOf(ref)('attente'),
      child: const Column(
        children: [Skeleton(height: 140), Skeleton(), Skeleton()],
      ),
    ),
  );
}

class TitrePage extends StatelessWidget {
  const TitrePage(this.texte, {super.key, this.action});
  final String texte;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
    child: SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Semantics(
            header: true,
            child: Text(texte, style: Theme.of(context).textTheme.titleLarge),
          ),
          ?action,
        ],
      ),
    ),
  );
}

/// Page d'une liste reçue par morceaux : vide, « voir plus », panne sur la suite.
class ListeVue<T> extends ConsumerWidget {
  const ListeVue({
    super.key,
    required this.titre,
    required this.valeur,
    required this.reessayer,
    required this.suite,
    required this.vide,
    required this.lignes,
    this.entete,
  });
  final String titre;
  final AsyncValue<Liste<T>> valeur;
  final VoidCallback reessayer;
  final VoidCallback suite;
  final String vide;
  final List<Widget> Function(List<T>) lignes;
  final Widget? entete;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SingleChildScrollView(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TitrePage(titre),
        if (entete != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: entete,
          ),
        VueAsync(
          valeur: valeur,
          reessayer: reessayer,
          contenu: (liste) => Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (liste.elements.isEmpty) Avis(vide),
                ...lignes(liste.elements),
                if (liste.panne != null)
                  PanneVue(liste.panne!, reessayer: suite)
                else if (!liste.complete)
                  OutlinedButton.icon(
                    key: const Key('suite'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: suite,
                    icon: const Icon(Icons.expand_more),
                    label: Text(
                      trOf(ref)('voir_plus'),
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
