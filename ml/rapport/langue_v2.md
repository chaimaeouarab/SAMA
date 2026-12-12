# Classifieur de langue : version 2 (12/12/2026)
Protocole commité avant les résultats (`19ef142`), détails dans `langue_v2.json`. **Test final non ouvert.**

## Méthode
- 4 plis : darija (DODa ou OLDI) x arabe (MASSIVE ou Tatoeba). Une source est entièrement à l'entraînement ou entièrement à la validation.
- Exception : la darija en lettres latines n'existe que dans DODa. Son score vient de la même source, il est optimiste.
- Phrases de validation coupées à 6 mots. 12 modèles comparés, plus la règle simple et la recette de la version 1 réentraînée.
- Modèle choisi : Naive Bayes, lettres + mots, « ال » uniformisé, un modèle par alphabet.

## Même examen pour les deux versions : bonnes réponses sur une source absente de l'entraînement
| Langue | Source de validation | Règle simple | Recette v1 | Version 2 |
|---|---|---|---|---|
| Darija, lettres arabes | doda | 30,1 % | 26,9 % | 74,8 % |
| Darija, lettres arabes | oldi | 10,0 % | 5,7 % | 45,5 % |
| Darija, lettres arabes | tatoeba-darija | 17,3 % | 38,0 % | 70,2 % |
| Arabe standard | massive | 99,5 % | 95,1 % | 77,3 % |
| Arabe standard | tatoeba | 100,0 % | 93,9 % | 67,1 % |
| Darija, lettres latines | doda (même source) | 34,6 % | 98,9 % | 99,7 % |
| Français | massive | 97,6 % | 98,6 % | 99,0 % |
| Français | oldi | 97,3 % | 98,1 % | 99,2 % |
| Français | tatoeba | 95,4 % | 99,5 % | 99,8 % |
| Anglais | doda | 85,0 % | 98,2 % | 99,1 % |
| Anglais | massive | 82,9 % | 97,4 % | 98,6 % |
| Anglais | oldi | 89,7 % | 97,3 % | 99,2 % |

Critère (moyenne des 5 groupes) : règle 0,672, recette v1 0,827, version 2 0,867.

## Lecture
- **Lettres latines : réussi.** 99,2 % de bonnes réponses en moyenne, sans devoir douter.
- **Lettres arabes : insuffisant.** La darija passe de 23,5 % à 63,5 %, mais l'arabe standard baisse de 94,5 % à 72,2 %. En moyenne : 59 % puis 68 %, alors que le hasard donne 50 %. Une grande partie du progrès est un rééquilibrage entre les deux langues.
- **L'uniformisation de « ال » n'aide presque pas** : critère 0,8661 sans, 0,8673 avec. L'article n'était donc pas la cause principale de l'échec de la version 1.
- **Doute** : en lettres arabes, il faudrait douter de 99,8 % des phrases pour atteindre 98 % de bonnes réponses.
- Score un peu optimiste : le meilleur de 12 modèles a été choisi sur ces mêmes données.

## Décision
Solution figée le 12/12/2026, avant tout test final :
- **Lettres latines** : le modèle est utilisé (`app/langue.joblib`, sha256 `5c82fdd847ca852cb2900651627dd66f62b9a9f1f5d21c9a9fd69887e18ed68c`).
- **Lettres arabes** : on ne devine pas. Langue du compte si c'est la darija ou l'arabe, sinon darija. Conséquence : une personne dont le compte est en darija et qui écrit en arabe standard reçoit une réponse en darija (et inversement).
- **Objectif annoncé du test final** : au moins 90 % pour chaque langue en lettres latines (`entrainement/tester_langue.py`).
- **Limite vue pendant les essais** : sur un seul mot, le modèle répond sans vraiment savoir (« tomate » donne anglais, un mot inventé donne français). Il ne doute presque jamais en lettres latines. Non corrigé, pour ne pas régler le modèle à la main.

Le modèle final est entraîné sur DODa et OLDI ensemble ; il peut être meilleur que ces plis, mais rien ne le mesure encore.

## Limites des données
- MASSIVE ar-SA contient des mots dialectaux saoudiens (« وش ») étiquetés arabe, et Tatoeba arabe quelques phrases dialectales.
- OLDI est encyclopédique : un morceau de 6 mots peut être identique en darija et en arabe standard.
