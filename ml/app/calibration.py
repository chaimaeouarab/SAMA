"""Corrige la probabilité brute de la simulation FAO avec la régression logistique figée (calibration_figee.json).

Apprise par entrainement/calibrer.py sur les saisons 1994-95 à 2015-16. Aucun gain démontré face à la
simulation brute : voir ml/rapport/. Ne pas réajuster les paramètres après un test.
"""
import json
from pathlib import Path

import numpy as np

PARAMETRES = json.loads((Path(__file__).parent / "calibration_figee.json").read_text(encoding="utf-8"))


def calibrer(p):
    p = np.clip(p, 0.01, 0.99)
    return 1 / (1 + np.exp(-(PARAMETRES["a"] + PARAMETRES["b"] * np.log(p / (1 - p)))))
