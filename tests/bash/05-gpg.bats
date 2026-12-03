#!/usr/bin/env bats
# Tests for the GPG shell/session helpers.

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'
  load 'helpers/bats-file/load'

  export HOME="$BATS_TEST_TMPDIR"
  export XDG_STATE_HOME="$BATS_TEST_TMPDIR/state"
  unset GNUPGHOME
  CONF_PATH="$BATS_TEST_DIRNAME/../../home/dot_config/shell/conf.d/05-gpg.sh"
  CACHE_PATH="$BATS_TEST_DIRNAME/../../home/dot_local/bin/executable_gpg-cache"
  _ORIG_PATH="$PATH"
  export PATH="$BATS_TEST_TMPDIR/bin:/usr/bin:/bin"
  export GPG_HELPER_LOG="$BATS_TEST_TMPDIR/gpg-helper.log"
  mkdir -p "$BATS_TEST_TMPDIR/bin"
  unset GPG_TTY
}

teardown() {
  # A test may leave the GnuPG home or the state directory unusable; restore
  # both so bats can clean up.
  chmod 700 "$HOME/.gnupg" 2>/dev/null || true
  chmod 700 "$XDG_STATE_HOME/dotfiles" 2>/dev/null || true
  export PATH="$_ORIG_PATH"
  unset GPG_TTY
}

make_mock_command() {
  cat > "$BATS_TEST_TMPDIR/bin/$1" << EOF
#!/bin/sh
$2
EOF
  chmod +x "$BATS_TEST_TMPDIR/bin/$1"
}

@test "sets GPG_TTY from tty when tty succeeds" {
  make_mock_command tty "printf '/dev/pts/42\n'"

  . "$CONF_PATH"

  assert_equal "$GPG_TTY" "/dev/pts/42"
}

@test "does not export GPG_TTY when tty fails" {
  make_mock_command tty "exit 1"

  . "$CONF_PATH"

  assert [ -z "${GPG_TTY+x}" ]
}

@test "reloads the agent once when gpg-agent.conf has no recorded checksum" {
  mkdir -p "$HOME/.gnupg"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  assert_file_exists "$GPG_HELPER_LOG"
  run head -1 "$GPG_HELPER_LOG"
  assert_output "reloadagent /bye"
  run sed -n '2p' "$GPG_HELPER_LOG"
  assert_output "updatestartuptty /bye"
  assert_file_exists "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
}

@test "does not reload the agent when gpg-agent.conf matches the recorded checksum" {
  mkdir -p "$HOME/.gnupg" "$XDG_STATE_HOME/dotfiles"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  printf '%s %s\n' "$HOME/.gnupg/gpg-agent.conf" "$(cksum < "$HOME/.gnupg/gpg-agent.conf")" > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run grep -- 'reloadagent' "$GPG_HELPER_LOG"
  assert_failure
  assert_file_contains "$GPG_HELPER_LOG" "updatestartuptty /bye"
}

@test "reloads the agent when gpg-agent.conf differs from the recorded checksum" {
  mkdir -p "$HOME/.gnupg" "$XDG_STATE_HOME/dotfiles"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  printf '1 2 stale\n' > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run head -1 "$GPG_HELPER_LOG"
  assert_output "reloadagent /bye"
  run cksum < "$HOME/.gnupg/gpg-agent.conf"
  assert_file_contains "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum" "$output"
}

@test "does not reload when gpg-agent.conf is missing and no record names its path" {
  mkdir -p "$XDG_STATE_HOME/dotfiles"
  printf '1 2 stale\n' > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run grep -- 'reloadagent' "$GPG_HELPER_LOG"
  assert_failure
  assert_file_contains "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum" "1 2 stale"
}

@test "reloads the agent once and forgets the record when the recorded gpg-agent.conf was removed" {
  mkdir -p "$HOME/.gnupg" "$XDG_STATE_HOME/dotfiles"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  printf '%s %s\n' "$HOME/.gnupg/gpg-agent.conf" "$(cksum < "$HOME/.gnupg/gpg-agent.conf")" > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  rm -f "$HOME/.gnupg/gpg-agent.conf"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run head -1 "$GPG_HELPER_LOG"
  assert_output "reloadagent /bye"
  assert [ ! -e "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum" ]

  # With the record forgotten, the next shell has nothing left to reload.
  : > "$GPG_HELPER_LOG"
  . "$CONF_PATH"
  run grep -- 'reloadagent' "$GPG_HELPER_LOG"
  assert_failure
}

@test "keeps the record when the reload fails after gpg-agent.conf was removed" {
  mkdir -p "$HOME/.gnupg" "$XDG_STATE_HOME/dotfiles"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  printf '%s %s\n' "$HOME/.gnupg/gpg-agent.conf" "$(cksum < "$HOME/.gnupg/gpg-agent.conf")" > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  rm -f "$HOME/.gnupg/gpg-agent.conf"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; if [ \"\$1\" = reloadagent ]; then exit 1; fi"

  . "$CONF_PATH"

  assert_file_contains "$GPG_HELPER_LOG" "reloadagent /bye"
  assert_file_exists "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
}

@test "skips a directory at the configuration path and leaves the record alone" {
  mkdir -p "$HOME/.gnupg/gpg-agent.conf" "$XDG_STATE_HOME/dotfiles"
  printf '%s %s\n' "$HOME/.gnupg/gpg-agent.conf" "1 2" > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run grep -- 'reloadagent' "$GPG_HELPER_LOG"
  assert_failure
  assert_file_contains "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum" "1 2"
}

@test "does not reload when the recorded configuration cannot be probed" {
  [ "$(id -u)" = 0 ] && skip "root ignores directory permissions"
  mkdir -p "$HOME/.gnupg" "$XDG_STATE_HOME/dotfiles"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  printf '%s %s\n' "$HOME/.gnupg/gpg-agent.conf" "$(cksum < "$HOME/.gnupg/gpg-agent.conf")" > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  chmod 000 "$HOME/.gnupg"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run grep -- 'reloadagent' "$GPG_HELPER_LOG"
  assert_failure
  chmod 700 "$HOME/.gnupg"
  assert_file_contains "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum" "$HOME/.gnupg/gpg-agent.conf"
}

@test "reloads the agent when the record was written for another GnuPG home" {
  mkdir -p "$HOME/.gnupg" "$XDG_STATE_HOME/dotfiles"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  printf '%s %s\n' "/elsewhere/.gnupg/gpg-agent.conf" "$(cksum < "$HOME/.gnupg/gpg-agent.conf")" > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run head -1 "$GPG_HELPER_LOG"
  assert_output "reloadagent /bye"
}

@test "normalizes a trailing slash in GNUPGHOME so the record matches the same home" {
  export GNUPGHOME="$BATS_TEST_TMPDIR/gnupghome/"
  mkdir -p "$BATS_TEST_TMPDIR/gnupghome"
  printf 'default-cache-ttl 86400\n' > "$BATS_TEST_TMPDIR/gnupghome/gpg-agent.conf"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run head -1 "$GPG_HELPER_LOG"
  assert_output "reloadagent /bye"
  assert_file_contains "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum" "$BATS_TEST_TMPDIR/gnupghome/gpg-agent.conf "
  run grep -c -- '//' "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  assert_output "0"

  # The same home without the slash must match the record and not reload.
  export GNUPGHOME="$BATS_TEST_TMPDIR/gnupghome"
  : > "$GPG_HELPER_LOG"
  . "$CONF_PATH"
  run grep -- 'reloadagent' "$GPG_HELPER_LOG"
  assert_failure
}

@test "reads gpg-agent.conf from GNUPGHOME when it is set" {
  export GNUPGHOME="$BATS_TEST_TMPDIR/gnupghome"
  mkdir -p "$GNUPGHOME" "$HOME/.gnupg"
  printf 'default-cache-ttl 86400\n' > "$GNUPGHOME/gpg-agent.conf"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""

  . "$CONF_PATH"

  run head -1 "$GPG_HELPER_LOG"
  assert_output "reloadagent /bye"
  assert_file_exists "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
}

@test "writes no record when the reload fails" {
  mkdir -p "$HOME/.gnupg"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  make_mock_command tty "printf '/dev/pts/42\n'"
  make_mock_command gpg-connect-agent "printf '%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; if [ \"\$1\" = reloadagent ]; then exit 1; fi"

  . "$CONF_PATH"

  assert_file_contains "$GPG_HELPER_LOG" "reloadagent /bye"
  assert_file_contains "$GPG_HELPER_LOG" "updatestartuptty /bye"
  assert [ ! -e "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum" ]
}

@test "gpg-cache reloads the agent before priming when gpg-agent.conf changed" {
  mkdir -p "$HOME/.gnupg" "$HOME/.config/shell/conf.d"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  cp "$CONF_PATH" "$HOME/.config/shell/conf.d/05-gpg.sh"
  make_mock_command tty "printf '/dev/pts/55\n'"
  make_mock_command gpg-connect-agent "printf 'agent:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""
  make_mock_command gpg "printf 'gpg:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; exit 0"
  make_mock_command git "exit 1"

  run /bin/sh "$CACHE_PATH"

  assert_success
  # The reload must be the first agent call, before any signing.
  run head -1 "$GPG_HELPER_LOG"
  assert_output "agent:reloadagent /bye"
  assert_file_contains "$GPG_HELPER_LOG" "gpg:--clearsign --yes"
  assert_file_exists "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
}

@test "gpg-cache still primes when the reload record cannot be written" {
  [ "$(id -u)" = 0 ] && skip "root ignores directory permissions"
  mkdir -p "$HOME/.gnupg" "$HOME/.config/shell/conf.d" "$XDG_STATE_HOME/dotfiles"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  cp "$CONF_PATH" "$HOME/.config/shell/conf.d/05-gpg.sh"
  chmod 500 "$XDG_STATE_HOME/dotfiles"
  make_mock_command tty "printf '/dev/pts/55\n'"
  make_mock_command gpg-connect-agent "printf 'agent:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""
  make_mock_command gpg "printf 'gpg:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; exit 0"
  make_mock_command git "exit 1"

  run /bin/sh "$CACHE_PATH"

  assert_success
  assert_file_contains "$GPG_HELPER_LOG" "agent:reloadagent /bye"
  assert_file_contains "$GPG_HELPER_LOG" "gpg:--clearsign --yes"
  assert [ ! -e "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum" ]
}

@test "gpg-cache does not reload the agent when gpg-agent.conf is unchanged" {
  mkdir -p "$HOME/.gnupg" "$HOME/.config/shell/conf.d" "$XDG_STATE_HOME/dotfiles"
  printf 'default-cache-ttl 86400\n' > "$HOME/.gnupg/gpg-agent.conf"
  printf '%s %s\n' "$HOME/.gnupg/gpg-agent.conf" "$(cksum < "$HOME/.gnupg/gpg-agent.conf")" > "$XDG_STATE_HOME/dotfiles/gpg-agent.conf.cksum"
  cp "$CONF_PATH" "$HOME/.config/shell/conf.d/05-gpg.sh"
  make_mock_command tty "printf '/dev/pts/55\n'"
  make_mock_command gpg-connect-agent "printf 'agent:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""
  make_mock_command gpg "printf 'gpg:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; exit 0"
  make_mock_command git "exit 1"

  run /bin/sh "$CACHE_PATH"

  assert_success
  run grep -- 'reloadagent' "$GPG_HELPER_LOG"
  assert_failure
  assert_file_contains "$GPG_HELPER_LOG" "gpg:--clearsign --yes"
}

@test "gpg-cache exits with an error when gpg is not in PATH" {
  export PATH="$BATS_TEST_TMPDIR/bin"

  run /bin/sh "$CACHE_PATH"

  assert_failure
  assert_output --partial "gpg not found in PATH"
}

@test "gpg-cache primes default key when no signing keys configured" {
  make_mock_command tty "printf '/dev/pts/55\n'"
  make_mock_command gpg-connect-agent "printf 'agent:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""
  make_mock_command gpg "printf 'gpg:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; exit 0"
  make_mock_command git "exit 1"

  run /bin/sh "$CACHE_PATH"

  assert_success
  assert_output --partial "Prompting GPG passphrase"
  assert_output --partial "Passphrase cached successfully"
  assert_file_contains "$GPG_HELPER_LOG" "agent:updatestartuptty /bye"
  run grep -- 'reloadagent' "$GPG_HELPER_LOG"
  assert_failure
  assert_file_contains "$GPG_HELPER_LOG" "gpg:--clearsign --yes"
  # Should NOT contain --local-user when no keys configured
  run grep -- '--local-user' "$GPG_HELPER_LOG"
  assert_failure
}

@test "gpg-cache primes specific key with --local-user from git config" {
  make_mock_command tty "printf '/dev/pts/55\n'"
  make_mock_command gpg-connect-agent "printf 'agent:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""
  make_mock_command gpg "printf 'gpg:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; exit 0"
  make_mock_command git \
    "if [ \"\$1\" = 'config' ] && [ \"\$2\" = 'user.signingkey' ]; then printf 'AAAA1111BBBB2222\n'; exit 0; fi; exit 1"

  run /bin/sh "$CACHE_PATH"

  assert_success
  assert_output --partial "Prompting GPG passphrase for key AAAA1111BBBB2222"
  assert_output --partial "Passphrase cached successfully"
  assert_file_contains "$GPG_HELPER_LOG" "gpg:--local-user AAAA1111BBBB2222 --clearsign --yes"
}

@test "gpg-cache primes multiple keys from git config and profiles" {
  make_mock_command tty "printf '/dev/pts/55\n'"
  make_mock_command gpg-connect-agent "printf 'agent:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""
  make_mock_command gpg "printf 'gpg:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; exit 0"
  make_mock_command git \
    "if [ \"\$1\" = 'config' ] && [ \"\$2\" = 'user.signingkey' ]; then printf 'EEEE5555FFFF6666\n'; exit 0; fi; exit 1"

  mkdir -p "$HOME/.config/git/profiles"
  printf '[user]\n  signingkey = "CCCC3333DDDD4444"\n' > "$HOME/.config/git/profiles/work"

  run /bin/sh "$CACHE_PATH"

  assert_success
  assert_output --partial "Prompting GPG passphrase for key EEEE5555FFFF6666"
  assert_output --partial "Prompting GPG passphrase for key CCCC3333DDDD4444"
  assert_file_contains "$GPG_HELPER_LOG" "gpg:--local-user EEEE5555FFFF6666 --clearsign --yes"
  assert_file_contains "$GPG_HELPER_LOG" "gpg:--local-user CCCC3333DDDD4444 --clearsign --yes"
}

@test "gpg-cache skips a non-hex user.signingkey (SSH key path) and falls back to the default key" {
  make_mock_command tty "printf '/dev/pts/55\n'"
  make_mock_command gpg-connect-agent "printf 'agent:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\""
  make_mock_command gpg "printf 'gpg:%s\n' \"\$*\" >> \"${GPG_HELPER_LOG}\"; exit 0"
  make_mock_command git \
    "if [ \"\$1\" = 'config' ] && [ \"\$2\" = 'user.signingkey' ]; then printf '%s/.ssh/id_ed25519.pub\n' \"$HOME\"; exit 0; fi; exit 1"

  run /bin/sh "$CACHE_PATH"

  assert_success
  assert_output --partial "Prompting GPG passphrase"
  refute_output --partial "--local-user"
  assert_file_contains "$GPG_HELPER_LOG" "gpg:--clearsign --yes"
  run grep -- '--local-user' "$GPG_HELPER_LOG"
  assert_failure
}

@test "gpg-cache returns failure when gpg exits nonzero" {
  make_mock_command tty "printf '/dev/pts/77\n'"
  make_mock_command gpg-connect-agent "true"
  make_mock_command gpg "exit 1"
  make_mock_command git "exit 1"

  run /bin/sh "$CACHE_PATH"

  assert_failure
  assert_output --partial "GPG passphrase caching failed."
}
