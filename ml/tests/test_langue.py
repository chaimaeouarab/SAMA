import numpy as np
import pytest
from fastapi.testclient import TestClient

from app.contrat import Langue
from app.langue import detecter, ecriture, normaliser, unifier_article
from app.main import app
from entrainement.langue_v2 import choisir_seuil, morceaux
from entrainement.tester_langue import evaluer


def test_normaliser_efface_les_habitudes_d_ecriture():
    assert normaliser("Où est-ce que je SÈME, en 2026 ?") == "ou est ce que je seme en"
    assert normaliser("wach nzra3 l9am7?") == "wach nzra3 l9am7"
    assert normaliser("مَاذَا أَزْرَعُ؟") == "ماذا ازرع"


def test_ecriture():
    assert ecriture("شنو نزرع") == "arabe" and ecriture("chno nzra3") == "latin"


def test_article_uniformise():
    assert unifier_article("القمح لقمح") == "قمح قمح"
    assert unifier_article("اللي الذي لي لا") == "اللي الذي لي لا"


def test_morceaux_garde_tous_les_mots():
    t = " ".join(map(str, range(30)))
    assert " ".join(morceaux([t])) == t and max(len(m.split()) for m in morceaux([t])) <= 8


def test_seuil_de_doute_pese_les_groupes_a_egalite():
    g = np.array(["a"] * 98 + ["b"] * 2)
    marges, justes = np.linspace(2, 1, 100), np.array([True] * 98 + [False] * 2)
    r = choisir_seuil([marges], [justes], [g])
    assert r["justes"] >= 0.98 and r["par_groupe"]["b"]["acceptees"] == 0


# Phrases simples et sans ambiguïté : un contrôle de bon fonctionnement, pas une évaluation.
@pytest.mark.parametrize("texte, langue", [
    ("Est-ce que je peux planter du blé cette année ?", "FRANCAIS"),
    ("How much water do I need for my tomatoes?", "ANGLAIS"),
    ("wach n9der nzra3 l9am7 had l3am wla la?", "DARIJA"),
])
def test_phrases_claires(texte, langue):
    assert detecter(texte) == langue


@pytest.mark.parametrize("texte", ["واش نقدر نزرع القمح هاد العام ولا لا؟", "ما هي كمية الماء التي يحتاجها القمح؟"])
def test_en_lettres_arabes_on_ne_devine_pas(texte):
    assert detecter(texte) is None


def test_final_compte_les_doutes_comme_des_erreurs_et_suit_la_langue_du_compte():
    r = evaluer([{"texte": "How much water do I need for my tomatoes?", "langue": "ANGLAIS"},
                 {"texte": "2026 ?", "langue": "FRANCAIS"},
                 {"texte": "شنو نزرع؟", "langue": "DARIJA"}])
    assert r["lettres_latines"]["ANGLAIS"]["part"] == 1 and r["lettres_latines"]["FRANCAIS"]["part"] == 0
    assert r["lettres_arabes"]["DARIJA"] == {"n": 1, "compte_DARIJA": 1, "compte_ARABE": 0, "compte_FRANCAIS": 1,
                                             "compte_ANGLAIS": 1}
    assert not r["reussi"]


@pytest.mark.parametrize("texte", ["", "???", "2026"])
def test_sans_mot_on_ne_devine_pas(texte):
    assert detecter(texte) is None


def test_endpoint_et_noms_du_contrat():
    r = TestClient(app).post("/detecter-langue", json={"texte": "How much water do I need for my tomatoes?"})
    assert r.status_code == 200 and Langue(r.json()["langue"]) is Langue.ANGLAIS
    assert TestClient(app).post("/detecter-langue", json={"texte": "?"}).json() == {"langue": None}
