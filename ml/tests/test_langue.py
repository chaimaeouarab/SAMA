import pytest
from fastapi.testclient import TestClient

from app.contrat import Langue
from app.langue import FICHIER, detecter, ecriture, normaliser
from app.main import app


def test_normaliser_efface_les_habitudes_d_ecriture():
    assert normaliser("Où est-ce que je SÈME, en 2026 ?") == "ou est ce que je seme en"
    assert normaliser("wach nzra3 l9am7?") == "wach nzra3 l9am7"
    assert normaliser("مَاذَا أَزْرَعُ؟") == "ماذا ازرع"


def test_ecriture():
    assert ecriture("شنو نزرع") == "arabe" and ecriture("chno nzra3") == "latin"


sans_modele = pytest.mark.skipif(not FICHIER.exists(), reason="aucun modèle de langue accepté (v1 refusé, voir ml/README.md)")


# Phrases simples et sans ambiguïté : un contrôle de bon fonctionnement, pas une évaluation.
@sans_modele
@pytest.mark.parametrize("texte, langue", [
    ("Est-ce que je peux planter du blé cette année ?", "FRANCAIS"),
    ("How much water do I need for my tomatoes?", "ANGLAIS"),
    ("واش نقدر نزرع القمح هاد العام ولا لا؟", "DARIJA"),
    ("wach n9der nzra3 l9am7 had l3am wla la?", "DARIJA"),
    ("ما هي كمية الماء التي يحتاجها القمح في هذا الموسم؟", "ARABE"),
])
def test_phrases_claires(texte, langue):
    assert detecter(texte) == langue


@pytest.mark.parametrize("texte", ["", "???", "2026"])
def test_sans_mot_on_ne_devine_pas(texte):
    assert detecter(texte) is None


@sans_modele
def test_endpoint_et_noms_du_contrat():
    r = TestClient(app).post("/detecter-langue", json={"texte": "How much water do I need for my tomatoes?"})
    assert r.status_code == 200 and Langue(r.json()["langue"]) is Langue.ANGLAIS
    assert TestClient(app).post("/detecter-langue", json={"texte": "?"}).json() == {"langue": None}
