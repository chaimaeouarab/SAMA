import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../api/modeles.dart';
import '../session/lecteur.dart';
import '../session/donnees.dart';
import '../state/settings.dart';
import '../widgets/common.dart';
import '../widgets/scene.dart';
import 'commun.dart';
import 'reponse.dart';

/// Anciennes questions et réponses, en texte et en voix, de la plus récente à la plus ancienne.
class HistoriqueEcran extends ConsumerWidget {
  const HistoriqueEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    return ListeVue(
      titre: t('hi_titre'),
      valeur: ref.watch(historiqueProvider),
      reessayer: () => ref.invalidate(historiqueProvider),
      suite: ref.read(historiqueProvider.notifier).suite,
      vide: t('hi_vide'),
      lignes: (messages) => [
        if (messages.isEmpty)
          FilledButton(
            onPressed: () => context.go('/assistant'),
            child: Text(t('q_nouvelle')),
          ),
        for (final (i, e) in echanges(messages).indexed)
          _EchangeAncien(e.$1, e.$2, i == 0),
      ],
    );
  }
}

/// Le serveur donne les messages du plus récent au plus ancien : chaque réponse
/// arrive juste avant sa question. On les remet ensemble.
List<(MessageVue?, MessageVue?)> echanges(List<MessageVue> messages) {
  final r = <(MessageVue?, MessageVue?)>[];
  MessageVue? reponse;
  for (final m in messages) {
    if (m.deLIa) {
      if (reponse != null) r.add((null, reponse));
      reponse = m;
    } else if (reponse != null && reponse.conversationId == m.conversationId) {
      r.add((m, reponse));
      reponse = null;
    } else {
      if (reponse != null) r.add((null, reponse));
      reponse = null;
      r.add((m, null));
    }
  }
  if (reponse != null) r.add((null, reponse));
  return r;
}

class _EchangeAncien extends ConsumerWidget {
  const _EchangeAncien(this.question, this.reponse, this.ouvert);
  final bool ouvert;
  final MessageVue? question;
  final MessageVue? reponse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = (question ?? reponse)!.date;
    final t = trOf(ref);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SamaCard(
        padding: const EdgeInsets.all(6),
        child: ExpansionTile(
          initiallyExpanded: ouvert,
          onExpansionChanged: (visible) {
            if (!visible &&
                reponse?.audioUrl != null &&
                ref.read(lecteurProvider).chemin == reponse?.audioUrl) {
              ref.read(lecteurProvider.notifier).arreter();
            }
          },
          leading: const Illustration('ai-sprout', taille: 44),
          title: Text(
            question?.texte ?? t('hi_titre'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: date == null
              ? null
              : Text(dateLongue(date, ref.watch(langProvider))),
          children: [
            if (reponse != null) ReponseCarte(reponse!),
            TextButton.icon(
              onPressed: () {
                ref.read(lecteurProvider.notifier).arreter();
                context.go('/assistant');
              },
              icon: const Icon(Icons.add_comment_outlined),
              label: Text(t('q_nouvelle')),
            ),
          ],
        ),
      ),
    );
  }
}
