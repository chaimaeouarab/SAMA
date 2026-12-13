# SAMA — Backend (API Spring Boot)

API REST utilisée par l'application mobile Flutter et l'interface web Angular.

## Prérequis
- Java 17 ou plus
- Maven 3.9
- PostgreSQL 14 ou plus
- Le service IA Python (dossier `ml/`) lancé sur `IA_URL`

## Lancer en local
```bash
# Base de données
createdb sama            # ou : psql -c "CREATE DATABASE sama;"

# Variables (exemple)
export DB_URL=jdbc:postgresql://localhost:5432/sama
export DB_USER=sama
export DB_PASSWORD=...   # celui de votre utilisateur PostgreSQL
export JWT_SECRET="$(openssl rand -base64 48)"   # à garder : une nouvelle clé déconnecte tout le monde
export IA_URL=http://localhost:8000

mvn spring-boot:run
```
Documentation interactive : http://localhost:8080/swagger-ui.html

## Tests
```bash
mvn test
```
Les tests utilisent une base H2 en mémoire et simulent NASA POWER et le service IA (aucune connexion Internet nécessaire).

## Variables d'environnement
| Variable | Rôle | Défaut |
|---|---|---|
| `DB_URL`, `DB_USER` | Connexion PostgreSQL | `localhost:5432/sama`, `sama` |
| `DB_PASSWORD` | Mot de passe PostgreSQL | **aucun : obligatoire**, sinon l'application ne démarre pas |
| `JWT_SECRET` | Clé de signature des jetons (≥ 32 caractères) | **aucun : obligatoire**, sinon l'application ne démarre pas |
| `JWT_DUREE_HEURES` | Durée de validité d'un jeton | 72 |
| `IA_URL` | Adresse du service IA Python | `http://localhost:8000` |
| `AUDIO_DIR` | Dossier des fichiers audio | `./donnees/audio` |
| `CORS_ORIGINES` | Origines autorisées (web Angular) | `http://localhost:4200` |
| `NASA_CRON` | Heure de la mise à jour NASA | `0 0 3 * * *` (3 h) |

## Endpoints (préfixe `/api/v1`)
| Méthode | Chemin | Service |
|---|---|---|
| POST | `/auth/inscription` | 1. Inscription |
| POST | `/auth/connexion` | 1. Connexion (renvoie le jeton JWT) |
| GET | `/auth/moi` | Profil connecté |
| POST | `/parcelles` | 2. Position GPS + chargement des données NASA (1984 → hier) |
| GET | `/parcelles` | Parcelles de l'agriculteur |
| POST | `/questions` | 3. Question écrite → réponse texte + audio |
| POST | `/questions/vocale` | 3. Question vocale (multipart `audio`) |
| GET | `/tableau-de-bord` | 4. Tableau de bord |
| POST / GET | `/activites` | 5. Enregistrer / lister les activités |
| GET | `/historique` | 6. Questions et réponses |
| GET | `/messages/{id}/audio` | 6. Réécouter une réponse |
| GET | `/cultures` | Liste des cultures |

La mise à jour des données NASA (service 7) tourne chaque nuit (`MiseAJourNasaJob`).

## Choix importants
- Les valeurs NASA `-999` sont des données manquantes : elles sont enregistrées comme vides et jamais comptées comme 0 dans les moyennes.
- NASA publie avec quelques jours de retard : les derniers jours sans valeur ne sont pas enregistrés ; ils sont repris à la mise à jour suivante.
- Si la synthèse vocale échoue, la réponse écrite est quand même renvoyée.
- Si le service IA est arrêté, l'API répond `503` avec un message clair.
