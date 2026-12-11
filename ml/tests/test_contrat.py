from fastapi.testclient import TestClient

from app.contrat import DemandePrediction
from app.main import app

client = TestClient(app)


def demande(**climat):
    """Même forme que le JSON vérifié côté Java par IaClientContratTest."""
    serie = {"debut": "2026-01-01", "pluie": [3.5, None, 0.0], "tMin": [5, None, 6], "tMax": [15, None, 16],
             "humidite": [70, None, None], "vent": [2, None, 2.5], "rayonnement": [10, None, 11]}
    return {"question": "Quoi planter ?", "langue": "DARIJA", "contexte": {
        "parcelle": {"latitude": 33.72, "longitude": -5.3, "altitude": None, "superficie": None},
        "donneesJusquAu": "2026-12-08", "climat": {**serie, **climat},
        "saisonEnCours": {"anneeDebut": 2026}, "activites": [], "historique": []}}


def test_les_valeurs_manquantes_restent_vides():
    d = DemandePrediction.model_validate(demande())
    assert d.contexte.climat.pluie == [3.5, None, 0.0]
    assert d.contexte.donneesJusquAu.isoformat() == "2026-12-08"


def test_des_series_de_longueurs_differentes_sont_refusees():
    assert client.post("/predire", json=demande(pluie=[1.0])).status_code == 422


def test_une_langue_inconnue_est_refusee():
    assert client.post("/synthese", json={"texte": "x", "langue": "ESPAGNOL"}).status_code == 422


def test_ce_qui_n_est_pas_pret_le_dit():
    assert client.get("/sante").status_code == 200
    assert client.post("/predire", json=demande()).status_code == 501
    assert client.post("/detecter-langue", json={"texte": "salam"}).status_code == 501
