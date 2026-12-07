# ~/.bashrc - Debian
# shellcheck shell=bash
# shellcheck disable=SC1090
# shellcheck disable=SC1090

# Do nothing for non-interactive shells.
case $- in
  *i*) ;;
  *) return ;;
esac

# Colours for ls/grep when no replacement is installed.
if [ -x /usr/bin/dircolors ]; then
  if [ -r ~/.dircolors ]; then eval "$(dircolors -b ~/.dircolors)"; else eval "$(dircolors -b)"; fi
fi

# Programmable completion.
if ! shopt -oq posix; then
  if [ -f /usr/share/bash-completion/bash_completion ]; then
    . /usr/share/bash-completion/bash_completion
  elif [ -f /etc/bash_completion ]; then
    . /etc/bash_completion
  fi
fi

# Personal aliases, if any.
if [ -f ~/.bash_aliases ]; then
  . ~/.bash_aliases
fi

# Shared prompt, history and aliases.
if [ -r "${HOME}/.config/bash/common.sh" ]; then
  . "${HOME}/.config/bash/common.sh"
fi
