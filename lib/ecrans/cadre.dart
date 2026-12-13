import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/colors.dart';
import '../widgets/common.dart';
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
            color: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            alignment: AlignmentDirectional.centerStart,
            child: const SamaLogo(height: 38),
          ),
          const BandeauHorsLigne(),
          Expanded(child: child),
        ],
      ),
    ),
    bottomNavigationBar: Material(
      color: Colors.white,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 74,
          child: Row(
            children: [
              for (final o in onglets)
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
      child: Column(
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
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: actif ? FontWeight.w800 : FontWeight.w600,
              color: actif ? SamaColors.green : SamaColors.ink,
            ),
          ),
        ],
      ),
    ),
  );
}
