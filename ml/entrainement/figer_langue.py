"""Crée le modèle servi par l'application (app/langue.joblib) à partir de la version 2.

Seule la partie « lettres latines » est gardée. En lettres arabes, la version 2 ne sépare pas assez bien la darija
et l'arabe (rapport/langue_v2.md) : le service ne devine pas et le backend utilise la langue du compte.

Usage : python -m entrainement.figer_langue   (après entrainement.langue_v2)
"""
import hashlib

import joblib

from app import langue
from entrainement.langue_v2 import FICHIER as COMPLET

if __name__ == "__main__":
    m = joblib.load(COMPLET)
    fige = langue.ModeleLangue({"latin": m.par_alphabet["latin"]}, m.unifier, {"latin": m.seuils["latin"]})
    joblib.dump(fige, langue.FICHIER, compress=9)
    octets = langue.FICHIER.read_bytes()
    print(f"{langue.FICHIER.name} : {len(octets) / 1e6:.1f} Mo, sha256 {hashlib.sha256(octets).hexdigest()}")
