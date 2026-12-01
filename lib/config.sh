#!/usr/bin/env bash
# shellcheck shell=bash disable=SC2034
# =============================================================================
#  Lecture et validation de etichack.conf, calcul des variables dérivées
# =============================================================================

load_config() {
    local main="$1"; shift
    [[ -r "${main}" ]] || die "configuration introuvable : ${main}"
    # shellcheck source=/dev/null
    source "${main}"
    local extra
    for extra in "$@"; do
        [[ -r "${extra}" ]] || die "configuration introuvable : ${extra}"
        msg2 "Surcharge : ${extra}"
        # shellcheck source=/dev/null
        source "${extra}"
    done

    # Valeurs par défaut si une variante omet une clé
    : "${DISTRO_VERSION:=auto}" "${KERNEL:=linux-cachyos}" "${NVIDIA:=yes}" "${ZFS:=no}"
    : "${LOCALE:=en_US.UTF-8}" "${KEYMAP:=us}" "${XKB_LAYOUT:=us}" "${XKB_VARIANT:=}"
    : "${TIMEZONE:=UTC}" "${CPU_REPOS:=auto}" "${DEFAULT_SHELL:=bash}" "${COMPRESSION:=xz}"
    : "${GNOME_COLOR_SCHEME:=prefer-dark}" "${GNOME_ACCENT:=blue}" "${OUT_DIR:=out}" "${WORK_DIR:=work}"
    : "${GNOME_BUTTON_LAYOUT:=appmenu:minimize,maximize,close}" "${KERNEL_FALLBACK:=}"
    : "${LOGO_SVG:=branding/logo.svg}" "${WALLPAPER:=branding/wallpaper.svg.in}" "${ISO_LABEL_PREFIX:=}"
    # Surcharges par variables d'environnement (utilisées par docker-build.sh et la CI)
    OUT_DIR="${ETICHACK_OUT_DIR:-${OUT_DIR}}"
    WORK_DIR="${ETICHACK_WORK_DIR:-${WORK_DIR}}"
    COMPRESSION="${ETICHACK_COMPRESSION:-${COMPRESSION}}"
    declare -p MODULES >/dev/null 2>&1          || MODULES=()
    declare -p EXTRA_PACKAGES >/dev/null 2>&1   || EXTRA_PACKAGES=()
    declare -p REMOVE_PACKAGES >/dev/null 2>&1  || REMOVE_PACKAGES=()
    declare -p EXTRA_SERVICES >/dev/null 2>&1   || EXTRA_SERVICES=()
    declare -p GNOME_FAVORITES >/dev/null 2>&1  || GNOME_FAVORITES=()
    declare -p GNOME_EXTENSIONS >/dev/null 2>&1 || GNOME_EXTENSIONS=()
}

validate_config() {
    local errors=() v m
    for v in DISTRO_NAME DISTRO_ID DISTRO_PUBLISHER DISTRO_HOME_URL KERNEL LOCALE TIMEZONE; do
        [[ -n "${!v:-}" ]] || errors+=("${v} est vide")
    done
    [[ "${DISTRO_ID}" =~ ^[a-z][a-z0-9-]{1,30}$ ]] \
        || errors+=("DISTRO_ID « ${DISTRO_ID} » : minuscules, chiffres et tirets uniquement (2-31 caractères)")
    [[ "${DISTRO_VERSION}" == auto || "${DISTRO_VERSION}" =~ ^[0-9A-Za-z._+]+$ ]] \
        || errors+=("DISTRO_VERSION « ${DISTRO_VERSION} » : lettres, chiffres, . _ + uniquement")
    for v in COLOR_BACKGROUND COLOR_SURFACE COLOR_ACCENT COLOR_SECONDARY COLOR_TEXT; do
        [[ "${!v:-}" =~ ^#[0-9A-Fa-f]{6}$ ]] || errors+=("${v} « ${!v:-} » n'est pas une couleur #RRGGBB")
    done
    [[ "${ISO_LABEL_PREFIX:-}" =~ ^[A-Z0-9_]{0,11}$ ]] \
        || errors+=("ISO_LABEL_PREFIX : 11 caractères max, majuscules/chiffres/_")
    [[ "${KERNEL}" =~ ^linux ]] || errors+=("KERNEL « ${KERNEL} » ne ressemble pas à un paquet noyau")
    [[ -z "${KERNEL_FALLBACK}" || "${KERNEL_FALLBACK}" =~ ^linux ]] \
        || errors+=("KERNEL_FALLBACK « ${KERNEL_FALLBACK} » ne ressemble pas à un paquet noyau")
    [[ "${KERNEL_FALLBACK}" != "${KERNEL}" ]] || errors+=("KERNEL_FALLBACK doit différer de KERNEL")
    [[ "${NVIDIA}" =~ ^(yes|no)$ ]] || errors+=("NVIDIA doit valoir yes ou no")
    [[ "${ZFS}" =~ ^(yes|no)$ ]] || errors+=("ZFS doit valoir yes ou no")
    [[ "${CPU_REPOS}" =~ ^(auto|generic)$ ]] || errors+=("CPU_REPOS doit valoir auto ou generic")
    [[ "${DEFAULT_SHELL}" =~ ^(bash|fish|zsh)$ ]] || errors+=("DEFAULT_SHELL doit valoir bash, fish ou zsh")
    [[ "${COMPRESSION}" =~ ^(xz|zstd)$ ]] || errors+=("COMPRESSION doit valoir xz ou zstd")
    [[ "${GNOME_COLOR_SCHEME}" =~ ^(prefer-dark|default|prefer-light)$ ]] \
        || errors+=("GNOME_COLOR_SCHEME doit valoir prefer-dark, default ou prefer-light")
    [[ "${GNOME_ACCENT}" =~ ^(blue|teal|green|yellow|orange|red|pink|purple|slate)$ ]] \
        || errors+=("GNOME_ACCENT « ${GNOME_ACCENT} » inconnu")
    [[ "${LOCALE}" =~ ^[a-z]{2,3}_[A-Z]{2}\.UTF-8$ ]] || errors+=("LOCALE « ${LOCALE} » : format attendu xx_XX.UTF-8")
    [[ -r "${ROOT_DIR}/${LOGO_SVG}" ]] || errors+=("LOGO_SVG introuvable : ${LOGO_SVG}")
    [[ -r "${ROOT_DIR}/${WALLPAPER}" ]] || errors+=("WALLPAPER introuvable : ${WALLPAPER}")
    for m in "${MODULES[@]}"; do
        [[ -r "${ROOT_DIR}/modules/${m}.x86_64" ]] || errors+=("module inconnu : ${m} (fichier modules/${m}.x86_64 absent)")
    done
    if ((${#errors[@]})); then
        printf '  - %s\n' "${errors[@]}" >&2
        die "etichack.conf contient ${#errors[@]} erreur(s)"
    fi
}

# Variables calculées, utilisées par les modèles (@VAR@)
derive_config() {
    BUILD_DATE="${SOURCE_DATE_EPOCH:-$(date +%s)}"
    if [[ "${DISTRO_VERSION}" == auto ]]; then
        DISTRO_VERSION="$(date --date="@${BUILD_DATE}" +%Y.%m.%d)"
    fi
    PKGVER="${DISTRO_VERSION//-/_}"
    ISO_LABEL="${ISO_LABEL_PREFIX:-${DISTRO_ID^^}}"
    ISO_LABEL="${ISO_LABEL//-/_}_$(date --date="@${BUILD_DATE}" +%Y%m)"
    KERNEL_SAFE="${KERNEL_FALLBACK:-${KERNEL}}"
    KERNELS=("${KERNEL}")
    [[ -n "${KERNEL_FALLBACK}" ]] && KERNELS+=("${KERNEL_FALLBACK}")
    LOCALE_GEN_LINE="${LOCALE} UTF-8"
    [[ "${LOCALE}" == "en_US.UTF-8" ]] && LOCALE_GEN_LINE=""
    XKB_SOURCE="${XKB_LAYOUT}${XKB_VARIANT:++${XKB_VARIANT}}"
    if [[ "${GNOME_COLOR_SCHEME}" == "prefer-dark" ]]; then GTK_THEME="adw-gtk3-dark"; else GTK_THEME="adw-gtk3"; fi
    GNOME_FAVORITES_GVARIANT="$(gvariant_list "${GNOME_FAVORITES[@]}")"
    GNOME_EXTENSIONS_GVARIANT="$(gvariant_list "${GNOME_EXTENSIONS[@]}")"
    local hex="${COLOR_ACCENT#\#}"
    ANSI_COLOR="38;2;$((16#${hex:0:2}));$((16#${hex:2:2}));$((16#${hex:4:2}))"
    if [[ "${COMPRESSION}" == "zstd" ]]; then
        SQUASHFS_OPTIONS="'-comp' 'zstd' '-Xcompression-level' '15' '-b' '1M'"
    else
        SQUASHFS_OPTIONS="'-comp' 'xz' '-Xbcj' 'x86' '-b' '1M' '-Xdict-size' '1M'"
    fi
    [[ "${WORK_DIR}" = /* ]] || WORK_DIR="${ROOT_DIR}/${WORK_DIR}"
    [[ "${OUT_DIR}" = /* ]]  || OUT_DIR="${ROOT_DIR}/${OUT_DIR}"
    PROFILE_DIR="${WORK_DIR}/profile"
    LOCAL_REPO="${WORK_DIR}/repo"
    ISO_NAME="${DISTRO_ID}-${DISTRO_VERSION}-x86_64.iso"
}

# 'a', 'b', 'c'
gvariant_list() {
    local out="" item
    for item in "$@"; do out+="${out:+, }'${item//\'/\\\'}'"; done
    printf '%s' "${out}"
}

show_config() {
    msg "Configuration"
    msg2 "Distribution : ${DISTRO_NAME} ${DISTRO_VERSION} (${DISTRO_ID})"
    msg2 "Noyau(x)     : ${KERNELS[*]}   NVIDIA=${NVIDIA}   ZFS=${ZFS}"
    msg2 "Langue       : ${LOCALE}, clavier ${XKB_SOURCE}, ${TIMEZONE}"
    msg2 "Modules      : ${MODULES[*]:-(aucun)}"
    msg2 "Compression  : ${COMPRESSION}"
    msg2 "Sortie       : ${OUT_DIR}/${ISO_NAME}"
}
