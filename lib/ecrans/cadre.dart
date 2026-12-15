import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/colors.dart';
import '../widgets/common.dart';
import '../widgets/language_sheet.dart';
import '../state/settings.dart';
import '../widgets/sama_logo.dart';
import 'commun.dart';

typedef Onglet = ({String chemin, IconData icone, String texte});

/// Logo, état du réseau et menu du bas, communs à tous les écrans connectés.
class Cadre extends ConsumerWidget {
  const Cadre({
    super.key,
    required this.onglets,
    required this.chemin,
    required this.auDepart,
    required this.child,
  });
  final List<Onglet> onglets;
  final String chemin;
  final VoidCallback auDepart;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Flexible(child: SamaLogo(height: 32)),
                Flexible(
                  child: TextButton(
                    onPressed: () => showLanguageSheet(context, ref),
                    child: Text(
                      ref.watch(langProvider).label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                Flexible(
                  child: _Bouton(
                    onglets.last,
                    actif: chemin == onglets.last.chemin,
                    ouvrir: () {
                      if (chemin != onglets.last.chemin) auDepart();
                      context.go(onglets.last.chemin);
                    },
                  ),
                ),
              ],
            ),
          ),
          const BandeauHorsLigne(),
          Expanded(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1440),
                child: child,
              ),
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: Material(
      color: const Color(0xED081E13),
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 52 + MediaQuery.textScalerOf(context).scale(14) * 2,
          child: Row(
            children: [
              for (final o in onglets.take(4))
                Expanded(
                  child: _Bouton(
                    o,
                    actif: chemin == o.chemin,
                    ouvrir: () {
                      if (chemin != o.chemin) auDepart();
                      context.go(o.chemin);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Bouton extends ConsumerWidget {
  const _Bouton(this.onglet, {required this.actif, required this.ouvrir});
  final Onglet onglet;
  final bool actif;
  final VoidCallback ouvrir;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Semantics(
    button: true,
    selected: actif,
    child: InkWell(
      key: Key('onglet${onglet.chemin}'),
      onTap: ouvrir,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56, minWidth: 56),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
              decoration: BoxDecoration(
                color: actif ? SamaColors.greenTint : null,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                onglet.icone,
                color: actif ? SamaColors.green : SamaColors.muted,
              ),
            ),
            Text(
              trOf(ref)(onglet.texte),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                height: 1.25,
                fontSize: 13,
                fontWeight: actif ? FontWeight.w600 : FontWeight.w500,
                color: actif ? SamaColors.green : SamaColors.ink,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
