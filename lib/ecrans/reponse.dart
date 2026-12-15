import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/modeles.dart';
import '../core/colors.dart';
import '../core/strings.dart';
import '../data/crops_catalog.dart';
import '../session/lecteur.dart';
import '../state/settings.dart';
import '../widgets/common.dart';
import '../widgets/scene.dart';
import 'commun.dart';

/// Noms des cultures dans les 4 langues, rangés par code (les mêmes codes que le backend).
final culturesProvider = FutureProvider<Map<String, Crop>>((ref) async {
  final j = jsonDecode(await rootBundle.loadString('assets/data/crops.json'));
  return {
    for (final c in (j as List).map((e) => Crop.fromJson(e as Json))) c.id: c,
  };
});

String nomCulture(WidgetRef ref, String code) =>
    ref
        .watch(culturesProvider)
        .value?[code]
        ?.name(ref.watch(langProvider).code) ??
    code;

/// Le conseil chiffré, toujours avec son étiquette « provisoire ».
class ConseilCarte extends ConsumerWidget {
  const ConseilCarte(this.conseil, {super.key});
  final Conseil conseil;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    final l = ref.watch(langProvider);
    final c = conseil;
    Widget ligne(IconData icone, Color couleur, String titre, String valeur) =>
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icone, color: couleur),
              const SizedBox(width: 10),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$titre : ',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      TextSpan(text: valeur),
                    ],
                  ),
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
        );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SamaColors.greenTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Illustration(switch (c.culture) {
                'softwheat' || 'durumwheat' => 'wheat',
                'barley' => 'barley',
                'olive' => 'olive-tree',
                _ => 'seedling',
              }),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  c.culture == null
                      ? t('co_titre')
                      : nomCulture(ref, c.culture!),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          if (c.saisonSuivante) ...[
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.event_busy, color: SamaColors.ink),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    t('co_saison_suivante'),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ],
            ),
          ],
          if (c.dateSemis != null)
            ligne(
              Icons.calendar_month,
              SamaColors.green,
              t('co_semis'),
              trf('co_vers', l, [dateLongue(c.dateSemis!, l)]),
            ),
          if (c.besoinEau != null)
            ligne(
              Icons.water_drop,
              SamaColors.water,
              t('co_eau'),
              trf('co_eau_val', l, [c.besoinEau!.round()]),
            ),
          if (c.confiance != null)
            ligne(
              Icons.history,
              SamaColors.green,
              t('co_saisons'),
              trf('co_saisons_val', l, [(c.confiance! * 10).round()]),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.science_outlined,
                size: 18,
                color: SamaColors.ink,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  t('provisoire'),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Texte de la réponse (toujours affiché), voix, puis conseil.
class ReponseCarte extends ConsumerWidget {
  const ReponseCarte(this.message, {super.key});
  final MessageVue message;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AppLang langue = message.langue ?? ref.watch(langProvider);
    return SamaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // La réponse suit la langue de la question, pas celle de l'application.
          Directionality(
            textDirection: langue.rtl ? TextDirection.rtl : TextDirection.ltr,
            child: SelectableText(
              message.texte,
              style: const TextStyle(
                fontSize: 18,
                height: 1.75,
                fontWeight: FontWeight.w400,
              ),
            ),
          ),
          const SizedBox(height: 12),
          BoutonVoix(message.audioUrl),
          const SizedBox(height: 12),
          Text(
            trOf(ref)('source_court'),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (message.conseil != null) ...[
            const SizedBox(height: 12),
            ConseilCarte(message.conseil!),
          ],
        ],
      ),
    );
  }
}

class BoutonVoix extends ConsumerWidget {
  const BoutonVoix(this.chemin, {super.key});
  final String? chemin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    final c = chemin;
    if (c == null) return Avis(t('sans_audio'), icone: Icons.volume_off);
    final l = ref.watch(lecteurProvider);
    final h = ref.watch(hautParleurProvider);
    final ici = l.chemin == c && !l.panne;
    final n = ref.read(lecteurProvider.notifier);
    return Column(
      children: [
        if (l.chemin == c && l.panne) ...[
          Avis(t('audio_panne'), icone: Icons.volume_off, alerte: true),
          const SizedBox(height: 10),
        ],
        if (ici && !l.charge && h is HautParleurReel) ...[
          StreamBuilder<Duration>(
            stream: h.positions,
            builder: (context, snap) {
              final total = h.duree?.inMilliseconds ?? 0;
              final position = snap.data?.inMilliseconds ?? 0;
              return total == 0
                  ? const SizedBox.shrink()
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        for (var i = 0; i < 36; i++)
                          Flexible(
                            child: Container(
                              width: 3,
                              height: 5 + (i * 13 % 23).toDouble(),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(2),
                                color: i * total < position * 36
                                    ? SamaColors.green
                                    : SamaColors.line,
                              ),
                            ),
                          ),
                      ],
                    );
            },
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: n.basculer,

            icon: Icon(l.pause ? Icons.play_arrow : Icons.pause),
            label: Text(t(l.pause ? 'ecouter' : 'pause_audio')),
          ),
          const SizedBox(height: 8),
        ],
        FilledButton.icon(
          key: Key('voix$c'),
          onPressed: () => ici ? n.arreter() : n.lire(c),
          icon: ici && l.charge
              ? const SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    color: Color(0xED081E13),
                  ),
                )
              : Icon(ici ? Icons.stop : Icons.volume_up),
          label: Text(t(ici ? 'arreter' : 'ecouter')),
        ),
      ],
    );
  }
}
