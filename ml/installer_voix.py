"""Télécharge les 4 voix Piper dans le dossier SAMA_VOIX. Versions figées ; licences dans README.md.

Usage : SAMA_VOIX=D:/SAMA_ia/voix python installer_voix.py
"""
import hashlib
import os
import sys
import urllib.request
from pathlib import Path

PIPER = "https://huggingface.co/rhasspy/piper-voices/resolve/787e2bde51f316fdd6727dbe37b765f37c766413/"
DARIJA = "https://huggingface.co/maromoya/piper-darija/resolve/9fa37c6957d4bb2aee84ef39fe4806dde15f3056/"
VOIX = {
    "darija": DARIJA + "ary_MA-darija_m1-medium-v2.onnx",
    "arabe": PIPER + "ar/ar_JO/clartts/medium/ar_JO-clartts-medium.onnx",
    "francais": PIPER + "fr/fr_FR/siwis/medium/fr_FR-siwis-medium.onnx",
    "anglais": PIPER + "en/en_US/ljspeech/medium/en_US-ljspeech-medium.onnx",
}

if __name__ == "__main__":
    if not os.environ.get("SAMA_VOIX"):
        sys.exit("Définir SAMA_VOIX : le dossier où ranger les voix.")
    dossier = Path(os.environ["SAMA_VOIX"])
    dossier.mkdir(parents=True, exist_ok=True)
    for nom, url in VOIX.items():
        for fin in (".onnx", ".onnx.json"):
            f = dossier / (nom + fin)
            if not f.exists():
                partiel = f.with_suffix(".partiel")
                urllib.request.urlretrieve(url + (".json" if fin.endswith("json") else ""), partiel)
                partiel.rename(f)
            print(f.name, f.stat().st_size, hashlib.sha256(f.read_bytes()).hexdigest()[:16], flush=True)
