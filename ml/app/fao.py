"""Bilan hydrique FAO-56 et rendement relatif FAO-33, portés de lib/domain/{et0,crop_model}.dart.

Les formules et leurs limites sont expliquées dans docs/MODEL.md. Les calculs sont vectorisés :
une ligne = une saison (1er octobre -> 30 septembre), une colonne = un jour.
"""
from dataclasses import dataclass
from datetime import date

import numpy as np

JOURS = 366
SEUIL_BONNE_SAISON = 0.80


@dataclass(frozen=True)
class Sol:
    """Hypothèses par défaut, les mêmes que l'application (lib/core/constants.dart)."""
    profondeur_m: float = 1.0
    reserve_mm_par_m: float = 140.0
    kc_jachere: float = 0.3
    epuisement_initial: float = 1.0


@dataclass(frozen=True)
class Culture:
    code: str
    mois_semis: int
    jour_semis: int
    stades: tuple[int, int, int, int]
    kc_ini: float
    kc_mid: float
    kc_end: float
    zr_max: float
    p: float
    ky: float | None

    @property
    def cycle(self) -> int:
        return sum(self.stades)

    def rang_semis(self, annee_debut: int) -> int:
        """Nombre de jours entre le 1er octobre et le semis."""
        annee = annee_debut if self.mois_semis >= 10 else annee_debut + 1
        return (date(annee, self.mois_semis, self.jour_semis) - date(annee_debut, 10, 1)).days

    def kc(self, j):
        """Coefficient cultural au jour j du cycle (0 = semis) : plat, montée, plat, descente."""
        ini, dev, mid, late = self.stades
        return np.interp(j, [ini, ini + dev, ini + dev + mid, self.cycle],
                         [self.kc_ini, self.kc_mid, self.kc_mid, self.kc_end])


def _e0(t):
    return 0.6108 * np.exp(17.27 * t / (t + 237.3))


def rayonnement_extraterrestre(latitude, jour_annee):
    phi = np.radians(latitude)
    dr = 1 + 0.033 * np.cos(2 * np.pi / 365 * jour_annee)
    delta = 0.409 * np.sin(2 * np.pi / 365 * jour_annee - 1.39)
    ws = np.arccos(np.clip(-np.tan(phi) * np.tan(delta), -1, 1))
    return 24 * 60 / np.pi * 0.0820 * dr * (
        ws * np.sin(phi) * np.sin(delta) + np.cos(phi) * np.cos(delta) * np.sin(ws))


def et0_penman_monteith(tmax, tmin, rh, vent, rs, latitude, altitude, jour_annee):
    """Évapotranspiration de référence FAO-56 (mm/jour), flux de chaleur du sol nul."""
    tmoy = (tmax + tmin) / 2
    gamma = 0.000665 * 101.3 * ((293 - 0.0065 * altitude) / 293) ** 5.26
    delta = 4098 * _e0(tmoy) / (tmoy + 237.3) ** 2
    es = (_e0(tmax) + _e0(tmin)) / 2
    ea = np.clip(rh, 0, 100) / 100 * es
    rso = (0.75 + 2e-5 * altitude) * rayonnement_extraterrestre(latitude, jour_annee)
    rnl = 4.903e-9 * ((tmax + 273.16) ** 4 + (tmin + 273.16) ** 4) / 2 \
        * (0.34 - 0.14 * np.sqrt(ea)) * (1.35 * np.clip(rs / rso, 0.3, 1.0) - 0.35)
    rn = 0.77 * rs - rnl
    num = 0.408 * delta * rn + gamma * 900 / (tmoy + 273) * vent * (es - ea)
    return np.maximum(0, num / (delta + gamma * (1 + 0.34 * vent)))


def rendement_relatif(culture: Culture, pluie, et0, rang_semis, nb_jours, sol: Sol = Sol(), manque=None):
    """Simule chaque saison jour par jour, en culture pluviale. Renvoie (etc, eta, rendement relatif).

    `manque` : tableau (saisons, jours) facultatif, rempli avec l'eau qui manque chaque jour à la culture (mm).
    """
    n = len(pluie)
    taw = sol.reserve_mm_par_m * min(culture.zr_max, sol.profondeur_m)
    raw = culture.p * taw
    rang_semis = np.broadcast_to(rang_semis, n)
    fin = np.minimum(nb_jours, rang_semis + culture.cycle)
    dr = np.full(n, taw * sol.epuisement_initial)
    etc, eta = np.zeros(n), np.zeros(n)
    for i in range(int(fin.max())):
        dr = np.maximum(0, dr - pluie[:, i])
        en_cycle = (i >= rang_semis) & (i < fin)
        jour_etc = culture.kc(i - rang_semis) * et0[:, i]
        ks = np.where(dr <= raw, 1.0, np.maximum(0, (taw - dr) / (taw - raw)))
        jour_eta = ks * jour_etc
        etc += en_cycle * jour_etc
        eta += en_cycle * jour_eta
        if manque is not None:
            manque[:, i] = en_cycle * (jour_etc - jour_eta)
        dr = np.minimum(taw, dr + np.where(en_cycle, jour_eta, sol.kc_jachere * et0[:, i]))
    ry = np.full(n, np.nan) if culture.ky is None else np.clip(1 - culture.ky * (1 - eta / etc), 0, 1)
    return etc, eta, ry


def eau_du_sol(pluie, et0, sol: Sol = Sol()):
    """Part de la réserve du sol nu remplie au début de chaque jour (0 = sec, 1 = plein)."""
    taw = sol.reserve_mm_par_m * sol.profondeur_m
    dr = np.full(len(pluie), taw * sol.epuisement_initial)
    part = np.empty(pluie.shape)
    for i in range(pluie.shape[1]):
        part[:, i] = 1 - dr / taw
        dr = np.minimum(taw, np.maximum(0, dr - pluie[:, i]) + sol.kc_jachere * et0[:, i])
    return part
