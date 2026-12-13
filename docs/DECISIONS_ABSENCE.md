# Travail du 13/12/2026 pendant votre absence

## Résumé

### Fait
- **Web, étape 4 terminée** : activités (liste par saison, ajout), historique (texte et voix), compte (langue, volume, vitesse, déconnexion avec
  confirmation). Essayé dans Chrome avec le vrai backend (base temporaire), la vraie NASA et la vraie IA. Un deuxième compte ne voit ni les
  activités, ni l'historique, ni l'audio du premier (404).
- **Étape 5, fichiers seulement** : `.gitlab-ci.yml`, `deploiement/` (Nginx, systemd, 3 scripts d'installation, script de mise en production)
  et `docs/DEPLOIEMENT.md`. Aucun secret dans ces fichiers.

### Vérifié sur le PC
| Quoi | Comment |
|---|---|
| Pipeline | conforme au schéma officiel de GitLab. Un vrai bug a été trouvé et corrigé ainsi |
| Scripts | syntaxe correcte (`bash -n`) |
| Mise en production | `sama-deployer` essayé avec des programmes système **simulés** : version cassée remplacée par la précédente, retour manuel |
| APK de production | construit (57,5 Mo) et signé avec une clé jetable |
| Archive livrée | jar, IA et site compilé lancés depuis une copie, avec les en-têtes de sécurité de Nginx : parcours complet dans Chrome sans erreur |

### Pas fait, pas vérifié
- **Aucune VM créée : les scripts d'installation, Nginx, systemd et le pipeline n'ont jamais tourné pour de vrai.**
- **PostgreSQL n'a toujours jamais été utilisé** par le backend : ce sera le point à surveiller au premier déploiement.
- APK jamais installé sur un téléphone. Voix du site jamais écoutée par une personne.
- `/transcrire` (question à la voix) : attend toujours le choix d'un modèle.
- Textes en darija et en arabe : brouillons à relire (`docs/ui_strings_review.csv`).

### Décisions à valider
1. **Nom de domaine.** Sans lui, le site marche avec un certificat local à importer sur le PC, mais **l'APK refusera la connexion**. Avez-vous un
   nom de domaine ? Sinon, il faudra apprendre à l'application à reconnaître votre certificat local.
2. **Déploiement à la main** : il faut cliquer dans GitLab pour chaque mise en production.
3. **Clé de signature de l'APK** : à créer et à garder vous-même avant toute distribution.
4. **Sauvegardes** : seulement à chaque déploiement, sur la même VM, sans les audios. Suffisant pour une démonstration, pas pour de vrais
   agriculteurs.

## Décisions prises

| Décision | Raison |
|---|---|
| Le script PowerShell collé dans la conversation n'a pas été lancé ; le travail a été fait dans la session ouverte | Il aurait ouvert une deuxième session Claude sur le même dossier |
| Volume et vitesse gardés sur l'appareil (`localStorage`) | Comme sur le mobile ; ce ne sont pas des données personnelles |
| Champs natifs du navigateur pour la date et la culture | Accessibles et adaptés au téléphone sans bibliothèque |
| Date future refusée par le site, avec un message | Le backend la refuse aussi, mais sans dire quel champ est faux |
| Déconnexion déplacée de l'accueil vers la page Compte | Comme sur le mobile |
| Menu avec l'icône au-dessus du mot sur téléphone | Les cinq pages tiennent sur une ligne à 360 px |
| Ubuntu 24.04 pour les 3 VM | Python 3.12 (le minimum demandé par numpy et scikit-learn), Java 17 et PostgreSQL dans les paquets officiels |
| Runner « shell », sans Docker | Moins de choses à apprendre et à installer |
| Versions de Node, Flutter et Android identiques au PC, avec contrôle des empreintes officielles | Mêmes résultats que sur le PC, téléchargements vérifiés |
| `DB_PASSWORD` et `JWT_SECRET` créés sur prod-vm | Ils ne passent ni par Git ni par GitLab |
| Le compte `deploiement` ne peut lancer en root que `sama-deployer` | Une clé volée ne donne pas toute la machine |
| Une seule archive, un dossier par version | Retour en arrière rapide |
| Le pipeline ne modifie ni Nginx, ni les services, ni `sama-deployer` | Il faudrait lui donner les droits root complets |
| 10 connexions par minute et par adresse (Nginx) | Contre les essais de mots de passe |
| Styles d'Angular dans un fichier séparé (`inlineCritical: false`) | Les en-têtes de sécurité peuvent ainsi interdire tout script écrit dans la page |
