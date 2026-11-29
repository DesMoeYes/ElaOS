# ElaOS GPU-Bibliothek (mit 'source' einbinden)
# Waehlt den Grafiktreiber nach Chip-FAMILIE (Tabelle gpu-profiles.conf), nicht nach einer bestimmten Karte.
# Wird vom Installer und von 'elaos-gpu' gemeinsam genutzt.

GPU_TABLE="${GPU_TABLE:-/usr/local/share/elaos/gpu-profiles.conf}"

# Alle Grafikchips (lspci-Zeilen)
gpu_lspci() {
  lspci -nn 2>/dev/null | grep -Ei 'vga|3d controller|display controller' || true
}

gpu_count() {
  local n
  n=$(gpu_lspci | grep -c . || true)
  echo "${n:-0}"
}

# Nur die NVIDIA-Zeilen
gpu_nvidia_lines() {
  gpu_lspci | grep -i nvidia || true
}

# "01:00.0 3D controller [0302]: NVIDIA Corporation GM107M [GeForce GTX 960M] ..." -> GM107M
gpu_codename() {
  local c
  c=$(sed -n 's/.*NVIDIA Corporation \([A-Za-z0-9_]*\).*/\1/p' <<<"$1" || true)
  c=${c%%$'\n'*}
  echo "${c:-Device}"
}

# Profil (open|legacy|free) fuer einen Chip-Codenamen
gpu_profile_for_code() {
  local kind a b c d code=$1 def=open
  while IFS='|' read -r kind a b c d; do
    case "$kind" in
      family)  if [[ "$code" =~ $a ]]; then echo "$b"; return 0; fi ;;
      default) def="$b" ;;
    esac
  done < "$GPU_TABLE"
  echo "$def"
}

# Empfohlenes Profil fuer diese Hardware: none (keine NVIDIA-Karte) | open | legacy | free
gpu_recommended_profile() {
  local line code
  line=$(gpu_nvidia_lines)
  line=${line%%$'\n'*}
  if [[ -z "$line" ]]; then echo none; return 0; fi
  code=$(gpu_codename "$line")
  gpu_profile_for_code "$code"
}

# gpu_profile_field PROFIL pkgs|opts|repo
gpu_profile_field() {
  local kind n pk op rp
  while IFS='|' read -r kind n pk op rp; do
    if [[ "$kind" == "profile" && "$n" == "$1" ]]; then
      case "$2" in
        pkgs) echo "$pk" ;;
        opts) echo "$op" ;;
        repo) echo "$rp" ;;
      esac
      return 0
    fi
  done < "$GPU_TABLE"
}

# Fingerabdruck der Grafik-Hardware (PCI-IDs), erkennt Hardware-Wechsel
gpu_signature() {
  gpu_lspci | grep -o '\[[0-9a-f]\{4\}:[0-9a-f]\{4\}\]' | tr -d '[]' | sort | tr '\n' ' ' || true
}

# Verzeichnis mit den vorgebauten Treiberpaketen (Installationsmedium oder installiertes System)
gpu_local_repo() {
  local d
  for d in /var/lib/elaos/repo /usr/local/share/elaos/repo; do
    if [[ -e "$d/elaos-local.db" ]]; then echo "$d"; return 0; fi
  done
  return 1
}

# Wurde ein NVIDIA-Kernelmodul gebaut/installiert?
gpu_nvidia_module_exists() {
  [[ -n "$(find /usr/lib/modules -name 'nvidia.ko*' -print -quit 2>/dev/null)" ]]
}
