"""Messages échangés avec le backend Spring Boot (IaClient.java, QuestionService.contexte, SerieClimat.java).

Toute modification se fait des deux côtés, dans le même commit.
"""
from datetime import date
from enum import Enum
from typing import Any

from pydantic import BaseModel, ConfigDict, Field, model_validator


class Langue(str, Enum):
    DARIJA = "DARIJA"
    ARABE = "ARABE"
    FRANCAIS = "FRANCAIS"
    ANGLAIS = "ANGLAIS"


class Parcelle(BaseModel):
    latitude: float = Field(ge=-90, le=90)
    longitude: float = Field(ge=-180, le=180)
    # Altitude de la maille NASA (m). Null pour les parcelles créées avant son ajout.
    altitude: float | None = None
    superficie: float | None = None


class Climat(BaseModel):
    """Une valeur par jour à partir de `debut`. None = donnée manquante, jamais 0."""
    debut: date
    pluie: list[float | None]
    tMin: list[float | None]
    tMax: list[float | None]
    humidite: list[float | None]
    vent: list[float | None]
    rayonnement: list[float | None]

    @model_validator(mode="after")
    def memes_longueurs(self):
        n = {len(s) for s in (self.pluie, self.tMin, self.tMax, self.humidite, self.vent, self.rayonnement)}
        if len(n) != 1:
            raise ValueError("les séries climatiques n'ont pas toutes la même longueur")
        return self


class Contexte(BaseModel):
    model_config = ConfigDict(extra="ignore")
    parcelle: Parcelle
    donneesJusquAu: date | None = None
    climat: Climat | None = None
    saisons: list[dict[str, Any]] = []
    saisonEnCours: dict[str, Any] | None = None
    activites: list[dict[str, Any]] = []
    historique: list[dict[str, Any]] = []


class DemandePrediction(BaseModel):
    question: str
    langue: Langue
    contexte: Contexte


class DemandeLangue(BaseModel):
    texte: str


class DemandeSynthese(BaseModel):
    texte: str
    langue: Langue
