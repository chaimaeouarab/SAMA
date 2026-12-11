"""Compare les modèles et les références. Protocole fixé AVANT de regarder les résultats :

1. Développement : saisons 1994-95 à 2015-16. Réglages choisis par validation glissante (on entraîne sur le
   passé, on valide sur les saisons suivantes), au plus petit score de Brier.
2. Nouveaux lieux : on retire une région entière et on la prédit, sans toucher au test final.
3. Test final : saisons 2016-17 à 2023-24, seulement avec --test-final. Ne pas changer les réglages ensuite.
4. Règle : un modèle est retenu s'il bat les DEUX références sur le test final (fréquence historique et bilan
   FAO prolongé) et si l'intervalle à 95 % de chaque écart (tirage par saison entière) exclut 0.
   Sinon, on garde la meilleure référence.

Les modèles « hybrides » (avec le bilan FAO prolongé en entrée) et la deuxième référence de la règle ont été
ajoutés après une première validation glissante, mais avant toute consultation du test final.

Usage : python -m entrainement.evaluer [--test-final]
"""
import argparse
import hashlib
import json
from datetime import date
from pathlib import Path

import numpy as np
from sklearn.ensemble import HistGradientBoostingClassifier, RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score
from sklearn.pipeline import make_pipeline
from sklearn.preprocessing import StandardScaler

from app import donnees, fao
from entrainement import jeu
from entrainement.jeu import DATES, VARIABLES

PREMIER_TEST = 2016
PLIS = [(2004, 2007), (2008, 2011), (2012, 2015)]
RAPPORT = Path(__file__).resolve().parents[1] / "rapport"


def candidats():
    """(famille, réglage, hybride, constructeur). Petites grilles : avec une quarantaine d'années, chercher
    plus loin reviendrait à apprendre le hasard."""
    for suffixe, hybride in (("", False), (" hybride", True)):
        for a in (1, 10, 100):
            yield "Régression logistique" + suffixe, f"alpha={a}", hybride, lambda a=a: make_pipeline(
                StandardScaler(), LogisticRegression(alpha=a, max_iter=2000))
        for f in (20, 60, 150):
            yield "Random Forest" + suffixe, f"feuille>={f}", hybride, lambda f=f: RandomForestClassifier(
                300, min_samples_leaf=f, max_features="sqrt", n_jobs=-1, random_state=42)
        for lr, f in ((0.03, 100), (0.03, 300), (0.1, 300)):
            yield "Gradient boosting" + suffixe, f"pas={lr}, feuille>={f}", hybride, \
                lambda lr=lr, f=f: HistGradientBoostingClassifier(
                    learning_rate=lr, max_iter=150, max_leaf_nodes=8, min_samples_leaf=f, random_state=42)


def entrees(X, infos, hybride):
    if not hybride:
        return X
    p = np.clip(infos["prolongement"], 0.01, 0.99)
    return np.column_stack([X, np.log(p / (1 - p))])


def charger():
    """Le jeu prend plusieurs minutes à construire : il est gardé tant que le code et les données ne changent pas."""
    sources = [Path(jeu.__file__), Path(fao.__file__), Path(donnees.__file__),
               donnees.DOSSIER / "nasa_power.json", donnees.DOSSIER / "crops.json"]
    empreinte = hashlib.sha256(b"".join(f.read_bytes() for f in sources)).hexdigest()[:16]
    cache = Path(__file__).resolve().parents[1] / "modele" / f"jeu-{empreinte}.npz"
    if not cache.exists():
        cache.parent.mkdir(exist_ok=True)
        X, y, infos = jeu.construire()
        np.savez_compressed(cache, X=X, y=y, infos=infos)
    d = np.load(cache)
    return d["X"], d["y"], d["infos"]


def brier(y, p):
    return float(np.mean((p - y) ** 2))


def auc(y, p):
    return float(roc_auc_score(y, p)) if 0 < y.mean() < 1 else None


def calibration(y, p, n=10):
    """Écart moyen entre la probabilité annoncée et la fréquence observée, plus le détail par tranche."""
    b = np.minimum((p * n).astype(int), n - 1)
    lignes = [(i / n, int((b == i).sum()), float(p[b == i].mean()), float(y[b == i].mean()))
              for i in range(n) if (b == i).any()]
    return sum(m * abs(a - o) for _, m, a, o in lignes) / len(y), lignes


def ecart_par_saison(y, p, ref, annees, tirages=5000):
    """Gain de Brier face à la référence (>0 = modèle meilleur), avec intervalle : on retire des saisons entières."""
    d = (ref - y) ** 2 - (p - y) ** 2
    u = np.unique(annees)
    somme = np.array([d[annees == a].sum() for a in u])
    nb = np.array([(annees == a).sum() for a in u])
    t = np.random.default_rng(42).integers(0, len(u), (tirages, len(u)))
    g = somme[t].sum(1) / nb[t].sum(1)
    return float(d.mean()), float(np.quantile(g, 0.025)), float(np.quantile(g, 0.975))


def validation_glissante(X, y, infos):
    res = []
    for famille, reglage, hybride, creer in candidats():
        E, ps, idx = entrees(X, infos, hybride), [], []
        for a, b in PLIS:
            tr, va = infos["annee"] < a, (infos["annee"] >= a) & (infos["annee"] <= b)
            ps.append(creer().fit(E[tr], y[tr]).predict_proba(E[va])[:, 1])
            idx.append(np.flatnonzero(va))
        p, i = np.concatenate(ps), np.concatenate(idx)
        res.append((famille, reglage, brier(y[i], p), (hybride, creer)))
    return res, i


def nouvelles_regions(modele, X, y, infos):
    """Une région jamais vue, sur des saisons postérieures à l'entraînement (toujours avant le test final)."""
    hybride, creer = modele
    X, res = entrees(X, infos, hybride), {}
    for r in np.unique(infos["region"]):
        tr = (infos["region"] != r) & (infos["annee"] < 2008)
        va = (infos["region"] == r) & (infos["annee"] >= 2008)
        res[r] = (brier(y[va], creer().fit(X[tr], y[tr]).predict_proba(X[va])[:, 1]),
                  brier(y[va], infos["freq"][va]), brier(y[va], infos["prolongement"][va]))
    return res


def tableau(y, preds, infos, masque):
    res = {}
    for nom, p in preds.items():
        gains = [ecart_par_saison(y[masque], p[masque], preds[ref][masque], infos["annee"][masque])
                 for ref in ("Fréquence historique", "Bilan FAO prolongé")]
        res[nom] = {"brier": brier(y[masque], p[masque]), "auc": auc(y[masque], p[masque]),
                    "calibration": calibration(y[masque], p[masque])[0], "gain_frequence": gains[0], "gain_bilan": gains[1]}
    return res


def afficher(titre, t, n):
    print(f"\n## {titre} ({n} lignes)")
    for nom, r in sorted(t.items(), key=lambda e: e[1]["brier"]):
        a = "  -  " if r["auc"] is None else f"{r['auc']:.3f}"
        g, h = r["gain_frequence"], r["gain_bilan"]
        print(f"{nom:30s} Brier {r['brier']:.4f}  AUC {a}  calib {r['calibration']:.3f}  "
              f"/freq {g[0]:+.4f} [{g[1]:+.4f};{g[2]:+.4f}]  /bilan {h[0]:+.4f} [{h[1]:+.4f};{h[2]:+.4f}]")


def main():
    args = argparse.ArgumentParser()
    args.add_argument("--test-final", action="store_true")
    args = args.parse_args()

    X, y, infos = charger()
    dev = infos["annee"] < PREMIER_TEST
    print(f"{len(y)} lignes, {len(VARIABLES)} variables, {y.mean():.0%} de bonnes saisons ; développement {dev.sum()}")

    cv, i = validation_glissante(X[dev], y[dev], infos[dev])
    ref = {n: brier(y[dev][i], infos[c][dev][i]) for n, c in
           (("Fréquence historique", "freq"), ("Bilan FAO prolongé", "prolongement"))}
    print("\n## Validation glissante (développement)")
    for n, b in ref.items():
        print(f"{n:30s} {'référence':26s} Brier {b:.4f}")
    for f, r, b, _ in cv:
        print(f"{f:30s} {r:26s} Brier {b:.4f}")
    meilleurs = {}
    for f, r, b, creer in cv:
        if f not in meilleurs or b < meilleurs[f][1]:
            meilleurs[f] = (r, b, creer)

    print("\n## Régions jamais vues (développement) : Brier modèle / fréquence / bilan FAO")
    regions = {}
    for f, (_, _, modele) in meilleurs.items():
        regions[f] = nouvelles_regions(modele, X[dev], y[dev], infos[dev])
        print(f"{f:30s}", "  ".join(f"{r} {a:.3f}/{b:.3f}/{c:.3f}" for r, (a, b, c) in regions[f].items()))

    if not args.test_final:
        print("\nTest final non consulté (--test-final).")
        return

    Xt, yt, it = X[~dev], y[~dev], infos[~dev]
    preds = {"Fréquence historique": it["freq"], "Bilan FAO prolongé": it["prolongement"]}
    for f, (_, _, (hybride, creer)) in meilleurs.items():
        preds[f] = creer().fit(entrees(X[dev], infos[dev], hybride), y[dev]).predict_proba(
            entrees(Xt, it, hybride))[:, 1]
    incertain = (it["freq"] >= 0.05) & (it["freq"] <= 0.95)
    groupes = {"Toutes les lignes": np.ones(len(yt), bool), "Cas incertains (fréquence passée 5-95 %)": incertain,
               "Avant le semis, cas incertains": incertain & it["avant_semis"],
               "Après le semis, cas incertains": incertain & ~it["avant_semis"]}
    for k, nom in DATES.items():
        groupes[f"Cas incertains, question le {nom}"] = incertain & (it["jour"] == k)
    sortie = {"date": date.today().isoformat(), "lignes_dev": int(dev.sum()), "lignes_test": int((~dev).sum()),
              "reglages": {f: r for f, (r, _, _) in meilleurs.items()},
              "validation": {**ref, **{f"{f} {r}": b for f, r, b, _ in cv}}, "regions": regions, "test": {}}
    for titre, g in groupes.items():
        t = tableau(yt, preds, it, g)
        afficher(titre, t, int(g.sum()))
        sortie["test"][titre] = {"n": int(g.sum()), "bonnes": float(yt[g].mean()), "resultats": t}
    sortie["par_saison"] = {int(a): {"bonnes": float(yt[it["annee"] == a].mean()),
                                     **{n: brier(yt[it["annee"] == a], p[it["annee"] == a]) for n, p in preds.items()}}
                            for a in np.unique(it["annee"])}
    sortie["calibration"] = {n: calibration(yt, p)[1] for n, p in preds.items()}
    RAPPORT.mkdir(exist_ok=True)
    (RAPPORT / "evaluation.json").write_text(json.dumps(sortie, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
