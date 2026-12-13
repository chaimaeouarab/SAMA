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

**À valider**
1. **Conseil en décembre.** Le 13/12/2026, à « Que planter cette année ? », SAMA répond : petits pois, à semer vers le
   15 novembre **2027**. C'est la règle de la date de référence : novembre 2026 est passé, donc il propose l'an prochain.
   Un agriculteur peut trouver cela étrange. Faut-il des périodes de semis (avec une source) ?
2. **Anciens écrans** (Explorer, Laboratoire, Détective, Conseiller…) : ils ne sont plus accessibles, mais le code et
   ses tests sont encore là. Les supprimer ?
3. La voix démarre toute seule après une question. La garder, ou attendre l'appui sur « Écouter » ?
4. Unités des activités : semis en kg, irrigation en m³, récolte en tonnes, rien pour un traitement.
5. `application.yml` a un mot de passe par défaut pour la base (`DB_PASSWORD:sama`), ce qui contredit la règle
   « pas de valeur par défaut pour un secret ». Je ne l'ai pas changé.
6. Le tableau d'état dans `CLAUDE.md` (section 2) dit encore que le mobile est l'ancienne version et que `ml/` est à créer.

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
| Anciens écrans gardés dans le code, mais plus accessibles | Rien d'irréversible ; leurs tests restent verts |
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
