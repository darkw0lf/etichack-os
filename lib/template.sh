#!/usr/bin/env bash
# shellcheck shell=bash
# =============================================================================
#  Moteur de modèles minimal (bash + awk, aucune dépendance)
#
#   @VARIABLE@          remplacé par la valeur de la variable
#   #@if VARIABLE       ...lignes conservées seulement si VARIABLE est non vide
#   #@endif
#
#  Les noms de fichiers contenant @VARIABLE@ sont renommés de la même façon.
# =============================================================================

TEMPLATE_VARS=(
    DISTRO_NAME DISTRO_ID DISTRO_VERSION DISTRO_TAGLINE DISTRO_PUBLISHER
    DISTRO_HOME_URL DISTRO_SUPPORT_URL DISTRO_BUG_URL ISO_LABEL PKGVER
    COLOR_BACKGROUND COLOR_SURFACE COLOR_ACCENT COLOR_SECONDARY COLOR_TEXT ANSI_COLOR
    KERNEL KERNEL_FALLBACK KERNEL_SAFE
    LOCALE LOCALE_GEN_LINE KEYMAP XKB_LAYOUT XKB_VARIANT XKB_SOURCE TIMEZONE
    GNOME_COLOR_SCHEME GNOME_ACCENT GTK_THEME GNOME_BUTTON_LAYOUT
    GNOME_FAVORITES_GVARIANT GNOME_EXTENSIONS_GVARIANT
    SQUASHFS_OPTIONS LOCAL_REPO SERVICES_UNITS
)

# render_file <fichier> : remplace en place
render_file() {
    local f="$1" tmp v
    tmp="$(mktemp)"
    local -a envs=()
    for v in "${TEMPLATE_VARS[@]}"; do envs+=("TPL_${v}=${!v-}"); done
    env "${envs[@]}" awk '
        function replace_all(s, from, to,    out, i) {
            out = ""
            while ((i = index(s, from)) > 0) { out = out substr(s, 1, i - 1) to; s = substr(s, i + length(from)) }
            return out s
        }
        BEGIN { skip = 0; depth = 0 }
        /^[[:space:]]*#@if[[:space:]]+[A-Z_]+[[:space:]]*$/ {
            depth++
            name = $2
            if (!skip && ENVIRON["TPL_" name] == "") skip = depth
            next
        }
        /^[[:space:]]*#@endif[[:space:]]*$/ { if (skip == depth) skip = 0; depth--; next }
        skip { next }
        {
            line = $0
            if (index(line, "@") > 0) {
                for (k in ENVIRON) {
                    if (substr(k, 1, 4) != "TPL_") continue
                    line = replace_all(line, "@" substr(k, 5) "@", ENVIRON[k])
                }
            }
            print line
        }
    ' "${f}" > "${tmp}" || { rm -f "${tmp}"; die "rendu impossible : ${f}"; }
    # conserve les droits du fichier d origine
    cat "${tmp}" > "${f}"
    rm -f "${tmp}"
}

# render_tree <dossier> : rend tous les fichiers texte contenant des marqueurs,
# renomme les chemins contenant @VAR@, supprime les fichiers devenus vides.
render_tree() {
    local dir="$1" f new
    while IFS= read -r -d '' f; do
        render_file "${f}"
        if ! grep -q '[^[:space:]]' "${f}"; then rm -f "${f}"; fi
    done < <(grep -rIlZ -E '@[A-Z][A-Z_]+@|#@if ' "${dir}" 2>/dev/null || true)

    # renommage (du plus profond au moins profond)
    while IFS= read -r -d '' f; do
        new="$(dirname "${f}")/$(render_string "$(basename "${f}")")"
        [[ "${f}" != "${new}" ]] && mv -- "${f}" "${new}"
    done < <(find "${dir}" -depth -name '*@*@*' -print0)
}

render_string() {
    local s="$1" v
    for v in "${TEMPLATE_VARS[@]}"; do s="${s//@${v}@/${!v-}}"; done
    printf '%s' "${s}"
}

# Vérifie qu'aucun marqueur n'a été oublié (variable inconnue, faute de frappe)
check_rendered() {
    local dir="$1" left
    left="$(grep -rIn -E '@[A-Z][A-Z_]{2,}@' "${dir}" 2>/dev/null | grep -v '/var/lib/pacman' || true)"
    if [[ -n "${left}" ]]; then
        printf '%s\n' "${left}" | head -20 >&2
        die "marqueurs @VARIABLE@ non remplacés (voir ci-dessus)"
    fi
}
