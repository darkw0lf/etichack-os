#!/usr/bin/env bash
# =============================================================================
#  run-iso.sh — démarre une ISO dans QEMU pour la tester
#
#  Usage : scripts/run-iso.sh [-b] [-d disque.qcow2] <fichier.iso>
#    -b   démarrage BIOS (par défaut : UEFI via OVMF)
#    -d   disque virtuel pour tester l'installation (créé s'il n'existe pas, 40 Go)
#  Paquets requis : qemu-desktop edk2-ovmf (Arch) / qemu-system-x86 ovmf (Debian)
# =============================================================================
set -euo pipefail

mode=uefi; disk=""
while getopts 'bd:h' o; do
    case "${o}" in
        b) mode=bios ;;
        d) disk="${OPTARG}" ;;
        *) sed -n '3,9p' "$0"; exit 0 ;;
    esac
done
shift $((OPTIND - 1))
iso="${1:?Indique le fichier .iso}"

# shellcheck disable=SC2054  # les virgules font partie des options QEMU
args=(
    -name "Etichack OS (test)" -m 6144 -smp 4
    -machine q35 -device virtio-vga-gl -display gtk,gl=on
    -device virtio-net-pci,netdev=n0 -netdev user,id=n0
    -device intel-hda -device hda-duplex
    -cdrom "${iso}" -boot order=d,menu=on
)
if [[ -e /dev/kvm ]]; then args+=(-enable-kvm -cpu host); else echo "KVM absent : ce sera lent" >&2; fi

if [[ -n "${disk}" ]]; then
    [[ -f "${disk}" ]] || qemu-img create -f qcow2 "${disk}" 40G
    args+=(-drive "file=${disk},if=virtio,format=qcow2")
fi

if [[ "${mode}" == uefi ]]; then
    ovmf=""
    for f in /usr/share/edk2/x64/OVMF_CODE.4m.fd /usr/share/OVMF/OVMF_CODE_4M.fd /usr/share/OVMF/OVMF_CODE.fd /usr/share/edk2/ovmf/OVMF_CODE.fd; do
        [[ -r "${f}" ]] && { ovmf="${f}"; break; }
    done
    [[ -n "${ovmf}" ]] || { echo "OVMF introuvable (paquet edk2-ovmf / ovmf), ou utilise -b" >&2; exit 1; }
    vars="${TMPDIR:-/tmp}/etichack-ovmf-vars.fd"
    [[ -f "${vars}" ]] || cp "${ovmf/CODE/VARS}" "${vars}"
    args+=(-drive "if=pflash,format=raw,readonly=on,file=${ovmf}" -drive "if=pflash,format=raw,file=${vars}")
fi

exec qemu-system-x86_64 "${args[@]}"
