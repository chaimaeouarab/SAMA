import numpy as np
import pytest

from app.calibration import calibrer
from entrainement.tester_recent import combler


def test_la_calibration_est_croissante_et_reste_une_probabilite():
    p = calibrer(np.linspace(0, 1, 101))
    assert (np.diff(p) >= 0).all() and p.min() > 0 and p.max() < 1


def test_une_valeur_manquante_reprend_la_veille():
    assert combler([100, -999, 120], "rad") == ([100, 100, 120], 1)


@pytest.mark.parametrize("ligne, variable", [([1, -999], "rain"), ([1, -999, -999, -999, -999], "rad"), ([-999, 1], "rad")])
def test_trop_de_valeurs_manquantes_arretent_le_test(ligne, variable):
    with pytest.raises(ValueError):
        combler(ligne, variable)
