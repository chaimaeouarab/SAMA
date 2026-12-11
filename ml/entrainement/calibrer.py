"""Modèle retenu pour l'application : simulation FAO prolongée + calibration apprise.

La version logistique est figée dans app/calibration_figee.json, choisie pour sa simplicité :
elle n'a PAS montré de gain face à la simulation brute (rapport/calibration.json).

La simulation donne une probabilité brute ; le modèle entraîné la corrige. Tout se passe sur les saisons de
développement (1994-95 à 2015-16). Le test final a déjà été ouvert : ce script ne le lit pas.

Protocole : les mêmes plis glissants que evaluer.py (on apprend sur le passé, on valide sur la suite).
Candidats fixés d'avance, du plus simple au plus souple ; choix au plus petit score de Brier.

Usage : python -m entrainement.calibrer
"""
import json
from pathlib import Path

import numpy as np
from sklearn.isotonic import IsotonicRegression
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import log_loss

from entrainement.evaluer import PLIS, PREMIER_TEST, RAPPORT, auc, brier, calibration, charger, ecart_par_saison


def logit(p):
    p = np.clip(p, 0.01, 0.99)
    return np.log(p / (1 - p))


class Logistique:
    """Deux paramètres : p corrigée = sigmoïde(a + b × logit(p simulée)). b < 1 = simulation trop sûre d'elle."""
    def colonnes(self, infos):
        return logit(infos["prolongement"])[:, None]

    def fit(self, infos, y):
        self.modele = LogisticRegression(max_iter=2000).fit(self.colonnes(infos), y)
        return self

    def predict(self, infos):
        return self.modele.predict_proba(self.colonnes(infos))[:, 1]


class LogistiqueFrequence(Logistique):
    """Ajoute la fréquence passée et la part de la saison écoulée : la correction dépend de la date."""
    def colonnes(self, infos):
        s, f, t = logit(infos["prolongement"]), logit(infos["freq"]), infos["jour"] / 182
        return np.column_stack([s, f, t, s * t, f * t])


class Isotonique:
    """Courbe croissante en escalier, sans forme imposée."""
    def fit(self, infos, y):
        self.modele = IsotonicRegression(y_min=0, y_max=1, out_of_bounds="clip").fit(infos["prolongement"], y)
        return self

    def predict(self, infos):
        return self.modele.predict(infos["prolongement"])


CANDIDATS = {"Logistique": Logistique, "Isotonique": Isotonique, "Logistique + fréquence + date": LogistiqueFrequence}


def hors_echantillon(y, infos):
    """Probabilités sur des saisons jamais vues par le calibrateur, pour chaque candidat."""
    idx, p = [], {n: [] for n in CANDIDATS}
    for a, b in PLIS:
        tr, va = infos["annee"] < a, (infos["annee"] >= a) & (infos["annee"] <= b)
        idx.append(np.flatnonzero(va))
        for n, creer in CANDIDATS.items():
            p[n].append(creer().fit(infos[tr], y[tr]).predict(infos[va]))
    idx = np.concatenate(idx)
    return idx, {"Simulation brute": infos["prolongement"][idx], **{n: np.concatenate(v) for n, v in p.items()}}


def main():
    _, y, infos = charger()
    dev = infos["annee"] < PREMIER_TEST
    y, infos = y[dev], infos[dev]
    idx, preds = hors_echantillon(y, infos)
    yv, iv = y[idx], infos[idx]
    incertain = (iv["freq"] >= 0.05) & (iv["freq"] <= 0.95)
    groupes = {"Tous les cas": np.ones(len(yv), bool), "Cas incertains": incertain,
               "Incertains avant semis": incertain & iv["avant_semis"],
               "Incertains après semis": incertain & ~iv["avant_semis"]}
    sortie = {"validation": f"{iv['annee'].min()}-{iv['annee'].max()}", "groupes": {}, "tranches": {}, "plis": {}}
    for titre, g in groupes.items():
        print(f"\n## {titre} ({g.sum()} lignes, {yv[g].mean():.0%} de bonnes saisons)")
        sortie["groupes"][titre] = {}
        for n, p in {**preds, "Fréquence historique": iv["freq"]}.items():
            gain = ecart_par_saison(yv[g], p[g], preds["Simulation brute"][g], iv["annee"][g])
            r = {"brier": brier(yv[g], p[g]), "logloss": float(log_loss(yv[g], np.clip(p[g], 0.005, 0.995))),
                 "ecart_fiabilite": calibration(yv[g], p[g])[0], "auc": auc(yv[g], p[g]), "gain": gain}
            sortie["groupes"][titre][n] = r
            print(f"{n:30s} Brier {r['brier']:.4f}  logloss {r['logloss']:.4f}  fiabilité {r['ecart_fiabilite']:.3f}  "
                  f"AUC {r['auc']:.3f}  gain {gain[0]:+.4f} [{gain[1]:+.4f};{gain[2]:+.4f}]")
    print("\n## Brier par période de validation (tous les cas)")
    for a, b in PLIS:
        g = (iv["annee"] >= a) & (iv["annee"] <= b)
        sortie["plis"][f"{a}-{b}"] = {n: brier(yv[g], p[g]) for n, p in preds.items()}
        print(f"{a}-{b}", {n: round(v, 4) for n, v in sortie["plis"][f"{a}-{b}"].items()}, f"bonnes {yv[g].mean():.0%}")
    print("\n## Fiabilité : annoncé -> observé (nombre)")
    for n, p in preds.items():
        sortie["tranches"][n] = calibration(yv, p)[1]
        print(n, "  ".join(f"{a:.0%}->{o:.0%} ({m})" for _, m, a, o in sortie["tranches"][n]))
    print("\n## Paramètres appris sur tout le développement")
    for n in ("Logistique", "Logistique + fréquence + date"):
        m = CANDIDATS[n]().fit(infos, y).modele
        sortie.setdefault("parametres", {})[n] = [float(m.intercept_[0]), *map(float, m.coef_[0])]
        print(n, np.round(sortie["parametres"][n], 3))
    (Path(RAPPORT) / "calibration.json").write_text(json.dumps(sortie, ensure_ascii=False, indent=1), encoding="utf-8")


if __name__ == "__main__":
    main()
