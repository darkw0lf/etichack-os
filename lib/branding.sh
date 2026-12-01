#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
#  Charte graphique : images, paquet <id>-branding, dépôt local
# =============================================================================

# svg_to_png <svg> <png> <largeur> [hauteur]
svg_to_png() {
    local svg="$1" png="$2" w="$3" h="${4:-}"
    if [[ -n "${h}" ]]; then
        rsvg-convert -w "${w}" -h "${h}" "${svg}" -o "${png}"
    else
        rsvg-convert -w "${w}" "${svg}" -o "${png}"
    fi
}

# Produit toutes les images dans ${WORK_DIR}/branding
make_branding_assets() {
    local out="${WORK_DIR}/branding"
    msg "Génération de la charte graphique"
    rm -rf "${out}"; mkdir -p "${out}"

    cp "${ROOT_DIR}/${LOGO_SVG}" "${out}/logo.svg"
    svg_to_png "${out}/logo.svg" "${out}/logo-128.png" 128
    svg_to_png "${out}/logo.svg" "${out}/logo-256.png" 256

    # Fond d'écran : modèle SVG (rendu avec les couleurs) ou image prête
    case "${WALLPAPER}" in
        *.svg.in|*.svg)
            cp "${ROOT_DIR}/${WALLPAPER}" "${out}/wallpaper.svg"
            render_file "${out}/wallpaper.svg"
            svg_to_png "${out}/wallpaper.svg" "${out}/wallpaper.png" 3840 2160 ;;
        *.png)
            cp "${ROOT_DIR}/${WALLPAPER}" "${out}/wallpaper.png" ;;
        *.jpg|*.jpeg)
            require_cmd magick
            magick "${ROOT_DIR}/${WALLPAPER}" "${out}/wallpaper.png" ;;
        *) die "format de WALLPAPER non géré : ${WALLPAPER}" ;;
    esac

    # Écran de démarrage (GRUB/syslinux de l'ISO, GRUB du système installé)
    cp "${ROOT_DIR}/branding/splash.svg.in" "${out}/splash.svg"
    render_file "${out}/splash.svg"
    svg_to_png "${out}/splash.svg" "${out}/splash.png" 1920 1080
    # syslinux (vesamenu) exige 640x480
    svg_to_png "${out}/splash.svg" "${out}/splash-640.png" 640 480

    # Écran d'accueil de l'installeur
    svg_to_png "${out}/logo.svg" "${out}/welcome.png" 360
    msg2 "Images prêtes dans ${out}"
}

# Construit le paquet <id>-branding et le dépôt local [etichack]
build_branding_package() {
    local src="${WORK_DIR}/pkg-branding" files
    msg "Construction du paquet ${DISTRO_ID}-branding ${PKGVER}"
    rm -rf "${src}"; mkdir -p "${src}"
    cp -r "${ROOT_DIR}/branding/package/." "${src}/"
    files="${src}/files"

    mv "${src}/PKGBUILD.in" "${src}/PKGBUILD"
    for f in apply-identity identity.hook os-release lsb-release issue background.xml; do
        mv "${files}/${f}.in" "${files}/${f}"
    done
    mv "${files}/gschema.override.in" "${files}/90_${DISTRO_ID}.gschema.override"
    cp "${WORK_DIR}/branding/wallpaper.png" "${files}/wallpaper.png"
    cp "${WORK_DIR}/branding/splash.png"    "${files}/grub.png"
    cp "${WORK_DIR}/branding/logo.svg"      "${files}/logo.svg"
    cp "${WORK_DIR}/branding/logo-128.png"  "${files}/logo-128.png"
    render_tree "${src}"
    check_rendered "${src}"

    if (( EUID == 0 )); then
        chown -R "${SUDO_USER:-nobody}" "${src}" 2>/dev/null || chown -R nobody "${src}"
    fi
    ( cd "${src}" && as_user env PKGDEST="${src}" makepkg --force --nodeps --noconfirm >/dev/null ) \
        || die "makepkg a échoué pour ${DISTRO_ID}-branding"

    rm -rf "${LOCAL_REPO}"; mkdir -p "${LOCAL_REPO}"
    cp "${src}"/*.pkg.tar.* "${LOCAL_REPO}/"
    repo-add -q "${LOCAL_REPO}/etichack.db.tar.gz" "${LOCAL_REPO}"/*.pkg.tar.zst >/dev/null \
        || die "repo-add a échoué"
    msg2 "Dépôt local : ${LOCAL_REPO}"
}

# Charte de l'installeur Calamares, copiée dans le profil
install_calamares_branding() {
    local dst="${PROFILE_DIR}/airootfs/etc/calamares/branding/${DISTRO_ID}"
    mkdir -p "${dst}"
    cp "${ROOT_DIR}/branding/calamares/branding.desc.in" "${dst}/branding.desc"
    cp "${ROOT_DIR}/branding/calamares/show.qml.in"      "${dst}/show.qml"
    cp "${ROOT_DIR}/branding/calamares/stylesheet.qss.in" "${dst}/stylesheet.qss"
    cp "${WORK_DIR}/branding/logo-256.png" "${dst}/logo.png"
    cp "${WORK_DIR}/branding/welcome.png"  "${dst}/welcome.png"
}
