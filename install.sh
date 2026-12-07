#!/usr/bin/env bash
# Dotfiles installer for Linux, WSL and Termux.
#
#   ./install.sh user   [--profile NAME] [--copy] [--dry-run]
#   ./install.sh system [--profile NAME] [--dry-run]      (root; Debian and Fedora)
#
# Profiles: debian, fedora, termux, wsl (auto-detected when --profile is omitted).
set -Eeuo pipefail

VERSION="1.0.0"
REPO_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
STAMP=$(date +%Y%m%d-%H%M%S)
DRY_RUN=0
COPY=0
PROFILE=''

declare -A PROFILE_DIR=([debian]=Debian [fedora]=Fedora [termux]=Termux [wsl]=WSL)

log()  { printf '==> %s\n' "$*"; }
ok()   { printf '[ok] %s\n' "$*"; }
warn() { printf '[!!] %s\n' "$*" >&2; }
die()  { printf '[xx] %s\n' "$*" >&2; exit 1; }

# run CMD... - executes the command, or only prints it in --dry-run mode.
run() {
  if ((DRY_RUN)); then
    printf '   [dry-run] %s\n' "$*"
  else
    "$@"
  fi
}

# confirm "Question?" - defaults to "no"; also "no" when stdin is not a terminal.
confirm() {
  local reply
  [[ -t 0 ]] || return 1
  read -r -p "$1 [y/N] " reply || return 1
  [[ $reply =~ ^([yY]|[yY][eE][sS])$ ]]
}

usage() {
  cat <<USAGE
Usage:
  ./install.sh user   [--profile NAME] [--copy] [--dry-run]
  ./install.sh system [--profile NAME] [--dry-run]
  ./install.sh --version

Commands:
  user     Link shell, terminal and fastfetch configuration into \$HOME.
           Existing files are moved aside as <name>.bak.<timestamp>.
  system   Apply GRUB and zram settings (needs root; Debian and Fedora only).

Options:
  --profile NAME   One of: ${!PROFILE_DIR[*]}  (default: auto-detect)
  --copy           Copy files instead of symlinking (user only).
  --dry-run        Show what would happen without changing anything.
  -h, --help       Show this help.

Windows: use install.ps1 from PowerShell instead.
USAGE
}

detect_profile() {
  local id
  if [[ -n ${TERMUX_VERSION:-} || -d /data/data/com.termux ]]; then
    echo termux; return
  fi
  if grep -qi microsoft /proc/version 2>/dev/null; then
    echo wsl; return
  fi
  # shellcheck disable=SC1090,SC1091
  id=$( . "${OS_RELEASE_FILE:-/etc/os-release}" 2>/dev/null && printf '%s' "${ID:-}" )
  case $id in
    debian|ubuntu|linuxmint|pop) echo debian ;;
    fedora)                      echo fedora ;;
    *)                           echo '' ;;
  esac
}

# --- user configuration -----------------------------------------------------------
# user_links - prints "path-in-repo|destination" pairs for the active profile.
user_links() {
  local dir=${PROFILE_DIR[$PROFILE]}
  echo "bash/common.sh|${HOME}/.config/bash/common.sh"
  echo "bash/${dir}/.bashrc|${HOME}/.bashrc"
  echo "fastfetch/${dir}/config.jsonc|${HOME}/.config/fastfetch/config.jsonc"
  case $PROFILE in
    debian|fedora) echo "kitty/kitty.conf|${HOME}/.config/kitty/kitty.conf" ;;
  esac
}

link_one() {
  local src="${REPO_DIR}/$1" dest=$2
  if [[ ! -e $src ]]; then
    warn "Missing in repository: $1"
    return 0
  fi
  if [[ -L $dest && $(readlink -f -- "$dest") == "$(readlink -f -- "$src")" ]]; then
    ok "Already linked: ${dest}"
    return 0
  fi
  run mkdir -p -- "$(dirname -- "$dest")"
  if [[ -e $dest || -L $dest ]]; then
    run mv -- "$dest" "${dest}.bak.${STAMP}"
    log "Moved existing ${dest} to ${dest}.bak.${STAMP}"
  fi
  if ((COPY)); then
    run cp -- "$src" "$dest"
  else
    run ln -s -- "$src" "$dest"
  fi
  ok "${dest}"
}

cmd_user() {
  local rel dest
  log "Installing user configuration (profile: ${PROFILE})"
  while IFS='|' read -r rel dest; do
    link_one "$rel" "$dest"
  done < <(user_links)
  log "Open a new terminal (or run: source ~/.bashrc) to apply the changes."
}

# --- system configuration -----------------------------------------------------------
# set_kv FILE KEY VALUE - replaces "KEY=..." in FILE, or appends it if absent.
set_kv() {
  local file=$1 key=$2 val=$3 tmp
  tmp=$(mktemp)
  awk -v k="$key" -v v="$val" '
    BEGIN { FS = "="; found = 0 }
    $1 == k { print k "=" v; found = 1; next }
    { print }
    END { if (!found) print k "=" v }
  ' "$file" > "$tmp"
  cat "$tmp" > "$file"
  rm -f "$tmp"
}

# apply_overrides TARGET OVERRIDES - applies each KEY=VALUE line, after a backup.
apply_overrides() {
  local target=$1 overrides=$2 line
  local skip_re='^[[:space:]]*(#|$)'
  if ((DRY_RUN)); then
    printf '   [dry-run] would update %s with:\n' "$target"
    grep -Ev "$skip_re" "$overrides" | sed 's/^/       /'
    return 0
  fi
  cp -a -- "$target" "${target}.bak.${STAMP}"
  while IFS= read -r line || [[ -n $line ]]; do
    if [[ $line =~ $skip_re ]]; then continue; fi
    if [[ $line != *=* ]]; then warn "Ignoring malformed line: ${line}"; continue; fi
    set_kv "$target" "${line%%=*}" "${line#*=}"
  done < "$overrides"
  ok "Updated ${target} (backup: ${target}.bak.${STAMP})"
}

system_grub() {
  local target=/etc/default/grub src="${REPO_DIR}/system/${PROFILE_DIR[$PROFILE]}/grub.conf"
  if [[ ! -f $target ]]; then
    warn "${target} not found; skipping GRUB."
    return 0
  fi
  log "GRUB settings to apply to ${target}:"
  grep -Ev '^[[:space:]]*(#|$)' "$src" | sed 's/^/       /'
  if ! ((DRY_RUN)) && ! confirm "Apply these GRUB settings?"; then
    log "Skipped GRUB."
    return 0
  fi
  apply_overrides "$target" "$src"
  case $PROFILE in
    debian) run update-grub ;;
    fedora) run grub2-mkconfig -o /boot/grub2/grub.cfg ;;
  esac
}

system_zram_debian() {
  local target=/etc/default/zramswap src="${REPO_DIR}/system/Debian/zramswap.conf"
  if ! dpkg-query -W zram-tools >/dev/null 2>&1; then
    warn "zram-tools is not installed."
    if ((DRY_RUN)) || confirm "Install zram-tools now?"; then
      run apt-get install -y zram-tools
    else
      return 0
    fi
  fi
  if ((DRY_RUN)) || [[ -f $target ]]; then
    apply_overrides "$target" "$src"
    run systemctl restart zramswap.service
  else
    warn "${target} does not exist; skipping zram."
  fi
}

system_zram_fedora() {
  local target=/etc/systemd/zram-generator.conf src="${REPO_DIR}/system/Fedora/zram-generator.conf"
  if ! rpm -q zram-generator >/dev/null 2>&1; then
    warn "zram-generator is not installed."
    if ((DRY_RUN)) || confirm "Install zram-generator now?"; then
      run dnf install -y zram-generator
    else
      return 0
    fi
  fi
  if [[ -e $target ]]; then
    run cp -a -- "$target" "${target}.bak.${STAMP}"
  fi
  run install -m 644 -- "$src" "$target"
  run systemctl daemon-reload
  # A zram device that is already in use cannot be reconfigured: the kernel
  # rejects a new compression algorithm with "Device or resource busy".
  # Fedora starts zram0 by default, so in that case the new settings apply at
  # the next boot instead of being forced onto the live device.
  if [[ $(swapon --show=NAME --noheadings 2>/dev/null) == */dev/zram* ]]; then
    ok "zram config installed (${target}); it takes effect after a reboot."
  else
    run systemctl start /dev/zram0
    if ! ((DRY_RUN)); then ok "zram configured and active (${target})"; fi
  fi
}

cmd_system() {
  case $PROFILE in
    debian|fedora) ;;
    *) log "No system configuration for profile '${PROFILE}'."; return 0 ;;
  esac
  if ! ((DRY_RUN)) && [[ $EUID -ne 0 ]]; then
    die "System mode needs root. Run: sudo $0 system"
  fi
  log "Applying system configuration (profile: ${PROFILE})"
  system_grub
  "system_zram_${PROFILE}"
  log "Reboot to make sure everything comes up as expected."
}

# --- entry point ----------------------------------------------------------------------
main() {
  local cmd=${1:-}
  case $cmd in
    user|system) shift ;;
    -V|--version|version) echo "$VERSION"; exit 0 ;;
    -h|--help|help|'') usage; exit 0 ;;
    *) usage >&2; die "Unknown command: ${cmd}" ;;
  esac

  while (($#)); do
    case $1 in
      --profile)
        [[ -n ${2:-} ]] || die "--profile needs a value"
        PROFILE=$2; shift 2 ;;
      --dry-run) DRY_RUN=1; shift ;;
      --copy)    COPY=1; shift ;;
      -h|--help) usage; exit 0 ;;
      *) die "Unknown option: $1" ;;
    esac
  done

  [[ -n $PROFILE ]] || PROFILE=$(detect_profile)
  [[ -n $PROFILE ]] || die "Could not detect a profile. Pass --profile (${!PROFILE_DIR[*]})."
  [[ -n ${PROFILE_DIR[$PROFILE]:-} ]] || die "Unknown profile '${PROFILE}'. Choose from: ${!PROFILE_DIR[*]}"

  if [[ $cmd == user ]]; then cmd_user; else cmd_system; fi
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  main "$@"
fi
