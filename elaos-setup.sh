#!/usr/bin/env bash
# ElaOS-Setup fuer die OFFIZIELLE Arch-Linux-ISO (kein ISO-Build noetig).
#
# 1. Offizielle Arch-ISO auf einen USB-Stick (z.B. mit Ventoy) und diesen Ordner mit auf den Stick kopieren.
# 2. Vom Stick booten (UEFI, Secure Boot aus). Im Arch-Live-System als root:
#      mkdir -p /mnt/usb && mount /dev/disk/by-label/Ventoy /mnt/usb
#      bash /mnt/usb/elaos/elaos-setup.sh
set -euo pipefail

SRC="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[[ $EUID -eq 0 ]] || exec sudo bash "$0" "$@"
[[ -d /run/archiso ]] || { echo "Bitte im Arch-Live-System (von der Arch-ISO gebootet) ausfuehren."; exit 1; }

TMP=/tmp/elaos-src
rm -rf "$TMP"; mkdir -p "$TMP"
cp -r "$SRC/overlay" "$SRC/branding" "$SRC/gaming.txt" "$SRC/apps.txt" "$TMP/"

# Windows-Zeilenenden entfernen (falls der Ordner ueber Windows kopiert wurde)
find "$TMP" -type f \( -path '*/usr/local/*' -o -name '*.script' -o -name '*.plymouth' -o -name '*.txt' \) \
  -exec sed -i 's/\r$//' {} +

# ElaOS-Dateien ins Live-System legen (liegt im RAM, nur fuer die Installation)
cp -r "$TMP/overlay/airootfs/usr/local/." /usr/local/
chmod 755 /usr/local/bin/*
install -Dm644 "$TMP/gaming.txt" /usr/local/share/elaos/gaming.txt
install -Dm644 "$TMP/apps.txt"   /usr/local/share/elaos/apps.txt
install -Dm644 "$TMP/branding/moon-wallpaper.png" /usr/share/backgrounds/elaos/moon-wallpaper.png
install -Dm644 "$TMP/branding/elaos.svg" /usr/share/icons/hicolor/scalable/apps/elaos.svg
mkdir -p /usr/local/share/elaos/plymouth
cp -r "$TMP/branding/plymouth/." /usr/local/share/elaos/plymouth/

# Internet pruefen
if ! curl -fsI --max-time 8 https://archlinux.org >/dev/null 2>&1; then
  echo
  echo "Keine Internetverbindung (Kabel geht automatisch)."
  if command -v nmtui >/dev/null 2>&1 && systemctl is-active -q NetworkManager; then
    nmtui
  else
    echo "WLAN einrichten:  iwctl"
    echo "                  station wlan0 scan"
    echo "                  station wlan0 get-networks"
    echo "                  station wlan0 connect \"NETZWERKNAME\""
    echo "Danach dieses Skript erneut starten."
    exit 1
  fi
fi

rfkill unblock all 2>/dev/null || true
cd /
exec elaos-install
