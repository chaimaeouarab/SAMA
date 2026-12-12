# Détection de la langue : test final sur des questions synthétiques (12/12/2026)
Lancé une seule fois, sur le modèle figé (commit `c955a4f`). Détails : `langue_test_final.json`.

## Origine des questions : à lire avant les chiffres
Les 120 questions sont des **questions synthétiques** : elles ont été entièrement générées par une IA (Claude, dans une autre
conversation, sans accès au projet ni au modèle). Aucune ne vient d'un agriculteur.
- Le modèle ne les avait jamais vues : le test est indépendant de l'entraînement.
- **Le score est probablement optimiste** : un texte généré est souvent plus régulier et plus propre que de vrais messages
  (fautes, abréviations, mélange darija-français, questions d'un seul mot).
- **Reste à faire : un test avec de vraies questions d'agriculteurs.** Tant qu'il n'est pas fait, on ne peut pas annoncer
  la fiabilité du modèle sur le terrain.

## Lettres latines : ce que le modèle détecte
| Langue | Bonnes réponses | Intervalle à 95 % |
|---|---|---|
| Darija | 15 / 15 | 80 à 100 % |
| Français | 30 / 30 | 89 à 100 % |
| Anglais | 30 / 30 | 89 à 100 % |

Objectif annoncé d'avance (90 % par langue) : atteint sur ces questions synthétiques. L'intervalle ne tient compte que du
nombre de questions, pas du fait qu'elles sont synthétiques.

## Lettres arabes : la règle du compte, rien n'est deviné
| Questions | Compte darija | Compte arabe | Compte français ou anglais |
|---|---|---|---|
| Darija (15) | 15 / 15 | 0 / 15 | 15 / 15 |
| Arabe standard (30) | 0 / 30 | 30 / 30 | 0 / 30 |

Ces chiffres découlent de la règle : ils ne mesurent pas le modèle. Seules 75 questions sur 120 le testent vraiment.
