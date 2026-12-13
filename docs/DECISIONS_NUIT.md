# Décisions de la nuit du 12 au 13/12/2026
Travail fait sans validation, à votre demande. Chaque ligne est à confirmer ou à corriger.

## Résumé du matin (13/12/2026)

**Fait**
- `/synthese` avec quatre voix Piper.
- Application mobile branchée sur le nouveau backend : langue, inscription/connexion, position GPS, tableau de bord,
  assistant écrit avec réponse en texte et en voix, activités, historique, compte.
- `flutter analyze` sans remarque, 154 tests verts. Ces tests utilisent un backend, un GPS et un haut-parleur **simulés**.
- **Essai réel dans Chrome** (version web de la même application), avec le vrai backend, la vraie API NASA, le vrai modèle
  et les vraies voix : tout le parcours passe, en français, avec une question en darija et l'interface en darija.
  Position puis données NASA depuis 1984 : environ 7 s. Réponse avec sa voix : environ 12 s. Le navigateur a bien lu le son.
- L'APK Android de test se compile (`build/app/outputs/flutter-apk/app-debug.apk`), mais il n'a pas été installé.

**Pas fait ou pas vérifié**
- **Aucun essai sur un téléphone ou un émulateur Android.** L'émulateur refuse de démarrer : le pilote de virtualisation
  (Android Emulator hypervisor driver) n'est pas installé. Il demande les droits administrateur, je ne l'ai pas installé.
  À essayer sur un vrai téléphone : GPS, voix et stockage chiffré.
- La position de l'essai était fixée à la main (Meknès), pas donnée par un vrai GPS.
- La base de données de l'essai était temporaire (H2). PostgreSQL n'a toujours jamais été essayé.
- Question vocale : absente de l'application, car `/transcrire` n'a pas encore de modèle choisi.
- Textes en darija et en arabe : brouillons, à relire dans `docs/ui_strings_review.csv`.

**Validé le 13/12/2026**
1. Date de semis passée : la réponse dit que la date habituelle est passée, que SAMA n'a pas de source fiable sur les
   semis tardifs, conseille de demander à un conseiller agricole, puis donne le conseil de la prochaine saison.
   La carte du conseil le dit aussi (champ `saisonSuivante`). Aucune période de semis n'est inventée.
2. Anciens écrans supprimés, avec leur code, leurs tests, leurs données et 8 dépendances. Ils restent dans l'historique Git.
3. La voix démarre seule après une question ; un bouton « Arrêter la voix » reste visible tant qu'elle parle.
4. Unités des activités gardées : kg, m³, tonnes, rien pour un traitement.
5. `DB_PASSWORD` n'a plus de valeur par défaut : sans lui, le backend refuse de démarrer.
6. Tableau d'état de `CLAUDE.md` mis à jour.

**Choix faits en appliquant ces décisions**
- Permission du micro retirée d'Android : plus rien ne l'utilise. À remettre avec la question vocale.
- Haut-parleurs de la page des langues retirés : aucun son n'a jamais été enregistré pour eux.
- Les photos des cultures restent dans le dépôt (licence à vérifier), mais seule celle de la page des langues est dans l'application.

## 1. Voix (`/synthese`)
| Décision | Raison |
|---|---|
| Voix arabe ClArTTS au lieu de Kareem | La page des données de Kareem n'existe plus : licence invérifiable |
| Les voix sont hors de Git, dans le dossier donné par `SAMA_VOIX` | Environ 250 Mo ; sans ce dossier le service répond 503 et le texte reste affiché |
| Les nombres au-dessus de 1000 sont écrits en lettres en arabe et en darija | La voix lisait « 2027 » chiffre par chiffre |
| Audio envoyé en WAV (environ 1,3 Mo par réponse) | Aucun outil de plus à installer ; à compresser plus tard pour les petits forfaits |

## 2. Application Flutter (étape 3)

| Décision | Raison |
|---|---|
| Choix de la langue avant l'inscription | Sans langue, la page d'inscription serait illisible pour certains |
| Page d'inscription d'abord, avec un bouton « J'ai déjà un compte » | CLAUDE.md : c'est la première page |
| Cinq onglets : Accueil, Demander, Activités, Historique, Compte | Une page par fonction demandée |
| Jeton gardé avec `flutter_secure_storage` (nouvelle dépendance) | Stockage chiffré ; les préférences simples sont en clair |
| Adresse du backend par `--dart-define=SAMA_API_URL`, par défaut `http://10.0.2.2:8080` | C'est le PC vu depuis l'émulateur ; ce n'est pas un secret. En production : HTTPS |
| Messages d'erreur écrits dans l'application | Ceux du backend sont seulement en français |
| Jeton refusé (401/403) : retour à la connexion avec une explication | Pas de renouvellement de jeton côté backend (72 h) |
| Permission de position approximative seulement | La maille NASA fait environ 50 km : la position précise n'apporterait rien |
| Avant d'enregistrer une parcelle, l'application regarde s'il y en a déjà une | Évite un doublon si la première réponse s'est perdue |
| La voix démarre après une question, jamais dans l'historique | CLAUDE.md : répondre en texte **et** en voix |
| Le son n'est pas écrit dans un fichier du téléphone | Moins de données personnelles ; réécouter retélécharge environ 1,3 Mo |
| La réponse s'affiche dans le sens de sa langue, pas celui de l'application | Une réponse en darija reste lisible dans une application en français |
| Activités rangées du 1er octobre au 30 septembre | Une récolte de juin reste avec son semis de novembre |
| Pas de quantité pour un traitement | Litres, kilos ou sachets : le backend ne garde pas l'unité ; à écrire dans la note |
| Mois marocains écrits dans l'application (غشت, دجنبر…) | Le paquet `intl` donne ceux du Moyen-Orient |
| Nouveaux textes dans `lib/core/textes.dart` | `strings.dart` fait déjà plus de 1 400 lignes |
| Étiquette « Offline » retirée de la page des langues | Faux maintenant : SAMA demande Internet |
| `compileSdk = 37` et NDK 28.2 installé dans le SDK Android du PC | Demandés par `permission_handler_android` et par Flutter |

**Historique Git :** le commit `51c65b7` vient d'une autre session Claude, qui a pris par erreur mes corrections en cours.
Son contenu est bon (bouton « Écouter » lisible, titre aligné), mais son message est inexact. Je n'ai pas réécrit l'historique.

**Pour relancer l'application sur le PC**
```bash
flutter run -d chrome --web-port 8092 --dart-define=SAMA_API_URL=http://localhost:8080
# backend : ajouter CORS_ORIGINES=http://localhost:8092 à ses variables d'environnement
```

## 3. Web Angular (étape 4), validé le 13/12/2026
| Décision | Raison |
|---|---|
| Un seul fichier de textes pour le mobile et le web : `textes/interface.json` | Une seule relecture en darija et en arabe |
| Connexion oubliée à la fermeture de l'onglet (`sessionStorage`) | Un ordinateur est souvent partagé |
| Latitude et longitude possibles à la main (étape 4.2) | La position d'un ordinateur est souvent peu précise |
| Le site appelle `/api` sur sa propre adresse (proxy en local, Nginx en production) | Pas d'adresse à régler ni d'appel vers un autre site |
| Position du navigateur refusée si l'écart annoncé dépasse 25 km | La maille NASA fait environ 50 km : au-delà de la moitié, ce serait une autre région |
| Position hors du Maroc : avertissement, un deuxième appui confirme | Un signe moins oublié place la parcelle en Algérie |
| Statistiques d'usage d'Angular désactivées (`analytics: false`) | L'outil les avait activées seul ; rien ne doit partir vers un tiers sans accord |
| La voix s'arrête quand on quitte la page de l'assistant | Le bouton « Arrêter la voix » est sur cette page : la voix doit toujours pouvoir être coupée |
| Si le navigateur refuse la voix automatique, pas de message d'erreur : le bouton « Écouter » reste | C'est un réglage du navigateur, pas une panne |
