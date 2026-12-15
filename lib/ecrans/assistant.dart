import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/colors.dart';
import '../core/strings.dart';
import '../session/conversation.dart';
import '../session/lecteur.dart';
import '../widgets/common.dart';
import '../widgets/scene.dart';
import 'commun.dart';
import 'reponse.dart';

/// Question écrite, réponse en texte et en voix.
class AssistantEcran extends ConsumerStatefulWidget {
  const AssistantEcran({super.key});

  @override
  ConsumerState<AssistantEcran> createState() => _AssistantEcranState();
}

class _AssistantEcranState extends ConsumerState<AssistantEcran> {
  final _champ = TextEditingController();
  final _derniere = GlobalKey();

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  void _envoyer([String? texte]) {
    final q = texte ?? _champ.text;
    if (q.trim().isEmpty || ref.read(conversationProvider).enCours) return;
    _champ.clear();
    FocusScope.of(context).unfocus();
    ref.read(conversationProvider.notifier).demander(q);
  }

  /// Montre le début du dernier échange : la réponse se lit depuis sa première ligne.
  void _montrerDerniere() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final c = _derniere.currentContext;
    if (c != null && c.mounted) {
      Scrollable.ensureVisible(
        c,
        duration: MediaQuery.disableAnimationsOf(c)
            ? Duration.zero
            : const Duration(milliseconds: 250),
      );
    }
  });

  @override
  Widget build(BuildContext context) {
    final t = trOf(ref);
    final conv = ref.watch(conversationProvider);
    ref.listen(conversationProvider, (_, _) => _montrerDerniere());
    return Column(
      children: [
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: TitrePage(
              t('n_assistant'),
              action: conv.echanges.isEmpty
                  ? null
                  : TextButton.icon(
                      key: const Key('nouvelle'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(56, 56),
                      ),
                      onPressed: ref
                          .read(conversationProvider.notifier)
                          .nouvelle,
                      icon: const Icon(Icons.add_comment_outlined),
                      label: Text(t('q_nouvelle')),
                    ),
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 900),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (conv.echanges.isEmpty) ...[
                      const SizedBox(height: 34),
                      Text(
                        t('q_bienvenue'),
                        style: Theme.of(context).textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 14),
                      for (final cle in const [
                        'q_ex1',
                        'q_ex2',
                        'q_ex3',
                        'q_ex4',
                      ])
                        _BoutonQuestion(
                          t(cle),
                          key: Key(cle),
                          poser: _envoyer,
                          image: const {
                            'q_ex1': 'seedling',
                            'q_ex2': 'calendar',
                            'q_ex3': 'water-drop',
                            'q_ex4': 'warning',
                          }[cle],
                        ),
                    ],
                    for (final (i, e) in conv.echanges.indexed)
                      _EchangeVue(
                        e,
                        key: i == conv.echanges.length - 1
                            ? _derniere
                            : ValueKey(i),
                        reessayer: () => _envoyer(e.question),
                      ),
                    // Sous la dernière réponse seulement : plus haut, ces questions n'ont plus de sens.
                    if (conv.echanges.isNotEmpty)
                      for (final (i, s)
                          in conv.echanges.last.suggestions.indexed)
                        _BoutonQuestion(
                          s,
                          key: Key('suggestion$i'),
                          langue: conv.echanges.last.reponse?.langue,
                          poser: _envoyer,
                        ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: const _StopVoix(),
          ),
        ),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900),
            child: _barre(t, conv.enCours),
          ),
        ),
      ],
    );
  }

  Widget _barre(String Function(String) t, bool enCours) => Container(
    color: const Color(0xED081E13),
    padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            key: const Key('question'),
            controller: _champ,
            maxLength: 1000,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.send,
            onSubmitted: (_) => _envoyer(),
            decoration: InputDecoration(
              hintText: t('q_champ'),
              counterText: '',
              filled: true,
              fillColor: SamaColors.bg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(28),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              minimumSize: const Size(56, 56),
              padding: const EdgeInsets.symmetric(horizontal: 12),
            ),
            key: const Key('envoyer'),
            label: Text(t('q_envoyer')),
            onPressed: enCours ? null : _envoyer,
            icon: const Icon(Icons.send),
          ),
        ),
      ],
    ),
  );
}

/// Une question toute prête : la toucher l'envoie.
class _BoutonQuestion extends StatelessWidget {
  const _BoutonQuestion(
    this.texte, {
    super.key,
    this.langue,
    this.image,
    required this.poser,
  });
  final String texte;

  /// Langue du texte, si ce n'est pas celle de l'application.
  final AppLang? langue;
  final String? image;
  final void Function(String) poser;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Directionality(
      textDirection: langue == null
          ? Directionality.of(context)
          : langue!.rtl
          ? TextDirection.rtl
          : TextDirection.ltr,
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(56),
          alignment: AlignmentDirectional.centerStart,
          backgroundColor: const Color(0xED081E13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        onPressed: () => poser(texte),
        icon: image == null
            ? const Icon(Icons.help_outline)
            : Illustration(image!, taille: 56),
        label: Text(texte, style: const TextStyle(fontSize: 16)),
      ),
    ),
  );
}

/// La voix démarre seule : ce bouton reste visible même quand la réponse défile.
class _StopVoix extends ConsumerWidget {
  const _StopVoix();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ref.watch(lecteurProvider);
    if (l.chemin == null || l.panne) return const SizedBox.shrink();
    return Container(
      color: const Color(0xED081E13),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: FilledButton.icon(
        key: const Key('stop'),
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(60)),
        onPressed: ref.read(lecteurProvider.notifier).arreter,
        icon: const Icon(Icons.stop_circle, size: 30),
        label: Text(trOf(ref)('arreter'), style: const TextStyle(fontSize: 18)),
      ),
    );
  }
}

class _EchangeVue extends ConsumerWidget {
  const _EchangeVue(this.echange, {super.key, required this.reessayer});
  final Echange echange;
  final VoidCallback reessayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BulleQuestion(echange.question),
        const SizedBox(height: 10),
        if (echange.reponse != null)
          ReponseCarte(echange.reponse!)
        else if (echange.panne != null)
          PanneVue(echange.panne!, reessayer: reessayer)
        else
          Semantics(
            liveRegion: true,
            child: Column(
              children: [
                const SizedBox(height: 8),
                const CircularProgressIndicator(),
                const SizedBox(height: 10),
                Text(trOf(ref)('q_calcul'), textAlign: TextAlign.center),
              ],
            ),
          ),
      ],
    ),
  );
}

class BulleQuestion extends StatelessWidget {
  const BulleQuestion(this.texte, {super.key});
  final String texte;

  @override
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.centerEnd,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: SamaColors.greenTint,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(
        texte,
        style: const TextStyle(
          color: SamaColors.ink,
          fontWeight: FontWeight.w500,
          fontSize: 17,
          height: 1.65,
        ),
      ),
    ),
  );
}
