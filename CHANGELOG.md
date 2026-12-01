# Journal des versions

## 0.1.0 — 2026-12-01

Première version du système de construction.

- Profil archiso dérivé de CachyOS-Live-ISO, édition GNOME
- Configuration unique `etichack.conf` validée avant build ; variantes dans `variantes/`
- Moteur de modèles `@VARIABLE@` / `#@if` (bash + awk)
- Paquet de charte `<id>-branding` généré : fond d'écran, logo, GDM, réglages GNOME, os-release persistant
- Installation Calamares hors-ligne avec nettoyage du live (`prepare-target`, `finalize-target`)
- Modules : bureautique, devops, securite, formation, multimedia, dev
- `overlay/` et `customize/` pour les ajouts
- Build local (Arch/CachyOS), Docker/Podman, GitHub Actions ; test QEMU UEFI/BIOS
