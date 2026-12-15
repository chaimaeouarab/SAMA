import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api.dart';
import '../api/modeles.dart';
import '../core/colors.dart';
import '../core/strings.dart';
import '../session/donnees.dart';
import '../state/settings.dart';
import '../widgets/common.dart';
import '../widgets/scene.dart';
import 'activite_ligne.dart';
import 'commun.dart';
import 'reponse.dart';

/// Année d'octobre de l'année agricole (1er octobre → 30 septembre) : une récolte de juin
/// appartient à la même saison que son semis de novembre.
int anneeAgricole(DateTime d) => d.month >= 10 ? d.year : d.year - 1;

/// Semis, irrigation, traitement, récolte, rangés par saison.
class ActivitesEcran extends ConsumerWidget {
  const ActivitesEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    return ListeVue(
      titre: t('ac_titre'),
      valeur: ref.watch(activitesProvider),
      reessayer: () => ref.invalidate(activitesProvider),
      suite: ref.read(activitesProvider.notifier).suite,
      vide: t('ac_vide'),
      entete: FilledButton.icon(
        key: const Key('ajouter'),
        onPressed: () => Navigator.of(context, rootNavigator: true).push(
          MaterialPageRoute<void>(builder: (_) => const AjoutActiviteEcran()),
        ),
        icon: const Icon(Icons.add),
        label: Text(t('ac_ajouter')),
      ),
      lignes: _lignes,
    );
  }

  List<Widget> _lignes(List<Activite> liste) {
    final saisons = <int, List<Activite>>{};
    for (final a in liste) {
      saisons.putIfAbsent(anneeAgricole(a.date), () => []).add(a);
    }
    return [
      for (final MapEntry(key: annee, value: activites) in saisons.entries)
        _Saison(annee, activites),
    ];
  }
}

class _Saison extends ConsumerWidget {
  const _Saison(this.annee, this.activites);
  final int annee;
  final List<Activite> activites;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        child: Semantics(
          header: true,
          child: Text(
            trf('ac_saison', ref.watch(langProvider), [
              nomSaison(annee, ref.watch(langProvider)),
            ]),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      SamaCard(
        child: DecoratedBox(
          decoration: const BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: SamaColors.greenTint, width: 4),
            ),
          ),
          child: Column(
            children: [for (final a in activites) ActiviteLigne(a)],
          ),
        ),
      ),
      const SizedBox(height: 12),
    ],
  );
}

class AjoutActiviteEcran extends ConsumerStatefulWidget {
  const AjoutActiviteEcran({super.key});

  @override
  ConsumerState<AjoutActiviteEcran> createState() => _AjoutActiviteEcranState();
}

class _AjoutActiviteEcranState extends ConsumerState<AjoutActiviteEcran> {
  final _quantite = TextEditingController();
  final _note = TextEditingController();
  TypeActivite _type = TypeActivite.semis;
  String? _culture;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  bool _enCours = false;

  /// Clé du message d'erreur affiché au-dessus du bouton.
  String? _erreur;

  @override
  void dispose() {
    _quantite.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _enregistrer() async {
    final brut = chiffresLatins(_quantite.text).trim().replaceAll(',', '.');
    final avecQuantite = uniteActivite(_type) != null && brut.isNotEmpty;
    final quantite = avecQuantite ? double.tryParse(brut) : null;
    final erreur = _culture == null
        ? 'ac_manque_culture'
        : avecQuantite &&
              (quantite == null || !quantite.isFinite || quantite < 0)
        ? 'ac_quantite_faux'
        : null;
    setState(() => _erreur = erreur);
    if (erreur != null || _enCours) return;
    final note = _note.text.trim();
    setState(() => _enCours = true);
    try {
      await ref
          .read(apiProvider)
          .ajouterActivite(
            Activite(
              type: _type,
              culture: _culture!,
              date: _date,
              quantite: quantite,
              note: note.isEmpty ? null : note,
            ),
          );
      ref
        ..invalidate(activitesProvider)
        ..invalidate(tableauProvider);
      if (!mounted) return;
      final texte = tr('ac_ok', ref.read(langProvider));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.check_circle, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Text(texte, style: const TextStyle(fontSize: 16)),
              ),
            ],
          ),
        ),
      );
      Navigator.of(context).pop();
    } on Object catch (e) {
      if (mounted) setState(() => _erreur = 'err_${panneDe(e).name}');
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  Future<void> _choisirDate() async {
    final jour = DateUtils.dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(jour.year - 5),
      lastDate: jour,
    );
    if (d != null && mounted) setState(() => _date = d);
  }

  Future<void> _choisirCulture() async {
    final cultures = (await ref.read(culturesProvider.future)).values;
    if (!mounted) return;
    final langue = ref.read(langProvider).code;
    final code = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: ListView(
          children: [
            for (final x in cultures)
              ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.eco_outlined),
                title: Text(x.name(langue)),
                onTap: () => Navigator.pop(c, x.id),
              ),
          ],
        ),
      ),
    );
    if (code != null && mounted) {
      setState(() {
        _culture = code;
        _erreur = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = trOf(ref);
    final l = ref.watch(langProvider);
    // Charge la liste avant l'ouverture de la feuille.
    ref.watch(culturesProvider);
    final unite = uniteActivite(_type);
    Widget titre(String cle) => Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(t(cle), style: Theme.of(context).textTheme.titleMedium),
    );
    Widget choix(String cle, IconData icone, String texte, VoidCallback f) =>
        OutlinedButton.icon(
          key: Key(cle),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(56),
            alignment: AlignmentDirectional.centerStart,
            backgroundColor: const Color(0xED081E13),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
          onPressed: f,
          icon: Icon(icone),
          label: Text(texte, style: const TextStyle(fontSize: 17)),
        );
    InputDecoration champ(String texte) => InputDecoration(
      labelText: texte,
      labelStyle: const TextStyle(fontSize: 16),
      counterText: '',
      filled: true,
      fillColor: const Color(0xED081E13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );

    return Scaffold(
      backgroundColor: SamaColors.bg,
      appBar: AppBar(title: Text(t('ac_ajouter'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              titre('ac_quoi'),
              LayoutBuilder(
                builder: (context, box) {
                  final deux =
                      box.maxWidth >= 280 &&
                      MediaQuery.textScalerOf(context).scale(16) < 24;
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      for (final x in TypeActivite.values)
                        SizedBox(
                          width: deux ? (box.maxWidth - 10) / 2 : box.maxWidth,
                          child: Semantics(
                            selected: x == _type,
                            child: OutlinedButton(
                              key: Key(x.code),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.all(8),
                                backgroundColor: x == _type
                                    ? SamaColors.greenTint
                                    : const Color(0xED081E13),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                                side: BorderSide(
                                  color: x == _type
                                      ? SamaColors.ink
                                      : SamaColors.line,
                                ),
                              ),
                              onPressed: () => setState(() => _type = x),
                              child: Column(
                                children: [
                                  Stack(
                                    alignment: AlignmentDirectional.topEnd,
                                    children: [
                                      Center(
                                        child: Illustration(
                                          imageActivite(x),
                                          taille: 76,
                                        ),
                                      ),
                                      if (x == _type)
                                        const Icon(Icons.check_circle),
                                    ],
                                  ),
                                  Text(
                                    t('ac_${x.code}'),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              titre('ac_culture'),
              choix(
                'culture',
                Icons.eco_outlined,
                _culture == null ? t('ac_choisir') : nomCulture(ref, _culture!),
                _choisirCulture,
              ),
              titre('ac_quand'),
              choix(
                'date',
                Icons.calendar_month,
                dateLongue(_date, l),
                _choisirDate,
              ),
              const SizedBox(height: 20),
              if (unite != null) ...[
                TextField(
                  key: const Key('quantite'),
                  controller: _quantite,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: champ(trf('ac_quantite', l, [t(unite)])),
                ),
                const SizedBox(height: 14),
              ],
              TextField(
                key: const Key('note'),
                controller: _note,
                maxLength: 500,
                minLines: 1,
                maxLines: 4,
                decoration: champ(t('ac_note')),
              ),
              const SizedBox(height: 20),
              if (_erreur != null) ...[
                Avis(t(_erreur!), icone: Icons.error_outline, alerte: true),
                const SizedBox(height: 14),
              ],
              FilledButton.icon(
                key: const Key('enregistrer'),
                onPressed: _enCours ? null : _enregistrer,
                icon: const Icon(Icons.check),
                label: Text(t(_enCours ? 'attente' : 'ac_enregistrer')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
