#!/usr/bin/env bash
# Baut die ElaOS-ISO. Muss auf Arch Linux (am besten im Arch-Container/CI) als root laufen.
# Voraussetzung: pacman -S archiso git base-devel sudo
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT="${OUT:-$SRC/out}"
WORK="${WORK:-/var/tmp/elaos-build}"
P="$WORK/profile"

[[ $EUID -eq 0 ]] || { echo "Bitte als root ausfuehren."; exit 1; }
command -v mkarchiso >/dev/null || { echo "archiso fehlt: pacman -S archiso"; exit 1; }

enable_multilib() {
  sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' "$1"
  grep -q '^\[multilib\]' "$1" || printf '\n[multilib]\nInclude = /etc/pacman.d/mirrorlist\n' >> "$1"
}

rm -rf "$WORK"
mkdir -p "$WORK" "$OUT"
cp -r /usr/share/archiso/configs/releng "$P"

enable_multilib "$P/pacman.conf"

# --- Pakete ---------------------------------------------------------------
# Fehlende/umbenannte Pakete werden uebersprungen (mit Warnung), damit der Bau nicht daran scheitert.
pacman --config "$P/pacman.conf" -Sy --noconfirm >/dev/null
pkg_exists() { pacman --config "$P/pacman.conf" -Si "$1" >/dev/null 2>&1; }
{
  echo
  echo "# --- ElaOS ---"
  for pkg in $(grep -vE '^\s*(#|$)' "$SRC/gaming.txt") \
             sudo parted dosfstools e2fsprogs arch-install-scripts util-linux curl rfkill \
             broadcom-wl sof-firmware; do
    if pkg_exists "$pkg"; then
      echo "$pkg"
    else
      echo "WARNUNG: Paket $pkg nicht gefunden - uebersprungen" >&2
    fi
  done
} >> "$P/packages.x86_64"
grep -qx steam "$P/packages.x86_64" || { echo "FEHLER: steam nicht in der Paketliste (multilib?)"; exit 1; }

# --- Overlay (Session, Installer, Autologin ...) -----------------------------
cp -a "$SRC/overlay/airootfs/." "$P/airootfs/"
install -Dm644 "$SRC/gaming.txt" "$P/airootfs/usr/local/share/elaos/gaming.txt"
install -Dm644 "$SRC/apps.txt"   "$P/airootfs/usr/local/share/elaos/apps.txt"

# Live-System: NetworkManager statt iwd/networkd (ein Werkzeug fuer WLAN: nmtui)
W="$P/airootfs/etc/systemd/system"
mkdir -p "$W/multi-user.target.wants"
ln -sf /usr/lib/systemd/system/NetworkManager.service "$W/multi-user.target.wants/NetworkManager.service"
for u in iwd.service systemd-networkd.service systemd-networkd.socket systemd-networkd-wait-online.service; do
  ln -sf /dev/null "$W/$u"
done

# --- Mond-Branding -----------------------------------------------------------
B="$SRC/branding"
install -Dm644 "$B/moon-wallpaper.png" "$P/airootfs/usr/share/backgrounds/elaos/moon-wallpaper.png"
install -Dm644 "$B/elaos.svg" "$P/airootfs/usr/share/icons/hicolor/scalable/apps/elaos.svg"
install -Dm644 "$B/elaos.svg" "$P/airootfs/usr/share/pixmaps/elaos.svg"
mkdir -p "$P/airootfs/usr/local/share/elaos/plymouth"
cp -r "$B/plymouth/." "$P/airootfs/usr/local/share/elaos/plymouth/"
[[ -d "$P/syslinux" ]] && install -Dm644 "$B/splash.png" "$P/syslinux/splash.png"

# --- Legacy-NVIDIA-Treiber (Maxwell/Pascal, z.B. GTX 960M) vorbauen ---------------
# Arch hat diese Karten aus den Hauptpaketen entfernt; die 580xx-Pakete kommen aus dem AUR.
# Sie werden hier gebaut und als lokales Repo in die ISO gelegt, damit die Installation nicht
# vom AUR abhaengt. Schlaegt der Bau fehl, wird die ISO trotzdem erzeugt (dann freier Treiber).
build_legacy_nvidia() {
  local repo="$P/airootfs/usr/local/share/elaos/repo" wd=/home/builder/aur pkg f
  mkdir -p "$repo"
  enable_multilib /etc/pacman.conf
  pacman -Syu --noconfirm --needed base-devel git sudo || return 1
  id builder >/dev/null 2>&1 || useradd -m builder || return 1
  echo 'builder ALL=(ALL) NOPASSWD: ALL' > /etc/sudoers.d/builder
  chmod 440 /etc/sudoers.d/builder
  rm -rf "$wd"
  sudo -u builder -H mkdir -p "$wd" || return 1
  for pkg in nvidia-580xx-utils lib32-nvidia-580xx-utils nvidia-580xx-dkms; do
    sudo -u builder -H git clone --depth 1 "https://aur.archlinux.org/$pkg.git" "$wd/$pkg" || return 1
    ( cd "$wd/$pkg" && sudo -u builder -H makepkg -s --noconfirm ) || return 1
    for f in "$wd/$pkg"/*.pkg.tar.*; do
      [[ "$f" == *-debug-* ]] && continue
      cp "$f" "$repo/" || return 1
      pacman -U --noconfirm "$f" || return 1
    done
  done
  repo-add "$repo/elaos-local.db.tar.zst" "$repo"/*.pkg.tar.* || return 1
}
if ! build_legacy_nvidia; then
  echo
  echo "WARNUNG: Legacy-NVIDIA-Treiber konnten nicht gebaut werden - ISO wird ohne sie erzeugt."
  echo "         (Maxwell/Pascal-Karten nutzen dann den freien Treiber.)"
  echo
  rm -rf "$P/airootfs/usr/local/share/elaos/repo"
fi

# --- Dateirechte -----------------------------------------------------------
sed -i 's|^file_permissions=(|file_permissions=(\
  ["/home/ela"]="1000:1000:750"\
  ["/home/ela/.bash_profile"]="1000:1000:644"\
  ["/usr/local/bin/steam-session"]="0:0:755"\
  ["/usr/local/bin/elaos-live-menu"]="0:0:755"\
  ["/usr/local/bin/elaos-install"]="0:0:755"\
  ["/usr/local/bin/elaos-banner"]="0:0:755"\
  ["/usr/local/bin/elaos-sysinfo"]="0:0:755"\
  ["/usr/local/bin/elaos-launch"]="0:0:755"\
  ["/usr/local/bin/elaos-settings"]="0:0:755"\
  ["/usr/local/bin/elaos-helper"]="0:0:755"\
  ["/usr/local/bin/elaos-shortcuts"]="0:0:755"\
  ["/usr/local/bin/elaos-diag"]="0:0:755"\
  ["/usr/local/bin/elaos-gpu"]="0:0:755"\
  ["/etc/sudoers.d/10-elaos-live"]="0:0:440"|' "$P/profiledef.sh"
grep -q '/home/ela' "$P/profiledef.sh" || { echo "profiledef.sh konnte nicht angepasst werden"; exit 1; }

# --- Branding --------------------------------------------------------------
sed -i \
  -e 's|^iso_name=.*|iso_name="elaos"|' \
  -e 's|^iso_publisher=.*|iso_publisher="ElaOS"|' \
  -e 's|^iso_application=.*|iso_application="ElaOS Steam-Konsole"|' \
  "$P/profiledef.sh"
for d in syslinux grub efiboot; do
  [[ -d "$P/$d" ]] && grep -rlI 'Arch Linux' "$P/$d" 2>/dev/null | \
    xargs -r sed -i -e 's/Arch Linux install medium/ElaOS/g' -e 's/Arch Linux/ElaOS/g'
done

# --- Bauen -------------------------------------------------------------------
mkarchiso -v -w "$WORK/work" -o "$OUT" "$P"

echo
echo "Fertig:"
ls -lh "$OUT"/*.iso
