# Déployer SAMA sur les 3 VM, pas à pas

> **État au 13/12/2026 : ces fichiers n'ont jamais tourné sur de vraies VM.** Vérifié sur le PC : le pipeline respecte le schéma officiel
> de GitLab et la syntaxe des scripts est correcte. Le détail des essais est dans `DECISIONS_ABSENCE.md`. Prévoyez du temps pour corriger
> des détails au premier passage, surtout pour PostgreSQL, que le backend n'a encore jamais utilisé.

Suivez les parties dans l'ordre. Les commandes marquées **PC** se tapent dans PowerShell, les autres sur la VM indiquée.

| VM | Rôle | Processeurs / mémoire / disque | Adresse dans ce guide |
|---|---|---|---|
| gitlab-vm | GitLab CE : code et pipeline | 4 / 8 Go / 50 Go | 192.168.56.10 |
| build-vm | GitLab Runner : tests, APK, déploiement | 4 / 8 Go / 60 Go | 192.168.56.11 |
| prod-vm | Nginx, API, service IA, PostgreSQL | 2 / 4 Go / 30 Go | 192.168.56.12 |

Ces adresses sont des **exemples** : remplacez-les partout par les vôtres. Les tailles sont des estimations, à ajuster.

```
PC ──git push──> gitlab-vm ──tâches──> build-vm ──SSH──> prod-vm ──HTTPS──> navigateurs et téléphones
```

## 1. Créer les VM

1. Installez **Ubuntu Server 24.04 LTS (64 bits)** sur les trois VM, avec le serveur OpenSSH.
   Ubuntu 24.04 fournit Python 3.12, le minimum demandé par les bibliothèques du service IA.
2. Donnez à chacune une adresse IP fixe. Elles doivent se joindre entre elles et accéder à Internet.
3. **PC** : copiez les scripts sur chaque VM (`moi` = le compte créé pendant l'installation) :
   ```powershell
   cd C:\Users\HP\Documents\SAMA
   scp -r deploiement moi@192.168.56.10:
   scp -r deploiement moi@192.168.56.11:
   scp -r deploiement moi@192.168.56.12:
   ```

## 2. gitlab-vm

```bash
cd deploiement
sudo URL_GITLAB=http://192.168.56.10 bash installer-gitlab-vm.sh
sudo grep Password: /etc/gitlab/initial_root_password
```

1. Ouvrez `http://192.168.56.10`, connectez-vous avec `root`, **changez le mot de passe**.
2. *Admin > Settings > General > Sign-up restrictions* : désactivez l'inscription libre.
3. Créez un compte à votre nom, puis un projet **privé et vide** nommé `sama`.
4. *Settings > Repository > Protected branches* : protégez `main` et `plateforme-sama`.
   Le déploiement n'existe que sur une branche protégée.

GitLab est ici en `http` : à garder sur un réseau privé. N'ouvrez pas cette VM sur Internet sans HTTPS.

## 3. build-vm

1. Lisez les [licences du SDK Android](https://developer.android.com/studio/terms). Si vous les acceptez :
   ```bash
   cd deploiement
   sudo ACCEPTER_LICENCES_ANDROID=oui bash installer-build-vm.sh
   ```
   Plusieurs Go sont téléchargés.
2. Dans GitLab : *projet sama > Settings > CI/CD > Runners > New project runner*. Étiquette : `sama`. Cochez **Protected** seulement si
   toutes vos branches de travail sont protégées. GitLab affiche un jeton `glrt-…`.
3. Sur build-vm, collez ce jeton quand il est demandé :
   ```bash
   sudo gitlab-runner register --url http://192.168.56.10 --executor shell
   ```

Un runner « shell » lance directement les commandes du projet sur la VM : réservez-le à ce projet.

## 4. prod-vm

1. **PC** : créez la clé de déploiement, sans phrase secrète, hors du dossier du projet :
   ```powershell
   ssh-keygen -t ed25519 -f $HOME\.ssh\sama-deploiement -C sama-deploiement
   scp $HOME\.ssh\sama-deploiement.pub moi@192.168.56.12:
   ```
2. Sur prod-vm (`IP_ADMIN` = l'adresse de votre PC vue par la VM ; une erreur ici bloque votre SSH, gardez la console de la VM ouverte) :
   ```bash
   cd deploiement
   sudo ADRESSE=192.168.56.12 IP_BUILD=192.168.56.11 IP_ADMIN=192.168.56.1 \
        CLE_PUBLIQUE=$HOME/sama-deploiement.pub bash installer-prod-vm.sh
   ```
3. Notez la ligne d'empreinte SSH affichée à la fin.

Le script crée lui-même `DB_PASSWORD` et `JWT_SECRET` dans `/etc/sama/api.env`, lisible par root seulement. **Ne les copiez nulle part.**

### HTTPS : choisir
La position du navigateur et l'APK demandent HTTPS.

- **Avec un nom de domaine** qui pointe vers prod-vm et les ports 80 et 443 ouverts sur Internet : lancez le script avec
  `ADRESSE=sama.exemple.ma` et `EMAIL_CERTIFICAT=<votre adresse>`. Cela envoie votre adresse à Let's Encrypt et accepte ses conditions. C'est le
  **seul cas où l'APK fonctionne** sans modification.
- **Sans nom de domaine** : le script crée une autorité de certification locale. Pour les essais dans un navigateur :
  ```bash
  sudo cat /etc/sama/tls/autorite.crt
  ```
  Enregistrez ce texte sur le PC dans `autorite.crt`, puis importez-le dans Windows (*Autorités de certification racines de confiance*).
  Faites-le seulement sur vos PC de test, et retirez-le après. **L'APK refusera ce certificat** : l'application ne connaît pas cette autorité.

## 5. Variables GitLab et premier pipeline

*projet sama > Settings > CI/CD > Variables*. Cochez **Protected** pour toutes.

| Variable | Type | Masquée | Valeur |
|---|---|---|---|
| `SAMA_API_URL` | Variable | non | `https://192.168.56.12` ou `https://<domaine>`, sans `/` à la fin |
| `PROD_HOTE` | Variable | non | `192.168.56.12` |
| `SSH_HOTES_CONNUS` | **File** | non | `192.168.56.12 ssh-ed25519 AAAA…` (ligne notée en partie 4, avec l'adresse de `PROD_HOTE`), puis un retour à la ligne |
| `SSH_CLE_DEPLOIEMENT` | **File** | impossible (plusieurs lignes) | le contenu de `sama-deploiement`, avec le retour à la ligne final |

GitLab ne sait pas masquer une clé SSH, qui a plusieurs lignes. Le pipeline ne l'affiche jamais, et elle ne sert que depuis build-vm, pour
un compte qui ne peut lancer en root que `sama-deployer`.

### Signature de l'APK (conseillé avant toute distribution)
Sans ces variables, l'APK est signé avec une clé de test : il s'installe, mais une version signée autrement ne pourra pas la mettre à jour.
```powershell
keytool -genkeypair -v -keystore $HOME\sama.p12 -storetype PKCS12 -alias sama -keyalg RSA -keysize 4096 -validity 10000
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\sama.p12")) | Set-Clipboard
```
Ajoutez `SAMA_KEYSTORE_BASE64` (collez), `SAMA_KEYSTORE_MDP`, `SAMA_CLE_ALIAS` (`sama`) et `SAMA_CLE_MDP` (le même mot de passe), **masquées
et protégées**. Gardez une copie de `sama.p12` et du mot de passe en lieu sûr : perdus, plus aucune mise à jour n'est possible.

### Envoyer le code
**PC** (GitHub reste en place, GitLab s'ajoute) :
```powershell
git remote add gitlab http://192.168.56.10/<votre-compte>/sama.git
git push gitlab plateforme-sama
```

| Étape | Tâches |
|---|---|
| test | `backend`, `ia`, `web`, `mobile` |
| construction | `apk`, puis `livraison` (une seule archive) |
| deploiement | `production` : **cliquez sur ▶ pour la lancer** |

`production` sauvegarde la base, active la nouvelle version, vérifie que l'API et le service IA répondent, et remet la version précédente si
ce n'est pas le cas.

## 6. Les voix (une seule fois, après le premier déploiement)

Environ 250 Mo. Licences et limites : `ml/README.md`.
```bash
sudo SAMA_VOIX=/opt/sama/voix python3 /opt/sama/actuelle/ml/installer_voix.py
```
Le début de chaque empreinte affichée doit être :

| Fichier | Empreinte |
|---|---|
| darija.onnx | `c73cc15a9c34746c` |
| arabe.onnx | `51b34b7b88800a6c` |
| francais.onnx | `b1d946fd68d03471` |
| anglais.onnx | `6f52a751e2349abe` |

Sans les voix, SAMA répond par écrit seulement.

## 7. Vérifier

```bash
systemctl status sama-api sama-ia nginx postgresql --no-pager
curl http://127.0.0.1:8000/sante
curl http://127.0.0.1:8080/actuator/health
sudo ss -ltnp
```
8000, 8080 et 5432 doivent être sur `127.0.0.1` (ou `[::1]`) uniquement.

Depuis le PC, dans le navigateur :
- [ ] `https://<ADRESSE>` s'affiche, dans les quatre langues
- [ ] inscription, puis position, puis chargement des données NASA
- [ ] une question : réponse écrite **et** voix
- [ ] ajouter une activité, la retrouver après déconnexion et reconnexion
- [ ] `http://<ADRESSE>:8080` et `http://<ADRESSE>:8000` ne répondent **pas**
- [ ] sur un téléphone : `https://<ADRESSE>/apk/sama.apk` (nom de domaine nécessaire)

## 8. Au quotidien

| Besoin | Commande sur prod-vm |
|---|---|
| Lire les erreurs | `sudo journalctl -u sama-api -u sama-ia -n 100` |
| Versions disponibles | `ls -lt /opt/sama/versions` |
| Revenir en arrière | `sudo sama-deployer <commit complet>` |
| Sauvegarder la base | `sudo -u postgres pg_dump -Fc -f /var/backups/sama/manuel.dump sama` |
| Restaurer la base | `sudo systemctl stop sama-api`, puis `sudo -u postgres pg_restore --clean --if-exists -d sama <fichier>`, puis `sudo systemctl start sama-api` |

- **La base n'est sauvegardée qu'à chaque déploiement** (7 copies gardées), sur la même VM. Copiez-les ailleurs.
  Les audios (`/var/lib/sama/audio`) ne sont pas sauvegardés.
- Un retour en arrière change le programme, **pas la base**.
- Après une modification de `deploiement/` (Nginx, services, `sama-deployer.sh`) : recopiez le dossier sur prod-vm et relancez
  `installer-prod-vm.sh` avec les mêmes valeurs. Les secrets existants sont gardés. Le pipeline ne change jamais ces fichiers.

## 9. Pannes probables

| Ce que vous voyez | Cause probable |
|---|---|
| Tâche « stuck » | le runner n'a pas l'étiquette `sama`, ou il est *Protected* et la branche ne l'est pas |
| `Host key verification failed` | `SSH_HOTES_CONNUS` : adresse différente de `PROD_HOTE`, ou ligne incomplète |
| `Permission denied (publickey)` | `SSH_CLE_DEPLOIEMENT` sans retour à la ligne final, ou `IP_BUILD` fausse |
| Inscription refusée, code 403 | `CORS_ORIGINES` dans `/etc/sama/api.env` n'est pas exactement l'adresse tapée dans le navigateur |
| Code 429 à la connexion | plus de 10 essais par minute depuis la même adresse : attendre une minute |
| `sama-api` s'arrête aussitôt | `journalctl -u sama-api` : souvent la base ou un secret manquant |
| APK arrêté sans message | mémoire insuffisante sur build-vm |
