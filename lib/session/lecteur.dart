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

  @override
  Future<void> jouer(
    Uint8List son, {
    required double volume,
    required double vitesse,
  }) async {
    await _lecteur.setVolume(volume);
    await _lecteur.setSpeed(vitesse);
    // Adresse « data: » : aucune voix n'est écrite dans les fichiers du téléphone.
    await _lecteur.setAudioSource(
      AudioSource.uri(Uri.dataFromBytes(son, mimeType: _type(son))),
    );
    await _lecteur.play();
    await _lecteur.stop();
  }

  /// Le service IA envoie du WAV (« RIFF ») ou du MP3.
  static String _type(Uint8List s) =>
      s.length > 4 && s[0] == 0x52 && s[1] == 0x49 ? 'audio/wav' : 'audio/mpeg';

  @override
  Future<void> arreter() => _lecteur.stop();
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
  const Lecture({this.chemin, this.charge = false, this.panne = false});
  final String? chemin;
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
