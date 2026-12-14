"""Prédit le SUJET d'une question (quoi planter, eau, pluie…). Rien d'autre : la réponse vient toujours des calculs.

Modèle entraîné par entrainement/intention.py. S'il doute, `classer` ne donne pas de sujet et l'assistant
demande de préciser avec des questions proposées.
"""
import re
import unicodedata
from functools import lru_cache
from pathlib import Path

import joblib
import numpy as np

from app.langue import ecriture, langue_et_marge, normaliser

FICHIER = Path(__file__).parent / "intention.joblib"
SUJETS = ("choix", "date", "eau", "risque", "pluie", "historique", "aide", "hors_sujet")
# Sujets auxquels les données répondent : les seuls que l'on propose en boutons.
REPONDUS = ("choix", "date", "eau", "risque", "pluie", "historique")
LETTRES = str.maketrans({"ة": "ه", "ڭ": "ك", "گ": "ك", "ڤ": "ف"})


def plier(t: str) -> str:
    """Rapproche les façons d'écrire la darija en lettres latines : « shnu », « chno » et « shnou » deviennent « chnu »."""
    for a, b in (("9", "q"), ("g", "q"), ("7", "h"), ("5", "kh"), ("sh", "ch"), ("x", "ch"), ("ou", "u"), ("o", "u")):
        t = t.replace(a, b)
    return re.sub(r"([^\W\d_])\1+", r"\1", t)


def preparer(texte: str, plie: bool) -> str:
    t = unicodedata.normalize("NFKC", texte).translate(LETTRES)
    # Une année (« 2015 ») annonce souvent une question sur le passé, peu importe laquelle.
    t = normaliser(re.sub(r"\b(?:19|20)\d\d\b", " zannee ", t))
    return plier(t) if plie and ecriture(t) == "latin" else t


class ModeleIntention:
    """Un classifieur par alphabet. Marge = écart entre les deux meilleurs sujets (pas une probabilité)."""

    def __init__(self, par_alphabet: dict, plie: bool, seuils: dict):
        self.par_alphabet, self.plie, self.seuils = par_alphabet, plie, seuils

    def classer(self, texte: str) -> tuple[str | None, list[str]]:
        """(sujet ou None si le modèle doute, sujets du plus au moins probable)"""
        t = preparer(texte, self.plie)
        if not t:
            return None, []
        a = ecriture(t)
        traits, modele = self.par_alphabet[a]
        X = traits.transform([t])
        if X.nnz == 0:
            return None, []
        noms, marges = langue_et_marge(modele, X)
        ordre = modele.classes_[np.argsort(-scores(modele, X)[0])].tolist()
        return (str(noms[0]) if marges[0] >= self.seuils[a] else None), ordre


def scores(modele, X):
    return modele.decision_function(X) if hasattr(modele, "decision_function") else modele.predict_log_proba(X)


@lru_cache(maxsize=1)
def _modele() -> ModeleIntention:
    return joblib.load(FICHIER)


def classer(texte: str) -> tuple[str | None, list[str]]:
    return _modele().classer(texte)
