import io
import os
import wave

import pytest
from fastapi.testclient import TestClient

from app import voix
from app.main import app

client = TestClient(app)
TEXTES = {
    "FRANCAIS": "Il manque 900 m³ par hectare.",
    "ANGLAIS": "About 400 mm of water is needed.",
    "ARABE": "نقص الماء في شهر أبريل.",
    "DARIJA": "شنو نزرع هاد العام؟",
}


def test_les_unites_sont_lisibles_a_voix_haute():
    assert voix.pour_l_oreille("Depuis le 1er octobre, 91 mm, 900 m³, 2 ha.", "FRANCAIS") == \
        "Depuis le premier octobre, 91 millimètres, 900 mètres cubes, 2 hectares."
    assert voix.pour_l_oreille("ڭاع 90 ملم", "DARIJA") == "قاع 90 مليمتر"


def test_en_arabe_les_milliers_sont_ecrits_en_lettres():
    assert voix.pour_l_oreille("15 نونبر 2027.", "DARIJA") == "15 نونبر ألفين و 27."
    assert voix.pour_l_oreille("4900 متر، 12000، 700", "ARABE") == "4 آلاف و 900 متر، 12 ألف، 700"
    assert voix.pour_l_oreille("15 novembre 2027", "FRANCAIS") == "15 novembre 2027"


def test_sans_voix_installee_le_service_le_dit(monkeypatch):
    monkeypatch.setattr(voix, "_voix", {})
    monkeypatch.delenv("SAMA_VOIX", raising=False)
    assert client.post("/synthese", json={"texte": "Bonjour", "langue": "FRANCAIS"}).status_code == 503


def test_un_texte_vide_est_refuse():
    assert client.post("/synthese", json={"texte": "  ", "langue": "FRANCAIS"}).status_code == 422


@pytest.mark.skipif(not os.environ.get("SAMA_VOIX"), reason="voix non installées (SAMA_VOIX)")
@pytest.mark.parametrize("langue", TEXTES)
def test_chaque_langue_produit_un_vrai_son(langue):
    r = client.post("/synthese", json={"texte": TEXTES[langue], "langue": langue})
    assert r.status_code == 200 and r.headers["content-type"] == "audio/wav"
    with wave.open(io.BytesIO(r.content)) as w:
        assert 0.8 < w.getnframes() / w.getframerate() < 10
        assert max(w.readframes(w.getnframes())) > 0
