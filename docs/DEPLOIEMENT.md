# Installer SAMA sur 3 machines virtuelles : guide pas à pas

Ce guide est écrit pour une première fois. Suivez les étapes **dans l'ordre**, sans en sauter. Chaque étape dit quoi taper et
**ce que vous devez voir**. Si vous voyez autre chose, arrêtez-vous et regardez l'étape 13 (pannes).

> **État au 14/12/2026 : les étapes 0 à 7 ont été faites pour de vrai** sur le PC (VMware Workstation en français, GitLab 18).
> Les corrections trouvées en route sont intégrées dans ce guide (repères **Corrigé**). Les étapes 6.3 et 8 à 10 restent à vérifier.
> Les noms de menus sont donnés en français (VMware) et en anglais (GitLab), comme à l'écran.

| Étape | Quoi |
|---|---|
| 0 | Préparer le PC |
| 1 à 5 | **gitlab-vm** : créer la VM, installer Ubuntu, installer GitLab |
| 6 | **build-vm** : la machine qui teste et construit |
| 7 | **prod-vm** : la machine qui fait tourner SAMA |
| 8 à 10 | Envoyer le code, mettre en production, vérifier |
| 11 à 13 | Allumer et éteindre, aller plus loin, pannes |

### Quelques mots
- **VM** (machine virtuelle) : un ordinateur simulé dans une fenêtre de votre PC.
- **Swap** : un morceau de disque qui sert de mémoire de secours. Plus lent que la vraie mémoire.
- **Terminal** : la fenêtre où l'on tape des commandes. Sur Windows : PowerShell.
- **sudo** : « fais-le en tant qu'administrateur ». Linux demande votre mot de passe, et **rien ne s'affiche pendant que vous le tapez** :
  c'est normal.

Dans les titres des commandes, **PC** veut dire PowerShell sur Windows ; **gitlab-vm**, **build-vm**, **prod-vm** disent sur quelle VM taper.

---

## Étape 0. Préparer le PC

### Les 3 VM

| VM | Mémoire | Swap | Processeurs | Disque | Adresse |
|---|---|---|---|---|---|
| gitlab-vm | 3 Go (3072 Mo) | 4 Go | 2 | 35 Go | `172.16.249.10` |
| build-vm | 2 Go (2048 Mo) | 4 Go | 2 | 45 Go | `172.16.249.11` |
| prod-vm | 1,5 Go (1536 Mo) | 2 Go | 2 | 20 Go | `172.16.249.12` |

Les disques grandissent au besoin. Au maximum : 100 Go sur D:, plus environ 7 Go de mémoire des VM et 4 Go pour Ubuntu. Il y avait
133 Go libres le 13/12/2026.

### La règle la plus importante : pas les 3 VM en plein travail ensemble
Les trois VM demandent 6,5 Go et votre PC en a 7,8, dont Windows a besoin de 2 à 3. Donc :

| Moment | VM allumées |
|---|---|
| Installer une VM | seulement cette VM (gitlab-vm aussi pour relier build-vm) |
| Tests et construction | gitlab-vm + build-vm |
| Mise en production | les trois, **après avoir redémarré build-vm** : elle ne prend alors presque rien (étape 9) |
| Montrer SAMA | prod-vm seule |

Avant d'allumer une VM, **fermez Edge, Chrome, VS Code, Ollama et Claude Code**. Gardez un seul onglet de navigateur pour GitLab. Ce sera lent : c'est
normal.

### Vérifier le réseau de VMware
**PC** (touche Windows, tapez `powershell`, Entrée) :
```powershell
Get-NetIPAddress -AddressFamily IPv4 -InterfaceAlias "*VMnet8*" | Select-Object IPAddress
```
Vous devez voir `172.16.249.1`. C'est l'adresse de votre PC vue par les VM.
Si c'est autre chose, par exemple `192.168.80.1`, remplacez partout dans ce guide `172.16.249` par vos trois premiers nombres (`192.168.80`).

### Télécharger Ubuntu
1. Ouvrez <https://releases.ubuntu.com/24.04/> et téléchargez **ubuntu-24.04.5-live-server-amd64.iso** (3,8 Go). « server », pas « desktop » : sans
   interface graphique, il prend beaucoup moins de mémoire.
2. **PC** : créez le dossier des VM et vérifiez le fichier :
   ```powershell
   New-Item -ItemType Directory -Force D:\VM
   Move-Item $HOME\Downloads\ubuntu-24.04.5-live-server-amd64.iso D:\VM\
   (Get-FileHash D:\VM\ubuntu-24.04.5-live-server-amd64.iso).Hash.ToLower()
   ```
   Si votre navigateur enregistre ailleurs, changez le chemin de la deuxième ligne.

   **Corrigé** : si la fenêtre PowerShell était ouverte « en administrateur » (elle démarre dans `C:\WINDOWS\system32`), VMware refusera ensuite
   de créer une VM dans `D:\VM` (*Aucune autorisation pour effectuer cette opération*). Donnez les droits à votre compte :
   ```powershell
   icacls D:\VM /grant "${env:USERNAME}:(OI)(CI)F"
   ```

   Vous devez voir exactement :
   `97f3d7ffb032c3eb3b23d2c8be9cc76e60c2c1f2c0146ba5ba9fe01cafae0fd8`
   Sinon, le téléchargement est abîmé : recommencez-le. Si Ubuntu a sorti une version plus récente, comparez avec le fichier `SHA256SUMS`
   de la même page.

### Autoriser VMware à dépasser un peu la mémoire
Dans VMware Workstation : **Modifier > Préférences > Mémoire**, choisissez **Autoriser l'échange de l'essentiel de la mémoire de machine virtuelle**
(en anglais : *Allow most virtual machine memory to be swapped*), puis **OK**. Ne changez pas le chiffre de la mémoire réservée. Sans cela,
VMware peut refuser d'allumer la troisième VM. Si le choix est grisé, fermez VMware et rouvrez-le par clic droit > *Exécuter en tant
qu'administrateur*.

---

## Étape 1. Créer gitlab-vm dans VMware

Cliquez d'abord sur **Mon ordinateur** dans la liste de gauche : la VM se crée sur votre PC, pas dans une autre VM (Serveur-ESXi, NAS…).
Laissez éteintes les VM des anciens TP : elles prendraient toute la mémoire.

1. **Fichier > Nouvelle machine virtuelle** (ou `Ctrl+N`).
2. **Standard (recommandé)** > Suivant.
3. **J'installerai le système d'exploitation plus tard** > Suivant.
   Important : si vous donnez le fichier Ubuntu ici, VMware peut installer à votre place avec d'autres réglages.
4. Système : **Linux**, version : **Ubuntu 64 bits** > Suivant.
5. Nom : `gitlab-vm`. Emplacement : **`D:\VM\gitlab-vm`** (VMware propose C: : changez-le) > Suivant.
6. Taille du disque : `35`. Choisissez **Fractionner le disque virtuel en plusieurs fichiers** > Suivant.
7. **Personnaliser le matériel…** :
   - **Mémoire** : `3072` Mo.
   - **Processeurs** : 1 processeur, `2` cœurs par processeur.
   - **Nouveau CD/DVD** : **Utiliser un fichier image ISO**, Parcourir, `D:\VM\ubuntu-24.04.5-live-server-amd64.iso`. La case **Connecter à la mise sous tension** est cochée.
   - **Carte réseau** : **NAT**.
   - **Carte son** et **Imprimante**, s'ils existent : Supprimer. **Gardez Affichage et Contrôleur USB.**
   - Fermer.
8. **Terminer**.

**Ce que vous devez voir** : `gitlab-vm` dans la liste à gauche, avec 3 Go, 2 processeurs, 35 Go, NAT.

---

## Étape 2. Installer Ubuntu dans gitlab-vm

Cliquez sur **Mettre sous tension cette machine virtuelle**, puis dans la fenêtre noire. Fermez la petite fenêtre *Périphériques amovibles* (OK). La souris ne sert à rien ici :

| Touche | Effet |
|---|---|
| Flèches ou `Tab` | se déplacer |
| `Espace` | cocher ou décocher |
| `Entrée` | valider |
| `Ctrl + Alt` | **rendre la souris à Windows** |

Vous voyez d'abord un menu : choisissez **Try or Install Ubuntu Server**. Du texte défile une à deux minutes, puis les écrans arrivent :

| Écran | Quoi faire |
|---|---|
| Langue | `English`. Les messages d'erreur sont plus faciles à chercher sur Internet |
| Installer update available | **Continue without updating** |
| Keyboard | Layout **French** pour un clavier AZERTY, puis Done |
| Type of installation | **Ubuntu Server** (pas *minimized*), Done |
| **Network** | voir juste en dessous |
| Proxy | laisser vide, Done |
| Mirror | attendre le message *This mirror location passed tests*, Done |
| **Storage** | voir juste en dessous |
| **Profile** | voir juste en dessous |
| Ubuntu Pro | **Skip for now** |
| **SSH** | cocher **Install OpenSSH server** avec `Espace` (un `X` apparaît), Done |
| Featured snaps | ne rien cocher, Done |

### Écran Network : une adresse fixe
Choisissez la carte (souvent `ens33` ou `ens160`) > `Entrée` > **Edit IPv4** > **Manual**, puis :

| Champ | gitlab-vm |
|---|---|
| Subnet | `172.16.249.0/24` |
| Address | `172.16.249.10` |
| Gateway | `172.16.249.2` |
| Name servers | `172.16.249.2` |
| Search domains | vide |

Remplissez **les quatre champs** : sans *Subnet*, un message rouge *should be in CIDR form* empêche d'enregistrer.
**Save**, puis **Done**. **Vous devez voir** `static 172.16.249.10/24` sous la carte (et plus `DHCPv4`).

### Écran Storage : décocher LVM
Laissez **Use an entire disk**. Descendez sur **Set up this disk as an LVM group** et **décochez** avec `Espace`. Sinon Ubuntu n'utilise que la
moitié du disque.
Done, Done. Un message demande de confirmer une action destructrice : **Continue**. Cela n'efface que le disque simulé de la VM, pas votre PC.

### Écran Profile

| Champ | Valeur |
|---|---|
| Your name | `moi` |
| Your server's name | `gitlab-vm` |
| Pick a username | `moi` (surtout pas `sama` ni `deploiement` : ces noms servent plus tard) |
| Password | un mot de passe que vous retiendrez. Testez-le sur un bout de papier : les touches dépendent du clavier choisi |

Mot de passe : seulement des lettres et des chiffres, sans accent ni symbole (ils changent de place entre AZERTY et QWERTY), et pas votre prénom.
Ne l'écrivez dans aucun fichier du projet.

L'installation dure de 5 à 20 minutes, dont le téléchargement des mises à jour de sécurité. Attendez **Reboot Now** en bas, puis `Entrée`. Si Ubuntu demande *Please remove the installation medium, then
press ENTER*, appuyez sur `Entrée`.

**Ce que vous devez voir** :
```
gitlab-vm login:
```
Si des lignes s'affichent par-dessus, appuyez sur `Entrée`. Tapez `moi`, Entrée, puis votre mot de passe. Vous voyez alors `moi@gitlab-vm:~$` :
Ubuntu attend vos commandes.

---

## Étape 3. Se connecter depuis Windows et vérifier

Dans la fenêtre de VMware, on ne peut pas copier-coller facilement. On travaille donc depuis PowerShell.

**PC** :
```powershell
ssh moi@172.16.249.10
```
La première fois, SSH demande `Are you sure you want to continue connecting` : tapez `yes`. Puis votre mot de passe.
Avant de répondre, comparez l'empreinte `ED25519 key fingerprint is SHA256:…` avec la ligne `(ED25519)` affichée par la VM au démarrage : elles
doivent être identiques. C'est la preuve que vous parlez à votre VM.

Coller dans PowerShell : clic droit (ou `Ctrl+V`). Collez **une commande `sudo` à la fois** quand le mot de passe va être demandé : sinon les lignes
suivantes sont avalées par la question du mot de passe.

**gitlab-vm**, une ligne à la fois :
```bash
df -h /
ping -c 3 ubuntu.com
```
**Ce que vous devez voir** :
- `df` : environ `34G` dans *Size*. Si vous lisez 14, 15 ou 17G, LVM n'a pas été décoché. **Corrigé** : pas besoin de tout refaire, agrandissez :
  ```bash
  sudo lvextend -l +100%FREE /dev/ubuntu-vg/ubuntu-lv
  sudo resize2fs /dev/ubuntu-vg/ubuntu-lv
  df -h /
  ```
- `ping` : `3 packets transmitted, 3 received`. Sinon, coupez votre VPN (Proton VPN peut bloquer les VM) et réessayez.

### Corrigé : si un écran de l'installation a été raté

**`ssh` répond *Connection refused*** (OpenSSH non coché) : dans la fenêtre VMware, tapez
```bash
sudo apt update
sudo apt install -y openssh-server
sudo systemctl enable --now ssh
```

**Le nom d'utilisateur n'est pas `moi`** (par exemple `sama`) : connecté avec ce nom, créez `moi`, reconnectez-vous avec `moi`, puis supprimez l'ancien.
```bash
sudo adduser --gecos "" moi
sudo usermod -aG sudo moi
exit
```
```bash
sudo pkill -KILL -u sama
sudo deluser --remove-home sama
ls /home
```
`ls /home` doit afficher seulement `moi`. Le `pkill` ferme la session encore ouverte dans la fenêtre VMware.

**L'adresse n'est pas fixe** (vous lisez `DHCPv4` ou une adresse comme `172.16.249.135`) : connecté avec `moi`, collez ce bloc (adresse de **cette** VM
à la 7ᵉ ligne : `.10`, `.11` ou `.12`) :
```bash
sudo tee /etc/netplan/01-sama.yaml >/dev/null <<'EOF'
network:
  version: 2
  ethernets:
    ens33:
      dhcp4: false
      addresses: [172.16.249.10/24]
      routes:
        - to: default
          via: 172.16.249.2
      nameservers:
        addresses: [172.16.249.2]
EOF
```
Vérifiez avec `sudo cat /etc/netplan/01-sama.yaml`, puis **une ligne à la fois** :
```bash
echo 'network: {config: disabled}' | sudo tee /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
sudo rm -f /etc/netplan/50-cloud-init.yaml
sudo chmod 600 /etc/netplan/01-sama.yaml
sudo netplan apply
```
La connexion se coupe (`Connection reset`) : c'est normal. Reconnectez-vous à la nouvelle adresse : `ssh moi@172.16.249.10`.

**Ubuntu propose `New release '26.04.1 LTS' available`** : ne lancez pas `do-release-upgrade`. Les scripts sont faits pour 24.04.

### Prendre une photo de la VM (conseillé)
Si l'étape suivante se passe mal, vous reviendrez ici en une minute.
1. **gitlab-vm** : `sudo poweroff`
2. VMware : clic droit sur gitlab-vm > **Instantané > Prendre un instantané…**, nom : `Ubuntu propre`.
3. Rallumez la VM, attendez `gitlab-vm login:`, reconnectez-vous avec `ssh`.

Quand tout marchera, supprimez cette photo (*Instantané > Gestionnaire d'instantanés > Supprimer*) : elle prend de la place.

---

## Étape 4. Installer GitLab

1. **PC**, dans une **deuxième** fenêtre PowerShell :
   ```powershell
   cd C:\Users\HP\Documents\SAMA
   scp -r deploiement moi@172.16.249.10:
   ```
   **Vous devez voir** une liste de fichiers avec `100%`.
2. **gitlab-vm** :
   ```bash
   cd deploiement
   sudo URL_GITLAB=http://172.16.249.10 bash installer-gitlab-vm.sh
   ```
   Le script crée les 4 Go de swap, puis installe GitLab avec les
   [réglages officiels pour peu de mémoire](https://docs.gitlab.com/omnibus/settings/memory_constrained_envs/) : un seul processus Puma, moins de tâches
   Sidekiq, surveillance coupée. Ils sont dans `deploiement/gitlab.rb`.

   Comptez de 20 minutes à une heure (environ une heure le 14/12/2026), avec des milliers de lignes. **Ne fermez pas la fenêtre**, même si rien ne bouge pendant plusieurs minutes.

**Ce que vous devez voir** au début :
```
               total        used        free ...
Mem:           2.8Gi ...
Swap:          4.0Gi ...
```
et à la fin :
```
gitlab Reconfigured!
...
GitLab est installé : http://172.16.249.10
```

3. **gitlab-vm** :
   ```bash
   sudo gitlab-ctl status
   free -h
   ```
   **Vous devez voir** 8 lignes qui commencent toutes par `run:` (gitaly, gitlab-workhorse, logrotate, nginx, postgresql, puma, redis, sidekiq).
   Une ligne `down:` est un problème. Environ 2,5 Go utilisés et un peu de swap, c'est normal.

---

## Étape 5. Premier réglage de GitLab

1. **gitlab-vm** : lisez le premier mot de passe. Ne le gardez pas ailleurs, vous le changez tout de suite.
   ```bash
   sudo grep Password: /etc/gitlab/initial_root_password
   ```
2. **PC**, dans le navigateur : `http://172.16.249.10`. Une erreur **502** pendant les 5 à 10 premières minutes est normale : GitLab démarre encore.
3. Connectez-vous : utilisateur `root`, et ce mot de passe. **Corrigé** : GitLab affiche des écrans d'accueil (*Create your first project* avec un
   groupe, *Set up your profile*…) : cliquez **Skip** à chacun. Le projet doit être sous `root`, pas dans un groupe.
4. Mot de passe : ouvrez `http://172.16.249.10/-/user_settings/password/edit` (ou *Edit profile > Password*) et mettez votre propre mot de passe.
   GitLab vous déconnecte, reconnectez-vous.
5. Inscriptions : ouvrez `http://172.16.249.10/admin/application_settings/general`. **Corrigé** : dans GitLab 18 la section s'appelle
   **New user account restrictions** et la case **Allow new user accounts** (pas *Sign-up enabled*). Décochez-la, **Save changes** de cette section.
   L'avertissement *Check the restrictions for new users* en haut de la page disparaît.
   Attention : dans la section voisine **Sign-in restrictions**, ne décochez pas *Allow password authentication for Git over HTTP(S)* : l'étape 8 en a besoin.
6. Ouvrez `http://172.16.249.10/admin/application_settings/metrics_and_profiling`. **Corrigé** : la case s'appelle
   **Enable GitLab Prometheus metrics endpoint**. Décochez-la, Save changes.
   Facultatif, dans **Usage statistics** de la même page : décochez *Enable version check*, *Enable Service Ping* et *Enable Service Ping Generation*,
   Save changes. GitLab n'envoie alors plus de statistiques à l'extérieur. L'avertissement *Service Ping payload not found* peut être ignoré.
7. Créez le projet : **+ > New project/repository > Create blank project**.
   - Nom : `sama`. Dans *Project URL*, choisissez `root`.
   - Visibilité : **Private**.
   - **Décochez** *Initialize repository with a README*.
   - Create project.

**Ce que vous devez voir** : la page du projet vide, à l'adresse `http://172.16.249.10/root/sama`.
N'exécutez **pas** les commandes que GitLab propose sur cette page (`git remote rename origin…`) : elles couperaient le lien avec GitHub. L'étape 8
ajoute GitLab à côté de GitHub.

Vous utilisez ici le compte `root` pour rester simple : cette machine n'est visible que de votre PC. N'ouvrez jamais ce GitLab sur Internet tel quel.

---

## Étape 6. build-vm

### 6.1 Créer la VM et installer Ubuntu
Éteignez gitlab-vm (`sudo poweroff`). Refaites **les étapes 1, 2 et 3** avec ces valeurs :

| | build-vm |
|---|---|
| Nom et dossier | `build-vm`, `D:\VM\build-vm` |
| Disque | `45` Go |
| Memory | `2048` MB |
| Processors | `2` cœurs |
| Address | `172.16.249.11` (les autres champs du réseau ne changent pas) |
| Your server's name | `build-vm` |

`df -h /` doit montrer environ `44G`.

### 6.2 Installer les outils
1. Lisez les [licences du SDK Android](https://developer.android.com/studio/terms). Continuez seulement si vous les acceptez.
2. **PC** :
   ```powershell
   cd C:\Users\HP\Documents\SAMA
   scp -r deploiement moi@172.16.249.11:
   ```
3. **build-vm** :
   ```bash
   cd deploiement
   sudo ACCEPTER_LICENCES_ANDROID=oui bash installer-build-vm.sh
   ```
   Plusieurs Go sont téléchargés : prévoyez une bonne connexion et une heure ou plus.

**Ce que vous devez voir** : plusieurs lignes `OK` après les téléchargements (les fichiers sont bien les originaux), puis les versions de Flutter (`3.47.9`),
Node (`v24.20.0`), Maven, Python (`3.12`), et à la fin `Outils installés.` Environ 40 minutes le 14/12/2026 avec une bonne connexion.
Les messages `gitlab-ci-multi-runner: the service is not installed` et `docker not found … skipping clear-docker-cache` sont normaux : le runner
fonctionne en mode `shell`, sans Docker.

**Gagner du temps** : pendant ce téléchargement, gitlab-vm étant éteinte, vous pouvez déjà faire l'étape 7.1 et 7.2 (créer et installer prod-vm,
créer la clé). build-vm et prod-vm ensemble prennent 3,5 Go : le PC suit. N'allumez pas gitlab-vm en même temps.

### 6.3 Relier build-vm à GitLab
1. Rallumez gitlab-vm et attendez que le site réponde.
2. Navigateur : projet **sama > Settings > CI/CD > Runners > New project runner** (ou *Create project runner*).
   - Tags : `sama`
   - Create runner. GitLab affiche un jeton qui commence par `glrt-`. Laissez la page ouverte.
3. **build-vm** :
   ```bash
   sudo gitlab-runner register --url http://172.16.249.10 --executor shell
   ```
   Le programme pose des questions : `Entrée` pour l'adresse, collez le jeton (clic droit) quand il demande *registration token* ou *authentication
   token*, `Entrée` pour le nom. N'écrivez ce jeton dans aucun fichier.
4. Vérifiez qu'une seule tâche tourne à la fois :
   ```bash
   sudo grep concurrent /etc/gitlab-runner/config.toml
   ```

**Ce que vous devez voir** : `Runner registered successfully`, puis `concurrent = 1`. Dans GitLab, la page *Runners* montre un rond vert.

Les limites de mémoire sont déjà en place : Gradle 1,3 Go, Maven 0,4 Go, Node 1 Go. Elles sont dans `/home/gitlab-runner/.gradle/gradle.properties` et
`/etc/profile.d/sama-outils.sh`.

---

## Étape 7. prod-vm

### 7.1 Créer la VM et installer Ubuntu
Éteignez gitlab-vm (build-vm peut rester allumée, voir « Gagner du temps » à l'étape 6.2). Refaites **les étapes 1, 2 et 3** avec :

| | prod-vm |
|---|---|
| Nom et dossier | `prod-vm`, `D:\VM\prod-vm` |
| Disque | `20` Go |
| Memory | `1536` MB |
| Processors | `2` cœurs |
| Address | `172.16.249.12` |
| Your server's name | `prod-vm` |

`df -h /` doit montrer environ `20G`.

### 7.2 Créer la clé de déploiement
Elle permet à build-vm d'envoyer une nouvelle version à prod-vm. **PC** :
```powershell
ssh-keygen -t ed25519 -f $HOME\.ssh\sama-deploiement -C sama-deploiement
```
Quand il demande une *passphrase*, appuyez deux fois sur `Entrée` sans rien taper. Deux fichiers sont créés :
- `sama-deploiement` : la clé **privée**. Ne l'envoyez à personne, ne la mettez pas dans le projet.
- `sama-deploiement.pub` : la clé publique, celle que l'on donne à prod-vm.

### 7.3 Installer
1. **PC** :
   ```powershell
   cd C:\Users\HP\Documents\SAMA
   scp -r deploiement moi@172.16.249.12:
   scp $HOME\.ssh\sama-deploiement.pub moi@172.16.249.12:
   ```
2. **prod-vm** :
   ```bash
   cd deploiement
   ```
   ```bash
   sudo ADRESSE=172.16.249.12 IP_BUILD=172.16.249.11 IP_ADMIN=172.16.249.1 CLE_PUBLIQUE=$HOME/sama-deploiement.pub bash installer-prod-vm.sh
   ```
   (Sur une seule ligne : le `\` de fin de ligne se colle mal dans PowerShell.)

**Ce que vous devez voir** : les titres `== Base de données`, `== Nginx`, `== Pare-feu`…, puis :
```
prod-vm est prête : https://172.16.249.12
Empreinte SSH à mettre dans la variable GitLab SSH_HOTES_CONNUS ...
<PROD_HOTE> ssh-ed25519 AAAA...
```
**Copiez cette dernière ligne** dans le Bloc-notes en la sélectionnant à la souris (ne la retapez pas : un seul caractère faux et le déploiement
échoue), et remplacez `<PROD_HOTE>` par `172.16.249.12`. Ce n'est pas un secret : c'est l'empreinte publique de prod-vm.
Le script dit aussi *erreur 404 ou 500 normale avant le premier déploiement* : c'est attendu.

Le script a créé lui-même le mot de passe de la base et le secret des connexions dans `/etc/sama/api.env`. Vous n'avez pas à les connaître. Ne les copiez
nulle part. Seul votre PC et build-vm peuvent se connecter en SSH à prod-vm.

---

## Étape 8. Envoyer le code à GitLab

Allumez **gitlab-vm et build-vm**. prod-vm reste éteinte.

### 8.1 Les variables
Navigateur : projet **sama > Settings > CI/CD > Variables > Add variable**. Pour chacune, cochez **Protect variable** et décochez *Expand variable
reference*.

| Key | Type | Value |
|---|---|---|
| `SAMA_API_URL` | Variable | `https://172.16.249.12` |
| `PROD_HOTE` | Variable | `172.16.249.12` |
| `SSH_HOTES_CONNUS` | **File** | la ligne de l'étape 7, avec `172.16.249.12` à la place de `<PROD_HOTE>` |
| `SSH_CLE_DEPLOIEMENT` | **File** | la clé privée (voir dessous) |

**Vérifiez la colonne Type avant d'enregistrer.** Avec `File`, GitLab écrit la valeur dans un fichier et donne au pipeline le *chemin* de ce
fichier : c'est voulu pour les deux variables SSH, mais faux pour `SAMA_API_URL` et `PROD_HOTE` (voir les pannes, étape 13).

Pour copier la clé privée sans l'afficher, **PC** :
```powershell
Get-Content $HOME\.ssh\sama-deploiement -Raw | Set-Clipboard
```
Dans GitLab 18, il n'y a pas de fichier à choisir, même avec le type **File** : collez la clé dans le champ *Value*, puis videz le presse-papiers : `Set-Clipboard " "`.

GitLab ne sait pas masquer une clé de plusieurs lignes : choisissez la visibilité **Visible**. Le pipeline ne l'affiche jamais.

### 8.2 Protéger la branche
**Settings > Repository > Protected branches > Add protected branch**. Tapez `plateforme-sama`, choisissez **Create wildcard `plateforme-sama`**,
*Allowed to merge* et *Allowed to push and merge* : **Maintainers**, puis Protect. Sans cela, ni l'APK ni la mise en production n'apparaissent.

### 8.3 Envoyer
**PC** (GitHub reste en place, GitLab s'ajoute) :
```powershell
cd C:\Users\HP\Documents\SAMA
git remote add gitlab http://172.16.249.10/root/sama.git
git push gitlab plateforme-sama
```
Une fenêtre demande un compte : `root` et votre mot de passe GitLab.

Si le mot de passe est refusé, créez un jeton dans GitLab : **votre photo > Edit profile > Access tokens** (ou *Personal access tokens*), avec une date
de fin et seulement la case `write_repository`. Refaites le `git push` avec `root` et ce jeton **à la place du mot de passe**. GitLab ne le montre
qu'une fois ; ne le mettez ni dans le projet ni dans l'adresse du dépôt.

**Ce que vous devez voir** : `* [new branch] plateforme-sama -> plateforme-sama`. Puis, dans GitLab, **Build > Pipelines** :

| Étape | Tâches, une par une |
|---|---|
| test | `backend`, `ia`, `web`, `mobile` |
| construction | `apk`, puis `livraison` |
| deploiement | `production`, avec un bouton ▶. **Ne cliquez pas encore** |

Cliquez sur une tâche pour lire ce qu'elle fait. Vert = réussi, rouge = échec, gris = attend son tour.
**La première fois est longue, peut-être plusieurs heures** : tout est téléchargé, et l'APK seul a pris 15 minutes sur le PC avec ces mêmes limites, hors téléchargements (2,6 Go au plus : le swap servira). Branchez
le PC et empêchez la mise en veille.

Si `apk` n'apparaît pas, la branche n'était pas protégée : faites 8.2, puis **Build > Pipelines > New pipeline**, branche `plateforme-sama`.

---

## Étape 9. Mettre en production

Quand `livraison` est vert :

1. **build-vm** : `sudo reboot`. La construction a rempli sa mémoire ; après un redémarrage, elle en prend très peu au PC.
2. Attendez une minute, puis allumez **prod-vm** et attendez `prod-vm login:`.
3. GitLab > **Build > Pipelines** > votre pipeline > ▶ à côté de `production`.

**Ce que vous devez voir** à la fin de la tâche (Java peut mettre plusieurs minutes à démarrer) :
```
[sama] Service IA répond
[sama] API répond
[sama] Terminé : ... est en ligne.
```
Si la nouvelle version ne répond pas, la précédente est remise en place automatiquement. Au tout premier déploiement, il n'y a pas de version
précédente : lisez le message d'erreur affiché.

4. Éteignez gitlab-vm et build-vm : `sudo poweroff` dans chacune.

### Les voix (une seule fois)
**prod-vm**, environ 250 Mo :
```bash
sudo SAMA_VOIX=/opt/sama/voix python3 /opt/sama/actuelle/ml/installer_voix.py
```
**Vous devez voir** quatre lignes `.onnx` qui finissent par ces empreintes :

| Fichier | Empreinte |
|---|---|
| darija.onnx | `c73cc15a9c34746c` |
| arabe.onnx | `51b34b7b88800a6c` |
| francais.onnx | `b1d946fd68d03471` |
| anglais.onnx | `6f52a751e2349abe` |

Sans les voix, SAMA répond par écrit seulement. Licences : `ml/README.md`.

---

## Étape 10. Ouvrir SAMA et vérifier

### Faire accepter le certificat par votre PC
Votre navigateur ne connaît pas encore prod-vm.

1. **prod-vm** :
   ```bash
   sudo install -m 644 /etc/sama/tls/autorite.crt /home/moi/autorite.crt
   ```
2. **PC** :
   ```powershell
   scp moi@172.16.249.12:autorite.crt $HOME\Downloads\
   Import-Certificate -FilePath $HOME\Downloads\autorite.crt -CertStoreLocation Cert:\CurrentUser\Root
   ```
   Windows demande confirmation : le nom doit être **SAMA autorite locale**. Répondez Oui.
3. Fermez complètement le navigateur et rouvrez-le.

Faites-le seulement sur votre PC de test. À la fin du projet, retirez-le :
```powershell
Get-ChildItem Cert:\CurrentUser\Root | Where-Object Subject -like "*SAMA autorite locale*" | Remove-Item
```

### La liste à cocher
Navigateur : `https://172.16.249.12`
- [ ] la page s'affiche avec un cadenas, dans les quatre langues
- [ ] inscription, position, puis chargement des données NASA
- [ ] une question : réponse écrite **et** voix
- [ ] une activité ajoutée est encore là après déconnexion et reconnexion
- [ ] `http://172.16.249.12:8080` et `http://172.16.249.12:8000` ne répondent **pas**

**prod-vm** :
```bash
systemctl is-active sama-api sama-ia nginx postgresql
free -h
systemctl status sama-api sama-ia --no-pager | grep Memory
```
**Vous devez voir** quatre fois `active`. Sur le PC, l'API prenait 400 Mo et le service IA jusqu'à 770 Mo : un peu de swap utilisé est donc normal.

---

## Étape 11. Au quotidien

**Toujours éteindre avec `sudo poweroff`**, jamais avec *Suspend* (l'horloge se décale) ni en fermant brutalement.

| Vous voulez | Allumez | Puis |
|---|---|---|
| montrer SAMA | prod-vm | `https://172.16.249.12`, après 2 ou 3 minutes |
| tester une modification | gitlab-vm, build-vm | `git push gitlab plateforme-sama` |
| la mettre en ligne | les trois | étape 9 |

| Besoin | Commande sur prod-vm |
|---|---|
| Lire les erreurs | `sudo journalctl -u sama-api -u sama-ia -n 100` |
| Versions disponibles | `ls -lt /opt/sama/versions` |
| Revenir en arrière | `sudo sama-deployer <commit complet>` |
| Sauvegarder la base | `sudo -u postgres pg_dump -Fc -f /var/backups/sama/manuel.dump sama` |
| Restaurer la base | `sudo systemctl stop sama-api`, puis `sudo -u postgres pg_restore --clean --if-exists -d sama <fichier>`, puis `sudo systemctl start sama-api` |

- La base est sauvegardée à chaque déploiement (7 copies), **sur la même VM** et sans les audios. Copiez-les ailleurs avant une démonstration importante.
- Un retour en arrière change le programme, **pas la base**.
- Après une modification du dossier `deploiement/`, recopiez-le avec `scp` et relancez le script de la VM avec les mêmes valeurs. Les secrets sont gardés.

---

## Étape 12. Plus tard

### L'application sur un téléphone
Avec cette installation, **l'APK ne marchera pas** : le téléphone ne voit pas le réseau interne de VMware, et il refuse le certificat local. Il faut un nom
de domaine et une machine visible sur Internet. Le script est prêt : `ADRESSE=sama.exemple.ma` et `EMAIL_CERTIFICAT=<votre adresse>` (votre adresse est
envoyée à Let's Encrypt et ses conditions sont acceptées).

### Signer l'APK avec votre clé
Sans elle, l'APK est signé avec une clé de test : il s'installe, mais ne pourra pas être mis à jour par une version signée autrement.
```powershell
keytool -genkeypair -v -keystore $HOME\sama.p12 -storetype PKCS12 -alias sama -keyalg RSA -keysize 4096 -validity 10000
[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\sama.p12")) | Set-Clipboard
```
`keytool` est dans le dossier `bin` de Java (`~\.jdks\...\bin`). Ajoutez dans GitLab `SAMA_KEYSTORE_BASE64` (collez), `SAMA_KEYSTORE_MDP`,
`SAMA_CLE_ALIAS` (`sama`) et `SAMA_CLE_MDP` (le même mot de passe) : protégées, et **masquées** sauf l'alias, trop court. Gardez une copie de `sama.p12`
et du mot de passe : perdus, plus aucune mise à jour n'est possible.

---

## Étape 13. Pannes

| Ce que vous voyez | Quoi faire |
|---|---|
| VMware : *not enough physical memory* | fermez des programmes ou une VM ; vérifiez le réglage *Memory* de l'étape 0 |
| Tout le PC est très lent | trop de VM allumées ensemble : revoyez le tableau de l'étape 0 |
| La VM n'a pas Internet | coupez le VPN ; vérifiez *Network Adapter : NAT* et la passerelle `172.16.249.2` |
| `ssh` : *Connection timed out* | la VM est-elle allumée ? Attendez `login:`. Vérifiez l'adresse avec `ip a` dans la fenêtre VMware |
| `ssh` : *Connection refused* | OpenSSH n'a pas été coché : dans la VM, `sudo apt install openssh-server` |
| `ssh` : *REMOTE HOST IDENTIFICATION HAS CHANGED* | vous avez refait la VM : **PC**, `ssh-keygen -R 172.16.249.10` (l'adresse de cette VM) |
| `Disque trop plein` | LVM n'a pas été décoché (étape 2) |
| Script arrêté par une coupure Internet | relancez la même commande : il reprend |
| GitLab : erreur 502 | attendez 10 minutes, puis `sudo gitlab-ctl status` et `free -h`. Si besoin : `sudo gitlab-ctl restart` |
| Tâche *stuck* ou *pending* | build-vm est éteinte, ou le runner n'a pas l'étiquette `sama` |
| Tâche arrêtée avec `Killed`, `exit code 137` ou *Gradle daemon disappeared* | mémoire pleine. Vérifiez `free -h` (swap de 4 Go), redémarrez build-vm et relancez la tâche avec ↻ |
| Job production bloqué en canceling, verrou resource_group toujours pris | Sur **build-vm**, `sudo systemctl restart gitlab-runner`, puis faites **Retry** sur le job. Vérifiez que l'ancien job est terminé avant de relancer. |
| `Java heap space` ou `Metaspace` dans `apk` | sur build-vm, montez `-Xmx1280m` à `-Xmx1536m` dans `/home/gitlab-runner/.gradle/gradle.properties` |
| `Host key verification failed` | `SSH_HOTES_CONNUS` : il faut `172.16.249.12 ssh-ed25519 AAAA…` sur une seule ligne |
| Tâche `production` : `cp: cannot create regular file 'deploiement@/home/gitlab-runner/builds/.../PROD_HOTE:/opt/sama/arrivees/'` | `PROD_HOTE` est de type **File** : remettez **Variable** (8.1), puis relancez `production` avec ↻ |
| L'application mobile n'a pas la bonne adresse, alors que `apk` est vert | `SAMA_API_URL` était de type **File** pendant `apk` : remettez **Variable**, puis relancez `apk`, `livraison` et `production`, dans cet ordre |
| `git push` vers GitLab : mot de passe refusé (*HTTP Basic: Access denied*) | utilisez un jeton d'accès personnel `write_repository` à la place du mot de passe (8.3) |
| `Permission denied (publickey)` | `SSH_CLE_DEPLOIEMENT` : recollez la clé **privée** entière, type **File** |
| Plus de SSH vers prod-vm | l'adresse `IP_ADMIN` était fausse. Dans la fenêtre VMware : `sudo ufw allow from 172.16.249.1 to any port 22 proto tcp` |
| Inscription refusée, code 403 | ouvrez exactement `https://172.16.249.12` |
| Code 429 à la connexion | plus de 10 essais en une minute : attendez |
| Écran « service indisponible » après une question | service IA encore en démarrage, ou mémoire pleine : `sudo systemctl restart sama-ia` |
| `sama-api` s'arrête aussitôt | `sudo journalctl -u sama-api -n 100` : gardez ce texte pour chercher l'erreur |
