#!/usr/bin/env bash
# gitlab-vm : installe GitLab CE. Ubuntu 24.04, 2 processeurs, 3 Go de mémoire + 4 Go de swap, 35 Go de disque.
# À lancer depuis le dossier « deploiement » copié sur la machine.
# Usage : sudo URL_GITLAB=http://172.16.249.10 bash installer-gitlab-vm.sh
set -euo pipefail

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ICI/commun.sh"

[[ $EUID -eq 0 ]] || { echo "Lancer avec sudo."; exit 1; }
[[ "${URL_GITLAB:-}" =~ ^https?://[A-Za-z0-9.-]+(:[0-9]+)?$ ]] || { echo "Donner URL_GITLAB=http://<adresse de gitlab-vm>"; exit 1; }

export DEBIAN_FRONTEND=noninteractive
attendre_apt
preparer_swap 4
apt-get update
apt-get install -y ca-certificates curl openssh-server tzdata ufw
timedatectl set-timezone Africa/Casablanca

# Avant l'installation : GitLab démarre ainsi directement avec peu de mémoire.
install -d -m 755 /etc/gitlab
if [[ -f /etc/gitlab/gitlab.rb ]]; then cp -p /etc/gitlab/gitlab.rb "/etc/gitlab/gitlab.rb.$(date +%Y%m%d-%H%M%S)"; fi
sed "s#@URL_GITLAB@#$URL_GITLAB#" "$ICI/gitlab.rb" > /etc/gitlab/gitlab.rb
chmod 600 /etc/gitlab/gitlab.rb

# Dépôt officiel de GitLab.
if [[ ! -f /etc/apt/sources.list.d/gitlab_gitlab-ce.list ]]; then
  script="$(mktemp)"
  curl -fsSL https://packages.gitlab.com/install/repositories/gitlab/gitlab-ce/script.deb.sh -o "$script"
  bash "$script"
  rm -f "$script"
fi
EXTERNAL_URL="$URL_GITLAB" apt-get install -y gitlab-ce
gitlab-ctl reconfigure

ufw allow OpenSSH
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

cat <<FIN

GitLab est installé : $URL_GITLAB
Compte : root. Premier mot de passe (effacé après 24 h) :
  sudo grep Password: /etc/gitlab/initial_root_password
Changez-le tout de suite, puis suivez docs/DEPLOIEMENT.md, étape 5.
FIN
