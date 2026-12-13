# Décisions de la nuit du 12 au 13/12/2026
Travail fait sans validation, à votre demande. Chaque ligne est à confirmer ou à corriger.

## 1. Voix (`/synthese`)
| Décision | Raison |
|---|---|
| Voix arabe ClArTTS au lieu de Kareem | La page des données de Kareem n'existe plus : licence invérifiable |
| Les voix sont hors de Git, dans le dossier donné par `SAMA_VOIX` | Environ 250 Mo ; sans ce dossier le service répond 503 et le texte reste affiché |
| Les nombres au-dessus de 1000 sont écrits en lettres en arabe et en darija | La voix lisait « 2027 » chiffre par chiffre |
| Audio envoyé en WAV (environ 1,3 Mo par réponse) | Aucun outil de plus à installer ; à compresser plus tard pour les petits forfaits |

## 2. Application Flutter (étape 3) : commencée, pas terminée

**Fait : le socle seulement** (client API, session, textes en 4 langues). Aucun écran n'est encore branché :
l'application affichée est toujours l'ancienne. Tests faits avec un backend **simulé**, pas avec le vrai.

**Reste à faire :** les six écrans (inscription/connexion, GPS, assistant, tableau de bord, activités, historique),
la navigation, la déconnexion, l'autorisation HTTP en mode debug sur Android, l'essai avec le vrai backend.

| Décision | Raison |
|---|---|
| Jeton gardé avec `flutter_secure_storage` (nouvelle dépendance) | Stockage chiffré du téléphone ; les préférences simples sont en clair |
| Adresse du backend par `--dart-define=SAMA_API_URL`, par défaut `http://10.0.2.2:8080` | C'est le PC vu depuis l'émulateur Android ; ce n'est pas un secret |
| Messages d'erreur écrits dans l'application | Ceux du backend sont seulement en français |
| Jeton refusé (401/403) : retour à la connexion | Pas de renouvellement de jeton côté backend (72 h) |
| Nouveaux textes dans `lib/core/textes.dart` | `strings.dart` fait déjà plus de 1 400 lignes |
| Darija et arabe : brouillons `reviewed:false` | À relire par un locuteur natif |
