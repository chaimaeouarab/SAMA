"""Détecte la langue d'une question : darija (lettres arabes ou latines), arabe, français ou anglais.

Le modèle est entraîné par entrainement/langue.py. Quand il doute, `detecter` renvoie None : le backend
utilise alors la langue préférée du compte.
"""
import re
import unicodedata
from functools import lru_cache
from pathlib import Path

import joblib
import numpy as np

FICHIER = Path(__file__).parent / "langue.joblib"
LETTRES_ARABES = str.maketrans({"أ": "ا", "إ": "ا", "آ": "ا", "ٱ": "ا", "ى": "ي", "ـ": None})


def normaliser(texte: str) -> str:
    """Minuscules, sans ponctuation, accents ni voyelles arabes : les habitudes d'écriture d'un corpus
    ne doivent pas servir à deviner la langue, et beaucoup de gens écrivent sans accents."""
    t = unicodedata.normalize("NFKC", texte).lower().translate(LETTRES_ARABES)
    t = "".join(c for c in unicodedata.normalize("NFD", t) if not unicodedata.combining(c))
    # Les chiffres restent dans les mots (« l9am7 ») ; un nombre seul ne dit rien de la langue.
    return " ".join(m for m in re.findall(r"[^\W_]+", t) if not m.isdigit())


def ecriture(t: str) -> str:
    lettres = [c for c in t if c.isalpha()]
    return "arabe" if 2 * sum("\u0600" <= c <= "\u06ff" for c in lettres) > len(lettres) else "latin"


class ParAlphabet:
    """Un modèle pour les lettres arabes (darija ou arabe) et un pour les lettres latines (darija, français, anglais)."""

    def __init__(self, creer):
        self.creer = creer

    def fit(self, textes, y):
        y, e = np.asarray(y), np.array([ecriture(t) for t in textes])
        self.classes_ = np.unique(y)
        self.modeles = {}
        for nom in ("arabe", "latin"):
            i = np.flatnonzero(e == nom)
            self.modeles[nom] = self.creer().fit([textes[j] for j in i], y[i])
        self.creer = None  # inutile après l'entraînement, et impossible à enregistrer
        return self

    def _par_groupe(self, textes, res, f):
        e = np.array([ecriture(t) for t in textes])
        for nom, m in self.modeles.items():
            i = np.flatnonzero(e == nom)
            if len(i):
                f(res, i, m, [textes[j] for j in i])
        return res

    def predict(self, textes):
        def remplir(res, i, m, t):
            res[i] = m.predict(t)
        return self._par_groupe(textes, np.empty(len(textes), dtype=self.classes_.dtype), remplir)

    def predict_proba(self, textes):
        def remplir(res, i, m, t):
            res[np.ix_(i, np.searchsorted(self.classes_, m.classes_))] = m.predict_proba(t)
        return self._par_groupe(textes, np.zeros((len(textes), len(self.classes_))), remplir)


@lru_cache(maxsize=1)
def _modele():
    return joblib.load(FICHIER)


def detecter(texte: str) -> str | None:
    t = normaliser(texte)
    if not t:
        return None
    m = _modele()
    p = m["modele"].predict_proba([t])[0]
    return str(m["modele"].classes_[p.argmax()]) if p.max() >= m["seuil"] else None
