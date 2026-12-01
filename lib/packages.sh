#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2034
# =============================================================================
#  Construction de la liste de paquets et vérification dans les dépôts
# =============================================================================

# Remplit PACKAGES (liste finale, triée, dédoublonnée) et LIVE_ONLY_PACKAGES
build_package_list() {
    local -a pkgs=() live=() k m
    mapfile -t pkgs < <(read_list "${ROOT_DIR}/packages/base.x86_64")
    mapfile -t -O "${#pkgs[@]}" pkgs < <(read_list "${ROOT_DIR}/packages/gnome.x86_64")
    mapfile -t live < <(read_list "${ROOT_DIR}/packages/live.x86_64")
    pkgs+=("${live[@]}")

    # Noyaux et modules associés
    for k in "${KERNELS[@]}"; do
        pkgs+=("${k}")
        [[ "${NVIDIA}" == yes ]] && pkgs+=("${k}-nvidia-open")
        [[ "${ZFS}" == yes ]] && pkgs+=("${k}-zfs")
    done
    pkgs+=("${KERNEL}-headers")
    [[ "${NVIDIA}" == yes ]] && pkgs+=(nvidia-utils egl-wayland)
    [[ "${ZFS}" == yes ]] && pkgs+=(zfs-utils)

    # Shell par défaut
    case "${DEFAULT_SHELL}" in
        fish) pkgs+=(fish) ;;
        zsh)  pkgs+=(zsh zsh-completions) ;;
    esac

    # Modules optionnels
    for m in "${MODULES[@]}"; do
        mapfile -t -O "${#pkgs[@]}" pkgs < <(read_list "${ROOT_DIR}/modules/${m}.x86_64")
    done
    pkgs+=("${EXTRA_PACKAGES[@]}")

    # Paquet de charte généré
    pkgs+=("${DISTRO_ID}-branding")

    # Retraits demandés
    local -A removed=()
    for k in "${REMOVE_PACKAGES[@]}"; do removed["${k}"]=1; done
    PACKAGES=()
    local -A seen=()
    for k in "${pkgs[@]}"; do
        [[ -z "${k}" || -n "${removed[${k}]:-}" || -n "${seen[${k}]:-}" ]] && continue
        seen["${k}"]=1
        PACKAGES+=("${k}")
    done
    mapfile -t PACKAGES < <(printf '%s\n' "${PACKAGES[@]}" | sort)

    # Paquets du live à désinstaller du système installé : ceux de live.x86_64
    # qui ne sont demandés nulle part ailleurs. cachyos-calamares est retiré à la
    # toute fin (finalize-target) car ses scripts servent jusque-là.
    local -A wanted=()
    for k in $(read_list "${ROOT_DIR}/packages/base.x86_64") $(read_list "${ROOT_DIR}/packages/gnome.x86_64") \
             "${EXTRA_PACKAGES[@]}"; do wanted["${k}"]=1; done
    for m in "${MODULES[@]}"; do
        for k in $(read_list "${ROOT_DIR}/modules/${m}.x86_64"); do wanted["${k}"]=1; done
    done
    LIVE_ONLY_PACKAGES=()
    for k in "${live[@]}"; do
        [[ "${k}" == cachyos-calamares || -n "${wanted[${k}]:-}" || -n "${removed[${k}]:-}" ]] && continue
        LIVE_ONLY_PACKAGES+=("${k}")
    done
}

# Vérifie que chaque paquet existe dans les dépôts configurés (Arch + CachyOS + local).
# Utilise une base de données pacman temporaire : ne touche pas au système hôte.
check_packages() {
    local conf="$1" dbpath="${WORK_DIR}/pkgcheck-db"
    msg "Vérification de ${#PACKAGES[@]} paquets dans les dépôts"
    mkdir -p "${dbpath}"
    as_root pacman --config "${conf}" --dbpath "${dbpath}" -Sy --noconfirm >/dev/null \
        || die "synchronisation des dépôts impossible (réseau ? clé CachyOS ? → scripts/setup-host.sh)"

    local -A available=()
    local p
    while IFS= read -r p; do available["${p}"]=1; done < <(pacman --config "${conf}" --dbpath "${dbpath}" -Slq)

    local -a missing=()
    for p in "${PACKAGES[@]}"; do
        [[ -n "${available[${p}]:-}" ]] && continue
        # groupe ou paquet virtuel (provides) ?
        pacman --config "${conf}" --dbpath "${dbpath}" -Sp --print-format '%n' "${p}" >/dev/null 2>&1 && continue
        missing+=("${p}")
    done
    if ((${#missing[@]})); then
        printf '  - %s\n' "${missing[@]}" >&2
        die "${#missing[@]} paquet(s) introuvable(s) dans Arch/CachyOS (l'AUR n'est pas utilisable dans l'ISO). Corrige la liste ou ajoute-les à REMOVE_PACKAGES."
    fi
    msg2 "Tous les paquets sont disponibles"
}

# Unités systemd activées sur le système installé (YAML pour Calamares)
build_services_yaml() {
    local -a units=(
        NetworkManager bluetooth avahi-daemon systemd-timesyncd fstrim.timer
        power-profiles-daemon vboxservice vmtoolsd vmware-vmblock-fuse
        docker.socket libvirtd.socket
    )
    [[ "${ZFS}" == yes ]] && units+=(zfs-import-cache zfs-mount zfs-import.target zfs.target)
    units+=("${EXTRA_SERVICES[@]}")
    local u out=""
    for u in "${units[@]}"; do
        out+="   - name: \"${u}\""$'\n'"     action: \"enable\""$'\n'"     mandatory: false"$'\n'
    done
    SERVICES_UNITS="${out%$'\n'}"
}
