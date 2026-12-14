# SAMA — Instructions pour Claude Code

SAMA (سما, « le ciel ») aide l'agriculteur à décider **quoi planter, quand semer, combien d'eau prévoir et quels risques surveiller**. Il pose sa question à l'écrit ou à la voix ; un modèle d'IA entraîné sur les données climatiques de la NASA répond en texte et en voix, dans sa langue.

Projet : Chaimae Ouarab, Université Euromed de Fès (EIDIA), 2026-2027. Référence fonctionnelle : le cahier des charges SAMA (PDF, hors du dépôt).

Ce fichier remplace l'ancien brief (application hors ligne, sans compte, « pas de machine learning »). `README.md`, `docs/MODEL.md`, `docs/PHASE2.md` et `docs/OPEN_ITEMS.md` décrivent encore l'ancienne version : utiles pour les données et les formules, **pas** pour le périmètre. En cas de contradiction, ce fichier gagne.

---

## 1. Règles de travail (prioritaires)

1. **Avancer étape par étape** (section 9). À la fin d'une étape : lancer les tests, dire ce qui marche, ce qui est provisoire et ce qu'il manque, puis attendre le « go ».
2. **Ne jamais inventer de données.** Climat, sols, paramètres des cultures, rendements, traductions, scores du modèle : tout a une source. Sinon, `TODO(source)` dans le code, une ligne dans `docs/OPEN_ITEMS.md`, et jamais présenté comme un fait dans l'interface.
3. **Demander avant de décider** ce qui n'est pas précisé ici (produit, données, contrat d'API, nommage) : question courte, 2 ou 3 options, la recommandation en premier.
4. **Aucun secret dans le code ni dans Git.** Variables d'environnement (backend, ml), `--dart-define` (Flutter), variables CI/CD masquées (GitLab). Pas de valeur par défaut pour un secret : le service refuse de démarrer.
5. **Rester simple et lisible.** Petits fichiers, pas d'abstraction inutile, commentaires seulement pour expliquer le *pourquoi*. Toute logique de calcul ou de modèle a un test.
6. **Dire la vérité sur l'état du projet.** Un test simulé n'est pas une vérification réelle : le préciser.
7. Pas de partage, WhatsApp ou fonction sociale.

---

## 2. Architecture

| Dossier | Rôle | Technologie | État (13/12/2026) |
|---|---|---|---|
| racine (`lib/`, `android/`, `test/`…) | Application mobile | Flutter, Android d'abord | Branchée sur l'API : compte, position, tableau de bord, assistant écrit et vocal en réponse, activités, historique. Essayée dans Chrome, jamais sur un téléphone |
| `backend/` | API REST, comptes, données NASA | Spring Boot 3.3, Java 17+, PostgreSQL | Tests verts (NASA et IA simulées) ; essayé avec la vraie NASA et la vraie IA sur une base temporaire, jamais avec PostgreSQL |
| `ml/` | Modèle, reconnaissance et synthèse vocales | Python, FastAPI, scikit-learn | `/predire`, `/detecter-langue` et `/synthese` fonctionnent ; `/transcrire` attend le choix d'un modèle (501) |
| `frontend/` | Interface web | Angular 22 | Même parcours que le mobile : compte, position, tableau de bord, assistant écrit et vocal en réponse, activités, historique. Essayé dans Chrome avec le vrai backend (base temporaire), la vraie NASA et la vraie IA |
| `.gitlab-ci.yml`, `deploiement/` | Pipeline et déploiement | GitLab CE + Runner, Nginx, systemd | Installé sur les 3 VM, premier pipeline vert, SAMA en ligne sur le réseau local des VM. Mode d'emploi : `docs/DEPLOIEMENT.md` |

```
Flutter / Angular ──HTTPS/JSON──> Nginx ──> API Spring Boot :8080 ──HTTP──> Service IA :8000
                                                   │        └──HTTPS──> NASA POWER
                                                   └──JDBC──> PostgreSQL :5432
```

- Le mobile et le web parlent **uniquement** à l'API Spring Boot, jamais directement au service IA.
- Le service IA ne garde aucune donnée d'agriculteur : le backend lui envoie le contexte à chaque appel.

---

## 3. Fonctionnalités

1. **Inscription / connexion** : première page. Nom, téléphone, mot de passe (haché) ; jeton JWT.
2. **GPS à la première utilisation** : juste après l'inscription, avec une explication claire. En cas de refus, expliquer pourquoi la position est nécessaire et permettre de réessayer.
3. **Données NASA POWER** de 1984 à aujourd'hui pour la position exacte, stockées par parcelle et mises à jour chaque nuit.
4. **Assistant écrit et vocal** : détecte la langue de la question (darija, arabe, français, anglais) et répond **en texte et en voix dans cette langue**. La conversation garde le contexte. Si la voix échoue, le texte reste toujours affiché.
5. **Tableau de bord** : parcelle, climat depuis 1984, saison en cours comparée à la normale, activités, dernières recommandations.
6. **Activités** : semis, irrigation, traitement, récolte.
7. **Historique** : questions et réponses (texte et audio), activités par saison.

L'assistant, la connexion et le premier chargement NASA demandent Internet. Sans réseau : message clair, jamais d'écran vide.

---

## 4. Données NASA POWER

- API journalière par point, communauté `AG`. Le backend demande `PRECTOTCORR, T2M_MAX, T2M_MIN, RH2M, WS2M, ALLSKY_SFC_SW_DWN`.
- **`-999` = donnée manquante** : jamais comptée comme 0 ni dans une moyenne.
- NASA publie avec quelques jours de retard : toujours afficher « données jusqu'au … ».
- Les données sont celles d'une **maille d'environ 50 km**, pas du champ. Ne pas les présenter comme une mesure sur la parcelle.
- `assets/data/nasa_power.json` : 15 lieux, 1984-2024, 40 saisons complètes (1984-85 à 2023-24), valeurs ×10. Produit par `scripts/fetch_nasa_power.py`, audité dans `docs/DATA_AUDIT.md`.
- **Sebaa Aioun, Mhaya et Meknès sont la même maille** : 13 séries distinctes, pas 15. Ne pas les compter plusieurs fois à l'entraînement ni à l'évaluation.
- Attention aux deux définitions de « saison » : 1er oct. → 31 mai (pluie, backend) et 1er oct. → 30 sept. (année agricole, fichier NASA et bilan hydrique). Toujours préciser laquelle.

---

## 5. Service IA (`ml/`)

**Contrat attendu par `backend/…/service/IaClient.java`.** Toute modification se fait des deux côtés, dans le même commit, avec un test.

| Endpoint | Entrée | Sortie |
|---|---|---|
| `POST /transcrire` | multipart `audio` | `{texte, langue}` |
| `POST /detecter-langue` | `{texte}` | `{langue}` ; `null` si doute ou lettres arabes : le backend prend la langue du compte (darija si le compte est en français ou en anglais) |
| `POST /predire` | `{question, langue, contexte}` | `{reponse, recommandation, suggestions}` |
| `POST /synthese` | `{texte, langue}` | `audio/mpeg` ou `audio/wav` |

- `langue` : `DARIJA`, `ARABE`, `FRANCAIS`, `ANGLAIS`.
- `recommandation` : `{culture, dateSemis, besoinEau (mm/saison), risques, confiance (0 à 1), saisonSuivante}`. `saisonSuivante` est vrai quand la date habituelle de semis de la saison est passée : la réponse doit alors l'expliquer avant de parler de la saison suivante.
- `suggestions` : 3 ou 4 questions à proposer en boutons quand le modèle doute ou ne sait pas répondre, sinon liste vide. Transmises par le backend, jamais enregistrées.
- `culture` : un code de `backend/src/main/resources/cultures.json`.

**Honnêteté du modèle :**
- Les données NASA ne contiennent **aucun rendement réel**. Une étiquette « bonne saison » calculée avec les formules FAO est une **simulation** : le dire dans le rapport et dans l'application.
- Évaluer sur des **saisons jamais vues**, découpées par année (jamais au hasard par ligne : les lieux d'une même année se ressemblent). Aucune information du futur dans les variables.
- Toujours comparer à une référence simple (fréquence historique). Si le modèle ne fait pas mieux, l'écrire et garder la référence.
- Publier les mauvais résultats comme les bons. `confiance` est une probabilité calibrée, pas un chiffre décoratif.
- Les paramètres des cultures (`assets/data/crops.json`) ne sont pas encore vérifiés par un agronome, et 7 cultures annuelles n'ont pas de Ky sourcé : ne pas les recommander.

---

## 6. Langue et honnêteté dans l'interface

- Phrases courtes, mots de tous les jours. Darija en écriture arabe, sans tournures d'arabe classique.
- Tout texte en darija ou en arabe reste `reviewed:false` jusqu'à la relecture par un locuteur natif (`docs/ui_strings_review.csv` pour l'application, `ml/app/textes.json` pour les réponses).
- Les textes de l'interface (mobile et web) sont dans `textes/interface.json` seulement. Après une modification : `python scripts/generer_textes.py && dart format lib/core/textes.dart`.
- Ne jamais promettre un résultat ni parler de prévision météo. Dire « d'après les saisons passées » et « ce n'est pas une garantie ».
- Afficher la source (NASA POWER, période) et un badge « provisoire » sur les valeurs non vérifiées.

---

## 7. Design et accessibilité

Les utilisateurs sont peu habitués au numérique : peu de mots, gros boutons, une réponse claire par écran.

- Cibles tactiles ≥ 56 dp pour les actions principales, texte courant ≥ 16 sp.
- Jamais d'information par la couleur seule : toujours icône + texte.
- RTL complet en darija et en arabe ; libellé de lecteur d'écran sur chaque contrôle ; respecter la réduction des animations.
- États obligatoires : chargement, vide, erreur avec « réessayer », hors ligne.
- Couleurs : vert `#0C5A3B`, vert 2 `#2A7556`, teinte `#E3F0E8`, fond `#F4F6F4`, texte `#1B2B23`, secondaire `#6B7A72`, ligne `#E6ECE8`, eau `#2F7FB5`, ambre `#C98A1C`, danger `#B4531A` (risque seulement, jamais un bouton principal). Mêmes couleurs pour le web.
- Formes : cartes rayon 22, tuiles 16, boutons en pilule. Référence visuelle : `docs/prototype.html`.

---

## 8. Sécurité et données personnelles

- `JWT_SECRET` (≥ 32 caractères) et `DB_PASSWORD` obligatoires : sans eux, le backend ne démarre pas. Les seules valeurs écrites dans le dépôt sont celles de `application-test.yml`, pour les tests.
- Un agriculteur n'accède qu'à ses parcelles, messages, audios et activités : tester chaque nouvel endpoint avec un deuxième compte.
- Position, téléphone et voix sont des données personnelles : pas dans les logs, pas envoyés à un service tiers sans accord explicite. Seule la position, arrondie à 2 décimales, part vers NASA POWER.
- Permissions mobiles : Internet, micro et localisation uniquement, demandées au moment utile avec une explication.

---

## 9. Étapes (s'arrêter après chacune)

1. **Backend** : compiler, tests verts, `JWT_SECRET` obligatoire. *Fait ; reste à vérifier avec PostgreSQL.*
2. **Service IA** (`ml/`) : plan validé d'abord, puis modèle, évaluation, les 4 endpoints. *Fait, sauf `/transcrire`.*
3. **Mobile** : inscription/connexion, GPS, assistant, tableau de bord, historique, branchés sur l'API. *Fait ; reste l'essai sur un téléphone.*
4. **Web Angular** (`frontend/`). *Fait ; voix à écouter, relecture des langues à faire.*
5. **CI/CD et déploiement** sur les 3 VM. *Fait sur les 3 VM (réseau local seulement).*
6. **Finition** : tests de bout en bout, accessibilité, relecture des langues, rapport et démonstration.

### Les 3 VM
VMware Workstation sur un PC de 7,8 Go de mémoire, VM dans `D:\VM`, Ubuntu Server 24.04 sans interface graphique. Mémoire + swap : 3 + 4 Go, 2 + 4 Go, 1,5 + 2 Go. Jamais les trois en plein travail ensemble ; toute nouvelle dépendance ou tâche doit tenir dans ces limites.
- **gitlab-vm** : GitLab CE (code, pipeline, artefacts).
- **build-vm** : GitLab Runner (Java, Node, Flutter, Python) : compilation, tests, APK, puis déploiement par SSH.
- **prod-vm** : Nginx (site Angular, proxy `/api`), API Spring Boot (systemd), service IA, PostgreSQL, APK dans `/opt/sama/apk`. Seul le port web est ouvert vers l'extérieur ; 8000, 8080 et 5432 restent internes.

---

## 10. Commandes et qualité

```bash
mvn -f backend/pom.xml test     # H2 en mémoire, NASA et IA simulées
flutter analyze && flutter test
npm --prefix frontend test -- --watch=false && npm --prefix frontend run build
```

Sur le PC de développement, `java` et `mvn` ne sont pas dans le PATH : JDK dans `~/.jdks/`, Maven dans `~/.m2/wrapper/dists/`.

- Avant chaque commit : tests verts et aucun avertissement `flutter analyze` pour la partie modifiée.
- Commit et push seulement sur demande. Branche de travail : `plateforme-sama`.
- Une ligne par étape dans `CHANGELOG.md`.
