"""Construit le jeu d'apprentissage : une ligne = (maille, saison, date de la question, culture).

Étiquette : « bonne saison » = rendement relatif FAO >= 80 %. C'est une SIMULATION à partir du climat réel,
pas un rendement observé. Les variables n'utilisent que ce qui est connu à la date de la question :
les saisons précédentes et les jours déjà écoulés de la saison en cours.
"""
import numpy as np

from app.donnees import cultures, mailles
from app.fao import JOURS, SEUIL_BONNE_SAISON, eau_du_sol, rendement_relatif

# Jours écoulés depuis le 1er octobre : 1er oct., 15 nov., 1er janv., 1er févr., 1er mars, 1er avril.
DATES = {0: "1er octobre", 45: "15 novembre", 92: "1er janvier", 123: "1er février", 151: "1er mars", 182: "1er avril"}
SAISONS_PASSEES_MIN = 10
PLUIE_UTILE = 243  # 1er octobre -> 31 mai

VARIABLES = ["freq_passee", "ry_passe_moyen", "ry_passe_ecart", "jour", "jours_avant_semis", "part_cycle",
             "kc_mid", "cycle", "zr_max", "p", "ky", "pluie_normale", "pluie_variation", "pluie_cumul",
             "pluie_ecart", "eau_sol", "eau_sol_ecart", "saison_precedente", "latitude", "altitude"]

REGIONS = {"boufakrane": "Saïs", "elhajeb": "Saïs", "sebaaaioun": "Saïs", "aintaoujdate": "Saïs",
           "kenitra": "Gharb", "sidislimane": "Gharb", "eljadida": "Doukkala", "zemamra": "Doukkala",
           "benimellal": "Tadla", "fquihbensalah": "Tadla", "taroudant": "Souss", "agadir": "Souss", "erfoud": "Erfoud"}


def _centre_reduit(x, ref):
    s = ref.std()
    return 0.0 if s < 1e-9 else float((x - ref.mean()) / s)


def cultures_distinctes():
    """Le blé dur a exactement les paramètres du blé tendre : le garder compterait deux fois les mêmes lignes."""
    vues, res = set(), []
    for c in cultures():
        cle = (c.mois_semis, c.jour_semis, c.stades, c.kc_ini, c.kc_mid, c.kc_end, c.zr_max, c.p, c.ky)
        if cle not in vues:
            vues.add(cle)
            res.append(c)
    return res


def _prolongement(m, i, k, c):
    """Référence physique : la saison réelle jusqu'au jour k, puis la suite de chaque saison passée."""
    pluie, et0 = m.pluie[:i].copy(), m.et0[:i].copy()
    pluie[:, :k], et0[:, :k] = m.pluie[i, :k], m.et0[i, :k]
    _, _, ry = rendement_relatif(c, pluie, et0, c.rang_semis(int(m.annees[i])), m.nb_jours[:i])
    return float((ry >= SEUIL_BONNE_SAISON).mean())


def construire(ms=None, premiere=SAISONS_PASSEES_MIN):
    """Renvoie (X, y, infos). `infos` est un tableau structuré pour les découpages et les références.

    `premiere` : rang de la première saison à prédire (les précédentes servent seulement de passé)."""
    X, y, infos = [], [], []
    cs = cultures_distinctes()
    for m in ms or mailles():
        region = REGIONS[m.lieux[0]]
        sol = eau_du_sol(m.pluie, m.et0)
        cumul = np.concatenate([np.zeros((len(m.annees), 1)), m.pluie.cumsum(axis=1)], axis=1)
        for c in cs:
            rangs = np.array([c.rang_semis(int(a)) for a in m.annees])
            _, _, ry = rendement_relatif(c, m.pluie, m.et0, rangs, m.nb_jours)
            bonne = ry >= SEUIL_BONNE_SAISON
            for i in range(premiere, len(m.annees)):
                normale = cumul[:i, PLUIE_UTILE]
                for k in DATES:
                    ecoule = k - rangs[i]
                    if ecoule >= c.cycle:
                        continue  # culture déjà récoltée : il n'y a plus rien à prédire
                    X.append([bonne[:i].mean(), ry[:i].mean(), ry[:i].std(), k, max(0, -ecoule),
                              max(0, ecoule) / c.cycle, c.kc_mid, c.cycle, c.zr_max, c.p, c.ky,
                              normale.mean(), normale.std() / normale.mean(), cumul[i, k],
                              _centre_reduit(cumul[i, k], cumul[:i, k]), sol[i, k],
                              _centre_reduit(sol[i, k], sol[:i, k]),
                              _centre_reduit(cumul[i - 1, PLUIE_UTILE], normale), m.latitude, m.altitude])
                    y.append(bonne[i])
                    infos.append((m.lieux[0], region, int(m.annees[i]), c.code, k, ecoule <= 0,
                                  bonne[:i].mean(), _prolongement(m, i, k, c)))
    infos = np.array(infos, dtype=[("maille", "U20"), ("region", "U20"), ("annee", int), ("culture", "U20"),
                                   ("jour", int), ("avant_semis", bool), ("freq", float), ("prolongement", float)])
    return np.array(X, float), np.array(y, int), infos
