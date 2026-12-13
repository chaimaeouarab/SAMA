#!/usr/bin/env bash
# build-vm : installe GitLab Runner et les outils (Java, Maven, Node, Python, Flutter, Android).
# Ubuntu 24.04, 2 processeurs, 2 Go de mémoire + 4 Go de swap, 45 Go de disque.
# À lancer depuis le dossier « deploiement » copié sur la machine.
# Usage : sudo ACCEPTER_LICENCES_ANDROID=oui bash installer-build-vm.sh
set -euo pipefail

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ICI/commun.sh"

# Mêmes versions que le PC de développement. Empreintes publiées par Node, Flutter et Google, relevées le 13/12/2026.
NODE=24.20.0
NODE_SHA256=2f2c0da162318f0de47665410c7c8c2ed3d36c8f3105de4bbc61176c70a7cbf2
FLUTTER=3.47.9
FLUTTER_SHA256=25ed8c3c29d51a7353f2a944310b478af8214920639524b19c50a19e6c044c5a
ANDROID_OUTILS=commandlinetools-linux-17093898_latest.zip
ANDROID_OUTILS_SHA1=004febf4fc1c08a429c3a8bb9811ce5b48c69652
ANDROID_PAQUETS=("platform-tools" "platforms;android-36" "platforms;android-37.0" "build-tools;36.0.0"
                 "ndk;28.2.13676358" "cmake;3.22.1")
OUTILS=/opt/outils

[[ $EUID -eq 0 ]] || { echo "Lancer avec sudo."; exit 1; }
[[ "$(uname -m)" == x86_64 ]] || { echo "Ce script est écrit pour un processeur x86_64."; exit 1; }
if [[ "${ACCEPTER_LICENCES_ANDROID:-}" != oui ]]; then
  echo "Lisez les licences du SDK Android : https://developer.android.com/studio/terms"
  echo "Si vous les acceptez, relancez avec ACCEPTER_LICENCES_ANDROID=oui"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
attendre_apt
preparer_swap 4
apt-get update
apt-get install -y ca-certificates curl git openssh-client openjdk-17-jdk-headless maven python3 python3-venv \
  unzip xz-utils zip tzdata ufw
timedatectl set-timezone Africa/Casablanca

if ! command -v gitlab-runner >/dev/null; then
  script="$(mktemp)"
  curl -fsSL https://packages.gitlab.com/install/repositories/runner/gitlab-runner/script.deb.sh -o "$script"
  bash "$script"
  rm -f "$script"
  apt-get install -y gitlab-runner
fi
# Sur Ubuntu, ce fichier fait échouer les tâches du runner « shell » (« prepare environment »).
rm -f /home/gitlab-runner/.bash_logout
# Une seule tâche à la fois : deux ne tiendraient pas dans 2 Go.
install -d -m 700 /etc/gitlab-runner
[[ -s /etc/gitlab-runner/config.toml ]] || (umask 077; echo 'concurrent = 1' > /etc/gitlab-runner/config.toml)
sed -i 's/^concurrent.*/concurrent = 1/' /etc/gitlab-runner/config.toml

telecharger() { # adresse, empreinte, outil de contrôle, destination
  curl -fSL --retry 3 "$1" -o "$4"
  echo "$2  $4" | "$3" -c -
}

mkdir -p "$OUTILS"
TEMPORAIRE="$(mktemp -d)"
trap 'rm -rf "$TEMPORAIRE"' EXIT

if [[ ! -x "$OUTILS/node-v$NODE-linux-x64/bin/node" ]]; then
  telecharger "https://nodejs.org/dist/v$NODE/node-v$NODE-linux-x64.tar.xz" "$NODE_SHA256" sha256sum "$TEMPORAIRE/node.tar.xz"
  tar -xJf "$TEMPORAIRE/node.tar.xz" -C "$OUTILS" --no-same-owner
fi
ln -sfn "$OUTILS/node-v$NODE-linux-x64" "$OUTILS/node"

if [[ ! -x "$OUTILS/flutter-$FLUTTER/bin/flutter" ]]; then
  telecharger "https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_$FLUTTER-stable.tar.xz" \
    "$FLUTTER_SHA256" sha256sum "$TEMPORAIRE/flutter.tar.xz"
  tar -xJf "$TEMPORAIRE/flutter.tar.xz" -C "$TEMPORAIRE" --no-same-owner
  mv "$TEMPORAIRE/flutter" "$OUTILS/flutter-$FLUTTER"
fi
ln -sfn "$OUTILS/flutter-$FLUTTER" "$OUTILS/flutter"

ANDROID_HOME="$OUTILS/android"
if [[ ! -x "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" ]]; then
  telecharger "https://dl.google.com/android/repository/$ANDROID_OUTILS" "$ANDROID_OUTILS_SHA1" sha1sum "$TEMPORAIRE/android.zip"
  unzip -q "$TEMPORAIRE/android.zip" -d "$TEMPORAIRE/android"
  mkdir -p "$ANDROID_HOME/cmdline-tools"
  mv "$TEMPORAIRE/android/cmdline-tools" "$ANDROID_HOME/cmdline-tools/latest"
fi
SDKMANAGER="$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager"
# « yes » est coupé quand sdkmanager a fini : ce n'est pas une erreur.
(yes || true) | "$SDKMANAGER" --sdk_root="$ANDROID_HOME" --licenses >/dev/null
"$SDKMANAGER" --sdk_root="$ANDROID_HOME" --install "${ANDROID_PAQUETS[@]}"

cat > /etc/profile.d/sama-outils.sh <<FIN
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export ANDROID_HOME=$ANDROID_HOME
export PATH="$OUTILS/node/bin:$OUTILS/flutter/bin:\$PATH"
# Limites pour une machine de 2 Go. Le runner lit ce fichier avant chaque tâche.
export MAVEN_OPTS="-Xmx384m -XX:+UseSerialGC"
export NODE_OPTIONS=--max-old-space-size=1024
export NG_BUILD_MAX_WORKERS=1 VITEST_MAX_WORKERS=1
FIN
# Le projet autorise Gradle à prendre 8 Go. Ce fichier passe avant les réglages du projet.
# Sans « daemon » : la mémoire est rendue à la fin de la construction. Kotlin compile dans Gradle, sans deuxième Java.
install -d -o gitlab-runner -g gitlab-runner /home/gitlab-runner/.gradle
cat > /home/gitlab-runner/.gradle/gradle.properties <<'FIN'
org.gradle.jvmargs=-Xmx1280m -XX:MaxMetaspaceSize=512m -XX:ReservedCodeCacheSize=128m -XX:+UseSerialGC
org.gradle.daemon=false
org.gradle.parallel=false
org.gradle.workers.max=1
kotlin.compiler.execution.strategy=in-process
FIN
chown gitlab-runner:gitlab-runner /home/gitlab-runner/.gradle/gradle.properties
# Flutter et Gradle écrivent dans leur propre dossier.
chown -R gitlab-runner:gitlab-runner "$OUTILS/flutter-$FLUTTER" "$ANDROID_HOME"

runuser -l gitlab-runner -c 'flutter config --no-analytics >/dev/null; flutter precache --android; flutter --version; node --version; mvn --version; python3 --version'

ufw allow OpenSSH
ufw --force enable

cat <<'FIN'

Outils installés. Il reste à relier ce runner à GitLab (docs/DEPLOIEMENT.md, étape 6) :
  sudo gitlab-runner register --url <URL_GITLAB> --executor shell
Le jeton « glrt-… » est demandé à l'écran : ne l'écrivez dans aucun fichier du projet.
FIN
