"""Version 2 du classifieur de langue. Protocole fixé AVANT de regarder les résultats.

La version 1 (rapport/langue_v1.md) reconnaissait la façon d'écrire de DODa, pas la darija. Changements :
1. OLDI-Seed entre dans l'entraînement ; ses longues phrases sont coupées en morceaux de 3 à 8 mots.
2. L'article « ال » / « ل » est uniformisé. On compare avec et sans, pour mesurer son effet.
3. Validation croisée par SOURCE, 4 plis : darija (DODa ou OLDI) x arabe (MASSIVE ou Tatoeba). Une source est
   entièrement à l'entraînement ou entièrement à la validation. Tatoeba darija n'est jamais à l'entraînement.
   Exception : la darija en lettres latines n'existe que dans DODa. Elle est coupée en deux moitiés, son score
   vient donc de la MÊME source : il est optimiste, et seules les vraies questions pourront le vérifier.
4. Les phrases de validation sont coupées à 6 mots, comme une question courte.
5. Critère : moyenne des bonnes réponses de 5 groupes (darija arabe, darija latine, arabe, français, anglais),
   chaque groupe étant la moyenne de ses sources. Ainsi une petite source compte autant qu'une grande.
6. Seuil de doute par alphabet : la plus petite marge qui donne 98 % de bonnes réponses (groupes à poids égal).

OLDI et Tatoeba darija ont servi de test final à la version 1 : ici ce sont des données de validation.
Le test final de la version 2 (vraies questions, jamais vues) n'est ni lu ni demandé par ce script.

Usage : python -m entrainement.langue_v2
"""
import json
import random
from collections import defaultdict
from pathlib import Path

import joblib
import numpy as np
from sklearn.linear_model import LogisticRegression
from sklearn.naive_bayes import MultinomialNB
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.pipeline import make_union
from sklearn.svm import LinearSVC

from app.langue import ModeleLangue, langue_et_marge, normaliser, unifier_article
from entrainement import corpus_langue as corpus
from entrainement.langue import CANDIDATS as V1
from entrainement.langue import Regle, _moitie, couper, preparer

RAPPORT = Path(__file__).resolve().parents[1] / "rapport" / "langue_v2.json"
# Hors de app/ : le service ne charge un modèle que s'il a été accepté.
FICHIER = Path(__file__).resolve().parents[1] / "modele" / "langue_v2.joblib"
RECETTE_V1 = "Version 1 (Naive Bayes, 1-4 lettres)"
REGLE = "Règle (alphabet + mots)"
MODELES = {
    "Naive Bayes": lambda: MultinomialNB(alpha=0.1, fit_prior=False),
    "Régression logistique": lambda: LogisticRegression(max_iter=1000, class_weight="balanced"),
    "SVM linéaire": lambda: LinearSVC(class_weight="balanced"),
}
PLIS = [(d, a) for d in ("doda", "oldi") for a in ("massive", "tatoeba")]


def lettres():
    return TfidfVectorizer(analyzer="char_wb", ngram_range=(1, 4), min_df=3, max_features=40000,
                           sublinear_tf=True, dtype=np.float32)


def mots():
    return TfidfVectorizer(token_pattern=r"\S+", min_df=3, max_features=20000, sublinear_tf=True, dtype=np.float32)


TRAITS = {"lettres": lambda: make_union(lettres()), "lettres + mots": lambda: make_union(lettres(), mots())}


def morceaux(textes):
    """Coupe les longs textes en morceaux de 3 à 8 mots (graine fixe), sans toucher aux phrases courtes."""
    alea, res = random.Random(7), []
    for t in textes:
        ms = t.split()
        while len(ms) > 8:
            n = alea.randint(3, 8)
            res.append(" ".join(ms[:n]))
            ms = ms[n:]
        res.append(" ".join(ms))
    return res


def groupes():
    """{(source, langue, alphabet, rôle imposé ou None): {"entrainement": textes, "validation": textes, "entier": textes}}"""
    lignes = corpus.doda()
    g = {("doda", "DARIJA", "arabe", None): [x[1] for x in lignes],
         ("doda", "ANGLAIS", "latin", None): [x[2] for x in lignes],
         ("oldi", "DARIJA", "arabe", None): corpus.oldi("ary"),
         ("oldi", "FRANCAIS", "latin", None): corpus.oldi("fra"),
         ("oldi", "ANGLAIS", "latin", None): corpus.oldi("eng"),
         ("tatoeba", "ARABE", "arabe", None): corpus.tatoeba("ara"),
         ("tatoeba", "FRANCAIS", "latin", None): corpus.tatoeba("fra"),
         ("tatoeba-darija", "DARIJA", "arabe", "validation"): corpus.tatoeba("ary")}
    for m, role in ((0, "entrainement"), (1, "validation")):
        g["doda", "DARIJA", "latin", role] = [x[0] for x in lignes if _moitie(normaliser(x[2])) == m]
    for langue in corpus.MASSIVE:
        g["massive", langue, "arabe" if langue == "ARABE" else "latin", None] = corpus.massive(langue)
    # Préparé une seule fois. Un tirage de 20 000 phrases suffit : on en garde 8 000 au plus.
    res = {}
    for cle, textes in g.items():
        t = random.Random(3).sample(textes, min(len(textes), 20000))
        res[cle] = {"entrainement": preparer(morceaux(t), alphabet=cle[2]), "entier": preparer(t, alphabet=cle[2]),
                    "validation": preparer([couper(x) for x in t], alphabet=cle[2])}
    return res


def pli(g, choisies):
    """choisies = les deux sources d'entraînement. Renvoie (textes, langues, sources) par alphabet et par rôle."""
    res = {}
    for alphabet in ("arabe", "latin"):
        roles = {"entrainement": ([], [], []), "validation": ([], [], []), "entier": ([], [], [])}
        for (source, langue, alph, role), textes in g.items():
            if alph != alphabet:
                continue
            r = role or ("entrainement" if source in choisies else "validation")
            for nom in ("entrainement",) if r == "entrainement" else ("validation", "entier"):
                t = textes[nom]
                for liste, valeur in zip(roles[nom], (t, [langue] * len(t), [source] * len(t))):
                    liste += valeur
        vus = set(roles["entrainement"][0])
        for nom in ("validation", "entier"):
            garder = [i for i, t in enumerate(roles[nom][0]) if t not in vus]
            roles[nom] = tuple([liste[i] for i in garder] for liste in roles[nom])
        res[alphabet] = {k: (v[0], np.array(v[1]), np.array(v[2])) for k, v in roles.items()}
    return res


def par_source(alphabet, y, sources, juste):
    cles = np.array([f"{la} ({alphabet}) / {s}" for la, s in zip(y, sources)])
    return {str(k): float(juste[cles == k].mean()) for k in np.unique(cles)}


def resume(scores):
    """scores : {(langue (alphabet) / source): [un score par pli]}"""
    sources = {k: float(np.mean(v)) for k, v in scores.items()}
    gr = defaultdict(list)
    for k, v in sources.items():
        gr[k.split(" / ")[0]].append(v)
    gr = {k: float(np.mean(v)) for k, v in gr.items()}
    return {"critere": float(np.mean(list(gr.values()))), "groupes": gr, "sources": sources,
            "par_pli": {k: [round(x, 4) for x in v] for k, v in scores.items()}}


def choisir_seuil(marges, justes, groupes_, cible=0.98):
    """Plus petite marge atteignant la cible, chaque groupe (langue / source) pesant autant."""
    marges, justes, groupes_ = map(np.concatenate, (marges, justes, groupes_))
    noms, idx, n = np.unique(groupes_, return_inverse=True, return_counts=True)
    poids = 1 / n[idx] / len(noms)
    ordre = np.argsort(-marges)
    cum = np.cumsum(poids[ordre])
    bons = np.cumsum((poids * justes)[ordre]) / cum
    ok = np.flatnonzero(bons >= cible)
    if not len(ok):
        return None
    i = ok[-1]
    gardes = marges >= marges[ordre[i]]
    return {"seuil": float(marges[ordre[i]]), "justes": float(bons[i]), "part_acceptee": float(cum[i]),
            "par_groupe": {str(k): {"acceptees": float(gardes[groupes_ == k].mean()),
                                    "justes": float(justes[gardes & (groupes_ == k)].mean())
                                    if (gardes & (groupes_ == k)).any() else None} for k in noms}}


def main():
    g = groupes()
    courts, entiers = defaultdict(lambda: defaultdict(list)), defaultdict(lambda: defaultdict(list))
    marges = defaultdict(lambda: defaultdict(lambda: ([], [], [])))

    def noter(nom, alphabet, role, d, pred, marge=None):
        _, y, s = d[alphabet][role]
        cible = courts if role == "validation" else entiers
        for k, v in par_source(alphabet, y, s, pred == y).items():
            cible[nom][k].append(v)
        if marge is not None and role == "validation":
            cles = np.array([f"{la} / {so}" for la, so in zip(y, s)])
            for liste, v in zip(marges[nom][alphabet], (marge, pred == y, cles)):
                liste.append(v)

    for choisies in PLIS:
        print("Pli entraîné sur", choisies, flush=True)
        d = pli(g, choisies)
        v1 = V1["Naive Bayes, 1-4 lettres"]().fit(
            d["arabe"]["entrainement"][0] + d["latin"]["entrainement"][0],
            np.concatenate([d["arabe"]["entrainement"][1], d["latin"]["entrainement"][1]]))
        for alphabet, roles in d.items():
            Xt, yt, _ = roles["entrainement"]
            for role in ("validation", "entier"):
                noter(RECETTE_V1, alphabet, role, d, v1.predict(roles[role][0]))
                noter(REGLE, alphabet, role, d, Regle().predict(roles[role][0]))
            for uni in (False, True):
                prep = (lambda ts: [unifier_article(t) for t in ts]) if uni else (lambda ts: ts)
                for nt, creer_traits in TRAITS.items():
                    traits = creer_traits()
                    A = traits.fit_transform(prep(Xt))
                    B = {r: traits.transform(prep(roles[r][0])) for r in ("validation", "entier")}
                    for nm, creer in MODELES.items():
                        m = creer().fit(A, yt)
                        for r, X in B.items():
                            noter(f"{nm}, {nt}{', ال uniformisé' if uni else ''}", alphabet, r, d, *langue_et_marge(m, X))

    val = {n: resume(v) for n, v in courts.items()}
    for n, r in sorted(val.items(), key=lambda x: -x[1]["critere"]):
        print(f"{r['critere']:.4f}  {n:55s}", {k: round(v, 3) for k, v in r["groupes"].items()})
    choix = max((n for n in val if n in marges), key=lambda n: val[n]["critere"])
    seuils = {a: choisir_seuil(*marges[choix][a]) for a in ("arabe", "latin")}
    for titre, n in (("CHOIX", choix), ("V1", RECETTE_V1)):
        print(f"\n{titre} : {n}")
        for k, v in val[n]["sources"].items():
            print(f"   {k:35s} 6 mots {v:.1%}   entier {np.mean(entiers[n][k]):.1%}   plis {val[n]['par_pli'][k]}")
    print("\nDoute", json.dumps(seuils, ensure_ascii=False, indent=1))

    sortie = {"protocole": "validation par source, 4 plis ; test final (vraies questions) non ouvert",
              "plis": PLIS, "validation_6_mots": val, "validation_entier": {n: resume(v) for n, v in entiers.items()},
              "choix": choix, "doute": seuils}
    RAPPORT.write_text(json.dumps(sortie, ensure_ascii=False, indent=1), encoding="utf-8")

    # Modèle final : mêmes réglages, toutes les sources d'entraînement.
    uni = choix.endswith("uniformisé")
    nm, nt = choix.split(", ")[:2]
    d = pli(g, ("doda", "oldi", "massive", "tatoeba"))
    par_alphabet = {}
    for a, roles in d.items():
        X, y, _ = roles["entrainement"]
        traits = TRAITS[nt]()
        A = traits.fit_transform([unifier_article(t) for t in X] if uni else X)
        par_alphabet[a] = (traits, MODELES[nm]().fit(A, y))
    # Sans seuil atteignant la cible, on doute toujours pour cet alphabet.
    s = {a: v["seuil"] if v else float("inf") for a, v in seuils.items()}
    joblib.dump(ModeleLangue(par_alphabet, uni, s), FICHIER, compress=3)
    print(f"Modèle : {FICHIER.name}, {FICHIER.stat().st_size / 1e6:.1f} Mo")


if __name__ == "__main__":
    main()
