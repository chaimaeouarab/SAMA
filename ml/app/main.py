"""Service IA de SAMA. Appelé uniquement par le backend ; ne garde aucune donnée d'agriculteur."""
from fastapi import FastAPI, File, HTTPException, UploadFile

from app.contrat import DemandeLangue, DemandePrediction, DemandeSynthese
from app.langue import detecter
from app.reponse import repondre

app = FastAPI(title="SAMA - service IA", version="0.1.0")


def _pas_encore(etape: str) -> HTTPException:
    # Une erreur claire plutôt qu'une fausse réponse : le backend la transforme en 503.
    return HTTPException(status_code=501, detail=f"Pas encore disponible (étape {etape})")


@app.get("/sante")
def sante():
    return {"statut": "ok"}


@app.post("/predire")
def predire(demande: DemandePrediction):
    return repondre(demande)


@app.post("/detecter-langue")
def detecter_langue(demande: DemandeLangue):
    # null = pas de réponse fiable (doute ou lettres arabes) : le backend choisit selon la langue du compte.
    return {"langue": detecter(demande.texte)}


@app.post("/transcrire")
def transcrire(audio: UploadFile = File(...)):
    raise _pas_encore("F")


@app.post("/synthese")
def synthese(demande: DemandeSynthese):
    raise _pas_encore("F")
