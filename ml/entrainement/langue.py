"""VERSION 1, REFUSÉE (rapport/langue_v1.md). Gardée pour reproduire ses résultats ; la suite est langue_v2.py.

Protocole fixé AVANT de regarder les résultats.

Piège : presque toute la darija vient de DODa et l'arabe vient d'ailleurs. Un modèle peut reconnaître la SOURCE
au lieu de la LANGUE. On valide donc toujours sur une source absente de l'entraînement :

1. Choix du modèle, deux plis croisés :
   - pli A : entraîné sur MASSIVE + moitié 1 de DODa, validé sur Tatoeba (ar, fr) + moitié 2 de DODa ;
   - pli B : entraîné sur Tatoeba (ar, fr) + moitié 1 de DODa, validé sur MASSIVE + moitié 2 de DODa.
   Critère : F1 macro moyen des deux plis. La darija de validation vient encore de DODa (pas d'autre corpus) :
   son score est donc optimiste, c'est le test final qui compte pour elle.
2. Seuil de doute : le plus petit qui donne au moins 98 % de bonnes réponses sur les cas acceptés en validation.
3. Test final, une seule fois (--test-final) : OLDI-Seed et Tatoeba darija, jamais vus. Phrases entières, puis
   coupées à 6 mots, car une question d'agriculteur est courte.
   OLDI-Seed n'a pas d'arabe standard : pour l'arabe, la seule mesure sur source inconnue est l'étape 1.
   Choix figé le 12/12/2026, avant l'ouverture : Naive Bayes 1-4 lettres, seuil 0,95.
4. Le modèle figé est ensuite entraîné sur toutes les sources d'entraînement, avec les mêmes réglages.

Usage : python -m entrainement.langue [--test-final]
"""
import argparse
import hashlib
import json
import random
from pathlib import Path

import joblib
import numpy as np
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import confusion_matrix, f1_score
from sklearn.naive_bayes import MultinomialNB
from sklearn.pipeline import make_pipeline
from sklearn.svm import LinearSVC

from app.langue import ParAlphabet, ecriture, normaliser
from entrainement import corpus_langue as corpus

LANGUES = ["ANGLAIS", "ARABE", "DARIJA", "FRANCAIS"]
MAX_PAR_GROUPE = 8000
RAPPORT = Path(__file__).resolve().parents[1] / "rapport" / "langue_v1.json"
FICHIER = Path(__file__).resolve().parents[1] / "modele" / "langue_v1_refuse.joblib"

# Référence sans apprentissage : l'alphabet, puis les mots très courants.
MOTS = {
    "DARIJA": "ديال واش شنو اش علاش فين وقتاش شحال بزاف هاد هادا هادي داك ديك غادي كاين ماشي دابا راه حيت باش "
              "wach wash chno ach 3lach fin chhal bzaf bzzaf had dyal dial ghadi kayn machi daba rah hit bach ana li",
    "ARABE": "في من على هل ما ماذا هذا هذه الذي التي ان كان لا لم لن هو هي الى عن مع كيف متي كم",
    "FRANCAIS": "le la les de des du un une est et je tu il que qui quoi pour dans pas en au ce quel quelle",
    "ANGLAIS": "the a an is are to of and in i you it what how my for do on this that when with",
}
MOTS = {langue: {normaliser(m) for m in liste.split()} for langue, liste in MOTS.items()}


class Regle:
    def fit(self, textes, y):
        return self

    def predict(self, textes):
        return np.array([self._une(t) for t in textes])

    @staticmethod
    def _une(t):
        arabe = any("؀" <= c <= "ۿ" for c in t)
        choix = ["ARABE", "DARIJA"] if arabe else ["FRANCAIS", "ANGLAIS", "DARIJA"]
        ms = t.split()
        return max(choix, key=lambda langue: sum(m in MOTS[langue] for m in ms))


def ngrammes(n):
    return TfidfVectorizer(analyzer="char_wb", ngram_range=(1, n), min_df=3, max_features=40000,
                           sublinear_tf=True, dtype=np.float32)


CANDIDATS = {
    "Règle (alphabet + mots)": Regle,
    "Naive Bayes, 1-3 lettres": lambda: make_pipeline(ngrammes(3), MultinomialNB(alpha=0.1)),
    "Naive Bayes, 1-4 lettres": lambda: make_pipeline(ngrammes(4), MultinomialNB(alpha=0.1)),
    "Régression logistique, 1-3 lettres": lambda: make_pipeline(
        ngrammes(3), LogisticRegression(max_iter=1000, class_weight="balanced")),
    "Régression logistique, 1-4 lettres": lambda: make_pipeline(
        ngrammes(4), LogisticRegression(max_iter=1000, class_weight="balanced")),
    "SVM linéaire, 1-4 lettres": lambda: make_pipeline(ngrammes(4), LinearSVC(class_weight="balanced")),
}
# Ajoutés après une première validation, test final toujours fermé : la darija s'écrit dans deux alphabets sans
# lettre commune, et un modèle unique la reconnaissait mal en lettres arabes.
# Résultat : pas de gain sur le critère (0,934 contre 0,945 pour Naive Bayes), donc non retenus.
for _nom in ("Naive Bayes, 1-4 lettres", "Régression logistique, 1-4 lettres", "SVM linéaire, 1-4 lettres"):
    CANDIDATS[f"{_nom}, par alphabet"] = lambda creer=CANDIDATS[_nom]: ParAlphabet(creer)


def _moitie(cle):
    """Les doublons et les deux écritures d'une même phrase DODa tombent toujours du même côté."""
    return hashlib.sha256(cle.encode()).digest()[0] % 2


def preparer(textes, n=MAX_PAR_GROUPE, alphabet=None):
    """Normalise, dédoublonne, mélange (graine fixe) et limite la taille.

    `alphabet` écarte les phrases dans le mauvais alphabet (MASSIVE ar-SA contient des phrases en anglais).
    """
    t = sorted({x for x in map(normaliser, textes) if x and alphabet in (None, ecriture(x))})
    random.Random(42).shuffle(t)
    return t[:n]


def groupes_entrainement():
    """{(source, langue, écriture, moitié DODa ou None): textes}"""
    g = {}
    lignes = corpus.doda()
    for m in (0, 1):
        choisies = [(lat, ar, en) for lat, ar, en in lignes if _moitie(normaliser(en)) == m]
        g["doda", "DARIJA", "latin", m] = preparer([x[0] for x in choisies], MAX_PAR_GROUPE // 2, "latin")
        g["doda", "DARIJA", "arabe", m] = preparer([x[1] for x in choisies], MAX_PAR_GROUPE // 2, "arabe")
        g["doda", "ANGLAIS", "latin", m] = preparer([x[2] for x in choisies], MAX_PAR_GROUPE // 2, "latin")
    for langue in corpus.MASSIVE:
        alphabet = "arabe" if langue == "ARABE" else "latin"
        g["massive", langue, alphabet, None] = preparer(corpus.massive(langue), alphabet=alphabet)
    g["tatoeba", "ARABE", "arabe", None] = preparer(corpus.tatoeba("ara"), alphabet="arabe")
    g["tatoeba", "FRANCAIS", "latin", None] = preparer(corpus.tatoeba("fra"), alphabet="latin")
    return g


def assembler(g, garder):
    X, y, e = [], [], []
    for cle, textes in g.items():
        if garder(*cle):
            X += textes
            y += [cle[1]] * len(textes)
            e += [f"{cle[1]} ({cle[2]})"] * len(textes)
    return X, np.array(y), np.array(e)


def plis(g):
    for nom, dedans, dehors in (("A (validé sur Tatoeba)", "massive", "tatoeba"),
                                ("B (validé sur MASSIVE)", "tatoeba", "massive")):
        tr = assembler(g, lambda s, lg, ec, m: s == dedans or (s == "doda" and m == 0))
        # En validation, DODa ne fournit que la darija : l'anglais de DODa est une source déjà vue.
        va = assembler(g, lambda s, lg, ec, m: s == dehors or (s == "doda" and m == 1 and lg == "DARIJA"))
        vus = set(tr[0])
        ok = np.array([t not in vus for t in va[0]])
        yield nom, tr, ([t for t, k in zip(va[0], ok) if k], va[1][ok], va[2][ok])


def detail(y, p, e):
    """Part de bonnes réponses par langue et par écriture."""
    return {str(k): round(float((p[e == k] == y[e == k]).mean()), 4) for k in np.unique(e)}


def matrice(y, p):
    presentes = [x for x in LANGUES if x in set(y) | set(p)]
    return {"langues": presentes, "lignes": confusion_matrix(y, p, labels=presentes).tolist()}


def f1(y, p):
    """F1 macro sur les langues réellement présentes dans l'échantillon."""
    return float(f1_score(y, p, labels=np.unique(y), average="macro"))


def choisir_seuil(probas, y, classes):
    juste, conf = classes[probas.argmax(1)] == y, probas.max(1)
    for s in np.arange(0.30, 1.0, 0.05):
        if juste[conf >= s].mean() >= 0.98:
            break
    return round(float(s), 2), float(juste[conf >= s].mean()), float((conf >= s).mean())


def couper(t, n=6):
    return " ".join(t.split()[:n])


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--test-final", action="store_true")
    a = a.parse_args()
    g = groupes_entrainement()
    for cle, t in g.items():
        print(f"{' / '.join(map(str, cle)):35s} {len(t)}")
    sortie = {"groupes": {" / ".join(map(str, c)): len(t) for c, t in g.items()}, "validation": {}}

    les_plis = list(plis(g))
    for nom, creer in CANDIDATS.items():
        r = {}
        for pli, (Xt, yt, _), (Xv, yv, ev) in les_plis:
            p = creer().fit(Xt, yt).predict(Xv)
            r[pli] = {"f1": f1(yv, p), "detail": detail(yv, p, ev), "confusion": matrice(yv, p)}
        r["f1_moyen"] = float(np.mean([v["f1"] for v in r.values()]))
        sortie["validation"][nom] = r
        print(f"\n{nom:36s} F1 moyen {r['f1_moyen']:.4f}")
        for pli, _, _ in les_plis:
            print(f"   {pli}: F1 {r[pli]['f1']:.4f}  {r[pli]['detail']}")

    # Le doute exige une probabilité : on choisit parmi les modèles qui en donnent une (pas la règle ni le SVM).
    avec_proba = [n for n in CANDIDATS if n.startswith(("Naive", "Régression"))]
    choix = max(avec_proba, key=lambda n: sortie["validation"][n]["f1_moyen"])
    ps, ys = [], []
    for _, (Xt, yt, _), (Xv, yv, _) in les_plis:
        m = CANDIDATS[choix]().fit(Xt, yt)
        ps.append(m.predict_proba(Xv))
        ys.append(yv)
    seuil, juste, couverture = choisir_seuil(np.vstack(ps), np.concatenate(ys), m.classes_)
    sortie["choix"] = {"modele": choix, "seuil": seuil, "justes_si_accepte": juste, "part_acceptee": couverture}
    print(f"\nChoix : {choix}, seuil {seuil} -> {juste:.1%} justes sur {couverture:.1%} des phrases")
    if not a.test_final:
        print("Test final non consulté (--test-final).")
        return

    X, y, _ = assembler(g, lambda *_: True)
    modeles = {n: creer().fit(X, y) for n, creer in CANDIDATS.items()}
    vus = set(X)
    test = {("OLDI", "DARIJA"): corpus.oldi("ary"), ("OLDI", "FRANCAIS"): corpus.oldi("fra"),
            ("OLDI", "ANGLAIS"): corpus.oldi("eng"), ("Tatoeba", "DARIJA"): corpus.tatoeba("ary")}
    test = {k: [t for t in preparer(v, None) if t not in vus] for k, v in test.items()}
    Xf = [t for v in test.values() for t in v]
    yf = np.array([k[1] for k, v in test.items() for _ in v])
    ef = np.array([" ".join(k) for k, v in test.items() for _ in v])
    sortie["test"] = {}
    for titre, textes in (("phrases entières", Xf), ("6 premiers mots", [couper(t) for t in Xf])):
        print(f"\n## Test final, {titre} ({len(textes)} phrases)")
        sortie["test"][titre] = {}
        for n, m in modeles.items():
            p = m.predict(textes)
            sortie["test"][titre][n] = {"f1": f1(yf, p), "detail": detail(yf, p, ef), "confusion": matrice(yf, p)}
            print(f"{n:36s} F1 {f1(yf, p):.4f}  {detail(yf, p, ef)}")
        m = modeles[choix]
        pr = m.predict_proba(textes)
        ok, juste = pr.max(1) >= seuil, m.classes_[pr.argmax(1)] == yf
        sortie["test"][titre]["avec_doute"] = {"part_acceptee": float(ok.mean()), "justes": float(juste[ok].mean())}
        print(f"Avec doute : {juste[ok].mean():.1%} justes sur {ok.mean():.1%} des phrases")
        print("Confusion", sortie["test"][titre][choix]["confusion"])

    joblib.dump({"modele": modeles[choix], "seuil": seuil, "nom": choix}, FICHIER, compress=3)
    print(f"\nModèle figé : {FICHIER.name}, {FICHIER.stat().st_size / 1e6:.1f} Mo")
    RAPPORT.write_text(json.dumps(sortie, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
