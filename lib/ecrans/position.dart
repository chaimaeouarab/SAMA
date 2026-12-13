import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../api/api.dart';
import '../core/colors.dart';
import '../session/session.dart';
import '../widgets/common.dart';
import '../widgets/sama_logo.dart';
import 'commun.dart';
import 'compte.dart';

/// Ce qui empêche d'avoir la position : une clé de texte, et une action si le téléphone bloque.
enum _Blocage {
  refus('pos_refus'),
  bloque('pos_bloque'),
  eteint('pos_eteint'),
  introuvable('pos_introuvable');

  const _Blocage(this.texte);
  final String texte;
}

/// Juste après l'inscription : expliquer, puis demander la position et charger les données NASA.
class PositionEcran extends ConsumerStatefulWidget {
  const PositionEcran({super.key});

  @override
  ConsumerState<PositionEcran> createState() => _PositionEcranState();
}

class _PositionEcranState extends ConsumerState<PositionEcran> {
  /// Texte de l'étape en cours, ou null quand on attend l'agriculteur.
  String? _etape;
  _Blocage? _blocage;
  Panne? _panne;

  Future<Position> _localiser() async {
    if (!await Geolocator.isLocationServiceEnabled()) throw _Blocage.eteint;
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) {
      p = await Geolocator.requestPermission();
    }
    if (p == LocationPermission.deniedForever) throw _Blocage.bloque;
    if (p == LocationPermission.denied ||
        p == LocationPermission.unableToDetermine) {
      throw _Blocage.refus;
    }
    try {
      return await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          timeLimit: Duration(seconds: 30),
        ),
      );
    } on LocationServiceDisabledException {
      throw _Blocage.eteint;
    } on Object {
      throw _Blocage.introuvable;
    }
  }

  Future<void> _commencer() async {
    setState(() {
      _etape = 'pos_recherche';
      _blocage = null;
      _panne = null;
    });
    final api = ref.read(apiProvider);
    try {
      // Si la réponse d'un premier essai s'est perdue, la parcelle existe déjà : pas de doublon.
      if (!await api.aUneParcelle()) {
        final p = await _localiser();
        if (!mounted) return;
        setState(() => _etape = 'pos_nasa');
        await api.creerParcelle(p.latitude, p.longitude);
      }
      // Le routeur ouvre alors l'application.
      await ref.read(sessionProvider.notifier).marquerParcelle(true);
    } on _Blocage catch (b) {
      if (mounted) setState(() => _blocage = b);
    } on Object catch (e) {
      if (mounted) setState(() => _panne = panneDe(e));
    } finally {
      if (mounted) setState(() => _etape = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = trOf(ref);
    final ouvrir = switch (_blocage) {
      _Blocage.bloque => Geolocator.openAppSettings,
      _Blocage.eteint => Geolocator.openLocationSettings,
      _ => null,
    };
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Align(
                alignment: AlignmentDirectional.centerStart,
                child: SamaLogo(height: 56),
              ),
              const SizedBox(height: 20),
              const Icon(Icons.location_on, size: 72, color: SamaColors.green),
              const SizedBox(height: 12),
              Semantics(
                header: true,
                child: Text(
                  t('pos_titre'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                t('pos_pourquoi'),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
              const SizedBox(height: 12),
              Avis(t('pos_dans_champ'), icone: Icons.agriculture),
              const SizedBox(height: 10),
              Avis(t('pos_prive'), icone: Icons.lock_outline),
              const SizedBox(height: 20),
              if (_blocage != null || _panne != null) ...[
                Avis(
                  t(_blocage?.texte ?? 'err_${_panne!.name}'),
                  icone: Icons.error_outline,
                  alerte: true,
                ),
                const SizedBox(height: 14),
              ],
              if (_etape != null)
                Semantics(
                  liveRegion: true,
                  child: Column(
                    children: [
                      const CircularProgressIndicator(),
                      const SizedBox(height: 12),
                      Text(t(_etape!), textAlign: TextAlign.center),
                    ],
                  ),
                )
              else ...[
                if (ouvrir != null) ...[
                  OutlinedButton.icon(
                    key: const Key('reglages'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(56),
                      shape: const StadiumBorder(),
                    ),
                    onPressed: () => unawaited(ouvrir()),
                    icon: const Icon(Icons.settings),
                    label: Text(
                      t('ouvrir_reglages'),
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                FilledButton.icon(
                  key: const Key('position'),
                  onPressed: _commencer,
                  icon: const Icon(Icons.my_location),
                  label: Text(
                    t(
                      _blocage == null && _panne == null
                          ? 'pos_bouton'
                          : 'retry',
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const BoutonDeconnexion(),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
