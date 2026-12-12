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

État : `/predire` (phrases modèles, aucun texte généré) et `/detecter-langue` (lettres latines) fonctionnent. `/transcrire` et `/synthese` répondent encore 501.

## À savoir avant d'utiliser les résultats
- « Bonne saison » = rendement relatif FAO ≥ 80 %. C'est une **simulation** sur le climat réel de NASA POWER, pas un rendement observé.
- Le test final (2016-17 à 2023-24) **a été ouvert le 11/12/2026** (`rapport/evaluation.json`). Il ne doit plus servir à choisir ou à régler un modèle.
- Hypothèses : sol moyen de 1 m, culture pluviale, paramètres des cultures non vérifiés (`docs/FAO_CHECKLIST.md`).

## Corpus du classifieur de langue
Téléchargés par `python -m entrainement.corpus_langue` dans `corpus/`, **hors de Git**. Licences vérifiées le 11/12/2026.

| Corpus | Langues utilisées | Licence | Auteurs et source |
|---|---|---|---|
| DODa (Darija Open Dataset) | darija (arabe et latin), anglais | **CC BY-NC 4.0** | Aissam Outchakoucht et Hamza Es-Samaali, [GitHub](https://github.com/darija-open-dataset/dataset), [article](https://arxiv.org/abs/2405.13016) |
| MASSIVE 1.1 | arabe (ar-SA), français, anglais | CC BY 4.0 | FitzGerald et al., Amazon, 2022, [GitHub](https://github.com/alexa/massive) ; issu de SLURP |
| Tatoeba | arabe, français, darija | CC BY 2.0 FR | Contributeurs de [Tatoeba](https://tatoeba.org/en/downloads) |
| OLDI-Seed | darija, français, anglais | CC BY-SA 4.0 | Open Language Data Initiative, à partir de NLLB-Seed, [Hugging Face](https://huggingface.co/datasets/openlanguagedata/oldi_seed) |

- **Usage non commercial** : DODa interdit l'usage commercial. Le classifieur est entraîné dessus : avant toute commercialisation de SAMA, demander l'accord des auteurs ou réentraîner sans DODa.
- L'article de 2021 parle de licence MIT ; le fichier `LICENSE` actuel du dépôt dit CC BY-NC 4.0. C'est lui qui compte.
- Modifications : phrases normalisées (minuscules, sans ponctuation ni voyelles arabes), dédoublonnées et échantillonnées.

## Classifieur de langue
- Version 1 : refusée après le test final. Résultats et explication : `rapport/langue_v1.md`.
- Version 2 : bonne en lettres latines, insuffisante pour séparer darija et arabe en lettres arabes. `rapport/langue_v2.md`.
- **Solution figée le 12/12/2026** : `app/langue.joblib` (version 2, lettres latines seulement). En lettres arabes, pas de devinette : langue du compte, ou darija si le compte est en français ou en anglais.
- `app/langue.joblib` est entraîné sur des corpus CC BY-NC (DODa) et CC BY-SA (OLDI) : usage non commercial, avec citation.
- Test final sur 120 questions synthétiques (générées par une IA) : 75/75 en lettres latines, probablement optimiste. `rapport/langue_test_final.md`. Un test avec de vraies questions reste à faire.
