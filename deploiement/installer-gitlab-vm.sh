#!/usr/bin/env bash
# gitlab-vm : installe GitLab CE. Ubuntu 24.04, 4 processeurs, 8 Go de mémoire, 50 Go de disque.
# Usage : sudo URL_GITLAB=http://192.168.56.10 ./installer-gitlab-vm.sh
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "Lancer avec sudo."; exit 1; }
[[ "${URL_GITLAB:-}" =~ ^https?://[A-Za-z0-9.-]+(:[0-9]+)?$ ]] || { echo "Donner URL_GITLAB=http://<adresse de gitlab-vm>"; exit 1; }

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y ca-certificates curl openssh-server tzdata ufw
timedatectl set-timezone Africa/Casablanca

# Dépôt officiel de GitLab.
if [[ ! -f /etc/apt/sources.list.d/gitlab_gitlab-ce.list ]]; then
  script="$(mktemp)"
  curl -fsSL https://packages.gitlab.com/install/repositories/gitlab/gitlab-ce/script.deb.sh -o "$script"
  bash "$script"
  rm -f "$script"
fi
EXTERNAL_URL="$URL_GITLAB" apt-get install -y gitlab-ce

ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

cat <<FIN

GitLab est installé : $URL_GITLAB
Compte : root. Premier mot de passe (effacé après 24 h) :
  sudo grep Password: /etc/gitlab/initial_root_password
Changez-le tout de suite, puis suivez docs/DEPLOIEMENT.md, partie 2.
FIN
