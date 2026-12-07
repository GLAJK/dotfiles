# ~/.bashrc - Termux
# shellcheck shell=bash
# shellcheck disable=SC1090
# shellcheck disable=SC1090

# Do nothing for non-interactive shells.
case $- in
  *i*) ;;
  *) return ;;
esac

# Shared prompt, history and aliases.
if [ -r "${HOME}/.config/bash/common.sh" ]; then
  . "${HOME}/.config/bash/common.sh"
fi

# SSH server control (Termux's sshd listens on port 8022).
ssh-start() {
  if pgrep -x sshd >/dev/null; then
    echo 'SSH already running'
  else
    sshd && echo 'SSH started (port 8022)'
  fi
}

ssh-stop() {
  if pkill sshd; then
    echo 'SSH stopped'
  else
    echo 'SSH was not running'
  fi
}
