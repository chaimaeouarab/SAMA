"""Test final de la détection de langue, sur de vraies questions jamais vues. À lancer UNE SEULE FOIS.

Écrit et commité avant de recevoir les questions. Entrée : un CSV UTF-8 avec les colonnes `texte` et `langue`
(DARIJA, ARABE, FRANCAIS ou ANGLAIS). Le système testé est celui de l'application :
- lettres latines : le modèle figé ; s'il doute, la langue du compte ;
- lettres arabes : la langue du compte si c'est la darija ou l'arabe, sinon la darija (QuestionService.java).

Réussite annoncée d'avance : au moins 90 % de bonnes réponses pour CHAQUE langue en lettres latines, doutes
comptés comme des erreurs. Avec environ 30 questions, l'incertitude est grande : on publie l'intervalle à 95 %.
En lettres arabes rien n'est deviné : on publie seulement ce que donne la règle selon la langue du compte.

Usage : python -m entrainement.tester_langue chemin/questions.csv
"""
import csv
import json
import sys
from pathlib import Path

from app.contrat import Langue
from app.langue import detecter, ecriture, normaliser

RAPPORT = Path(__file__).resolve().parents[1] / "rapport" / "langue_test_final.json"
OBJECTIF = 0.90


def intervalle(k, n, z=1.96):
    """Intervalle de Wilson à 95 %, correct même avec peu de questions."""
    p, d = k / n, 1 + z * z / n
    c, e = p + z * z / (2 * n), z * (p * (1 - p) / n + z * z / (4 * n * n)) ** 0.5
    return [round((c - e) / d, 3), round((c + e) / d, 3)]


def langue_reponse(texte, detectee, compte):
    """Même règle que QuestionService.langueDeReponse."""
    if detectee:
        return detectee
    if any("\u0600" <= c <= "\u06ff" for c in texte) and compte not in ("DARIJA", "ARABE"):
        return "DARIJA"
    return compte


def evaluer(questions):
    latin, arabe, erreurs = {}, {}, []
    for q in questions:
        texte, vraie = q["texte"], Langue(q["langue"].strip()).value
        detectee = detecter(texte)
        if ecriture(normaliser(texte)) == "latin":
            r = latin.setdefault(vraie, {"n": 0, "justes": 0, "doutes": 0})
            r["n"] += 1
            r["justes"] += detectee == vraie
            r["doutes"] += detectee is None
            if detectee != vraie:
                erreurs.append({"texte": texte, "vraie": vraie, "detectee": detectee})
        else:
            r = arabe.setdefault(vraie, {"n": 0, **{f"compte_{x.value}": 0 for x in Langue}})
            r["n"] += 1
            for x in Langue:
                r[f"compte_{x.value}"] += langue_reponse(texte, detectee, x.value) == vraie
    for r in latin.values():
        r["part"] = round(r["justes"] / r["n"], 4)
        r["intervalle_95"] = intervalle(r["justes"], r["n"])
    attendues = {"DARIJA", "FRANCAIS", "ANGLAIS"}
    reussi = attendues <= set(latin) and all(latin[x]["part"] >= OBJECTIF for x in attendues)
    return {"objectif": OBJECTIF, "reussi": reussi, "lettres_latines": latin, "lettres_arabes": arabe, "erreurs": erreurs}


if __name__ == "__main__":
    if RAPPORT.exists():
        sys.exit(f"Test déjà fait ({RAPPORT.name}) : on ne le refait pas.")
    with open(sys.argv[1], encoding="utf-8-sig", newline="") as f:
        res = evaluer(list(csv.DictReader(f)))
    texte = json.dumps(res, ensure_ascii=False, indent=1)
    RAPPORT.write_text(texte, encoding="utf-8")
    print(texte)
