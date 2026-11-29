# ElaOS - Dein Mond für Steam

ElaOS ist ein schlankes, Arch-basiertes Linux, das **direkt in Steam (Big Picture) bootet**. Kein klassischer
Desktop: einschalten → Mond-Bootlogo → Steam. Dateimanager, App-Store und Einstellungen liegen **in Steams
Bibliothek** und sind aus dem Hauptbildschirm erreichbar.

## Was drin ist

**Hauptbildschirm = Steam Big Picture** (in gamescope). In deiner Bibliothek erscheinen zusätzlich:

| Eintrag | Zweck |
|---|---|
| **Dateien** | Dateimanager (Thunar): Ordner, USB-Sticks, Handys (MTP), Windows-Laufwerke (NTFS/exFAT) |
| **App-Store** | GNOME Software mit **Flathub**: offizielle Linux-Apps (Browser, Spotify, Discord, OBS, ...) |
| **ElaOS Einstellungen** | alle Einstellungen, siehe unten |
| **Terminal** | Terminalfenster |

Beim allerersten Start: bei Steam anmelden. Danach startet Steam **einmal automatisch neu** und legt die
Einträge an. Nach "Steam beenden" erscheint außerdem ein Textmenü (Steam neu starten, Neustart, Ausschalten,
Terminal, Diagnose).

### Einstellungen (grafisch)

- **Anzeige und Skalierung**: Render-Skalierung **40-150 % in 1-%-Schritten** relativ zur Bildschirmauflösung
  (erkennt Full HD 1920×1080 selbst; 80 % = 1536×864, hochskaliert), Programm-Zoom 75-200 %,
  Upscaling-Filter (FSR, linear, nearest, NIS, pixel), Schärfe, FPS-Limit, Adaptive Sync. Mit Knopf
  *Standard*. Startet Steam mit den Werten 3× nicht, setzt ElaOS sie automatisch zurück.
- **Netzwerk und WLAN**, **Bluetooth**, **Ton**
- **Energie und Helligkeit**: Energieprofil, Helligkeit, Deckel zuklappen, Akkustand
- **Steam und Spiele**: Steam-Schnellstart, **Steam reparieren**, GE-Proton installieren
- **Grafik**: Grafikchips und Treiber, NVIDIA-Karte für Spiele
- **Sicherheit**: Firewall-Status, **Sicherheitscheck**, offene Ports, Passwort ändern, Streaming-Freigabe
- **Updates**, **System/Zeit/Tastatur** (Zeitzone, Tastaturlayout, Systeminformationen),
  **Laufwerke und Speicher**, **Hilfe und Diagnose**, **Neustart und Ausschalten**

### Steam-Updates (das ChimeraOS-Problem)

Steams Programmdateien liegen **dauerhaft** in `~/.local/share/Steam` auf der Festplatte (kein
Read-only-System, nichts wird beim Start zurückgesetzt). Ein Update wird nur geladen, wenn Valve eine neue
Steam-Version veröffentlicht, nicht bei jedem Start. Außerdem gibt es den **Steam-Schnellstart**
(*Einstellungen → Steam und Spiele*): ElaOS überspringt dann die Update-Prüfung beim Hochfahren
(`-noverifyfiles -nobootstrapupdate`), Steam prüft später selbst im Hintergrund. Bei Problemen:
*Steam reparieren*.

> Ich habe nur die Ursache vermutet (Steam-Dateien im zurückgesetzten Bereich bei ChimeraOS); getestet ist
> das hier nicht.

### Windows-Spiele

Steam Play ist beim ersten Start **für alle Spiele** aktiviert (Proton Experimental): Spiele, die nur "für
Windows" gelistet sind, lassen sich installieren. Für Problemfälle: *GE-Proton installieren*.

## Sicherheit

- **Firewall** (nftables): alles Eingehende gesperrt, nur Antworten auf eigene Verbindungen. Optional
  *Steam Remote Play* im Heimnetz freigeben.
- **Kein SSH und kein Fernzugriff.** Keine offenen Dienste.
- **Root-Konto gesperrt**, Administrator-Aktionen brauchen dein Passwort (mind. 8 Zeichen, wird im
  Installer erzwungen). Die grafischen Einstellungen nutzen einen kleinen, begrenzten Helfer
  (`elaos-helper`), der nur feste Aktionen ausführt.
- **Kernel-Härtung** (sysctl), WLAN-Ländercode, Updates automatisch (alle 12 h).
- **Sicherheitscheck** unter *Einstellungen → Sicherheit*.

Ehrlich: Das ist eine solide Grundabsicherung gegen Angriffe aus dem Netzwerk, aber keine Garantie.
**Nicht enthalten:** Festplattenverschlüsselung (wer das Gerät in die Hände bekommt, kommt an die
Daten) und Secure Boot. Der Autologin startet ohne Passwort in Steam (wie bei einer Konsole).

## NVIDIA, WLAN

**NVIDIA (hardware-unabhängig)** - der Treiber ist nicht auf eine bestimmte Karte zugeschnitten. Eine
Tabelle (`gpu-profiles.conf`) ordnet die **Chip-Familie** (Codename aus `lspci`) einem Profil zu. Der
Installer erkennt sie automatisch, danach verwaltet `elaos-gpu` das Profil:

| Karte | Treiber |
|---|---|
| RTX 20xx / GTX 16xx und neuer | `nvidia-open` |
| GTX 900 / 1000 / Volta, z.B. **GTX 960M** | **Legacy-Treiber 580xx**, vorgebaut in der ISO (Arch hat diese Karten aus den Hauptpaketen entfernt) |
| ältere Karten | freier Treiber (Mesa) |

- **Folgt der Hardware:** Der Booteintrag enthält keine Treiberoptionen (nur `quiet splash ...`). Die
  Treiber-Einstellung liegt in `/etc/modprobe.d` und `/etc/elaos`. Wechselst du die Grafikkarte oder steckst
  die Festplatte in einen anderen Rechner, erkennt ElaOS das beim Start (Hardware-Fingerabdruck) und bietet an,
  den Treiber automatisch anzupassen. Ein unbekannter, ganz neuer Chip bekommt das Profil `open`.
- **Von Hand wählbar:** *Einstellungen → Grafik* (Automatisch / NVIDIA offen / Legacy 580xx / Freier Treiber).
- **Sicher:** nouveau wird nur gesperrt, wenn das NVIDIA-Modul wirklich vorhanden ist, sonst bleibt der freie Treiber.
- **Erweiterbar:** neue Familien oder Treiberzweige kommen als Zeile in `gpu-profiles.conf`.
- Laptops mit zwei Grafikchips: Bild über Intel/AMD, **Spiele auf der NVIDIA-Karte** (`prime-run`),
  umschaltbar unter *Einstellungen → Grafik*. Experimentell; ElaOS fällt bei Startproblemen selbst zurück.
- Der Legacy-Treiber wird beim ISO-Bau aus dem AUR gebaut und liegt als lokales Repo in der ISO. Klappt
  der Bau nicht, entsteht die ISO trotzdem (dann freier Treiber). Die 580xx-Pakete bekommen keine
  automatischen Updates; eine neue ISO enthält neuere.

**WLAN** - komplette `linux-firmware`, `wpa_supplicant`, Broadcom-Treiber (`broadcom-wl`/`-dkms`),
Ländercode, Energiesparmodus aus, `rfkill`-Entsperrung. Im Live-System eingerichtete WLAN-Netze werden
**ins installierte System übernommen**. Notfall: Netzwerkkabel oder Handy per USB-Tethering.

## Design

Violetter Nachthimmel mit Nebel, Sternschnuppe und funkelnden Sternen, cremefarbener Mond mit weichem
Schattenrand und Dunstringen (Maria und Krater nur als zarter Hauch, auf den ersten Blick unsichtbar),
gestaffelte Hügel mit Tannen. Der Boot-Splash (Plymouth) hat funkelnde Sterne, pulsierenden Mond,
Wortmarke und Fortschrittsbalken. Icon `branding/elaos.svg`,
Wallpaper `branding/moon-wallpaper.png`, Boot-Splash (Plymouth), Mond-Logo in den Menüs.

## ISO bauen

Gebaut wird in einer Arch-Umgebung (`archiso`), die Windows nicht hat.

**Variante A - GitHub Actions (kein Linux nötig):** Ordner in ein GitHub-Repo pushen → Reiter *Actions* →
*ElaOS-ISO bauen* → *Run workflow* → ISO unter *Artifacts* laden. Baut außerdem jeden Montag eine frische ISO.

**Variante B - Arch Linux (oder WSL2 mit Arch):**

```bash
sudo pacman -S --needed archiso git base-devel sudo
sudo bash build-iso.sh        # ISO landet in ./out
```

**Variante C - Docker (Linux/WSL):**

```bash
docker run --rm --privileged -v "$PWD:/src" archlinux:latest \
  bash -c "pacman -Syu --noconfirm archiso git base-devel sudo && bash /src/build-iso.sh"
```

## Ohne ISO-Build: offizielle Arch-ISO + ElaOS-Setup

Geht ohne Linux, WSL oder Virtualisierung auf dem PC:

1. Aktuelle **Arch-Linux-ISO** von archlinux.org laden und mit **Ventoy** auf einen USB-Stick bringen.
2. Diesen Ordner `elaos` zusätzlich auf den Stick kopieren (Ventoy-Datenpartition).
3. UEFI: Secure Boot aus, vom Stick booten, Arch-ISO wählen.
4. Im Arch-Live-System:

```bash
mkdir -p /mnt/usb && mount /dev/disk/by-label/Ventoy /mnt/usb
bash /mnt/usb/elaos/elaos-setup.sh
```

Das installierte System ist dasselbe. In dieser Variante ist der Legacy-NVIDIA-Treiber nicht dabei (freier
Treiber). **Wähle beim Installieren nicht den USB-Stick als Ziel.**

## Installieren

1. ISO mit **Rufus** (GPT/UEFI, DD-Modus) oder **balenaEtcher** auf einen USB-Stick schreiben.
2. Im UEFI vom Stick booten (Secure Boot aus).
3. Im ElaOS-Menü *1) ElaOS installieren*. Der Installer führt in 9 Schritten durch Systemprüfung,
   Laufwerk (wird **komplett gelöscht**), Einstellungen, Hardware-Erkennung mit Zusammenfassung,
   Partitionierung, Paket-Installation, Einrichtung und Bootloader.
4. Stick abziehen, neu starten → Steam.

## Wenn etwas nicht klappt

- Der Installer schreibt alles in `/var/log/elaos-install.log` und zeigt bei einem Fehler Zeile und Befehl.
  **Mach ein Foto/Screenshot vom Bildschirm** und schick es weiter.
- `elaos-diag` (auch im Live-Menü und unter *Einstellungen → Hilfe und Diagnose*) speichert einen Bericht
  mit Hardware, Treibern und Logs, auf Wunsch auch auf einen USB-Stick.
- Screenshots in Steam: Steam-Taste + R1 oder F12.

## Grenzen

- Nur **UEFI**, nur **x86_64**.
- NVIDIA-Karten älter als Maxwell (GTX 700 und älter): nur freier Treiber, eingeschränkt.
- Optimus-Modus (Spiele auf der NVIDIA-Karte) ist experimentell.
- Die Skripte konnten bisher **nicht auf echter Hardware oder in einer VM getestet** werden.
- Spiele mit Kernel-Anti-Cheat laufen unter Linux oft nicht.
- Live-Modus "Steam ausprobieren" nutzt RAM als Speicher; für Dauerbetrieb installieren.

## Aufbau

| Datei | Zweck |
|---|---|
| `build-iso.sh` | baut die ISO aus dem offiziellen archiso-Profil + Overlay |
| `gaming.txt`, `apps.txt` | Paketlisten (Spiele-Basis / Programme); fehlende Pakete werden übersprungen |
| `elaos-setup.sh` | Installer für die offizielle Arch-ISO |
| `overlay/airootfs/usr/local/bin/` | `steam-session`, `elaos-install`, `elaos-settings`, `elaos-helper`, `elaos-shortcuts`, `elaos-launch`, `elaos-sysinfo`, `elaos-diag`, `elaos-gpu`, `elaos-live-menu`, `elaos-banner` |
| `overlay/airootfs/usr/local/lib/elaos/` | `common.sh` (Einstellungen, Skalierung), `gpu.sh` (Treiberwahl nach Chip-Familie) |
| `overlay/airootfs/usr/local/share/elaos/gpu-profiles.conf` | Tabelle: Chip-Familie → NVIDIA-Profil (erweiterbar) |
| `branding/` | Mond-Grafiken (`make-art.ps1` erzeugt die PNGs), Plymouth-Theme |
