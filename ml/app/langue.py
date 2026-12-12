"""Détecte la langue d'une question en lettres latines : darija, français ou anglais.

Modèle entraîné par entrainement/langue_v2.py et figé par entrainement/figer_langue.py. `detecter` renvoie None
quand il doute, et toujours en lettres arabes : la darija et l'arabe standard n'y sont pas séparés de façon fiable
(rapport/langue_v2.md). Le backend choisit alors à partir de la langue du compte.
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


def unifier_article(t: str) -> str:
    """Retire l'article « ال » et sa forme parlée « ل » : certains écrivent « القمح », d'autres « لقمح ».

    Il faut au moins 3 lettres derrière, pour garder « اللي », « الذي », « لي » et « لا », qui sont de bons indices.
    """
    return " ".join(re.sub(r"^ل(?=...)", "", re.sub(r"^([وفبك]?)ال(?=...)", r"\1", m)) for m in t.split())


class ModeleLangue:
    """Version 2 : un classifieur par alphabet. La marge = écart entre les deux meilleures langues (pas une probabilité)."""

    def __init__(self, par_alphabet: dict, unifier: bool, seuils: dict):
        self.par_alphabet, self.unifier, self.seuils = par_alphabet, unifier, seuils

    def detecter(self, t: str) -> str | None:
        a = ecriture(t)
        if a not in self.par_alphabet:
            return None
        traits, modele = self.par_alphabet[a]
        langues, marges = langue_et_marge(modele, traits.transform([unifier_article(t) if self.unifier else t]))
        return str(langues[0]) if marges[0] >= self.seuils[a] else None


def langue_et_marge(modele, X):
    s = modele.decision_function(X) if hasattr(modele, "decision_function") else modele.predict_log_proba(X)
    if s.ndim == 1:
        s = np.column_stack([-s, s])
    ordre = np.sort(s, axis=1)
    return modele.classes_[s.argmax(1)], ordre[:, -1] - ordre[:, -2]


@lru_cache(maxsize=1)
def _modele() -> ModeleLangue:
    return joblib.load(FICHIER)


def detecter(texte: str) -> str | None:
    t = normaliser(texte)
    return _modele().detecter(t) if t else None
