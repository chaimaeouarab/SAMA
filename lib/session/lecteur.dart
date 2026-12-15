import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';

import '../api/api.dart';
import '../state/settings.dart';
import 'session.dart';

/// Joue un son entier. Séparé pour pouvoir tester sans haut-parleur.
abstract class HautParleur {
  /// Se termine à la fin du son ou après [arreter].
  Future<void> jouer(
    Uint8List son, {
    required double volume,
    required double vitesse,
  });
  Future<void> arreter();
  Future<void> fermer();
}

class HautParleurReel implements HautParleur {
  final _lecteur = AudioPlayer();
  Stream<Duration> get positions => _lecteur.positionStream;
  Duration? get duree => _lecteur.duration;
  int _generation = 0;
  bool _suspendu = false;
  Future<void> pause() {
    _suspendu = true;
    return _lecteur.pause();
  }

  Future<void> reprendre() async {
    _suspendu = false;
    await _lecteur.play();
    if (_lecteur.processingState == ProcessingState.completed) {
      await _lecteur.stop();
    }
  }

  @override
  Future<void> jouer(
    Uint8List son, {
    required double volume,
    required double vitesse,
  }) async {
    final generation = ++_generation;
    _suspendu = false;
    await _lecteur.setVolume(volume);
    await _lecteur.setSpeed(vitesse);
    if (generation != _generation) return;
    // Adresse « data: » : aucune voix n'est écrite dans les fichiers du téléphone.
    await _lecteur.setAudioSource(
      AudioSource.uri(Uri.dataFromBytes(son, mimeType: _type(son))),
    );
    if (generation == _generation && !_suspendu) await reprendre();
  }

  /// Le service IA envoie du WAV (« RIFF ») ou du MP3.
  static String _type(Uint8List s) =>
      s.length > 4 && s[0] == 0x52 && s[1] == 0x49 ? 'audio/wav' : 'audio/mpeg';

  @override
  Future<void> arreter() {
    _generation++;
    return _lecteur.stop();
  }

  @override
  Future<void> fermer() => _lecteur.dispose();
}

final hautParleurProvider = Provider<HautParleur>((ref) {
  final h = HautParleurReel();
  ref.onDispose(h.fermer);
  return h;
});

/// [chemin] : la réponse concernée. Une seule voix à la fois.
class Lecture {
  const Lecture({
    this.chemin,
    this.pause = false,
    this.charge = false,
    this.panne = false,
  });
  final String? chemin;
  final bool pause;
  final bool charge;
  final bool panne;
}

class LecteurNotifier extends Notifier<Lecture> {
  int _tour = 0;

  @override
  Lecture build() {
    // Un autre compte n'entend jamais la suite de la réponse précédente.
    ref.watch(jetonProvider);
    final h = ref.watch(hautParleurProvider);
    ref.onDispose(() {
      _tour++;
      h.arreter();
    });
    return const Lecture();
  }

  Future<void> basculer() async {
    final h = ref.read(hautParleurProvider);
    final chemin = state.chemin;
    if (h is! HautParleurReel ||
        chemin == null ||
        state.charge ||
        state.panne) {
      return;
    }
    final tour = ++_tour;
    final reprendre = state.pause;
    state = Lecture(chemin: chemin, pause: !reprendre);
    try {
      if (reprendre) {
        await h.reprendre();
        if (tour == _tour) state = const Lecture();
      } else {
        await h.pause();
      }
    } on Object {
      if (tour == _tour) state = Lecture(chemin: chemin, panne: true);
    }
  }

  Future<void> lire(String chemin) async {
    await arreter();
    final tour = _tour;
    state = Lecture(chemin: chemin, charge: true);
    try {
      final son = await ref.read(apiProvider).audio(chemin);
      if (tour != _tour) return;
      state = Lecture(chemin: chemin);
      final r = ref.read(settingsProvider);
      await ref
          .read(hautParleurProvider)
          .jouer(son, volume: r.volume, vitesse: r.speed);
      if (tour == _tour) state = const Lecture();
    } on Object {
      if (tour == _tour) state = Lecture(chemin: chemin, panne: true);
    }
  }

  Future<void> arreter() async {
    _tour++;
    if (state.chemin == null) return;
    state = const Lecture();
    await ref.read(hautParleurProvider).arreter();
  }
}

final lecteurProvider = NotifierProvider<LecteurNotifier, Lecture>(
  LecteurNotifier.new,
);
