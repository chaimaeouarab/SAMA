"""Vérification indépendante du modèle figé, sur deux saisons jamais utilisées : 2024-25 et 2025-26.

Protocole écrit et commité AVANT le téléchargement des données :
- modèle figé : app/calibration_figee.json, aucun réajustement après ce test ;
- mêmes 13 mailles, 16 cultures et dates de question que le jeu d'apprentissage ;
- on rapporte simulation brute, version calibrée et fréquence historique, quel que soit le résultat ;
- deux saisons ne permettent pas d'intervalle de confiance utile : c'est une vérification, pas une preuve ;
- contrôle : 2023-24 est retéléchargée et comparée au fichier d'origine ;
- valeur manquante : une pluie manquante arrête le test ; pour les autres variables, la valeur de la veille est
  reprise (comme dans docs/MODEL.md), 3 jours de suite au maximum, et le nombre de jours repris est rapporté.

Usage : python -m entrainement.tester_recent telecharger | evaluer
"""
import json
import sys
import time
import urllib.request
from datetime import date, timedelta
from pathlib import Path

import numpy as np

from app.calibration import PARAMETRES, calibrer
from app.donnees import DOSSIER, _maille
from entrainement.evaluer import RAPPORT, auc, brier, calibration
from entrainement.jeu import DATES, construire

FICHIER = Path(__file__).resolve().parents[1] / "donnees" / "saisons_recentes.json"
SAISONS = (2023, 2024, 2025)
VARIABLES = {"rain": "PRECTOTCORR", "tmax": "T2M_MAX", "tmin": "T2M_MIN", "rh": "RH2M", "ws": "WS2M",
             "rad": "ALLSKY_SFC_SW_DWN"}
URL = ("https://power.larc.nasa.gov/api/temporal/daily/point?parameters={p}&community=AG"
       "&longitude={lon}&latitude={lat}&start=20231001&end=20260930&format=JSON")


def _points():
    """Un seul lieu par maille NASA."""
    vus, res = set(), {}
    for nom, p in json.loads((DOSSIER / "nasa_power.json").read_text(encoding="utf-8"))["points"].items():
        cle = json.dumps(p["seasons"])
        if cle not in vus:
            vus.add(cle)
            res[nom] = p
    return res


def telecharger():
    sortie = {"source": "NASA POWER daily point API, community AG", "telecharge_le": date.today().isoformat(),
              "points": {}}
    for nom, p in _points().items():
        url = URL.format(p=",".join(VARIABLES.values()), lon=p["srcLon"], lat=p["srcLat"])
        with urllib.request.urlopen(url, timeout=180) as r:
            param = json.load(r)["properties"]["parameter"]
        sortie["points"][nom] = {}
        for v, code in VARIABLES.items():
            lignes = []
            for a in SAISONS:
                n = (date(a + 1, 10, 1) - date(a, 10, 1)).days
                jours = [param[code][f"{date(a, 10, 1) + timedelta(j):%Y%m%d}"] for j in range(n)]
                lignes.append([-999 if x <= -999 else round(x * 10) for x in jours])
            sortie["points"][nom][v] = lignes
        print(nom, "ok")
        time.sleep(1)
    FICHIER.parent.mkdir(exist_ok=True)
    FICHIER.write_text(json.dumps(sortie, separators=(",", ":")), encoding="utf-8")


def combler(ligne, variable):
    """Reprend la valeur de la veille. Renvoie (ligne, nombre de jours repris)."""
    res, suite, total = list(ligne), 0, 0
    for j, x in enumerate(res):
        suite = suite + 1 if x == -999 else 0
        if suite:
            if variable == "rain" or suite > 3 or j == 0:
                raise ValueError(f"trop de valeurs manquantes : {variable}, jour {j}")
            res[j] = res[j - 1]
            total += 1
    return res, total


def evaluer():
    recent = json.loads(FICHIER.read_text(encoding="utf-8"))["points"]
    mailles, repris, differences = [], 0, 0
    for nom, p in _points().items():
        saisons = {}
        for v in VARIABLES:
            differences += int(np.sum(np.array(recent[nom][v][0]) != np.array(p["seasons"][v][-1])))
            nouvelles = []
            for ligne in recent[nom][v][1:]:
                ligne, n = combler(ligne, v)
                nouvelles.append(ligne)
                repris += n
            saisons[v] = p["seasons"][v] + nouvelles
        mailles.append(_maille((nom,), {**p, "seasons": saisons}, 1984))
    print(f"Contrôle 2023-24 : {differences} valeurs différentes du fichier d'origine ; {repris} jours repris")

    _, y, infos = construire(mailles, premiere=40)
    preds = {"Simulation brute": infos["prolongement"], "Simulation + logistique": calibrer(infos["prolongement"]),
             "Fréquence historique": infos["freq"]}
    incertain = (infos["freq"] >= 0.05) & (infos["freq"] <= 0.95)
    groupes = {"Tous les cas": np.ones(len(y), bool), "Cas incertains": incertain,
               "Incertains 2024-25": incertain & (infos["annee"] == 2024),
               "Incertains 2025-26": incertain & (infos["annee"] == 2025),
               "Incertains avant semis": incertain & infos["avant_semis"],
               "Incertains après semis": incertain & ~infos["avant_semis"]}
    groupes |= {f"Incertains, {d}": incertain & (infos["jour"] == k) for k, d in DATES.items()}
    sortie = {"modele": PARAMETRES, "differences_2023": differences, "jours_repris": repris, "groupes": {}}
    for titre, g in groupes.items():
        print(f"\n## {titre} ({g.sum()} lignes, {y[g].mean():.0%} de bonnes saisons)")
        sortie["groupes"][titre] = {"n": int(g.sum()), "bonnes": float(y[g].mean())}
        for n, p in preds.items():
            r = {"brier": brier(y[g], p[g]), "fiabilite": calibration(y[g], p[g])[0], "auc": auc(y[g], p[g]),
                 "annonce_moyen": float(p[g].mean())}
            sortie["groupes"][titre][n] = r
            print(f"{n:25s} Brier {r['brier']:.4f}  fiabilité {r['fiabilite']:.3f}  "
                  f"AUC {'-' if r['auc'] is None else round(r['auc'], 3)}  annoncé en moyenne {r['annonce_moyen']:.0%}")
    print("\n## Annoncé -> observé (nombre), tous les cas")
    sortie["tranches"] = {}
    for n, p in preds.items():
        sortie["tranches"][n] = calibration(y, p)[1]
        print(n, "  ".join(f"{a:.0%}->{o:.0%} ({m})" for _, m, a, o in sortie["tranches"][n]))
    (RAPPORT / "test_2024_2026.json").write_text(json.dumps(sortie, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    {"telecharger": telecharger, "evaluer": evaluer}[sys.argv[1]]()
