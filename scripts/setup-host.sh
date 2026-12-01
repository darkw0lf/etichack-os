#!/usr/bin/env bash
# =============================================================================
#  setup-host.sh — prépare un hôte Arch Linux / CachyOS pour construire l'ISO
#  (à lancer une fois, en root ou avec sudo)
# =============================================================================
set -euo pipefail

CACHYOS_KEY="F3B607488DB35A47"

as_root() { if (( EUID == 0 )); then "$@"; else sudo "$@"; fi; }

[[ -r /etc/arch-release ]] || {
    echo "Cet hôte n'est pas Arch/CachyOS : utilise scripts/docker-build.sh" >&2
    exit 1
}

echo "==> Installation des outils de construction"
as_root pacman -Syu --noconfirm --needed archiso librsvg base-devel git grub mtools xorriso squashfs-tools

echo "==> Clé de signature des dépôts CachyOS (${CACHYOS_KEY})"
if ! as_root pacman-key --list-keys "${CACHYOS_KEY}" >/dev/null 2>&1; then
    as_root pacman-key --init
    for ks in keyserver.ubuntu.com keys.openpgp.org; do
        as_root pacman-key --recv-keys "${CACHYOS_KEY}" --keyserver "${ks}" && break
    done
    as_root pacman-key --lsign-key "${CACHYOS_KEY}"
else
    echo "   déjà présente"
fi

echo "==> Hôte prêt. Lance : ./build.sh"
