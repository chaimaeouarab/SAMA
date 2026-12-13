"""Compose la réponse : phrases modèles (textes.json) remplies avec les chiffres calculés. Aucun texte généré."""
import json
from datetime import date
from pathlib import Path

from app.contrat import DemandePrediction, Langue
from app.donnees import _json, cultures
from app.parcelle import Avis, DonneesInsuffisantes, Parcelle
from app.question import comprendre

TEXTES = json.loads((Path(__file__).parent / "textes.json").read_text(encoding="utf-8"))
CLE_NOM = {Langue.DARIJA: "dar", Langue.ARABE: "ar", Langue.FRANCAIS: "fr", Langue.ANGLAIS: "en"}
CATALOGUE = {c["id"]: c for c in _json("crops.json")}
CULTURES = {c.code: c for c in cultures()}
# En dessous d'une saison sur deux, on ne conseille pas la culture : on le dit. Seuil produit, confirmé le 11/12/2026.
SEUIL_CONSEIL = 0.5


def _dizaine(x):
    return int(round(x / 10) * 10)


class Redacteur:
    def __init__(self, langue: Langue):
        self.t, self.cle = TEXTES[langue.value], CLE_NOM[langue]

    def nom(self, code):
        return CATALOGUE[code]["names"][self.cle]

    def date(self, d: date):
        return f"{d.day} {self.t['mois'][d.month - 1]} {d.year}"

    def dire(self, cle, **valeurs):
        return self.t[cle].format(**valeurs)

    def avis(self, cle, a: Avis):
        valeurs = {"culture": self.nom(a.culture.code), "x": round(a.proba * 10), "date": self.date(a.date_semis)}
        return self.dire(cle, **valeurs)

    def passee(self, a: Avis):
        return self.dire("passee", culture=self.nom(a.culture.code), date=self.date(a.date_passee))

    def risque(self, a: Avis):
        if a.mois_critique is None:
            return self.t["risque_faible"]
        return self.dire("risque_mois", mois=self.t["mois"][a.mois_critique - 1])

    def eau(self, a: Avis, superficie):
        phrases = [self.dire("eau_besoin", culture=self.nom(a.culture.code), mm=_dizaine(a.besoin_mm))]
        mm = _dizaine(a.manque_mm)
        if mm < 10:
            return [*phrases, self.t["eau_suffit"]]
        # 1 mm = 10 m³ par hectare.
        phrases.append(self.dire("eau_manque_suivi" if a.suivi else "eau_manque", mm=mm, m3=mm * 10))
        if superficie:
            phrases.append(self.dire("eau_parcelle", ha=f"{superficie:g}", m3=round(mm * 10 * superficie)))
        return phrases

    def pluie(self, p: Parcelle):
        s = p.pluie_saison()
        return [] if s is None else [self.dire("saison", mm=round(s[0]), normale=round(s[1]), date=self.date(p.jusqu_au))]


def _semis_en_cours(activites, p: Parcelle) -> list[Avis]:
    """Cultures semées cette saison et pas encore récoltées, la plus récente d'abord."""
    lignes = [(a["type"], a["culture"], date.fromisoformat(str(a["date"]))) for a in activites]
    res = []
    for type_, code, d in lignes:
        recoltee = any(t == "RECOLTE" and c == code and r > d for t, c, r in lignes)
        if type_ == "SEMIS" and code in CULTURES and not recoltee:
            avis = p.apres_semis(CULTURES[code], d)
            if avis:
                res.append(avis)
    return sorted(res, key=lambda a: a.date_semis, reverse=True)


def _choisir(r: Redacteur, p: Parcelle):
    """« Quoi planter ? » : les cultures à semer d'ici la fin de la saison, sinon la saison suivante."""
    tous = sorted((p.avant_semis(c) for c in CULTURES.values()), key=lambda a: -a.proba)
    if tous[0].proba < SEUIL_CONSEIL:
        return [r.avis("aucune", tous[0])], None
    surs = [a for a in tous if a.proba >= SEUIL_CONSEIL]
    bientot = [a for a in surs if a.date_semis <= date(p.annee + 1, 9, 30)]
    choix, *autres = bientot or surs
    # La culture conseillée est citée en premier : « et combien d'eau ? » s'y rapportera.
    phrases = [r.avis("conseil", choix)]
    if not bientot:
        phrases.append(r.t["rien_bientot"])
    if autres:
        phrases.append(r.dire("autres", liste=r.t["separateur"].join(r.avis("element", a) for a in autres[:2])))
    return [*phrases, r.risque(choix)], choix


def repondre(demande: DemandePrediction) -> dict:
    r = Redacteur(demande.langue)
    ctx = demande.contexte

    def sans_conseil(texte):
        return {"reponse": texte, "recommandation": None}

    q = comprendre(demande.question, ctx.historique)
    if q.sujet is None:
        return sans_conseil(r.t["pas_compris"])
    if q.culture and not CATALOGUE[q.culture]["annual"]:
        return sans_conseil(r.dire("arbre", culture=r.nom(q.culture)))
    if q.culture and q.culture not in CULTURES:
        return sans_conseil(r.dire("sans_parametre", culture=r.nom(q.culture)))
    try:
        p = Parcelle(ctx)
    except DonneesInsuffisantes:
        return sans_conseil(r.t["donnees_insuffisantes"])
    if q.sujet == "pluie":
        return sans_conseil(" ".join([r.t["pas_de_meteo"], *r.pluie(p)]))

    a = None
    if q.culture or q.sujet != "choix":  # « quoi planter ? » ne parle pas de la culture déjà en place
        a = next((s for s in _semis_en_cours(ctx.activites, p) if q.culture in (None, s.culture.code)), None)
    if a is None and q.culture:
        a = p.avant_semis(CULTURES[q.culture])

    if a is None:
        phrases, a = _choisir(r, p)
        if a and q.sujet == "eau":
            phrases = [r.avis("conseil", a), *r.eau(a, ctx.parcelle.superficie)]
    elif q.sujet == "eau":
        phrases = r.eau(a, ctx.parcelle.superficie)
    elif a.suivi:
        phrases = [r.avis("suivi", a), *r.pluie(p), r.risque(a)]
    elif q.sujet == "date":
        phrases = [r.avis("date", a), r.avis("bilan", a)]
    else:
        phrases = [r.avis("bilan", a), r.risque(a),
                   r.avis("conseil_oui" if a.proba >= SEUIL_CONSEIL else "conseil_non", a)]

    conseille = a is not None and (a.suivi or a.proba >= SEUIL_CONSEIL)
    if a and a.date_passee and (conseille or q.sujet == "date"):
        # Jamais l'année suivante sans explication. Aucune période de semis n'est inventée (docs/OPEN_ITEMS.md).
        phrases = [r.passee(a), *phrases]
    recommandation = None
    if conseille:
        recommandation = {"culture": a.culture.code, "dateSemis": a.date_semis.isoformat(),
                          "besoinEau": round(a.besoin_mm, 1), "risques": r.risque(a), "confiance": round(a.proba, 2),
                          "saisonSuivante": a.date_passee is not None}
    return {"reponse": " ".join([*phrases, r.t["note"]]), "recommandation": recommandation}
