"""Calculs pour la parcelle de l'agriculteur, à partir des séries NASA envoyées par le backend.

Avant le semis : fréquence des bonnes saisons passées à cet endroit (aucun modèle ne fait nettement mieux, voir rapport/).
Après le semis : simulation FAO prolongée, corrigée par la régression logistique figée.
"""
from dataclasses import dataclass, replace
from datetime import date, timedelta

import numpy as np

from app.calibration import calibrer
from app.contrat import Contexte
from app.fao import JOURS, SEUIL_BONNE_SAISON, Culture, et0_penman_monteith, rendement_relatif

SAISONS_MIN = 10
REPRISE_MAX = 3  # jours de suite pour lesquels on reprend la valeur de la veille (jamais pour la pluie)
PLUIE_UTILE = 243  # 1er octobre -> 31 mai


class DonneesInsuffisantes(Exception):
    pass


@dataclass(frozen=True)
class Avis:
    culture: Culture
    date_semis: date
    suivi: bool  # True = culture déjà semée cette saison
    proba: float
    besoin_mm: float  # besoin total de la culture (ETc), moyenne
    manque_mm: float  # eau qui manque sans irrigation, moyenne (à partir d'aujourd'hui pour un suivi)
    mois_critique: int | None  # mois où il manque le plus d'eau
    date_passee: date | None = None  # date de référence de cette saison, si elle est passée (date_semis = la suivante)


def annee_saison(d: date) -> int:
    return d.year if d.month >= 10 else d.year - 1


def _reprendre(v):
    """Comble avec la valeur de la veille, REPRISE_MAX jours de suite au plus ; le reste demeure inconnu (NaN)."""
    v, suite = v.copy(), 0
    for j in range(1, len(v)):
        suite = suite + 1 if np.isnan(v[j]) else 0
        if 0 < suite <= REPRISE_MAX:
            v[j] = v[j - 1]
    return v


class Parcelle:
    def __init__(self, contexte: Contexte):
        c = contexte.climat
        if c is None or not c.pluie:
            raise DonneesInsuffisantes
        pluie = np.array(c.pluie, float)
        autres = [_reprendre(np.array(s, float)) for s in (c.tMax, c.tMin, c.humidite, c.vent, c.rayonnement)]
        jours = [c.debut + timedelta(i) for i in range(len(pluie))]
        # Altitude absente (ancienne parcelle) : pression au niveau de la mer ; l'effet sur l'ET0 est de quelques %.
        et0 = et0_penman_monteith(*autres, contexte.parcelle.latitude, contexte.parcelle.altitude or 0.0,
                                  np.array([d.timetuple().tm_yday for d in jours]))
        connu = ~(np.isnan(pluie) | np.isnan(et0))
        if not connu.any():
            raise DonneesInsuffisantes
        dernier = int(np.flatnonzero(connu)[-1])
        self.jusqu_au = jours[dernier]
        self.annee = annee_saison(self.jusqu_au)

        annees, lignes_pluie, lignes_et0 = [], [], []
        for a in range(c.debut.year, self.annee):
            i, n = (date(a, 10, 1) - c.debut).days, (date(a + 1, 10, 1) - date(a, 10, 1)).days
            # Une saison avec un jour manquant est écartée : on ne remplace jamais une pluie inconnue par 0.
            if i >= 0 and connu[i:i + n].all():
                annees.append(a)
                lignes_pluie.append(np.pad(pluie[i:i + n], (0, JOURS - n)))
                lignes_et0.append(np.pad(et0[i:i + n], (0, JOURS - n)))
        if len(annees) < SAISONS_MIN:
            raise DonneesInsuffisantes
        self.annees, self.pluie, self.et0 = np.array(annees), np.array(lignes_pluie), np.array(lignes_et0)
        self.nb_jours = np.array([(date(a + 1, 10, 1) - date(a, 10, 1)).days for a in annees])

        # Saison en cours : utilisable seulement si aucun jour ne manque depuis le 1er octobre.
        debut = (date(self.annee, 10, 1) - c.debut).days
        self.ecoules = dernier + 1 - debut
        self.suivi_possible = bool(connu[debut:dernier + 1].all())
        self.pluie_cours, self.et0_cours = pluie[debut:dernier + 1], et0[debut:dernier + 1]

    def pluie_saison(self):
        """(mm tombés depuis le 1er octobre, normale à la même date), ou None hors saison des pluies."""
        if not self.suivi_possible or self.ecoules > PLUIE_UTILE:
            return None
        return float(self.pluie_cours.sum()), float(self.pluie[:, :self.ecoules].sum(axis=1).mean())

    def pluies_passees(self) -> dict[int, float]:
        """{année de début: mm du 1er octobre au 31 mai}, saisons finies et sans jour manquant seulement."""
        def duree(a):
            return (date(a + 1, 6, 1) - date(a, 10, 1)).days
        res = {int(a): float(p[:duree(int(a))].sum()) for a, p in zip(self.annees, self.pluie)}
        if self.suivi_possible and self.ecoules >= duree(self.annee):  # entre juin et septembre, la saison est déjà finie
            res[self.annee] = float(self.pluie_cours[:duree(self.annee)].sum())
        return res

    def avant_semis(self, c: Culture) -> Avis:
        rangs = np.array([c.rang_semis(int(a)) for a in self.annees])
        manque = np.zeros(self.pluie.shape)
        etc, _, ry = rendement_relatif(c, self.pluie, self.et0, rangs, self.nb_jours, manque=manque)
        bonnes, n = int((ry >= SEUIL_BONNE_SAISON).sum()), len(ry)
        semis = date(self.annee, 10, 1) + timedelta(c.rang_semis(self.annee))
        passee = None
        if semis <= self.jusqu_au:
            passee, semis = semis, date(self.annee + 1, 10, 1) + timedelta(c.rang_semis(self.annee + 1))
        # (k+1)/(n+2) : ne jamais annoncer 0 % ni 100 % à partir d'une quarantaine de saisons.
        return Avis(c, semis, False, (bonnes + 1) / (n + 2), float(etc.mean()), float(manque.sum(axis=1).mean()),
                    _mois_critique(manque), passee)

    def apres_semis(self, c: Culture, semis: date) -> Avis | None:
        """Suivi d'une culture semée cette saison. None si ce n'est pas possible (cycle terminé, données absentes)."""
        rang = (semis - date(self.annee, 10, 1)).days
        k = self.ecoules
        if not self.suivi_possible or rang < 0 or semis > self.jusqu_au or k >= rang + c.cycle:
            return None
        c = replace(c, mois_semis=semis.month, jour_semis=semis.day)
        pluie, et0 = self.pluie.copy(), self.et0.copy()
        pluie[:, :k], et0[:, :k] = self.pluie_cours, self.et0_cours
        manque = np.zeros(pluie.shape)
        etc, _, ry = rendement_relatif(c, pluie, et0, rang, self.nb_jours, manque=manque)
        manque[:, :k] = 0  # l'eau qui a déjà manqué ne se rattrape pas
        return Avis(c, semis, True, float(calibrer((ry >= SEUIL_BONNE_SAISON).mean())), float(etc.mean()),
                    float(manque.sum(axis=1).mean()), _mois_critique(manque))


def _mois_critique(manque) -> int | None:
    if manque.sum(axis=1).mean() < 10:
        return None
    par_mois = np.zeros(13)
    for j, mm in enumerate(manque.mean(axis=0)):
        par_mois[(date(2023, 10, 1) + timedelta(j)).month] += mm
    return int(par_mois.argmax())
