# SAMA — Service IA (Python)

Appelé uniquement par `backend/`. Contrat : `app/contrat.py` (côté Java : `IaClient.java`, `SerieClimat.java`).

```bash
python -m venv .venv && .venv/Scripts/python -m pip install -r requirements.txt   # Linux : .venv/bin/python
.venv/Scripts/python -m pytest
.venv/Scripts/python -m uvicorn app.main:app --port 8000
.venv/Scripts/python -m entrainement.evaluer        # saisons de développement seulement
```

| Dossier | Contenu |
|---|---|
| `app/` | Service FastAPI, contrat, lecture des données, bilan hydrique FAO-56 / FAO-33 |
| `entrainement/` | Jeu d'apprentissage, comparaison des modèles |
| `rapport/` | Résultats chiffrés |

État : `/predire` fonctionne (phrases modèles, aucun texte généré). `/detecter-langue`, `/transcrire` et `/synthese` répondent encore 501.

## À savoir avant d'utiliser les résultats
- « Bonne saison » = rendement relatif FAO ≥ 80 %. C'est une **simulation** sur le climat réel de NASA POWER, pas un rendement observé.
- Le test final (2016-17 à 2023-24) **a été ouvert le 11/12/2026** (`rapport/evaluation.json`). Il ne doit plus servir à choisir ou à régler un modèle.
- Hypothèses : sol moyen de 1 m, culture pluviale, paramètres des cultures non vérifiés (`docs/FAO_CHECKLIST.md`).
