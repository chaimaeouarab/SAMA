"""Réponses de /predire sur les vraies données NASA de Boufakrane (octobre 1984 -> septembre 2026)."""
import csv
import json
import string
from datetime import date

import pytest
from fastapi.testclient import TestClient

from app.contrat import Climat, Contexte, Langue
from app.donnees import DOSSIER
from app.main import app
from app.parcelle import Parcelle
from app.question import comprendre, trouver_culture
from app.langue import detecter
from app.reponse import CULTURES, TEXTES, Redacteur
from entrainement.corpus_intention import DOSSIER as PHRASES
from entrainement.tester_recent import FICHIER

FICHIER_PHRASES = PHRASES / "non_regression.csv"

client = TestClient(app)
NOMS = {"rain": "pluie", "tmin": "tMin", "tmax": "tMax", "rh": "humidite", "ws": "vent", "rad": "rayonnement"}
DEBUT = date(1984, 10, 1)
LIEU = {"latitude": 33.72, "longitude": -5.3, "altitude": 1377.2}


@pytest.fixture(scope="module")
def series():
    ancien = json.loads((DOSSIER / "nasa_power.json").read_text(encoding="utf-8"))["points"]["boufakrane"]["seasons"]
    recent = json.loads(FICHIER.read_text(encoding="utf-8"))["points"]["boufakrane"]
    return {n: [x / 10 for s in ancien[v] + recent[v][1:] for x in s] for v, n in NOMS.items()}


def couper(series, jusqu_au):
    n = (jusqu_au - DEBUT).days + 1
    return {v: s[:n] for v, s in series.items()}


def demander(series, question, langue="FRANCAIS", jusqu_au=date(2025, 10, 20), activites=(), superficie=None):
    r = client.post("/predire", json={"question": question, "langue": langue, "contexte": {
        "parcelle": {**LIEU, "superficie": superficie}, "donneesJusquAu": jusqu_au.isoformat(),
        "climat": {"debut": DEBUT.isoformat(), **couper(series, jusqu_au)}, "activites": list(activites)}})
    assert r.status_code == 200, r.text
    return r.json()


@pytest.mark.parametrize("texte, sujet, culture", [
    ("Quoi planter cette année ?", "choix", None),
    ("Est-ce que je plante du blé ?", "choix", "softwheat"),
    ("Quand semer l'orge ?", "date", "barley"),
    ("Combien d'eau pour la pomme de terre ?", "eau", "potato"),
    ("mais quand semer ?", "date", None),
    ("Combien d'eau pour le maïs ?", "eau", "maize"),
    ("Est-ce qu'il va pleuvoir ?", "pluie", None),
    ("What should I plant?", "choix", None),
    ("How much water do tomatoes need?", "eau", "tomato"),
    ("wach nzra3 l9am7 had l3am?", "choix", "softwheat"),
    ("شنو نزرع هاد العام؟", "choix", None),
    ("شحال ديال الما خاص البطاطا؟", "eau", "potato"),
    ("متى أزرع الشعير؟", "date", "barley"),
    ("ما هي المخاطر على القمح الصلب؟", "risque", "durumwheat"),
    ("Bonjour", "aide", None),
])
def test_comprendre(texte, sujet, culture):
    q = comprendre(texte)
    assert (q.sujet, q.culture) == (sujet, culture)


def test_la_conversation_garde_la_culture():
    h = [{"auteur": "AGRICULTEUR", "texte": "Est-ce que je plante des lentilles ?"}, {"auteur": "IA", "texte": "..."}]
    assert comprendre("Et combien d'eau ?", h).culture == "lentil"
    assert trouver_culture("الذرة الرفيعة") == "sorghum"


def test_avant_le_semis_on_conseille_une_culture_a_semer(series):
    r = demander(series, "Quoi planter ?")
    reco = r["recommandation"]
    assert date(2025, 10, 20) < date.fromisoformat(reco["dateSemis"]) <= date(2026, 9, 30)
    assert 0.5 <= reco["confiance"] < 1 and reco["besoinEau"] > 100
    assert "garantie" in r["reponse"]


@pytest.mark.parametrize("question", ["Quoi planter cette année ?", "Quand semer les petits pois ?",
                                      "Combien d'eau pour les petits pois ?"])
def test_apres_la_date_de_semis_on_explique_avant_de_parler_de_la_saison_suivante(series, question):
    r = demander(series, question, jusqu_au=date(2025, 12, 10))
    texte, reco = r["reponse"], r["recommandation"]
    assert reco["dateSemis"] == "2026-11-15" and reco["saisonSuivante"] is True
    assert "15 novembre 2025, est passée" in texte and "conseiller agricole" in texte
    assert texte.index("est passée") < texte.index("prochaine saison")
    if "2026" in texte:
        assert texte.index("prochaine saison") < texte.index("2026")


def test_avant_la_date_de_semis_aucune_explication(series):
    r = demander(series, "Quand semer les petits pois ?")
    assert r["recommandation"]["saisonSuivante"] is False and "est passée" not in r["reponse"]


def test_une_culture_trop_risquee_n_est_pas_recommandee(series):
    r = demander(series, "Je peux planter des tomates ?")
    assert r["recommandation"] is None and "ne le conseille pas" in r["reponse"]


def test_le_suivi_depend_de_la_saison_en_cours(series):
    semis = [{"type": "SEMIS", "culture": "softwheat", "date": "2025-11-20"}]
    r = demander(series, "Mon blé, quel risque ?", jusqu_au=date(2026, 3, 1), activites=semis)
    assert r["recommandation"]["dateSemis"] == "2025-11-20"
    debut = (date(2025, 10, 1) - DEBUT).days
    sec = {**series, "pluie": series["pluie"][:debut] + [0.0] * (len(series["pluie"]) - debut)}
    s = demander(sec, "Mon blé, quel risque ?", jusqu_au=date(2026, 3, 1), activites=semis)
    assert s["recommandation"]["confiance"] < min(0.1, r["recommandation"]["confiance"])


def test_une_culture_recoltee_n_est_plus_suivie(series):
    activites = [{"type": "SEMIS", "culture": "pea", "date": "2025-11-15"},
                 {"type": "RECOLTE", "culture": "pea", "date": "2026-02-20"}]
    r = demander(series, "Quel risque pour les petits pois ?", jusqu_au=date(2026, 2, 25), activites=activites)
    assert "semis du" not in r["reponse"]


def test_la_saison_en_cours_ne_compte_pas_comme_saison_passee(series):
    p = Parcelle(Contexte(parcelle=LIEU, climat=Climat(debut=DEBUT, **couper(series, date(2025, 10, 20)))))
    assert len(p.annees) == 41 and p.annees[-1] == 2024 and p.ecoules == 20


def test_une_pluie_manquante_ecarte_la_saison(series):
    pluie = [None if i == 400 else x for i, x in enumerate(series["pluie"])]
    p = Parcelle(Contexte(parcelle=LIEU, climat=Climat(debut=DEBUT, **{**series, "pluie": pluie})))
    assert 1985 not in p.annees and 1984 in p.annees


def test_la_superficie_donne_un_volume_total(series):
    assert "Pour vos" not in demander(series, "Combien d'eau pour les tomates ?")["reponse"]
    assert "Pour vos 2 ha" in demander(series, "Combien d'eau pour les tomates ?", superficie=2)["reponse"]


@pytest.mark.parametrize("question, extrait", [
    ("Bonjour", "Je vous aide"), ("zzz kkk www", "pas compris"), ("Quel est le prix du blé ?", "ne sais pas répondre"), ("Je plante des oliviers ?", "arbre"),
    ("Je plante des lentilles ?", "pas encore de donnée fiable"), ("Il va pleuvoir ?", "pas prévoir")])
def test_les_refus_sont_clairs(series, question, extrait):
    r = demander(series, question)
    assert extrait in r["reponse"] and r["recommandation"] is None


def test_non_regression():
    """Phrases réelles ou générées qui doivent toujours marcher. Plusieurs ressemblent à l'entraînement : pas une évaluation."""
    with open(FICHIER_PHRASES, encoding="utf-8", newline="") as f:
        lignes = list(csv.DictReader(f))
    assert {x["origine"] for x in lignes} == {"réelle", "générée"}
    rates = [(x["texte"], q) for x in lignes
             if ((q := comprendre(x["texte"])).sujet, q.culture) != (x["sujet"], x["culture"] or None)]
    assert not rates


def test_la_question_reelle_recoit_un_conseil(series):
    r = demander(series, "guliya shnu nqdr nzr3 had leam?", "DARIJA")
    assert r["recommandation"]["culture"] in CULTURES and r["suggestions"] == []


@pytest.mark.parametrize("question", ["Bonjour", "zzz kkk www", "Quel est le prix du blé ?"])
def test_sans_reponse_on_propose_des_questions(series, question):
    r = demander(series, question)
    assert 3 <= len(r["suggestions"]) <= 4 and r["recommandation"] is None
    for s in r["suggestions"]:
        suite = demander(series, s)
        assert suite["suggestions"] == [], s


def test_les_suggestions_gardent_la_culture_citee(series):
    assert all("Blé tendre" in s for s in demander(series, "Quel est le prix du blé ?")["suggestions"])
    # Pas de bouton sur une culture pour laquelle on n'a pas de donnée fiable.
    assert not any("Lentilles" in s for s in demander(series, "Quel est le prix des lentilles ?")["suggestions"])


@pytest.mark.parametrize("langue", list(Langue))
def test_sama_comprend_ses_propres_suggestions(langue):
    r = Redacteur(langue)
    rates = []
    for sujet in ("choix", "date", "eau", "risque", "pluie", "historique"):
        textes = [(r.t["q_" + sujet], None)]
        if "qc_" + sujet in r.t:
            textes += [(r.dire("qc_" + sujet, culture=r.nom(c)), c) for c in CULTURES]
        for t, c in textes:
            q = comprendre(t)
            # Une question en lettres latines doit rester dans la même langue (ou celle du compte en cas de doute).
            if (q.sujet, q.culture) != (sujet, c) or detecter(t) not in (None, langue.value):
                rates.append((t, q.sujet, q.culture, detecter(t)))
    assert not rates


def test_l_historique_vient_des_donnees(series):
    debut = (date(2015, 10, 1) - DEBUT).days
    mm = round(sum(series["pluie"][debut:debut + (date(2016, 6, 1) - date(2015, 10, 1)).days]))
    r = demander(series, "Combien de pluie en 2015-2016 ?")
    assert f"Saison 2015-2016 : {mm} mm" in r["reponse"] and "2014-2015" not in r["reponse"]
    assert "NASA" in r["reponse"] and r["recommandation"] is None
    # Une année seule touche deux saisons : on donne les deux.
    deux = demander(series, "Combien de pluie en 2015 ?")["reponse"]
    assert "2014-2015" in deux and "2015-2016" in deux
    assert "Saison 2024-2025" in demander(series, "Comment était la pluie l'année dernière ?")["reponse"]


def test_l_historique_donne_les_extremes_et_le_dit_quand_il_ne_sait_pas(series):
    r = demander(series, "Quelles sont les saisons les plus sèches depuis 1984 ?")["reponse"]
    assert "1984-1985" in demander(series, "Combien de pluie en 1984-1985 ?")["reponse"]
    assert "Les saisons les plus sèches" in r and r.count(" mm)") == 6
    assert "pas de données complètes pour 1970" in demander(series, "Combien de pluie en 1970 ?")["reponse"]


def test_une_saison_finie_compte_des_juin(series):
    assert "Saison 2025-2026" in demander(series, "Combien de pluie en 2025-2026 ?", jusqu_au=date(2026, 7, 15))["reponse"]
    assert "Saison 2025-2026" not in demander(series, "Combien de pluie en 2025-2026 ?", jusqu_au=date(2026, 3, 1))["reponse"]


def test_sans_donnees_climatiques():
    r = client.post("/predire", json={"question": "Quoi planter ?", "langue": "FRANCAIS",
                                      "contexte": {"parcelle": {"latitude": 33, "longitude": -5}}}).json()
    assert "pas assez de données" in r["reponse"]


def test_les_quatre_langues_ont_les_memes_phrases():
    def champs(t):
        return {k: {f for _, f, _, _ in string.Formatter().parse(v) if f} for k, v in t.items() if isinstance(v, str)}
    ref = champs(TEXTES["FRANCAIS"])
    assert all(champs(t) == ref and len(t["mois"]) == 12 and t["reviewed"] is False for t in TEXTES.values())
