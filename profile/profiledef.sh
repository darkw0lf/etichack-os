#!/usr/bin/env bash
# shellcheck disable=SC2034
# Généré à partir de profile/profiledef.sh par build.sh — ne pas éditer la copie dans work/.

iso_name="@DISTRO_ID@"
iso_label="@ISO_LABEL@"
iso_publisher="@DISTRO_PUBLISHER@ <@DISTRO_HOME_URL@>"
iso_application="@DISTRO_NAME@ Live/Install"
iso_version="@DISTRO_VERSION@"
install_dir="arch"
buildmodes=('iso')
bootmodes=('bios.syslinux' 'uefi.grub')
arch="x86_64"
pacman_conf="pacman.conf"
airootfs_image_type="squashfs"
airootfs_image_tool_options=(@SQUASHFS_OPTIONS@)
bootstrap_tarball_compression=('zstd' '-c' '-T0' '--long' '-19')
file_permissions=(
  ["/etc/shadow"]="0:0:400"
  ["/etc/gshadow"]="0:0:400"
  ["/root"]="0:0:750"
  ["/etc/polkit-1/rules.d"]="0:0:750"
  ["/etc/sudoers.d"]="0:0:750"
  ["/etc/sudoers.d/g_wheel"]="0:0:440"
  ["/root/.automated_script.sh"]="0:0:755"
  ["/root/.gnupg"]="0:0:700"
  ["/usr/local/bin/"]="0:0:755"
  ["/etc/calamares/scripts/etichack/"]="0:0:755"
)
