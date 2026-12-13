import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/modeles.dart';
import '../core/colors.dart';
import '../state/settings.dart';
import '../widgets/common.dart';
import 'commun.dart';
import 'reponse.dart';

IconData iconeActivite(TypeActivite t) => switch (t) {
  TypeActivite.semis => Icons.grass,
  TypeActivite.irrigation => Icons.water_drop,
  TypeActivite.traitement => Icons.sanitizer,
  TypeActivite.recolte => Icons.agriculture,
};

/// Le backend garde un nombre sans unité : l'application fixe une unité par type.
/// Pas de quantité pour un traitement (litres, kilos ou sachets : à écrire dans la note).
String? uniteActivite(TypeActivite t) => switch (t) {
  TypeActivite.semis => 'u_kg',
  TypeActivite.irrigation => 'u_m3',
  TypeActivite.traitement => null,
  TypeActivite.recolte => 'u_t',
};

class ActiviteLigne extends ConsumerWidget {
  const ActiviteLigne(this.activite, {super.key});
  final Activite activite;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    final l = ref.watch(langProvider);
    final a = activite;
    final unite = uniteActivite(a.type);
    final q = a.quantite;
    final quantite = q == null
        ? ''
        : ' · ${q == q.roundToDouble() ? q.round() : q} ${unite == null ? '' : t(unite)}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      minTileHeight: 56,
      leading: Icon(iconeActivite(a.type), color: SamaColors.green),
      title: Text(
        '${t('ac_${a.type.code}')} · ${nomCulture(ref, a.culture)}',
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '${dateLongue(a.date, l)}$quantite${a.note == null ? '' : '\n${a.note}'}',
        style: const TextStyle(fontSize: 16, color: SamaColors.ink),
      ),
    );
  }
}
