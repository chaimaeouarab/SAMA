#!/usr/bin/env bash
# Active une version de SAMA sur prod-vm. Installé dans /usr/local/sbin/sama-deployer.
# Usage : sudo sama-deployer <identifiant complet du commit>
#
# Nouvelle version : lit /opt/sama/arrivees/sama-<commit>.tar.gz.
# Retour en arrière : redonner l'identifiant d'une version encore présente dans /opt/sama/versions.
# Si la nouvelle version ne répond pas, la précédente est remise en place.
set -euo pipefail
umask 022

RACINE=/opt/sama
SAUVEGARDES=/var/backups/sama
GARDER=5

dire() { echo "[sama] $*"; }

COMMIT="${1:-}"
# Cet argument arrive par SSH et sert dans des chemins : rien d'autre que 40 chiffres hexadécimaux.
[[ "$COMMIT" =~ ^[0-9a-f]{40}$ ]] || { dire "Usage : sama-deployer <commit, 40 caractères>"; exit 2; }

exec 9>/run/lock/sama-deployer.lock
flock -n 9 || { dire "Un autre déploiement est en cours."; exit 1; }

VERSION="$RACINE/versions/$COMMIT"
ARCHIVE="$RACINE/arrivees/sama-$COMMIT.tar.gz"
PRECEDENTE="$(readlink "$RACINE/actuelle" || true)"

if [[ ! -d "$VERSION" ]]; then
  [[ -f "$ARCHIVE" ]] || { dire "Archive absente : $ARCHIVE"; exit 1; }
  dire "Extraction"
  TEMPORAIRE="$(mktemp -d "$RACINE/versions/.nouvelle.XXXXXX")"
  trap 'rm -rf "$TEMPORAIRE"' EXIT
  tar -xzf "$ARCHIVE" -C "$TEMPORAIRE" --no-same-owner --no-same-permissions
  for f in api/sama-backend.jar web/index.html ml/app/main.py ml/requirements.txt assets/data/crops.json; do
    [[ -f "$TEMPORAIRE/$f" ]] || { dire "Archive incomplète : $f manque"; exit 1; }
  done

  # Un environnement Python par liste de bibliothèques : refait seulement si elle change.
  CLE="$( (python3 --version; cat "$TEMPORAIRE/ml/requirements.txt") | sha256sum | cut -c1-16)"
  VENV="$RACINE/venvs/$CLE"
  if [[ ! -f "$VENV/.pret" ]]; then
    dire "Installation des bibliothèques Python"
    rm -rf "$VENV"
    python3 -m venv "$VENV"
    # Paquets déjà compilés seulement : aucun code d'installation n'est exécuté en root.
    "$VENV/bin/python" -m pip install --quiet --only-binary :all: -r "$TEMPORAIRE/ml/requirements.txt"
    touch "$VENV/.pret"
  fi
  ln -s "$VENV" "$TEMPORAIRE/venv"
  chmod 755 "$TEMPORAIRE"
  mv "$TEMPORAIRE" "$VERSION"
  trap - EXIT
fi
rm -f "$ARCHIVE"

dire "Sauvegarde de la base"
install -d -m 700 -o postgres -g postgres "$SAUVEGARDES"
runuser -u postgres -- pg_dump -Fc -f "$SAUVEGARDES/sama-$(date +%Y%m%d-%H%M%S).dump" sama
find "$SAUVEGARDES" -name 'sama-*.dump' -printf '%T@ %p\n' | sort -rn | tail -n +8 | cut -d' ' -f2- | xargs -r rm -f --

activer() {
  # « mv -T » remplace le lien d'un seul coup : Nginx ne voit jamais un dossier absent.
  ln -s "$1" "$RACINE/actuelle.nouveau" &&
    mv -T "$RACINE/actuelle.nouveau" "$RACINE/actuelle" &&
    systemctl restart sama-ia sama-api
}

attendre() {
  local nom="$1" url="$2"
  # 5 minutes : avec peu de mémoire, Java démarre lentement.
  for _ in $(seq 150); do
    curl -fsS -m 3 -o /dev/null "$url" 2>/dev/null && { dire "$nom répond"; return 0; }
    sleep 2
  done
  dire "$nom ne répond pas"
  return 1
}

en_marche() {
  attendre "Service IA" http://127.0.0.1:8000/sante && attendre "API" http://127.0.0.1:8080/actuator/health
}

rm -f "$RACINE/actuelle.nouveau"
dire "Activation de $COMMIT"
if ! { activer "$VERSION" && en_marche; }; then
  journalctl -u sama-api -u sama-ia -n 40 --no-pager || true
  if [[ -n "$PRECEDENTE" && "$PRECEDENTE" != "$VERSION" && -d "$PRECEDENTE" ]]; then
    dire "Échec : retour à $(basename "$PRECEDENTE")"
    activer "$PRECEDENTE" && en_marche || dire "La version précédente ne répond pas non plus."
  fi
  exit 1
fi

if [[ -f "$VERSION/sama.apk" ]]; then
  install -m 644 "$VERSION/sama.apk" "$RACINE/apk/sama.apk.nouveau"
  mv "$RACINE/apk/sama.apk.nouveau" "$RACINE/apk/sama.apk"
fi

touch "$VERSION"
# Anciennes versions : garde les dernières, jamais celle qui tourne.
find "$RACINE/versions" -mindepth 1 -maxdepth 1 -type d -printf '%T@ %p\n' | sort -rn | tail -n +$((GARDER + 1)) |
  cut -d' ' -f2- | while read -r ancienne; do
    [[ "$ancienne" == "$VERSION" ]] || rm -rf -- "$ancienne"
  done
dire "Terminé : $COMMIT est en ligne."
