"""Lecture des vraies données : cultures (crops.json) et saisons NASA POWER (nasa_power.json)."""
import json
import os
from dataclasses import dataclass
from datetime import date, timedelta
from pathlib import Path

import numpy as np

from app.fao import JOURS, Culture, et0_penman_monteith

DOSSIER = Path(os.environ.get("SAMA_DONNEES", Path(__file__).resolve().parents[2] / "assets" / "data"))


@dataclass(frozen=True)
class Maille:
    """Saisons d'une maille NASA. Les tableaux ont une ligne par saison ; la colonne 366 reste à 0 hors bissextile."""
    lieux: tuple[str, ...]
    latitude: float
    longitude: float
    altitude: float
    annees: np.ndarray
    nb_jours: np.ndarray
    pluie: np.ndarray
    et0: np.ndarray


def _json(nom):
    return json.loads((DOSSIER / nom).read_text(encoding="utf-8"))


def cultures(recommandables=True) -> list[Culture]:
    """Cultures annuelles. Par défaut, seulement celles qui ont un Ky : les autres n'ont pas de rendement calculable."""
    res = []
    for c in _json("crops.json"):
        m = c.get("model")
        if not m or (recommandables and m["ky"] is None):
            continue
        s, k = m["stages"], m["kc"]
        res.append(Culture(c["id"], m["sow"]["month"], m["sow"]["day"], (s["ini"], s["dev"], s["mid"], s["late"]),
                           k["ini"], k["mid"], k["end"], m["zrMax"], m["p"], m["ky"]))
    return res


def mailles() -> list[Maille]:
    """Séries distinctes : les lieux d'une même maille NASA ont des données identiques et ne comptent qu'une fois."""
    d = _json("nasa_power.json")
    groupes: dict[str, list[str]] = {}
    for nom, p in d["points"].items():
        groupes.setdefault(json.dumps(p["seasons"]), []).append(nom)
    return [_maille(tuple(noms), d["points"][noms[0]], d["years"][0]) for noms in groupes.values()]


def _maille(lieux, p, premiere_annee) -> Maille:
    s = p["seasons"]
    n = len(s["rain"])
    annees = premiere_annee + np.arange(n)
    nb_jours = np.array([len(x) for x in s["rain"]])
    v = {}
    for nom, lignes in s.items():
        t = np.zeros((n, JOURS))
        for i, ligne in enumerate(lignes):
            # L'entraînement exige des saisons complètes : mieux vaut s'arrêter que remplacer une valeur en silence.
            if -999 in ligne:
                raise ValueError(f"valeur manquante : {lieux[0]}, {nom}, saison {annees[i]}")
            attendu = (date(int(annees[i]) + 1, 10, 1) - date(int(annees[i]), 10, 1)).days
            if len(ligne) != attendu:
                raise ValueError(f"saison incomplète : {lieux[0]}, {nom}, saison {annees[i]}")
            t[i, :len(ligne)] = np.array(ligne) / 10
        v[nom] = t
    jour_annee = np.array([[(date(int(a), 10, 1) + timedelta(j)).timetuple().tm_yday for j in range(JOURS)]
                           for a in annees])
    et0 = et0_penman_monteith(v["tmax"], v["tmin"], v["rh"], v["ws"], v["rad"],
                              p["srcLat"], p["elev"], jour_annee)
    et0[np.arange(JOURS) >= nb_jours[:, None]] = 0
    return Maille(lieux, p["srcLat"], p["srcLon"], p["elev"], annees, nb_jours, v["rain"], et0)
