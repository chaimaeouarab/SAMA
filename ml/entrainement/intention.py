"""Entraîne le classifieur de sujet, le compare aux mots-clés sur la validation et enregistre le candidat.

Protocole :
1. Entraînement et validation n'ont aucune phrase en commun ; leurs tournures sont différentes (phrases/*.txt).
2. Critère de choix : moyenne des bonnes réponses par groupe (sujet, langue, alphabet, origine), chaque groupe
   pesant autant. La validation sert à choisir le modèle et le seuil : son score est donc optimiste.
3. Seuil de doute par alphabet : le plus de bonnes réponses possible avec au plus 5 % d'erreurs données avec assurance.
4. Le test final (entrainement/tester_intention.py) n'est ni lu ni demandé ici.

Usage : python -m entrainement.intention
"""
import json
from collections import defaultdict
from pathlib import Path

import joblib
import numpy as np

from app.intention import FICHIER, SUJETS, ModeleIntention, preparer
from app.langue import langue_et_marge
from entrainement import corpus_intention as corpus
from entrainement.langue_v2 import MODELES, TRAITS
from entrainement.mots_cles import comprendre as mots_cles

RAPPORT = Path(__file__).resolve().parents[1] / "rapport" / "intention_validation.json"
ERREURS_MAX = 0.05
ORIGINES = {"ia-courante": "IA, tournures courantes", "ia": "IA, tournures détournées", "doda": "vraies personnes (DODa)"}
# L'ancienne méthode ne connaît ni l'historique, ni l'aide, ni le hors sujet : on compare aussi sans eux, pour être juste.
CONNUS_MOTS_CLES = ("choix", "date", "eau", "risque", "pluie")
ALPHABETS = ("latin", "arabe")


def groupe(p):
    return f"{p.sujet} / {p.langue} {p.alphabet} / {p.origine}"


def poids_groupes(phrases):
    """Chaque groupe pèse autant, quel que soit son nombre de phrases."""
    _, i, n = np.unique([groupe(p) for p in phrases], return_inverse=True, return_counts=True)
    return 1 / n[i] / len(n)


def choisir_seuil(marges, justes, poids, erreurs_max=ERREURS_MAX):
    """Plus petite marge avec au plus `erreurs_max` (du total) d'erreurs données avec assurance."""
    ordre = np.argsort(-marges)
    erreurs = np.cumsum((poids * ~justes)[ordre]) / poids.sum()
    ok = np.flatnonzero(erreurs <= erreurs_max)
    return float(marges[ordre[ok[-1]]]) if len(ok) else float("inf")


def compter(phrases, predits):
    """Bonnes réponses, demandes de précision et erreurs données avec assurance (groupes à poids égal)."""
    p = poids_groupes(phrases)
    p = p / p.sum()
    doute = np.array([x is None for x in predits])
    juste = np.array([x == q.sujet for q, x in zip(phrases, predits)])
    return {"n": len(phrases), "justes": float(p[juste].sum()), "precisions": float(p[doute].sum()),
            "erreurs": float(p[~juste & ~doute].sum())}


def comparer(phrases, methodes):
    """{coupe: {méthode: comptes}} pour l'ensemble, par origine, par langue et par sujet."""
    coupes = defaultdict(list)
    for i, q in enumerate(phrases):
        for c in ("Ensemble", f"Origine : {ORIGINES[q.origine]}", f"{q.langue} ({q.alphabet})", f"Sujet : {q.sujet}"):
            coupes[c].append(i)
        if q.sujet in CONNUS_MOTS_CLES:
            coupes["Les 5 sujets connus des mots-clés"].append(i)
    return {c: {m: compter([phrases[i] for i in idx], [pred[i] for i in idx]) for m, pred in methodes.items()}
            for c, idx in coupes.items()}


def main():
    train, val = corpus.entrainement(), corpus.validation()
    vus = {preparer(p.texte, True) for p in train}
    communes = [p for p in val if preparer(p.texte, True) in vus]
    val = [p for p in val if preparer(p.texte, True) not in vus]
    print(f"{len(train)} phrases d'entraînement, {len(val)} de validation ({len(communes)} écartées car déjà vues)")

    essais = {}
    for plie in (False, True):
        for nt, creer_traits in TRAITS.items():
            parties = {}
            for a in ALPHABETS:
                T, V = [p for p in train if p.alphabet == a], [p for p in val if p.alphabet == a]
                traits = creer_traits()
                X = traits.fit_transform([preparer(p.texte, plie) for p in T])
                parties[a] = (traits, X, np.array([p.sujet for p in T]), V,
                              traits.transform([preparer(p.texte, plie) for p in V]))
            for nm, creer in MODELES.items():
                par_alphabet, seuils, score, poids_total = {}, {}, 0.0, 0.0
                for a, (traits, X, y, V, XV) in parties.items():
                    m = creer().fit(X, y)
                    pred, marge = langue_et_marge(m, XV)
                    juste, poids = pred == [p.sujet for p in V], poids_groupes(V)
                    n = len({groupe(p) for p in V})
                    score, poids_total = score + n * float((poids * juste).sum()), poids_total + n
                    par_alphabet[a], seuils[a] = (traits, m), choisir_seuil(marge, juste, poids)
                nom = f"{nm}, {nt}{', écriture rapprochée' if plie else ''}"
                essais[nom] = (score / poids_total, ModeleIntention(par_alphabet, plie, seuils))
    for nom, (s, _) in sorted(essais.items(), key=lambda e: -e[1][0]):
        print(f"{s:.3f}  {nom}")
    choix = max(essais, key=lambda n: essais[n][0])
    modele = essais[choix][1]

    methodes = {"mots-clés": [mots_cles(p.texte).sujet for p in val], "modèle": [modele.classer(p.texte)[0] for p in val]}
    tableau = comparer(val, methodes)
    print(f"\nCHOIX : {choix}, seuils {modele.seuils}\n")
    for c, r in tableau.items():
        print(f"{c:32s} n={r['modèle']['n']:4d} " + " | ".join(
            f"{m} {v['justes']:4.0%} justes {v['precisions']:4.0%} doutes {v['erreurs']:4.0%} erreurs" for m, v in r.items()))
    erreurs = [{"texte": p.texte, "sujet": p.sujet, "predit": x, "origine": p.origine}
               for p, x in zip(val, methodes["modèle"]) if x not in (None, p.sujet)]
    RAPPORT.write_text(json.dumps({
        "statut": "validation, pas le test final", "entrainement": len(train), "validation": len(val), "sujets": SUJETS,
        "essais": {n: round(s, 4) for n, (s, _) in essais.items()}, "choix": choix, "seuils": modele.seuils,
        "comparaison": tableau, "erreurs_du_modele": erreurs}, ensure_ascii=False, indent=1), encoding="utf-8")
    joblib.dump(modele, FICHIER, compress=9)
    print(f"Candidat : {FICHIER.name}, {FICHIER.stat().st_size / 1e6:.1f} Mo")


if __name__ == "__main__":
    main()
