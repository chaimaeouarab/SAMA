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

## Classifieur de langue : version 1 refusée (12/12/2026)
Choix figé avant le test (commit `c6e2332`) : Naive Bayes sur des groupes de 1 à 4 lettres, seuil de doute 0,95.
Détails et autres modèles : `rapport/langue.json`.

| Bonnes réponses du modèle choisi | Validation (Tatoeba / MASSIVE / DODa) | Test final, phrases entières | Test final, 6 premiers mots |
|---|---|---|---|
| Français | 99,5 % / 99,0 % | 99,4 % (OLDI) | 98,4 % |
| Anglais | 97,2 % (MASSIVE) | 99,5 % (OLDI) | 97,7 % |
| Darija, lettres arabes | 66 à 77 % (DODa) | **0,3 %** (OLDI), 41 % (Tatoeba, 115 phrases) | **3,4 %** (OLDI), 42 % (Tatoeba) |
| Darija, lettres latines | 99 % (DODa) | non testé ailleurs | non testé ailleurs |
| Arabe standard | 97 % | non testé (absent d'OLDI) | non testé |

- **Aucun candidat ne réussit** : le meilleur sur OLDI darija (SVM par alphabet) atteint 24 % (33 % sur 6 mots).
- Le doute ne protège pas : le modèle se trompe avec une probabilité proche de 1.
- **Cause probable** : la darija d'entraînement ne vient que de DODa, qui écrit souvent sans « ال » (7 % des mots, contre 28 % dans OLDI et 15 à 22 % dans nos corpus arabes). Le modèle a appris des habitudes d'écriture. OLDI est aussi du texte encyclopédique, loin d'une question d'agriculteur.
- **Limite du protocole** : la darija de validation venait aussi de DODa ; le critère ne pouvait pas bien voir ce défaut.
- Le modèle n'est donc **pas activé** : `/detecter-langue` répond toujours 501. Ce test est ouvert : il ne peut plus servir de test final à une version 2.
