"""Réponse parlée : une voix Piper par langue, calculée sur ce serveur (aucun texte n'est envoyé ailleurs).

Les voix sont hors de Git, dans le dossier donné par la variable SAMA_VOIX (voir installer_voix.py).
"""
import io
import os
import re
import threading
import wave
from pathlib import Path

# Ce qui s'écrit mais ne se lit pas bien. Darija et arabe : à relire par un locuteur natif (reviewed:false).
PRONONCER = {
    "FRANCAIS": [(r"\b1er\b", "premier"), (r"m³", "mètres cubes"), (r"\bmm\b", "millimètres"), (r"\bha\b", "hectares")],
    "ANGLAIS": [(r"m³", "cubic metres"), (r"\bmm\b", "millimetres"), (r"\bha\b", "hectares")],
    "ARABE": [(r"\bملم\b", "مليمتر")],
    # La fiche de la voix darija demande ces remplacements de lettres.
    "DARIJA": [(r"\bملم\b", "مليمتر"), ("[ڭگ]", "ق"), ("ڤ", "ف")],
}
SILENCE_ENTRE_PHRASES = 0.35
_voix, _verrou = {}, threading.Lock()


class VoixIndisponible(Exception):
    pass


def _milliers(m: re.Match) -> str:
    """En arabe, la voix lit « 2027 » chiffre par chiffre : on écrit les milliers en lettres."""
    milliers, reste = divmod(int(m[0]), 1000)
    mot = {1: "ألف", 2: "ألفين"}.get(milliers) or f"{milliers} {'آلاف' if milliers <= 10 else 'ألف'}"
    return f"{mot} و {reste}" if reste else mot


def pour_l_oreille(texte: str, langue: str) -> str:
    for motif, parle in PRONONCER[langue]:
        texte = re.sub(motif, parle, texte)
    if langue in ("ARABE", "DARIJA"):
        texte = re.sub(r"(?<![\d.,])\d{4,6}(?![\d.,]\d)", _milliers, texte)
    return texte


def _charger(langue: str):
    if langue not in _voix:
        dossier = os.environ.get("SAMA_VOIX")
        if not dossier:
            raise VoixIndisponible("variable SAMA_VOIX non définie")
        fichier = Path(dossier) / f"{langue.lower()}.onnx"
        if not fichier.exists():
            raise VoixIndisponible(f"voix absente : {fichier.name}")
        from piper_tts import PiperVoice  # long à importer : seulement si on parle
        _voix[langue] = PiperVoice.load(fichier)
    return _voix[langue]


def parler(texte: str, langue: str) -> bytes:
    """Renvoie un fichier WAV."""
    from piper_tts import SynthesisConfig
    sortie = io.BytesIO()
    # Une synthèse à la fois : le PC n'a que quelques cœurs, et Piper n'est pas prévu pour des appels simultanés.
    with _verrou:
        voix = _charger(langue)
        with wave.open(sortie, "wb") as w:
            voix.synthesize_wav(pour_l_oreille(texte, langue), w, SynthesisConfig(sentence_silence=SILENCE_ENTRE_PHRASES))
    return sortie.getvalue()
