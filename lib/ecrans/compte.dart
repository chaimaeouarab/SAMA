import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/colors.dart';
import '../session/session.dart';
import '../state/settings.dart';
import '../widgets/common.dart';
import '../widgets/language_sheet.dart';
import 'commun.dart';

class CompteEcran extends ConsumerWidget {
  const CompteEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    final compte = ref.watch(sessionProvider).value;
    final reglages = ref.watch(settingsProvider);
    final n = ref.read(settingsProvider.notifier);
    final petit = Theme.of(context).textTheme.bodySmall;
    return SingleChildScrollView(
      child: Column(
        children: [
          TitrePage(t('n_reglages')),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            child: Column(
              children: [
                if (compte != null)
                  SamaCard(
                    color: SamaColors.greenTint,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.person),
                      title: Text(
                        compte.nom,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              color: const Color(0xffffdb92),
                              fontStyle: ref.watch(langProvider).rtl
                                  ? FontStyle.normal
                                  : FontStyle.italic,
                            ),
                      ),
                      subtitle: Text(
                        compte.telephone,
                        textDirection: TextDirection.ltr,
                        textAlign: ref.watch(langProvider).rtl
                            ? TextAlign.right
                            : TextAlign.left,
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                SamaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        minTileHeight: 56,
                        leading: const Icon(Icons.translate),
                        title: Text(t('language')),
                        subtitle: Text(ref.watch(langProvider).label),
                        trailing: const Icon(Icons.expand_more),
                        onTap: () => showLanguageSheet(context, ref),
                      ),
                      Text(t('re_langue_note'), style: petit),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                SamaCard(
                  child: Column(
                    children: [
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.volume_up),
                        title: Text(t('volume')),
                        trailing: Text(
                          '${(reglages.volume * 100).round()} %',
                          textDirection: TextDirection.ltr,
                        ),
                      ),
                      SizedBox(
                        height: 56,
                        child: Slider(
                          value: reglages.volume,
                          onChanged: n.setVolume,
                          semanticFormatterCallback: (v) =>
                              '${t('volume')} ${(v * 100).round()} %',
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.speed),
                        title: Text(t('speed')),
                        trailing: Text(
                          '${reglages.speed.toStringAsFixed(1)} ×',
                          textDirection: TextDirection.ltr,
                        ),
                      ),
                      SizedBox(
                        height: 56,
                        child: Slider(
                          value: reglages.speed,
                          min: 0.7,
                          max: 1.3,
                          divisions: 6,
                          label: reglages.speed.toStringAsFixed(1),
                          onChanged: n.setSpeed,
                          semanticFormatterCallback: (v) =>
                              '${t('speed')} ${v.toStringAsFixed(1)}',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Avis(t('re_apropos')),
                const SizedBox(height: 8),
                Text(t('source_court'), style: petit),
                Text(t('tb_source'), style: petit),
                const SizedBox(height: 20),
                const BoutonDeconnexion(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class BoutonDeconnexion extends ConsumerWidget {
  const BoutonDeconnexion({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = trOf(ref);
    final grand = TextButton.styleFrom(minimumSize: const Size(56, 56));
    Future<void> demander() async {
      final oui = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(t('deconnexion_q')),
          actions: [
            TextButton(
              style: grand,
              onPressed: () => Navigator.pop(c, false),
              child: Text(t('cancel')),
            ),
            TextButton(
              style: grand,
              onPressed: () => Navigator.pop(c, true),
              child: Text(t('deconnexion')),
            ),
          ],
        ),
      );
      if (oui ?? false) await ref.read(sessionProvider.notifier).fermer();
    }

    return OutlinedButton.icon(
      key: const Key('deconnexion'),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(56),
        shape: const StadiumBorder(),
      ),
      onPressed: demander,
      icon: const Icon(Icons.logout),
      label: Text(t('deconnexion'), style: const TextStyle(fontSize: 16)),
    );
  }
}
