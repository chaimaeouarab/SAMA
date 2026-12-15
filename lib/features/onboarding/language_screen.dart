import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/colors.dart';
import '../../core/strings.dart';
import '../../state/settings.dart';
import '../../widgets/motion.dart';
import '../../widgets/sama_logo.dart';

class PremierLancement extends StatefulWidget {
  const PremierLancement({super.key});
  @override
  State<PremierLancement> createState() => _PremierLancementState();
}

class _PremierLancementState extends State<PremierLancement> {
  bool introduction = true;
  @override
  Widget build(BuildContext context) {
    if (!introduction) return const LanguageScreen();
    return Scaffold(
      backgroundColor: SamaColors.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SamaLogo(height: 38),
              const SizedBox(height: 32),
              Text(
                'Du ciel à la terre',
                style: Theme.of(context).textTheme.titleLarge
                    ?.copyWith(fontSize: 44, fontFamily: 'Fraunces'),
              ),
              const Text(
                'من السما للأرض ديالك',
                textDirection: TextDirection.rtl,
                style: TextStyle(fontFamily: 'Tajawal', fontSize: 24),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                key: const Key('commencer'),
                onPressed: () => setState(() => introduction = false),
                icon: const Icon(Icons.north_east),
                label: const Text('Commencer · بدا'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// First launch. Four language cards
/// (each in its own script). Everything is shown in all four languages at once.
class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key});

  static const _badge = {
    AppLang.dar: 'د',
    AppLang.ar: 'ع',
    AppLang.en: 'EN',
    AppLang.fr: 'FR',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Scaffold(
        backgroundColor: SamaColors.bg,
        body: SingleChildScrollView(
          child: Column(
            children: [
              const _Hero(),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const FadeSlideIn(
                      index: 1,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'اختار اللغة ديالك',
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontSize: 30,
                              fontFamily: "Tajawal",
                              fontWeight: FontWeight.w600,
                              color: SamaColors.green,
                            ),
                          ),
                          SizedBox(height: 6),
                          Text(
                            'Choose your language',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: SamaColors.ink,
                            ),
                          ),
                          Text(
                            'Choisissez votre langue',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              color: SamaColors.ink,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    for (var i = 0; i < AppLang.values.length; i++)
                      FadeSlideIn(
                        index: i + 2,
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 14),
                          child: _LangCard(
                            lang: AppLang.values[i],
                            badge: _badge[AppLang.values[i]]!,
                          ),
                        ),
                      ),
                    const SizedBox(height: 6),
                    const FadeSlideIn(index: 7, child: _TrustRow()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero();
  @override
  Widget build(BuildContext context) => const SafeArea(
    bottom: false,
    child: Column(
      children: [
        SizedBox(height: 16),
        SamaLogo(height: 48),
        SizedBox(height: 72),
      ],
    ),
  );
}

class _LangCard extends ConsumerWidget {
  const _LangCard({required this.lang, required this.badge});
  final AppLang lang;
  final String badge;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Semantics(
      button: true,
      label: lang.label,
      child: Material(
        color: const Color(0xED081E13),
        elevation: 3,
        shadowColor: const Color(0x330C5A3B),
        borderRadius: BorderRadius.circular(26),
        child: InkWell(
          borderRadius: BorderRadius.circular(26),
          onTap: () => ref.read(settingsProvider.notifier).setLang(lang),
          child: Container(
            constraints: const BoxConstraints(minHeight: 68),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: SamaColors.line, width: 1),
            ),
            child: Row(
              textDirection: lang.rtl ? TextDirection.rtl : TextDirection.ltr,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [SamaColors.green2, SamaColors.greenTint],
                    ),
                  ),
                  child: Text(
                    badge,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 19,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lang.label,
                        textDirection: lang.rtl
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w600,
                          color: SamaColors.green,
                        ),
                      ),
                      Text(
                        tr('lang_sub_${lang.code}', AppLang.en),
                        style: const TextStyle(
                          fontSize: 16,
                          color: SamaColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TrustRow extends StatelessWidget {
  const _TrustRow();

  @override
  Widget build(BuildContext context) {
    Widget chip(IconData i, String t) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: SamaColors.greenTint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(i, size: 16, color: SamaColors.green),
          const SizedBox(width: 6),
          Text(
            t,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: SamaColors.green,
            ),
          ),
        ],
      ),
    );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        chip(Icons.satellite_alt, 'NASA POWER'),
        chip(Icons.science_outlined, 'FAO-56'),
      ],
    );
  }
}
