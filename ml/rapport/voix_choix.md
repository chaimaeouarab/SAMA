# Reconnaissance vocale de la darija : première comparaison (12-13/12/2026)
60 extraits (244 s) de la partie marocaine de Casablanca, fichier « validation ». PC sans carte graphique.

| Modèle | Mots faux (WER) | Lettres fausses (CER) | Temps médian | Score valable ? |
|---|---|---|---|---|
| Whisper small (général) | 92 % | 46 % | 6 s | Oui |
| Anass-Srk small (darija) | 90 % | 48 % | 6 s | Pas de fuite constatée, données non vérifiées |
| amineouaki medium (darija) | ~~16 %~~ | ~~8 %~~ | 17 s (max 46 s) | **Non : il avait déjà vu le test** |
| amineouaki small (darija) | non mesuré | | | Le fichier publié est un Wav2Vec2, pas un Whisper |

## Pourquoi le meilleur score est annulé
Le modèle medium recopiait jusqu'aux orthographes inhabituelles du corpus. Vérification : ses transcriptions d'entraînement
ont été comparées à celles de Casablanca (451 phrases de 5 mots et plus).
- `mohamedmou/moroccan-darija-asr-dataset-split` : **451 sur 451** y sont.
- `afyfbadreddine77/darija-asr-dataset` : 324 sur 451.
- Les 4 autres corpus lus : 0. `atlasia/Moroccan-Darija-Wiki-Audio-Dataset` : accès restreint, non vérifié.

Le protocole disait que Casablanca n'était cité dans l'entraînement d'aucun candidat. C'était vrai sur les fiches, mais faux
dans les faits : ces corpus le contiennent sans le dire.

## Conclusion
- **Aucun modèle n'est choisi.** Les deux petits sont inutilisables ici (environ 9 mots faux sur 10) ; la vraie qualité du medium est inconnue.
- Le fichier « test » de Casablanca n'a pas été ouvert. Il ne peut pas servir à juger le medium : le même corpus peut aussi le contenir.
- Il faut des enregistrements que personne n'a publiés : environ 30 questions en darija, avec l'accord des personnes.
- Casablanca vient de séries télévisées (bruit, dialogues) : c'est plus difficile qu'une question posée près du téléphone.
- La mémoire mesurée n'était pas fiable et a été retirée. Pic observé par Windows avec un modèle small : environ 1,2 Go.
