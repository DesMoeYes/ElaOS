# ElaOS gemeinsame Funktionen (wird mit 'source' eingebunden)

ELAOS_CONF="${XDG_CONFIG_HOME:-$HOME/.config}/elaos"
ELAOS_SETTINGS="$ELAOS_CONF/settings.conf"
mkdir -p "$ELAOS_CONF" 2>/dev/null || true

# --- Einstellungen lesen/schreiben -------------------------------------------------
conf_get() {   # conf_get SCHLUESSEL STANDARD
  local v
  v=$(grep -m1 "^$1=" "$ELAOS_SETTINGS" 2>/dev/null | cut -d= -f2-)
  printf '%s' "${v:-$2}"
}

conf_set() {   # conf_set SCHLUESSEL WERT
  local k=$1 v
  v=$(printf '%s' "$2" | tr -d '|&\\\n')
  touch "$ELAOS_SETTINGS"
  if grep -q "^$k=" "$ELAOS_SETTINGS"; then
    sed -i "s|^$k=.*|$k=$v|" "$ELAOS_SETTINGS"
  else
    echo "$k=$v" >> "$ELAOS_SETTINGS"
  fi
}

conf_reset_display() {
  local k
  for k in RENDER_SCALE FILTER SHARPNESS FPS_LIMIT VRR; do
    sed -i "/^$k=/d" "$ELAOS_SETTINGS" 2>/dev/null || true
  done
}

display_is_custom() {
  grep -qE '^(RENDER_SCALE|FILTER|SHARPNESS|FPS_LIMIT|VRR)=' "$ELAOS_SETTINGS" 2>/dev/null
}

# --- Tastaturlayout (XKB) fuer gamescope und Programme ----------------------------------
keyboard_layout() {
  local k
  k=$(conf_get KEYBOARD "")
  if [[ -z "$k" ]]; then
    k=$(sed -n 's/^KEYMAP=//p' /etc/vconsole.conf 2>/dev/null | head -n1)
    k=${k%%-*}
    [[ "$k" == "uk" ]] && k=gb
  fi
  printf '%s' "${k:-us}"
}

# --- NVIDIA-Karte fuer Spiele (Laptops mit zwei Grafikchips) ------------------------------
prime_enabled() {
  command -v prime-run >/dev/null 2>&1 && [[ "$(conf_get PRIME off)" == "on" ]]
}

# --- Bildschirm ----------------------------------------------------------------
native_res() {
  local s d m
  for s in /sys/class/drm/card*-*/status; do
    [[ -r "$s" && "$(cat "$s")" == "connected" ]] || continue
    d=$(dirname "$s")
    m=$(head -n1 "$d/modes" 2>/dev/null)
    if [[ "$m" =~ ^[0-9]+x[0-9]+$ ]]; then echo "$m"; return 0; fi
  done
  echo 1920x1080
}

# Baut die gamescope-Parameter (Array GS_ARGS) aus den gespeicherten Einstellungen
build_gamescope_args() {
  local nat W H scale rw rh filter sharp fps
  nat=$(native_res); W=${nat%x*}; H=${nat#*x}
  scale=$(conf_get RENDER_SCALE 100)
  filter=$(conf_get FILTER fsr)
  sharp=$(conf_get SHARPNESS 5)
  fps=$(conf_get FPS_LIMIT 0)
  [[ "$scale" =~ ^[0-9]+$ ]] && (( scale >= 40 && scale <= 150 )) || scale=100
  [[ "$sharp" =~ ^[0-9]+$ ]] && (( sharp <= 20 )) || sharp=5
  [[ "$fps" =~ ^[0-9]+$ ]] || fps=0
  GS_ARGS=(-e -W "$W" -H "$H")
  if (( scale != 100 )); then
    rw=$(( W * scale / 100 / 2 * 2 ))
    rh=$(( H * scale / 100 / 2 * 2 ))
    GS_ARGS+=(-w "$rw" -h "$rh")
  fi
  case "$filter" in
    fsr|nis)              GS_ARGS+=(-F "$filter" --sharpness "$sharp") ;;
    linear|nearest|pixel) GS_ARGS+=(-F "$filter") ;;
  esac
  (( fps > 0 )) && GS_ARGS+=(--framerate-limit "$fps")
  [[ "$(conf_get VRR off)" == "on" ]] && GS_ARGS+=(--adaptive-sync)
  return 0
}

# --- Terminalfenster fuer Befehle (laeuft auch in der Steam-Oberflaeche) ----------------
term_run() {   # term_run 'befehl'
  xterm -fa Monospace -fs 13 -bg '#1a1030' -fg '#f0e8ff' -cr '#b48cff' -title ElaOS \
    -e bash -c "$1; echo; read -rp '  Enter zum Schliessen... ' _"
}
