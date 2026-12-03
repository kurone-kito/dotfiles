#!/bin/sh
# GPG agent: set current TTY so pinentry-curses can find the terminal, and
# inform the running agent of the new session. The agent re-reads its
# configuration only when gpg-agent.conf changed since the last reload: a
# reload flushes the passphrase cache, so an unconditional reload would
# discard the cache that gpg-cache primed. Use gpg-cache when you want to
# warm the signing cache up front for a long session.

if _dotfiles_gpg_tty="$(tty 2>/dev/null)"; then
  export GPG_TTY="$_dotfiles_gpg_tty"
fi

if command -v gpg-connect-agent >/dev/null 2>&1; then
  _dotfiles_gpg_conf="${GNUPGHOME:-$HOME/.gnupg}/gpg-agent.conf"
  if [ -r "$_dotfiles_gpg_conf" ]; then
    _dotfiles_gpg_state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
    _dotfiles_gpg_record="$_dotfiles_gpg_state/gpg-agent.conf.cksum"
    _dotfiles_gpg_sum="$_dotfiles_gpg_conf $(cksum < "$_dotfiles_gpg_conf")"
    if [ "$_dotfiles_gpg_sum" != "$(cat "$_dotfiles_gpg_record" 2>/dev/null)" ]; then
      if gpg-connect-agent reloadagent /bye >/dev/null 2>&1; then
        mkdir -p "$_dotfiles_gpg_state" &&
          printf '%s\n' "$_dotfiles_gpg_sum" > "$_dotfiles_gpg_record"
      fi
    fi
    unset _dotfiles_gpg_state _dotfiles_gpg_record _dotfiles_gpg_sum
  fi
  unset _dotfiles_gpg_conf
  gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1 || true
fi

unset _dotfiles_gpg_tty
