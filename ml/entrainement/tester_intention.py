"""Test final du classifieur de sujet, sur des questions SYNTHÉTIQUES jamais vues. À lancer UNE SEULE FOIS, modèle figé.

Écrit et commité avant d'ouvrir les questions. Entrée : CSV UTF-8, colonnes `texte`, `langue`, `ecriture`, `sujet`.
Les questions sont écrites par une IA indépendante (autre conversation, sans accès au projet), pas par des agriculteurs.

Réussite annoncée d'avance : au moins 85 % de bons sujets, au plus 5 % d'erreurs données avec assurance, et plus de
bons sujets que les mots-clés. Une demande de précision n'est ni un bon sujet ni une erreur. Chaque question compte pour 1.

Usage : python -m entrainement.tester_intention chemin/questions.csv
"""
import csv
import hashlib
import json
import sys
from collections import Counter, defaultdict
from pathlib import Path

from app.intention import FICHIER, classer
from entrainement.mots_cles import comprendre as mots_cles
from entrainement.tester_langue import intervalle

RAPPORT = Path(__file__).resolve().parents[1] / "rapport" / "intention_test_final.json"
JUSTES_MIN, ERREURS_MAX = 0.85, 0.05
SUJETS = {"QUOI_PLANTER": "choix", "QUAND_SEMER": "date", "EAU": "eau", "RISQUE": "risque", "PLUIE": "pluie",
          "HISTORIQUE": "historique", "HORS_SUJET": "hors_sujet", "AIDE": "aide"}


def compter(vrais, predits):
    n = len(vrais)
    justes, doutes = sum(v == p for v, p in zip(vrais, predits)), sum(p is None for p in predits)
    return {"n": n, "justes": justes, "precisions": doutes, "erreurs": n - justes - doutes,
            "part_justes": round(justes / n, 3), "part_erreurs": round((n - justes - doutes) / n, 3),
            "justes_intervalle_95": intervalle(justes, n)}


def evaluer(questions):
    vrais = [SUJETS[q["sujet"].strip()] for q in questions]
    methodes = {"mots-clés": [mots_cles(q["texte"]).sujet for q in questions],
                "modèle": [classer(q["texte"])[0] for q in questions]}
    coupes = defaultdict(list)
    for i, q in enumerate(questions):
        for c in ("Ensemble", f"{q['langue'].strip()} ({q['ecriture'].strip()})", f"Sujet : {vrais[i]}"):
            coupes[c].append(i)
    tableau = {c: {m: compter([vrais[i] for i in idx], [p[i] for i in idx]) for m, p in methodes.items()}
               for c, idx in coupes.items()}
    e = tableau["Ensemble"]
    return {"origine": "questions synthétiques, écrites par une IA indépendante ; aucune ne vient d'un agriculteur",
            "objectif": {"justes_min": JUSTES_MIN, "erreurs_max": ERREURS_MAX},
            "reussi": e["modèle"]["justes"] >= JUSTES_MIN * len(vrais) and e["modèle"]["erreurs"] <= ERREURS_MAX * len(vrais)
            and e["modèle"]["justes"] > e["mots-clés"]["justes"],
            "tableau": tableau,
            "confusions": {f"{v} -> {p}": n for (v, p), n in Counter(zip(vrais, methodes["modèle"])).items() if v != p},
            "rates": [{"texte": q["texte"], "sujet": v, "predit": p}
                      for q, v, p in zip(questions, vrais, methodes["modèle"]) if v != p]}


if __name__ == "__main__":
    if RAPPORT.exists():
        sys.exit(f"Test final déjà lancé : {RAPPORT.name} existe. Il ne se relance pas.")
    with open(sys.argv[1], encoding="utf-8-sig", newline="") as f:
        r = evaluer(list(csv.DictReader(f)))
    r["modele_sha256"] = hashlib.sha256(FICHIER.read_bytes()).hexdigest()
    RAPPORT.write_text(json.dumps(r, ensure_ascii=False, indent=1), encoding="utf-8")
    print(json.dumps({k: r[k] for k in ("reussi", "tableau", "confusions")}, ensure_ascii=False, indent=1))
