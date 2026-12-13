import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/modeles.dart';
import '../session/donnees.dart';
import '../state/settings.dart';
import '../widgets/common.dart';
import 'assistant.dart';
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
        for (final e in echanges(messages)) _EchangeAncien(e.$1, e.$2),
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
  const _EchangeAncien(this.question, this.reponse);
  final MessageVue? question;
  final MessageVue? reponse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final date = (question ?? reponse)!.date;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (date != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                dateLongue(date, ref.watch(langProvider)),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          if (question != null) BulleQuestion(question!.texte),
          if (reponse != null) ...[
            const SizedBox(height: 10),
            ReponseCarte(reponse!),
          ],
        ],
      ),
    );
  }
}
