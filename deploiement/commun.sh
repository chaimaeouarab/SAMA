# Fonctions utilisées par les trois scripts d'installation. Ne se lance pas seul.

# Juste après l'installation, Ubuntu fait ses propres mises à jour : attendre au lieu d'échouer.
attendre_apt() {
  echo 'DPkg::Lock::Timeout "900";' > /etc/apt/apt.conf.d/99-sama
}

# preparer_swap <taille en Go> : réserve sur le disque une mémoire de secours, gardée après un redémarrage.
preparer_swap() {
  local go="$1" fichier=/swap.img
  if [[ "$(stat -c %s "$fichier" 2>/dev/null || echo 0)" -ne $((go * 1024 ** 3)) ]]; then
    local libre
    libre="$(df --output=avail -BG / | tail -1 | tr -dc 0-9)"
    if ((libre < go + 5)); then
      echo "Disque trop plein : $libre Go libres. Avez-vous décoché LVM pendant l'installation d'Ubuntu ?"
      exit 1
    fi
    # Ubuntu crée souvent /swap.img lui-même, trop petit.
    if swapon --show=NAME --noheadings | grep -qx "$fichier"; then swapoff "$fichier"; fi
    rm -f "$fichier"
    fallocate -l "${go}G" "$fichier"
    chmod 600 "$fichier"
    mkswap "$fichier" >/dev/null
  fi
  swapon --show=NAME --noheadings | grep -qx "$fichier" || swapon "$fichier"
  grep -q "^$fichier[[:space:]]" /etc/fstab || echo "$fichier none swap sw 0 0" >> /etc/fstab
  # Valeur conseillée par GitLab : le disque ne sert que si la mémoire est vraiment pleine.
  echo 'vm.swappiness=10' > /etc/sysctl.d/99-sama.conf
  sysctl -q -p /etc/sysctl.d/99-sama.conf
  free -h
}
