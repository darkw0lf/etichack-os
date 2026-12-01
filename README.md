# Etichack OS

Distribution Linux **basée sur CachyOS** (donc Arch Linux), avec le bureau **GNOME**,
pensée pour la formation, le DevOps et la cybersécurité — et **entièrement
personnalisable depuis un seul fichier** : [`etichack.conf`](etichack.conf).

- Noyau CachyOS optimisé (BORE), dépôts compilés pour ton processeur (x86-64-v3/v4, Zen 4) détectés à l'installation
- GNOME sombre aux couleurs d'Etichack : fond d'écran, logo, GDM, installeur, menus de démarrage
- Live USB + installeur graphique (Calamares) : **ce que tu vois en live est ce qui est installé**
- Modules de logiciels à cocher : bureautique, DevOps, sécurité, formation, multimédia, dev
- Construction locale, dans Docker, ou directement sur GitHub Actions

---

## Construire l'ISO

### 1. Sur GitHub (rien à installer)

Onglet **Actions → « Construire l'ISO » → Run workflow**. Tu peux choisir une variante
(ex. `variantes/formation.conf`). Au bout de 30 à 60 min, l'ISO est téléchargeable dans
les artefacts du run (conservée 14 jours). Pousser un tag `v1.0` lance aussi un build.

### 2. Sur n'importe quel Linux avec Docker ou Podman

```bash
git clone https://github.com/darkw0lf/etichack-os && cd etichack-os
scripts/docker-build.sh                           # ISO par défaut
scripts/docker-build.sh -c variantes/formation.conf
```

### 3. Sur une machine Arch Linux / CachyOS

```bash
scripts/setup-host.sh      # une seule fois : archiso, librsvg, clé CachyOS
./build.sh                 # ISO dans out/
./build.sh -p              # vérification rapide : profil + existence des paquets, sans ISO
```

Prévoir ~20 Go d'espace libre. L'ISO fait 3 à 4 Go avec les modules par défaut
(`COMPRESSION="zstd"` : build 3× plus rapide, ISO ~15 % plus grosse).

### Tester dans une VM

```bash
scripts/run-iso.sh out/etichack-*.iso                  # UEFI
scripts/run-iso.sh -b out/etichack-*.iso               # BIOS
scripts/run-iso.sh -d test.qcow2 out/etichack-*.iso    # avec un disque pour tester l'installation
```

---

## Personnaliser

| Je veux…                                   | Où                                                        |
|--------------------------------------------|-----------------------------------------------------------|
| changer le nom, la version, les URL        | `etichack.conf` → section *Identité*                      |
| changer les couleurs                        | `etichack.conf` → `COLOR_*` (fond d'écran et menus régénérés) |
| changer le logo / le fond d'écran          | `branding/logo.svg`, `branding/wallpaper.svg.in` (ou `WALLPAPER="mon-image.png"`) |
| choisir le noyau, NVIDIA, ZFS              | `etichack.conf` → section *Système*                       |
| langue, clavier, fuseau                    | `LOCALE`, `KEYMAP`, `XKB_LAYOUT`, `TIMEZONE`              |
| ajouter / retirer des logiciels            | `MODULES=(…)`, `EXTRA_PACKAGES`, `REMOVE_PACKAGES`        |
| créer un nouveau module                    | un fichier `modules/<nom>.x86_64` (un paquet par ligne)   |
| applis épinglées, thème GNOME              | `GNOME_FAVORITES`, `GNOME_COLOR_SCHEME`, `GNOME_ACCENT`   |
| déposer des fichiers (supports, configs)   | [`overlay/`](overlay/README.md)                           |
| lancer des commandes pendant le build      | [`customize/`](customize/README.md)                       |
| faire plusieurs éditions                   | un fichier dans `variantes/`, puis `./build.sh -c variantes/xxx.conf` |

Chaque option est commentée dans `etichack.conf`. La configuration est **validée avant le
build** (couleurs, identifiants, modules) et `./build.sh -p` vérifie que **chaque paquet
existe** dans les dépôts Arch/CachyOS : une faute de frappe est signalée en quelques secondes
plutôt qu'au bout de 30 minutes de build.

> Les paquets AUR ne peuvent pas être mis dans l'ISO. Sur le système installé, `paru` est
> fourni pour les installer.

---

## Comment ça marche

```
etichack.conf ─┐
packages/ ─────┤                          ┌─► paquet etichack-branding (dépôt local)
modules/ ──────┼─► build.sh ──► work/ ────┤      fond d'écran, logo, réglages GNOME, os-release
branding/ ─────┤   (valide,             ├─► profil archiso rendu (@VARIABLES@ remplacées)
profile/ ──────┤    rend les modèles)   └─► mkarchiso ──► out/etichack-<version>-x86_64.iso
overlay/ ──────┘
```

- **`profile/`** est le profil archiso, dérivé de [CachyOS-Live-ISO](https://github.com/CachyOS/CachyOS-Live-ISO)
  (bureau KDE remplacé par GNOME, menus de démarrage et installeur rebrandés). Les fichiers
  contiennent des marqueurs `@VARIABLE@` remplis depuis `etichack.conf`.
- **La charte** est livrée dans un vrai paquet pacman généré à chaque build
  (`<id>-branding`) : elle survit aux mises à jour, et un hook pacman réapplique l'identité
  (`/usr/lib/os-release`, `/etc/issue`) quand Arch met à jour le paquet `filesystem`.
- **L'installation est hors-ligne** : Calamares copie le système live sur le disque, puis
  `prepare-target` le nettoie (sudo/polkit sans mot de passe du live, autologin, SSH root,
  outils de l'ISO, pilotes NVIDIA si pas de carte NVIDIA, outils VM sur machine physique) et
  `finalize-target` détecte les dépôts optimisés CachyOS, règle le shell et retire l'installeur.
  Pas besoin de réseau pour installer.

```
build.sh                      point d'entrée
lib/                          config, modèles, paquets, charte, profil
etichack.conf                 LA configuration
variantes/                    surcharges (formation, légère…)
packages/                     base.x86_64, gnome.x86_64, live.x86_64 (outils de l'ISO seulement)
modules/                      listes optionnelles
branding/                     logo, modèles de fond d'écran / splash, charte Calamares, paquet de charte
profile/                      profil archiso (démarrage GRUB/syslinux, système live, configuration Calamares)
overlay/  customize/          tes ajouts
scripts/                      setup-host, docker-build, run-iso
.github/workflows/            vérification à chaque push, build de l'ISO
```

---

## Licence et crédits

GPL-3.0, comme le projet d'origine. Le profil archiso et les scripts d'installation sont
dérivés de [CachyOS-Live-ISO](https://github.com/CachyOS/CachyOS-Live-ISO) et de
[archiso](https://gitlab.archlinux.org/archlinux/archiso) ; l'installeur est
[Calamares](https://calamares.io) dans sa version CachyOS. Etichack OS n'est pas affiliée à
CachyOS ni à Arch Linux.

© SENÉ PASCAL Formation & Conseil — [etichack.com](https://etichack.com)
