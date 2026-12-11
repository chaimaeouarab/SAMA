import numpy as np
import pytest

from app.donnees import cultures, mailles
from app.fao import rendement_relatif


@pytest.fixture(scope="module")
def donnees():
    return {l: m for m in mailles() for l in m.lieux}, {c.code: c for c in cultures(recommandables=False)}


def simuler(donnees, lieu, code, annee):
    m, c = donnees[0][lieu], donnees[1][code]
    i = int(np.flatnonzero(m.annees == annee)[0])
    return m, i, rendement_relatif(c, m.pluie[[i]], m.et0[[i]], c.rang_semis(annee), m.nb_jours[[i]])


def test_exemple_de_model_md(donnees):
    """docs/MODEL.md §10 : blé tendre, Boufakrane, saison 1994-95."""
    m, i, (etc, eta, ry) = simuler(donnees, "boufakrane", "softwheat", 1994)
    assert m.pluie[i, :243].sum() == pytest.approx(293.2, abs=0.1)
    assert m.et0[i, 0] == pytest.approx(2.911, abs=0.005)
    assert m.et0[i].sum() == pytest.approx(1333.2, abs=0.5)
    assert etc[0] == pytest.approx(400.1, abs=0.5)
    assert eta[0] == pytest.approx(238.9, abs=0.5)
    assert ry[0] == pytest.approx(0.597, abs=0.002)


def test_saison_la_plus_humide(donnees):
    _, _, (_, _, ry) = simuler(donnees, "boufakrane", "softwheat", 2009)
    assert ry[0] == pytest.approx(0.936, abs=0.002)


def test_sans_pluie_le_rendement_est_nul(donnees):
    m, c = donnees[0]["boufakrane"], donnees[1]["softwheat"]
    _, eta, ry = rendement_relatif(c, np.zeros((1, 366)), m.et0[[0]], 45, np.array([365]))
    assert eta[0] == 0 and ry[0] == 0


def test_treize_series_distinctes_et_dix_sept_cultures(donnees):
    ms = mailles()
    assert len(ms) == 13 and sum(len(m.lieux) for m in ms) == 15
    assert all(len(m.annees) == 40 and m.annees[0] == 1984 and m.annees[-1] == 2023 for m in ms)
    assert len(cultures()) == 17


def test_le_jour_de_semis_suit_les_annees_bissextiles(donnees):
    mais = donnees[1]["maize"]
    assert mais.rang_semis(2023) == mais.rang_semis(2022) + 1
