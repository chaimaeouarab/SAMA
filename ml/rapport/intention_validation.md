# Sujet de la question : validation (14/12/2026)
**Modèle figé le 14/12/2026**, avant d'ouvrir le test final : `app/intention.joblib`, sha256 `ab7692fc8879331b1276d6a0504ec3f1b328e15a32fb774d4efa7e137c63e360`.

**L'objectif de 85 % de bons sujets n'a pas été atteint en validation (78 %). La validation a servi à régler le modèle : ce n'est pas une mesure indépendante.** Détails : `intention_validation.json`.

Modèle : SVM linéaire, lettres (un par alphabet), 30725 phrases d'entraînement. Il ne prédit que le sujet ; la réponse reste calculée à partir des données NASA.

## Comparaison avec les mots-clés
Chaque groupe (sujet, langue, alphabet, origine) pèse autant. « Erreur » = mauvais sujet donné avec assurance.

| Phrases | Nombre | Mots-clés : bon sujet | demande de préciser | erreur | Modèle : bon sujet | demande de préciser | erreur |
|---|---|---|---|---|---|---|---|
| Ensemble | 726 | 30 % | 37 % | 33 % | 78 % | 18 % | 5 % |
| Les 5 sujets connus des mots-clés | 282 | 49 % | 23 % | 28 % | 80 % | 14 % | 5 % |
| Origine : IA, tournures détournées | 216 | 13 % | 47 % | 40 % | 64 % | 28 % | 8 % |
| Origine : IA, tournures courantes | 171 | 48 % | 23 % | 29 % | 92 % | 7 % | 1 % |
| Origine : vraies personnes (DODa) | 339 | 36 % | 64 % | 1 % | 76 % | 13 % | 11 % |

### Par langue
| Phrases | Nombre | Mots-clés : bon sujet | demande de préciser | erreur | Modèle : bon sujet | demande de préciser | erreur |
|---|---|---|---|---|---|---|---|
| DARIJA (latin) | 257 | 27 % | 50 % | 23 % | 77 % | 16 % | 7 % |
| DARIJA (arabe) | 242 | 36 % | 30 % | 34 % | 85 % | 11 % | 4 % |
| ARABE (arabe) | 72 | 29 % | 34 % | 37 % | 79 % | 15 % | 6 % |
| FRANCAIS (latin) | 87 | 28 % | 36 % | 36 % | 74 % | 22 % | 4 % |
| ANGLAIS (latin) | 68 | 32 % | 32 % | 37 % | 73 % | 24 % | 2 % |

### Par sujet
| Phrases | Nombre | Mots-clés : bon sujet | demande de préciser | erreur | Modèle : bon sujet | demande de préciser | erreur |
|---|---|---|---|---|---|---|---|
| Sujet : choix | 49 | 55 % | 46 % | 0 % | 78 % | 13 % | 10 % |
| Sujet : date | 49 | 18 % | 7 % | 74 % | 85 % | 15 % | 0 % |
| Sujet : eau | 49 | 54 % | 7 % | 40 % | 76 % | 19 % | 5 % |
| Sujet : risque | 48 | 52 % | 19 % | 30 % | 78 % | 15 % | 7 % |
| Sujet : pluie | 87 | 64 % | 35 % | 1 % | 85 % | 12 % | 3 % |
| Sujet : historique | 48 | 0 % | 28 % | 72 % | 81 % | 17 % | 2 % |
| Sujet : aide | 47 | 0 % | 100 % | 0 % | 64 % | 28 % | 9 % |
| Sujet : hors_sujet | 349 | 0 % | 49 % | 51 % | 75 % | 23 % | 2 % |

## Comment lire ces chiffres
- **L'objectif annoncé (85 % de bons sujets, 5 % d'erreurs au plus) n'est pas atteint sur l'ensemble de la validation** : 78 %. Il l'est sur les tournures courantes.
- **Le score est optimiste.** La validation a servi à choisir le modèle et les seuils, et le 5 % d'erreurs est imposé par le réglage du seuil.
- Les mots-clés ne connaissent ni l'historique, ni l'aide, ni le hors sujet : la ligne « 5 sujets connus » est la comparaison la plus juste.
- Une erreur vers « hors sujet » affiche des questions en boutons, pas un mauvais conseil. Sur 726 phrases, 9 reçoivent la réponse d'un autre sujet.
- Les phrases DODa ne couvrent que la pluie et le hors sujet, et beaucoup ne sont pas des questions.

## Origine des phrases
**Aucune ne vient d'un agriculteur.**

| Usage | Source | Origine |
|---|---|---|
| Entraînement | `phrases/entrainement.txt`, `entrainement_2.txt`, avec fautes ajoutées ; questions des boutons | générées par une IA (Claude) |
| Entraînement | MASSIVE : météo, saluts, hors sujet | vraies personnes |
| Entraînement | DODa, une moitié : hors sujet en darija | vraies personnes |
| Validation | `phrases/validation.txt` (tournures détournées), `validation_courante.txt` | générées par la même IA |
| Validation | DODa, l'autre moitié : hors sujet ; phrases sur la pluie | vraies personnes |

Écart avec le plan : DODa devait servir seulement à la validation ; une moitié du hors sujet est à l'entraînement, faute d'autre source en darija.

## Ce qui a été fait après avoir vu des résultats
1. Premier essai : 12 % de bons sujets, 83 % de demandes de préciser. Entraînement trop pauvre.
2. Deuxième lot de phrases (`entrainement_2.txt`) et bloc de validation « tournures courantes » ajoutés. L'auteur connaissait la validation : aucune phrase recopiée, mais l'indépendance est affaiblie.
3. Plus de variantes par modèle, formes courtes en français (« je peux planter des tomates »), phrases DODa mal traduites écartées de la validation.
4. Réglages arrêtés là, pour ne pas sur-apprendre la validation.

## Non-régression
`phrases/non_regression.csv` : 2 phrases réelles (celles essayées en production) et 17 générées. « guliya shnu nqdr nzr3 had leam? » ressemble à des phrases d'entraînement : qu'elle marche ne prouve rien sur les phrases nouvelles.

## Test final
`entrainement/tester_intention.py`, écrit avant d'ouvrir les questions : 100 questions **synthétiques**, écrites par une IA indépendante. Lancé une seule fois, modèle figé : `intention_test_final.md`. Un test avec de vraies questions d'agriculteurs reste à faire.
