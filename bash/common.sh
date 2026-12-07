# shellcheck shell=bash
# Shared interactive-shell configuration.
# Installed to ~/.config/bash/common.sh and sourced from each profile's ~/.bashrc.

# --- Prompt ---------------------------------------------------------------------
PS1='╭──(\u@\h)─[\w]\n╰──\$ '

# --- History ----------------------------------------------------------------------
HISTCONTROL=ignoreboth:erasedups
HISTSIZE=10000
HISTFILESIZE=20000
shopt -s histappend checkwinsize

# --- Aliases ----------------------------------------------------------------------
alias grep='grep --color=auto'

# eza replaces ls when it is installed; plain coloured ls otherwise.
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons --group-directories-first'
  alias ll='eza -lah --icons --group-directories-first'
  alias tree='eza --tree --icons'
else
  alias ls='ls --color=auto'
  alias ll='ls -lah'
fi

# Debian and Ubuntu install bat as "batcat".
if ! command -v bat >/dev/null 2>&1 && command -v batcat >/dev/null 2>&1; then
  alias bat='batcat'
fi
