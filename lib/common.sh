#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
#  Fonctions communes : messages, erreurs, exécution privilégiée
# =============================================================================

if [[ -t 1 ]]; then
    C_RESET=$'\e[0m'; C_BOLD=$'\e[1m'; C_GREEN=$'\e[32m'; C_BLUE=$'\e[34m'
    C_YELLOW=$'\e[33m'; C_RED=$'\e[31m'
else
    C_RESET=""; C_BOLD=""; C_GREEN=""; C_BLUE=""; C_YELLOW=""; C_RED=""
fi

msg()  { printf '%s==>%s %s%s%s\n' "${C_GREEN}${C_BOLD}" "${C_RESET}" "${C_BOLD}" "$*" "${C_RESET}"; }
msg2() { printf '%s  ->%s %s\n' "${C_BLUE}${C_BOLD}" "${C_RESET}" "$*"; }
warn() { printf '%s==> ATTENTION :%s %s\n' "${C_YELLOW}${C_BOLD}" "${C_RESET}" "$*" >&2; }
die()  { printf '%s==> ERREUR :%s %s\n' "${C_RED}${C_BOLD}" "${C_RESET}" "$*" >&2; exit 1; }

# Exécute une commande en root (directement si on l'est déjà, sinon via sudo)
as_root() {
    if (( EUID == 0 )); then "$@"; else sudo "$@"; fi
}

# Exécute une commande en utilisateur non privilégié (makepkg refuse root)
as_user() {
    if (( EUID != 0 )); then
        "$@"
    else
        local u="${SUDO_USER:-nobody}"
        [[ "${u}" == "root" ]] && u="nobody"
        runuser -u "${u}" -- "$@"
    fi
}

require_cmd() {
    local missing=() c
    for c in "$@"; do command -v "${c}" >/dev/null 2>&1 || missing+=("${c}"); done
    ((${#missing[@]} == 0)) || die "commande(s) introuvable(s) : ${missing[*]} — lance scripts/setup-host.sh (Arch/CachyOS) ou scripts/docker-build.sh"
}

# Lit une liste de paquets : ignore commentaires et lignes vides
read_list() {
    local f="$1"
    [[ -r "${f}" ]] || die "liste introuvable : ${f}"
    grep -Ev '^[[:space:]]*(#|$)' "${f}" | sed -E 's/[[:space:]]*#.*$//; s/^[[:space:]]+//; s/[[:space:]]+$//'
}
