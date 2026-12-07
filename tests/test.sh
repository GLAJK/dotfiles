#!/usr/bin/env bash
# Unit and integration tests for install.sh and the files it installs.
# Everything runs against a temporary $HOME; nothing outside it is touched.
#
#   bash tests/test.sh
set -uo pipefail

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

# shellcheck source=../install.sh
source "${ROOT}/install.sh"
# install.sh enables strict mode; the harness must survive failing tests.
set +eE
trap - ERR

PASS=0
FAIL=0

run_test() {
  local name=$1 status
  # Run as a plain statement (not inside `if`): bash ignores `set -e` in any
  # command evaluated as a condition, which would hide every failing assertion
  # except the last one.
  (
    set -Eeuo pipefail
    trap 'printf "    failed at line %s: %s\n" "$LINENO" "$BASH_COMMAND" >&2' ERR
    "$name"
  ) >"${WORK}/out" 2>&1
  status=$?
  if ((status == 0)); then
    printf 'ok    %s\n' "$name"
    PASS=$((PASS + 1))
  else
    printf 'FAIL  %s\n' "$name"
    sed 's/^/      /' "${WORK}/out"
    FAIL=$((FAIL + 1))
  fi
}

# --- assertions ---------------------------------------------------------------
assert_eq() {
  [[ $1 == "$2" ]] || { printf 'expected: %q\nactual:   %q\n' "$2" "$1"; return 1; }
}
assert_contains() {
  [[ $1 == *"$2"* ]] || { printf 'expected output to contain: %s\nactual output:\n%s\n' "$2" "$1"; return 1; }
}
assert_file_has() {
  grep -qF -- "$2" "$1" || { printf 'expected %s to contain: %s\n--- file:\n' "$1" "$2"; cat "$1"; return 1; }
}
assert_dies() {
  if ( "$@" ) >/dev/null 2>&1; then printf 'expected failure but succeeded: %s\n' "$*"; return 1; fi
}
# count_matches GLOB - prints how many paths match.
count_matches() {
  # shellcheck disable=SC2206
  local -a m=($1)
  [[ -e ${m[0]} || -L ${m[0]} ]] && echo "${#m[@]}" || echo 0
}

# --- tests ------------------------------------------------------------------------
test_version_matches_the_changelog() {
  local top
  top=$(grep -m1 -oE '^## \[[0-9]+\.[0-9]+\.[0-9]+\]' "${ROOT}/CHANGELOG.md" | tr -d '#[] ')
  assert_eq "$VERSION" "$top"
}

test_install_script_reports_version_and_help() {
  assert_eq "$(bash "${ROOT}/install.sh" --version)" "$VERSION"
  assert_contains "$(bash "${ROOT}/install.sh" --help)" "Usage:"
}

test_entry_point_is_executable_and_parses() {
  [[ -x ${ROOT}/install.sh ]] || { echo "install.sh is not executable"; return 1; }
  bash -n "${ROOT}/install.sh"
}

test_detect_profile_maps_os_ids() {
  if grep -qi microsoft /proc/version 2>/dev/null || [[ -n ${TERMUX_VERSION:-} ]]; then
    echo "skipped: running under WSL or Termux"; return 0
  fi
  printf 'ID=debian\n' > "${WORK}/os-debian"; printf 'ID=fedora\n' > "${WORK}/os-fedora"; printf 'ID=arch\n' > "${WORK}/os-arch"
  assert_eq "$(OS_RELEASE_FILE="${WORK}/os-debian" detect_profile)" debian
  assert_eq "$(OS_RELEASE_FILE="${WORK}/os-fedora" detect_profile)" fedora
  assert_eq "$(OS_RELEASE_FILE="${WORK}/os-arch" detect_profile)" ""
}

test_every_profile_links_only_files_that_exist() {
  local p rel
  for p in "${!PROFILE_DIR[@]}"; do
    PROFILE=$p
    while IFS='|' read -r rel _; do
      [[ -e ${ROOT}/${rel} ]] || { echo "profile '${p}' links a missing file: ${rel}"; return 1; }
    done < <(user_links)
  done
}

test_kitty_is_only_linked_for_desktop_profiles() {
  PROFILE=debian; assert_contains "$(user_links)" "kitty/kitty.conf"
  PROFILE=fedora; assert_contains "$(user_links)" "kitty/kitty.conf"
  PROFILE=termux; [[ $(user_links) != *kitty* ]]
  PROFILE=wsl;    [[ $(user_links) != *kitty* ]]
}

test_set_kv_replaces_existing_and_appends_missing() {
  printf 'A=1\nB=2\n' > "${WORK}/kv"
  set_kv "${WORK}/kv" A 9
  set_kv "${WORK}/kv" C 3
  assert_eq "$(cat "${WORK}/kv")" $'A=9\nB=2\nC=3'
}

test_apply_overrides_keeps_unrelated_lines() {
  STAMP=t
  cat > "${WORK}/grub" <<'GRUB'
GRUB_TIMEOUT=5
GRUB_DEFAULT=saved
GRUB_CMDLINE_LINUX="rd.luks.uuid=luks-abc rd.lvm.lv=fedora/root rhgb quiet"
GRUB
  apply_overrides "${WORK}/grub" "${ROOT}/system/Fedora/grub.conf" >/dev/null
  assert_file_has "${WORK}/grub" "GRUB_TIMEOUT=1"
  assert_file_has "${WORK}/grub" "GRUB_TIMEOUT_STYLE=hidden"
  assert_file_has "${WORK}/grub" "GRUB_DEFAULT=saved"
  assert_file_has "${WORK}/grub" 'GRUB_CMDLINE_LINUX="rd.luks.uuid=luks-abc rd.lvm.lv=fedora/root rhgb quiet"'
  assert_eq "$(grep -c '^GRUB_TIMEOUT=' "${WORK}/grub")" 1
  [[ -f ${WORK}/grub.bak.t ]] || { echo "no backup was made"; return 1; }
}

test_apply_overrides_is_idempotent() {
  STAMP=a
  printf 'GRUB_TIMEOUT=5\n' > "${WORK}/grub2"
  apply_overrides "${WORK}/grub2" "${ROOT}/system/Debian/grub.conf" >/dev/null
  cp "${WORK}/grub2" "${WORK}/grub2.after-first"
  STAMP=b
  apply_overrides "${WORK}/grub2" "${ROOT}/system/Debian/grub.conf" >/dev/null
  cmp "${WORK}/grub2" "${WORK}/grub2.after-first"
}

test_apply_overrides_dry_run_changes_nothing() {
  printf 'GRUB_TIMEOUT=5\n' > "${WORK}/grub3"
  DRY_RUN=1
  assert_contains "$(apply_overrides "${WORK}/grub3" "${ROOT}/system/Debian/grub.conf")" "dry-run"
  assert_eq "$(cat "${WORK}/grub3")" "GRUB_TIMEOUT=5"
}

test_system_config_files_are_well_formed() {
  local f line
  for f in "${ROOT}"/system/Debian/grub.conf "${ROOT}"/system/Debian/zramswap.conf "${ROOT}"/system/Fedora/grub.conf; do
    while IFS= read -r line; do
      [[ $line =~ ^[[:space:]]*(#|$) ]] && continue
      [[ $line =~ ^[A-Z_]+= ]] || { echo "${f}: malformed line: ${line}"; return 1; }
    done < "$f"
  done
}

test_link_one_backs_up_existing_files_and_is_idempotent() {
  STAMP=t
  local dest="${WORK}/target-bashrc"
  echo "# mine" > "$dest"
  link_one "bash/Debian/.bashrc" "$dest" >/dev/null
  [[ -L $dest ]] || { echo "not a symlink"; return 1; }
  assert_eq "$(cat "${dest}.bak.t")" "# mine"
  assert_contains "$(link_one "bash/Debian/.bashrc" "$dest")" "Already linked"
}

test_user_install_end_to_end() {
  local home="${WORK}/home"
  mkdir -p "$home"
  echo "# old bashrc" > "${home}/.bashrc"
  HOME=$home bash "${ROOT}/install.sh" user --profile debian >/dev/null
  assert_eq "$(readlink "${home}/.bashrc")" "${ROOT}/bash/Debian/.bashrc"
  assert_eq "$(readlink "${home}/.config/bash/common.sh")" "${ROOT}/bash/common.sh"
  [[ -L ${home}/.config/kitty/kitty.conf ]] || { echo "kitty config not linked"; return 1; }
  assert_eq "$(count_matches "${home}/.bashrc.bak.*")" 1
  # a second run must neither fail nor create more backups
  assert_contains "$(HOME=$home bash "${ROOT}/install.sh" user --profile debian)" "Already linked"
  assert_eq "$(count_matches "${home}/.bashrc.bak.*")" 1
}

test_termux_profile_installs_without_kitty() {
  local home="${WORK}/home-termux"
  mkdir -p "$home"
  HOME=$home bash "${ROOT}/install.sh" user --profile termux >/dev/null
  [[ -L ${home}/.bashrc ]]
  [[ ! -e ${home}/.config/kitty ]] || { echo "kitty should not be installed on Termux"; return 1; }
}

test_copy_mode_creates_regular_files() {
  local home="${WORK}/home-copy"
  mkdir -p "$home"
  HOME=$home bash "${ROOT}/install.sh" user --profile fedora --copy >/dev/null
  [[ -f ${home}/.bashrc && ! -L ${home}/.bashrc ]] || { echo ".bashrc should be a regular file"; return 1; }
}

test_dry_run_changes_nothing() {
  local home="${WORK}/home-dry"
  mkdir -p "$home"
  assert_contains "$(HOME=$home bash "${ROOT}/install.sh" user --profile debian --dry-run)" "[dry-run]"
  assert_eq "$(find "$home" -mindepth 1 | wc -l | tr -d ' ')" 0
}

test_unknown_profile_is_rejected() {
  assert_dies bash "${ROOT}/install.sh" user --profile nonsense
}

test_system_mode_refuses_to_run_without_root() {
  if [[ $EUID -eq 0 ]]; then echo "skipped: running as root"; return 0; fi
  assert_dies bash "${ROOT}/install.sh" system --profile debian
}

# --- runner -----------------------------------------------------------------------------
for name in $(declare -F | awk '{print $3}' | grep '^test_' | sort); do
  run_test "$name"
done

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ $FAIL -eq 0 ]]
