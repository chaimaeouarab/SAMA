#!/usr/bin/env bash
# prod-vm : Nginx, PostgreSQL, Java, Python, services SAMA et pare-feu.
# Ubuntu 24.04, 2 processeurs, 1,5 Go de mémoire + 2 Go de swap, 20 Go de disque.
# À lancer depuis le dossier « deploiement » copié sur la machine. Peut être relancé : les secrets existants sont gardés.
#
# Usage : sudo ADRESSE=172.16.249.12 IP_BUILD=172.16.249.11 IP_ADMIN=172.16.249.1 \
#              CLE_PUBLIQUE=/home/moi/sama-deploiement.pub bash installer-prod-vm.sh
# Avec un vrai nom de domaine : ADRESSE=sama.exemple.ma et EMAIL_CERTIFICAT=<votre adresse>
set -euo pipefail

ICI="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$ICI/commun.sh"
IPV4='^[0-9]{1,3}(\.[0-9]{1,3}){3}$'

[[ $EUID -eq 0 ]] || { echo "Lancer avec sudo."; exit 1; }
[[ "${ADRESSE:-}" =~ ^[A-Za-z0-9.-]+$ ]] || { echo "ADRESSE manquante : nom de domaine ou adresse IP du site."; exit 1; }
[[ "${IP_BUILD:-}" =~ $IPV4 ]] || { echo "IP_BUILD manquante : adresse IP de build-vm."; exit 1; }
[[ "${IP_ADMIN:-}" =~ $IPV4 ]] || { echo "IP_ADMIN manquante : adresse IP du PC qui administre cette machine."; exit 1; }
[[ -f "${CLE_PUBLIQUE:-}" ]] || { echo "CLE_PUBLIQUE manquante : fichier .pub de la clé de déploiement."; exit 1; }
ssh-keygen -l -f "$CLE_PUBLIQUE" >/dev/null || { echo "$CLE_PUBLIQUE n'est pas une clé SSH."; exit 1; }
if grep -q 'PRIVATE KEY' "$CLE_PUBLIQUE"; then echo "C'est la clé PRIVÉE : donnez le fichier .pub."; exit 1; fi

export DEBIAN_FRONTEND=noninteractive
attendre_apt
preparer_swap 2
apt-get update
apt-get install -y ca-certificates curl nginx openjdk-17-jre-headless openssh-server openssl postgresql \
  python3 python3-venv sudo tzdata ufw
# Le backend compare la date d'une activité à « aujourd'hui », et met à jour la NASA à 3 h.
timedatectl set-timezone Africa/Casablanca

echo "== Comptes et dossiers"
id sama >/dev/null 2>&1 || useradd --system --home-dir /var/lib/sama --shell /usr/sbin/nologin sama
id deploiement >/dev/null 2>&1 || useradd --create-home --shell /bin/bash deploiement
install -d -m 755 /opt/sama /opt/sama/versions /opt/sama/venvs /opt/sama/voix /opt/sama/apk
install -d -m 700 -o deploiement -g deploiement /opt/sama/arrivees
install -d -m 700 -o sama -g sama /var/lib/sama /var/lib/sama/audio
install -d -m 700 /etc/sama /etc/sama/tls

echo "== Base de données"
for dossier in /etc/postgresql/*/main/conf.d; do
  cat > "$dossier/sama.conf" <<'FIN'
# Petite machine : 1,5 Go partagés avec Java et le service IA.
shared_buffers = 64MB
max_connections = 30
jit = off
FIN
done
systemctl restart postgresql
if [[ ! -f /etc/sama/api.env ]]; then
  MDP_BASE="$(openssl rand -hex 24)"
  if runuser -u postgres -- psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='sama'" | grep -q 1; then
    ACTION="ALTER ROLE sama LOGIN"
  else
    ACTION="CREATE ROLE sama LOGIN"
  fi
  # Par l'entrée standard : un mot de passe en argument serait visible dans la liste des programmes.
  printf "%s PASSWORD '%s';\n" "$ACTION" "$MDP_BASE" | runuser -u postgres -- psql -q -v ON_ERROR_STOP=1
  (
    umask 077
    cat > /etc/sama/api.env.nouveau <<FIN
# Secrets de prod-vm, créés ici : ils ne sont ni dans Git ni dans GitLab.
DB_URL=jdbc:postgresql://127.0.0.1:5432/sama
DB_USER=sama
DB_PASSWORD=$MDP_BASE
JWT_SECRET=$(openssl rand -hex 32)
IA_URL=http://127.0.0.1:8000
AUDIO_DIR=/var/lib/sama/audio
CORS_ORIGINES=https://$ADRESSE
SERVER_ADDRESS=127.0.0.1
PORT=8080
FIN
  )
  mv /etc/sama/api.env.nouveau /etc/sama/api.env
fi
# Le navigateur annonce cette adresse ; sans elle, le backend refuse les inscriptions (403).
sed -i "s#^CORS_ORIGINES=.*#CORS_ORIGINES=https://$ADRESSE#" /etc/sama/api.env
if ! runuser -u postgres -- psql -tAc "SELECT 1 FROM pg_database WHERE datname='sama'" | grep -q 1; then
  runuser -u postgres -- createdb -O sama -E UTF8 -T template0 sama
fi

echo "== Certificat HTTPS"
TLS=/etc/sama/tls
if [[ ! -f $TLS/site.crt ]]; then
  # Autorité locale : à importer une fois sur les PC de test (docs/DEPLOIEMENT.md, étape 10).
  if [[ "$ADRESSE" =~ $IPV4 ]]; then NOM="IP:$ADRESSE"; else NOM="DNS:$ADRESSE"; fi
  (
    umask 077
    openssl req -x509 -newkey rsa:3072 -nodes -days 1095 -subj "/CN=SAMA autorite locale" \
      -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" \
      -keyout $TLS/autorite.key -out $TLS/autorite.crt
    openssl req -newkey rsa:3072 -nodes -subj "/CN=$ADRESSE" -keyout $TLS/local.key -out $TLS/local.csr
    openssl x509 -req -in $TLS/local.csr -CA $TLS/autorite.crt -CAkey $TLS/autorite.key -CAcreateserial -days 397 \
      -extfile <(printf 'subjectAltName=%s\nextendedKeyUsage=serverAuth\n' "$NOM") -out $TLS/local.crt
  )
  ln -s local.crt $TLS/site.crt
  ln -s local.key $TLS/site.key
fi

echo "== Nginx"
install -m 644 "$ICI/nginx/sama.conf" /etc/nginx/sites-available/sama.conf
install -m 644 "$ICI/nginx/sama-entetes.conf" "$ICI/nginx/sama-proxy.conf" /etc/nginx/snippets/
ln -sfn /etc/nginx/sites-available/sama.conf /etc/nginx/sites-enabled/sama.conf
rm -f /etc/nginx/sites-enabled/default
install -d -m 755 /var/www/certbot
nginx -t
systemctl enable nginx
systemctl restart nginx

echo "== Services et déploiement"
install -m 644 "$ICI/systemd/sama-api.service" "$ICI/systemd/sama-ia.service" /etc/systemd/system/
install -m 755 "$ICI/sama-deployer.sh" /usr/local/sbin/sama-deployer
systemctl daemon-reload
systemctl enable sama-ia sama-api
# Le compte « deploiement » ne peut lancer en root que ce programme.
echo 'deploiement ALL=(root) NOPASSWD: /usr/local/sbin/sama-deployer' > /etc/sudoers.d/sama-deployer.nouveau
chmod 440 /etc/sudoers.d/sama-deployer.nouveau
visudo -cf /etc/sudoers.d/sama-deployer.nouveau
mv /etc/sudoers.d/sama-deployer.nouveau /etc/sudoers.d/sama-deployer
install -d -m 700 -o deploiement -g deploiement /home/deploiement/.ssh
echo "restrict,from=\"$IP_BUILD\" $(cat "$CLE_PUBLIQUE")" > /home/deploiement/.ssh/authorized_keys
chown deploiement:deploiement /home/deploiement/.ssh/authorized_keys
chmod 600 /home/deploiement/.ssh/authorized_keys

echo "== Pare-feu : le site pour tous, SSH pour build-vm et le PC d'administration seulement"
ufw default deny incoming
ufw allow from "$IP_BUILD" to any port 22 proto tcp
ufw allow from "$IP_ADMIN" to any port 22 proto tcp
ufw allow 80/tcp
ufw allow 443/tcp
ufw --force enable

if [[ -n "${EMAIL_CERTIFICAT:-}" ]]; then
  echo "== Certificat Let's Encrypt"
  apt-get install -y certbot
  certbot certonly --webroot -w /var/www/certbot -d "$ADRESSE" -m "$EMAIL_CERTIFICAT" --agree-tos --non-interactive \
    --deploy-hook "systemctl reload nginx"
  ln -sfn "/etc/letsencrypt/live/$ADRESSE/fullchain.pem" $TLS/site.crt
  ln -sfn "/etc/letsencrypt/live/$ADRESSE/privkey.pem" $TLS/site.key
  nginx -t
  systemctl reload nginx
fi

cat <<FIN

prod-vm est prête : https://$ADRESSE (erreur 404 ou 500 normale avant le premier déploiement).
Empreinte SSH à mettre dans la variable GitLab SSH_HOTES_CONNUS (avec l'adresse de PROD_HOTE) :
$(for f in /etc/ssh/ssh_host_ed25519_key.pub; do echo "<PROD_HOTE> $(cut -d' ' -f1,2 "$f")"; done)
Il reste les voix : docs/DEPLOIEMENT.md, étape 9.
FIN
