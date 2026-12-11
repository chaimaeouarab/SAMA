import dataclasses

import numpy as np
import pytest

import entrainement.jeu as jeu
from app.donnees import mailles


@pytest.fixture(scope="module")
def une_maille():
    return next(m for m in mailles() if "boufakrane" in m.lieux)


def construire_avec(monkeypatch, m):
    monkeypatch.setattr(jeu, "mailles", lambda: [m])
    monkeypatch.setattr(jeu, "cultures_distinctes", lambda c=jeu.cultures_distinctes(): c[:2])
    return jeu.construire()


def test_aucune_information_du_futur(monkeypatch, une_maille):
    """Changer tout ce qui suit la date de la question ne doit changer ni les variables ni les références."""
    i, k = 20, 92
    annee = int(une_maille.annees[i])
    X, _, infos = construire_avec(monkeypatch, une_maille)
    pluie, et0 = une_maille.pluie.copy(), une_maille.et0.copy()
    pluie[i, k:], et0[i, k:] = 50, 0.1
    pluie[i + 1:], et0[i + 1:] = 50, 0.1
    X2, _, infos2 = construire_avec(monkeypatch, dataclasses.replace(une_maille, pluie=pluie, et0=et0))
    connu = (infos["annee"] < annee) | ((infos["annee"] == annee) & (infos["jour"] <= k))
    assert connu.sum() > 100
    np.testing.assert_allclose(X[connu], X2[connu])
    np.testing.assert_array_equal(infos[connu], infos2[connu])


def test_au_1er_octobre_le_prolongement_est_la_frequence_passee(monkeypatch, une_maille):
    _, _, infos = construire_avec(monkeypatch, une_maille)
    debut = infos[infos["jour"] == 0]
    # Seul le jour de semis peut différer d'un jour (année bissextile).
    assert np.abs(debut["freq"] - debut["prolongement"]).mean() < 0.02


def test_les_cultures_identiques_ne_comptent_qu_une_fois():
    codes = [c.code for c in jeu.cultures_distinctes()]
    assert "softwheat" in codes and "durumwheat" not in codes and len(codes) == 16
