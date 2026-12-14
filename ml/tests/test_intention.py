import hashlib
import random

import numpy as np
import pytest

from app.donnees import _json
from app.intention import FICHIER, classer, plier, preparer
from app.question import DARIJA_LATINE, trouver_culture
from entrainement.corpus_intention import Phrase, developper, lire
from entrainement.intention import choisir_seuil, compter
from entrainement.tester_intention import SUJETS, evaluer


def test_le_modele_est_celui_qui_a_ete_fige():
    """Figé le 14/12/2026, avant le test final. Un autre modèle demande une nouvelle évaluation."""
    assert hashlib.sha256(FICHIER.read_bytes()).hexdigest() == "ab7692fc8879331b1276d6a0504ec3f1b328e15a32fb774d4efa7e137c63e360"


def test_les_ecritures_de_la_darija_se_rapprochent():
    assert plier("shnu") == plier("chnou") == plier("chnnu") == "chnu"
    assert preparer("L9am7 f 2015", True) == preparer("lqamh f 2019", True)


@pytest.mark.parametrize("texte, culture", [
    ("lgmh", "softwheat"), ("l9am7", "softwheat"), ("gm7", "softwheat"), ("lbtata", "potato"), ("matisha", "tomato"),
    ("lful", "fava"), ("cha3ir", "barley"), ("della7", "watermelon"),
    # Mots proches qui ne sont pas des cultures.
    ("ch3ri twil", None), ("lmatch lbare7", None), ("lkarama", None), ("chems skhouna", None), ("a full season", None)])
def test_cultures_en_darija_latine(texte, culture):
    assert trouver_culture(texte) == culture


def test_chaque_nom_darija_donne_sa_culture():
    codes = {c["id"] for c in _json("crops.json")}
    for code, noms in DARIJA_LATINE.items():
        assert code in codes
        assert {n: trouver_culture(n) for n in noms.split()} == {n: code for n in noms.split()}


def test_sans_mot_connu_on_doute():
    assert classer("") == (None, []) and classer("؟؟؟") == (None, [])
    assert classer("zzz kkk www")[0] is None


def test_developper_ne_laisse_aucune_marque():
    r = developper("date", "FRANCAIS", "latin", "{quand|kan} semer C {demain|}", random.Random(1))
    assert len(r) == 4 and not any(c in p.texte for p in r for c in "{|}") and not any(" C" in p.texte for p in r)


def test_aucune_phrase_de_validation_dans_les_modeles_d_entrainement():
    train = {preparer(t, True) for f in ("entrainement.txt", "entrainement_2.txt") for *_, t in lire(f)}
    val = {preparer(t, True) for f in ("validation.txt", "validation_courante.txt") for *_, t in lire(f)}
    assert not train & val


def test_seuil_limite_les_erreurs_avec_assurance():
    marges = np.array([4.0, 3.0, 2.0, 1.0])
    justes = np.array([True, True, False, True])
    assert choisir_seuil(marges, justes, np.ones(4), 0.0) == 3.0
    assert choisir_seuil(marges, justes, np.ones(4), 0.25) == 1.0


def test_compter_pese_les_groupes_a_egalite():
    q = [Phrase(str(i), "eau", "FRANCAIS", "latin", "ia") for i in range(3)] + [Phrase("x", "date", "FRANCAIS", "latin", "ia")]
    r = compter(q, ["eau", "eau", None, "eau"])
    assert r["justes"] == pytest.approx(1 / 3) and r["erreurs"] == pytest.approx(1 / 2)


def test_final_compte_les_precisions_a_part():
    """Phrases inventées ici : le vrai fichier de test n'est jamais ouvert par les tests."""
    def q(texte, sujet):
        return {"texte": texte, "langue": "FRANCAIS", "ecriture": "latine", "sujet": sujet}
    r = evaluer([q("Quand semer le blé ?", "QUAND_SEMER"), q("zzz kkk www", "EAU"), q("Quand semer le blé ?", "EAU")])
    assert (r["tableau"]["Ensemble"]["modèle"]["justes"], r["tableau"]["Ensemble"]["modèle"]["precisions"],
            r["tableau"]["Ensemble"]["modèle"]["erreurs"]) == (1, 1, 1)
    assert not r["reussi"] and len(SUJETS) == 8
