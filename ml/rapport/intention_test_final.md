# Sujet de la question : test final SYNTHÉTIQUE (14/12/2026)
Lancé une seule fois, sur le modèle figé (commit `4b14b19`, sha256 `ab7692fc8879331b1276d6a0504ec3f1b328e15a32fb774d4efa7e137c63e360`). Aucun réglage après. Détails : `intention_test_final.json`.

## À lire avant les chiffres
- **Le test est synthétique** : 100 questions écrites par une IA indépendante (Claude, dans une autre conversation, sans accès au projet). **Aucune ne vient d'un agriculteur.** Une partie des phrases d'entraînement vient aussi d'une IA de la même famille : les tournures peuvent se ressembler.
- **L'objectif de 85 % de bons sujets n'a pas été atteint en validation : 78 %.** La validation a servi à régler le modèle (choix, seuils, ajout de phrases) : `intention_validation.md`.
- Le test est donc meilleur que la validation. Explication probable : la validation contenait exprès beaucoup de tournures détournées, et ses groupes pèsent autant quel que soit leur nombre de phrases ; ici chaque question compte pour 1.
- **Le score est probablement optimiste** pour de vrais messages (fautes, abréviations, mélange de langues). On ne peut pas annoncer la fiabilité sur le terrain.

## Résultat
Objectif annoncé d'avance (au moins 85 % de bons sujets, au plus 5 % d'erreurs, mieux que les mots-clés) : **atteint sur ces questions synthétiques, 93 sur 100 et 3 erreurs. Pas atteint pour la darija en lettres latines : 33 sur 40 (82,5 %) et 3 erreurs (7,5 %).**

Nombres de questions. « Erreur » = mauvais sujet donné avec assurance.

| Questions | Nombre | Mots-clés : bon sujet | erreur | Modèle : bon sujet | demande de préciser | erreur | Intervalle à 95 % (bon sujet) |
|---|---|---|---|---|---|---|---|
| DARIJA (LATIN) | 40 | 12 | 7 | 33 | 4 | 3 | 68 à 91 % |
| DARIJA (ARABE) | 20 | 10 | 5 | 20 | 0 | 0 | 84 à 100 % |
| ARABE (ARABE) | 15 | 10 | 1 | 15 | 0 | 0 | 80 à 100 % |
| FRANCAIS (LATIN) | 15 | 8 | 2 | 15 | 0 | 0 | 80 à 100 % |
| ANGLAIS (LATIN) | 10 | 6 | 2 | 10 | 0 | 0 | 72 à 100 % |
| Ensemble | 100 | 46 | 17 | 93 | 4 | 3 | 86 à 97 % |

L'intervalle tient compte du nombre de questions, pas du fait qu'elles sont synthétiques.

## Par sujet
| Questions | Nombre | Mots-clés : bon sujet | erreur | Modèle : bon sujet | demande de préciser | erreur | Intervalle à 95 % (bon sujet) |
|---|---|---|---|---|---|---|---|
| choix | 19 | 11 | 2 | 17 | 2 | 0 | 69 à 97 % |
| date | 15 | 5 | 7 | 14 | 0 | 1 | 70 à 99 % |
| eau | 13 | 11 | 1 | 13 | 0 | 0 | 77 à 100 % |
| risque | 12 | 9 | 1 | 11 | 1 | 0 | 65 à 98 % |
| pluie | 12 | 10 | 0 | 10 | 1 | 1 | 55 à 95 % |
| historique | 9 | 0 | 4 | 9 | 0 | 0 | 70 à 100 % |
| hors_sujet | 9 | 0 | 2 | 9 | 0 | 0 | 70 à 100 % |
| aide | 11 | 0 | 0 | 10 | 0 | 1 | 62 à 98 % |

## Les 7 questions ratées
Toutes en darija, lettres latines.

| Question | Sujet attendu | Sujet prédit |
|---|---|---|
| `bghit nzr3 chi haja tjib lflous chno nsiyb` | choix | doute : demande de préciser |
| `nzr3 l7mes wla lfoul?` | choix | doute : demande de préciser |
| `3la ach7al nzr3 lbtata` | date | choix |
| `l7rara ghadi tdrb lmahsoul?` | risque | doute : demande de préciser |
| `ch7al tay7 mn oktobr` | pluie | doute : demande de préciser |
| `had l3am fih chta ktar mn l3am li fat?` | pluie | historique |
| `kifach nkhdm b had tatbi9` | aide | hors_sujet |

## Questions déjà présentes dans l'entraînement
Vérifié après le test : 7 questions sur 100 existaient déjà dans l'entraînement (« salam », « bonjour », « 3tini chi fikra ash nzr3 »…), aucune dans la validation. Sans elles : 86 sur 93 (92 %), et 30 sur 37 (81 %) en darija latine.

## Reste à faire
Un test avec de vraies questions d'agriculteurs, surtout en darija latine. Ces 100 questions ont été vues : elles ne pourront plus servir de test final à un autre modèle.
