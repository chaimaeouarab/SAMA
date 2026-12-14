import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api.dart';
import '../api/modeles.dart';
import 'donnees.dart';
import 'lecteur.dart';
import 'session.dart';

/// Une question, puis sa réponse ou la panne qui l'a empêchée.
class Echange {
  const Echange(
    this.question, {
    this.reponse,
    this.panne,
    this.suggestions = const [],
  });
  final String question;
  final MessageVue? reponse;
  final Panne? panne;

  /// Questions proposées en boutons quand SAMA n'a pas compris ou ne sait pas répondre.
  final List<String> suggestions;

  bool get enCours => reponse == null && panne == null;
}

class Conversation {
  const Conversation({this.id, this.echanges = const []});

  /// Donné par le serveur : c'est lui qui garde le contexte.
  final int? id;
  final List<Echange> echanges;

  bool get enCours => echanges.isNotEmpty && echanges.last.enCours;
}

class ConversationNotifier extends Notifier<Conversation> {
  @override
  Conversation build() {
    ref.watch(jetonProvider);
    return const Conversation();
  }

  Future<void> demander(String texte) async {
    final q = texte.trim();
    if (q.isEmpty || state.enCours) return;
    unawaited(ref.read(lecteurProvider.notifier).arreter());
    // Une question restée sans réponse est remplacée, pas répétée.
    final avant = [
      for (final e in state.echanges)
        if (e.panne == null) e,
    ];
    final id = state.id;
    final jeton = ref.read(jetonProvider);
    // « Nouvelle conversation » ou un autre compte pendant l'attente : la réponse est ignorée.
    final attendu = state = Conversation(
      id: id,
      echanges: [...avant, Echange(q)],
    );
    bool abandonne() =>
        !ref.mounted ||
        ref.read(jetonProvider) != jeton ||
        !identical(state, attendu);
    try {
      final r = await ref.read(apiProvider).demander(q, id);
      if (abandonne()) return;
      state = Conversation(
        id: r.conversation,
        echanges: [
          ...avant,
          Echange(q, reponse: r.reponse, suggestions: r.suggestions),
        ],
      );
      ref
        ..invalidate(tableauProvider)
        ..invalidate(historiqueProvider);
      final audio = r.reponse.audioUrl;
      if (audio != null) {
        unawaited(ref.read(lecteurProvider.notifier).lire(audio));
      }
    } on Object catch (e) {
      if (abandonne()) return;
      final panne = panneDe(e);
      state = Conversation(
        id: id,
        echanges: [
          ...avant,
          Echange(q, panne: panne),
        ],
      );
      // 409 : le serveur n'a pas de parcelle pour ce compte ; le routeur redemande la position.
      if (panne == Panne.conflit) {
        await ref.read(sessionProvider.notifier).marquerParcelle(false);
      }
    }
  }

  void nouvelle() {
    unawaited(ref.read(lecteurProvider.notifier).arreter());
    state = const Conversation();
  }
}

final conversationProvider =
    NotifierProvider<ConversationNotifier, Conversation>(
      ConversationNotifier.new,
    );
