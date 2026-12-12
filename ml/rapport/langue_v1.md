# Classifieur de langue : version 1 refusée (12/12/2026)
Choix figé avant le test (commit `c6e2332`) : Naive Bayes sur des groupes de 1 à 4 lettres, seuil de doute 0,95.
Détails et autres modèles : `langue_v1.json`.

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

## Leçon
Avec une validation sur la même source, on aurait annoncé un score F1 d'environ 0,95. Le test sur une source jamais
vue a montré que le modèle reconnaissait une façon d'écrire, pas une langue. C'est un cas d'apprentissage d'un
raccourci (« shortcut learning ») : l'explication par « ال » est la plus probable, elle n'est pas prouvée par ce seul test.

**Correction après la version 2** : uniformiser « ال » n'a presque rien changé (voir `langue_v2.md`). L'article n'était
donc pas la cause principale. Ce qui reste établi : le modèle ne passe pas d'une source de darija à une autre.
