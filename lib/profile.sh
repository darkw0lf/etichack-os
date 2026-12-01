#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
#  Assemblage du profil archiso dans ${WORK_DIR}/profile
# =============================================================================

assemble_profile() {
    local p="${PROFILE_DIR}" a="${PROFILE_DIR}/airootfs" k
    msg "Assemblage du profil archiso"
    rm -rf "${p}"; mkdir -p "${p}"
    cp -a "${ROOT_DIR}/profile/." "${p}/"

    # --- Paquets
    printf '%s\n' "# Généré par build.sh — ne pas éditer" "${PACKAGES[@]}" > "${p}/packages.x86_64"

    # --- Presets mkinitcpio du live : une image archiso par noyau
    mkdir -p "${a}/etc/mkinitcpio.d"
    for k in "${KERNELS[@]}"; do
        cat > "${a}/etc/mkinitcpio.d/${k}.preset" <<EOF
# Preset mkinitcpio de l'ISO live (remplacé par le preset standard à l'installation)
PRESETS=('archiso')

ALL_kver='/boot/vmlinuz-${k}'
archiso_config='/etc/mkinitcpio.conf.d/archiso.conf'

archiso_image="/boot/initramfs-${k}.img"
EOF
    done

    # --- ZFS
    [[ "${ZFS}" == yes ]] || rm -f "${a}/etc/modules-load.d/zfs.conf"

    # --- Fuseau horaire
    ln -sf "/usr/share/zoneinfo/${TIMEZONE}" "${a}/etc/localtime"

    # --- Paramètres lus par les scripts d'installation
    mkdir -p "${a}/etc/calamares/scripts/etichack"
    cat > "${a}/etc/calamares/scripts/etichack/install.conf" <<EOF
# Généré par build.sh
DISTRO_NAME="${DISTRO_NAME}"
DISTRO_ID="${DISTRO_ID}"
CPU_REPOS="${CPU_REPOS}"
DEFAULT_SHELL="${DEFAULT_SHELL}"
EOF
    printf '%s\n' "# Paquets du live désinstallés du système installé (généré par build.sh)" \
        "${LIVE_ONLY_PACKAGES[@]}" > "${a}/etc/calamares/scripts/etichack/live-packages.list"

    # --- Charte : installeur et écrans de démarrage
    install_calamares_branding
    cp "${WORK_DIR}/branding/splash-640.png" "${p}/syslinux/splash.png"
    cp "${WORK_DIR}/branding/splash.png"     "${p}/grub/splash.png"

    # --- Personnalisations de l'utilisateur
    if [[ -d "${ROOT_DIR}/overlay" ]]; then
        msg2 "Ajout de overlay/"
        cp -a --no-preserve=ownership "${ROOT_DIR}/overlay/." "${a}/" || die "copie de overlay/ impossible"
        rm -f "${a}/README.md" "${a}/.gitkeep"
    fi
    install_customize_scripts

    # --- Rendu des modèles
    render_tree "${p}"
    check_rendered "${p}"
    msg2 "Profil prêt : ${p}"
}

# Scripts de customize/*.sh exécutés dans le chroot de l'ISO, une fois tous
# les paquets installés (via un hook pacman supprimé ensuite).
install_customize_scripts() {
    local a="${PROFILE_DIR}/airootfs" s n=0
    local dst="${a}/root/etichack-customize.d"
    mkdir -p "${dst}"
    for s in "${ROOT_DIR}"/customize/*.sh; do
        [[ -e "${s}" ]] || continue
        install -m755 "${s}" "${dst}/"
        n=$((n + 1))
    done
    if (( n == 0 )); then rmdir "${dst}"; return 0; fi
    msg2 "Ajout de ${n} script(s) de customize/"
    mkdir -p "${a}/etc/pacman.d/hooks"
    cat > "${a}/etc/pacman.d/hooks/zz-etichack-customize.hook" <<'EOF'
# remove from airootfs!
[Trigger]
Operation = Install
Type = Package
Target = *

[Action]
Description = Scripts de personnalisation (customize/)...
When = PostTransaction
Depends = bash
Exec = /bin/bash -c 'set -e; for s in /root/etichack-customize.d/*.sh; do echo "  -> $s"; bash "$s"; done; rm -rf /root/etichack-customize.d'
EOF
}
