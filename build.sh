#!/usr/bin/env bash
# =============================================================================
#  build.sh — construit l'ISO d'Etichack OS (dérivée de CachyOS)
#
#  Usage : ./build.sh [options]
#    -c <fichier>   configuration supplémentaire (lue après etichack.conf, cumulable)
#    -p             prépare seulement le profil (pas d'ISO) : rapide, pour vérifier
#    -n             ne vérifie pas l'existence des paquets dans les dépôts
#    -k             garde le dossier de travail après le build
#    -h             aide
#
#  Prérequis : hôte Arch Linux / CachyOS (ou scripts/docker-build.sh partout ailleurs)
# =============================================================================
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ROOT_DIR

# shellcheck source=lib/common.sh
source "${ROOT_DIR}/lib/common.sh"
# shellcheck source=lib/config.sh
source "${ROOT_DIR}/lib/config.sh"
# shellcheck source=lib/template.sh
source "${ROOT_DIR}/lib/template.sh"
# shellcheck source=lib/packages.sh
source "${ROOT_DIR}/lib/packages.sh"
# shellcheck source=lib/branding.sh
source "${ROOT_DIR}/lib/branding.sh"
# shellcheck source=lib/profile.sh
source "${ROOT_DIR}/lib/profile.sh"

usage() {
    sed -n '3,13p' "${BASH_SOURCE[0]}" | sed 's/^#  \{0,1\}//'
    exit "${1:-0}"
}

extra_configs=()
prepare_only=false
check_pkgs=true
keep_work=false
while getopts 'c:pnkh' opt; do
    case "${opt}" in
        c) extra_configs+=("${OPTARG}") ;;
        p) prepare_only=true ;;
        n) check_pkgs=false ;;
        k) keep_work=true ;;
        h) usage 0 ;;
        *) usage 1 ;;
    esac
done

main() {
    local start=${SECONDS}

    load_config "${ROOT_DIR}/etichack.conf" "${extra_configs[@]}"
    validate_config
    derive_config
    show_config

    require_cmd awk grep sed rsvg-convert makepkg repo-add
    build_package_list
    build_services_yaml
    msg2 "${#PACKAGES[@]} paquets, dont ${#LIVE_ONLY_PACKAGES[@]} réservés au live"

    mkdir -p "${WORK_DIR}" "${OUT_DIR}"
    make_branding_assets
    build_branding_package
    assemble_profile

    if ${check_pkgs}; then
        require_cmd pacman
        check_packages "${PROFILE_DIR}/pacman.conf"
    fi

    if ${prepare_only}; then
        msg "Profil prêt (option -p) : ${PROFILE_DIR}"
        msg2 "Pour construire l'ISO : relance sans -p"
        return 0
    fi

    require_cmd mkarchiso
    msg "Construction de l'ISO (mkarchiso) — compter 15 à 40 minutes"
    as_root rm -rf "${WORK_DIR}/archiso"
    as_root mkarchiso -v -w "${WORK_DIR}/archiso" -o "${OUT_DIR}" "${PROFILE_DIR}"

    local iso="${OUT_DIR}/${ISO_NAME}"
    [[ -f "${iso}" ]] || die "ISO attendue introuvable : ${iso}"
    as_root chown "$(id -u):$(id -g)" "${iso}"
    ( cd "${OUT_DIR}" && sha256sum "${ISO_NAME}" > "${ISO_NAME}.sha256" )
    as_root cat "${WORK_DIR}/archiso/iso/arch/pkglist.x86_64.txt" > "${OUT_DIR}/${ISO_NAME%.iso}.pkgs.txt" 2>/dev/null || true

    if ! ${keep_work}; then
        msg2 "Nettoyage du dossier de travail"
        as_root rm -rf "${WORK_DIR}/archiso"
    fi

    msg "ISO prête en $(( (SECONDS - start) / 60 )) min : ${iso} ($(du -h "${iso}" | cut -f1))"
    msg2 "Tester : scripts/run-iso.sh ${iso}"
}

main "$@"
