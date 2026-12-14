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
| `installer_voix.py` | Télécharge les voix (hors de Git) |

## Voix
```bash
SAMA_VOIX=D:/SAMA_ia/voix python installer_voix.py                       # une fois, environ 250 Mo
SAMA_VOIX=D:/SAMA_ia/voix python -m uvicorn app.main:app --port 8000
```
Sans `SAMA_VOIX`, `/synthese` répond 503 et l'application garde la réponse écrite. Sur le PC de développement, l'environnement
Python avec la voix est `D:\SAMA_ia\env`.

| Langue | Voix | Licence |
|---|---|---|
| Darija | [maromoya/piper-darija](https://huggingface.co/maromoya/piper-darija) v2 | CC BY 4.0 (DODa / AtlasIA, Jip7e). Construite à partir de la voix Kareem, dont la licence des données n'a pas pu être vérifiée |
| Arabe | Piper ar_JO clartts | CC BY 4.0 ([ClArTTS](https://www.clartts.com/)), style de lecture classique |
| Français | Piper fr_FR siwis | CC BY 4.0 ([SIWIS](https://datashare.is.ed.ac.uk/handle/10283/2353)) |
| Anglais | Piper en_US ljspeech | domaine public ([LJSpeech](https://keithito.com/LJ-Speech-Dataset/)) |

Moteur : `piper-tts`, licence GPL-3.0 : à prendre en compte avant de distribuer le service.

**Contrôle automatique (une réponse par langue, retranscrite par un modèle de reconnaissance) :** français et anglais presque
sans faute, arabe 7 % de lettres fausses, darija 41 %. Ce dernier chiffre mélange les erreurs de la voix et celles du transcripteur :
**seule l'écoute par un locuteur natif peut valider la voix darija.** Les nombres sont prononcés en arabe standard.

État : `/predire` (phrases modèles, aucun texte généré) et `/detecter-langue` (lettres latines) et `/synthese` (4 voix) fonctionnent. `/transcrire` répond encore 501.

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

## Classifieur de sujet
`app/intention.joblib` prédit le sujet de la question (quoi planter, date, eau, risque, pluie, historique, aide, hors sujet), jamais la réponse. S'il doute, l'assistant propose des questions en boutons.
```bash
python -m entrainement.corpus_langue      # une fois : mêmes corpus que la langue
python -m entrainement.intention          # entraîne, compare aux mots-clés, écrit le candidat
```
- Validation (78 %, objectif de 85 % non atteint, a servi au réglage) et origine des phrases : `rapport/intention_validation.md`.
- Test final sur 100 questions **synthétiques** : 93 bons sujets, 3 erreurs ; darija latine 33 sur 40, sous l'objectif. `rapport/intention_test_final.md`. Un test avec de vraies questions reste à faire.
- **Modèle figé le 14/12/2026** : relancer `entrainement.intention` remplacerait le fichier figé (un test vérifie son empreinte).
- Entraîné en partie sur DODa (CC BY-NC) et MASSIVE (CC BY 4.0) : usage non commercial, avec citation.
