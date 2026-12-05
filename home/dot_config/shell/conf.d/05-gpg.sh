#!/bin/sh
# GPG agent: set current TTY so pinentry-curses can find the terminal, and
# inform the running agent of the new session. The agent re-reads its
# configuration only when gpg-agent.conf changed since the last reload: a
# reload flushes the passphrase cache, so an unconditional reload would
# discard the cache that gpg-cache primed. A recorded configuration that has
# since been removed also gets one reload, so the agent reverts to its
# defaults. Use gpg-cache when you want to warm the signing cache up front
# for a long session.

if _dotfiles_gpg_tty="$(tty 2>/dev/null)"; then
  export GPG_TTY="$_dotfiles_gpg_tty"
fi

if command -v gpg-connect-agent >/dev/null 2>&1; then
  # A trailing slash in GNUPGHOME would record "//"; PowerShell's Join-Path
  # drops it, so strip it here to keep both hooks on one record.
  _dotfiles_gpg_home="${GNUPGHOME:-$HOME/.gnupg}"
  _dotfiles_gpg_home="${_dotfiles_gpg_home%/}"
  _dotfiles_gpg_conf="$_dotfiles_gpg_home/gpg-agent.conf"
  _dotfiles_gpg_state="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles"
  _dotfiles_gpg_record="$_dotfiles_gpg_state/gpg-agent.conf.cksum"
  _dotfiles_gpg_recorded="$(cat "$_dotfiles_gpg_record" 2>/dev/null || true)"
  _dotfiles_gpg_sum=""
  _dotfiles_gpg_reload=""
  if [ -f "$_dotfiles_gpg_conf" ]; then
    # A directory, or a file this user cannot read, is skipped: nothing is
    # reloaded and the record is left alone.
    if [ -r "$_dotfiles_gpg_conf" ] &&
      _dotfiles_gpg_cks="$(cksum < "$_dotfiles_gpg_conf")"; then
      _dotfiles_gpg_sum="$_dotfiles_gpg_conf $_dotfiles_gpg_cks"
    fi
  elif [ -d "${_dotfiles_gpg_conf%/*}" ] && [ -x "${_dotfiles_gpg_conf%/*}" ] &&
    [ ! -e "$_dotfiles_gpg_conf" ]; then
    # Removed since it was recorded. The directory must be searchable, because
    # [ -e ] also returns false when the probe is denied. A record for another
    # path says nothing about this one, so only a record that names this path
    # triggers a reload.
    case "$_dotfiles_gpg_recorded" in
      "$_dotfiles_gpg_conf "*) _dotfiles_gpg_reload=1 ;;
    esac
  fi
  if [ -n "$_dotfiles_gpg_sum" ] &&
    [ "$_dotfiles_gpg_sum" != "$_dotfiles_gpg_recorded" ]; then
    _dotfiles_gpg_reload=1
  fi
  if [ -n "$_dotfiles_gpg_reload" ] &&
    gpg-connect-agent reloadagent /bye >/dev/null 2>&1; then
    # Best effort: an unwritable record only means the next shell reloads
    # again. Under `set -e` (gpg-cache sources this file), a failure here must
    # not stop the caller before it primes the cache.
    if [ -n "$_dotfiles_gpg_sum" ]; then
      { mkdir -p "$_dotfiles_gpg_state" &&
        printf '%s\n' "$_dotfiles_gpg_sum" > "$_dotfiles_gpg_record"; } 2>/dev/null || true
    else
      rm -f "$_dotfiles_gpg_record" 2>/dev/null || true
    fi
  fi
  unset _dotfiles_gpg_home _dotfiles_gpg_conf _dotfiles_gpg_state _dotfiles_gpg_record \
    _dotfiles_gpg_recorded _dotfiles_gpg_sum _dotfiles_gpg_cks \
    _dotfiles_gpg_reload
  gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1 || true
fi

unset _dotfiles_gpg_tty
