# ~/.bashrc - WSL (Fedora-based distribution)
# shellcheck shell=bash
# shellcheck disable=SC1090
# shellcheck disable=SC1090

# Source global definitions.
if [ -f /etc/bashrc ]; then
  . /etc/bashrc
fi

# User-specific PATH.
case ":${PATH}:" in
  *":${HOME}/.local/bin:"*) ;;
  *) PATH="${HOME}/.local/bin:${HOME}/bin:${PATH}" ;;
esac
export PATH

# Drop-in snippets.
if [ -d "${HOME}/.bashrc.d" ]; then
  for rc in "${HOME}"/.bashrc.d/*; do
    if [ -f "$rc" ]; then
      . "$rc"
    fi
  done
fi
unset rc

# Everything below is for interactive shells only.
case $- in
  *i*) ;;
  *) return ;;
esac

# Shared prompt, history and aliases.
if [ -r "${HOME}/.config/bash/common.sh" ]; then
  . "${HOME}/.config/bash/common.sh"
fi

# System summary on every new terminal.
if command -v fastfetch >/dev/null 2>&1; then
  fastfetch
fi

# Development.
alias nb='jupyter-notebook'
