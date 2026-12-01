#!/usr/bin/env bash
# =============================================================================
#  docker-build.sh — construit l'ISO depuis n'importe quel Linux avec Docker
#  (Debian, Ubuntu, Fedora…). Le build tourne dans un conteneur archlinux.
#
#  Usage : scripts/docker-build.sh [options de build.sh]   ex. : -c variantes/formation.conf
#  Docker ou Podman requis ; le conteneur doit être --privileged (montages pacstrap).
# =============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="${CONTAINER_ENGINE:-$(command -v docker || command -v podman || true)}"
[[ -n "${ENGINE}" ]] || { echo "Docker ou Podman est requis" >&2; exit 1; }

mkdir -p "${ROOT_DIR}/out"

# Cache pacman persistant : les builds suivants ne retéléchargent pas tout
"${ENGINE}" volume create etichack-pacman-cache >/dev/null

exec "${ENGINE}" run --rm --privileged \
    -v "${ROOT_DIR}:/src:ro" \
    -v "${ROOT_DIR}/out:/out" \
    -v etichack-pacman-cache:/var/cache/pacman/pkg \
    -e ETICHACK_OUT_DIR=/out \
    -e ETICHACK_WORK_DIR=/var/tmp/etichack-work \
    -e ETICHACK_COMPRESSION="${ETICHACK_COMPRESSION:-}" \
    -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
    docker.io/library/archlinux:base-devel \
    bash -c '
        set -euo pipefail
        /src/scripts/setup-host.sh
        cp -a /src /build
        cd /build
        ./build.sh "$@"
        chown -R "${HOST_UID}:${HOST_GID}" /out
    ' _ "$@"
