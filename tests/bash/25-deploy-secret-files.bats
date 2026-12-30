#!/usr/bin/env bats
# Tests for the secret file deployment script (25-deploy-secret-files).

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'
  load 'helpers/bats-file/load'

  FIXTURE="$BATS_TEST_DIRNAME/fixtures/25-deploy-secret-files.sh"
  FIXTURE_SKIP="$BATS_TEST_DIRNAME/fixtures/25-deploy-secret-files-skip.sh"
  TEMPLATE="$BATS_TEST_DIRNAME/../../home/run_onchange_after_25-deploy-secret-files.sh.tmpl"

  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
}

# ---------------------------------------------------------------------------
# Template structure — static checks
# ---------------------------------------------------------------------------

@test "template starts with bash shebang" {
  head -1 "$TEMPLATE" | grep -qF '#!/bin/bash'
}

@test "template uses set -euo pipefail" {
  grep -qF 'set -euo pipefail' "$TEMPLATE"
}

@test "template skips when manager is none" {
  grep -q 'eq \$manager "none"' "$TEMPLATE"
}

@test "template validates target has no path traversal" {
  grep -q 'contains "\.\."' "$TEMPLATE"
}

@test "template validates target is not absolute" {
  grep -q 'hasPrefix "/"' "$TEMPLATE"
}

@test "template creates directories with umask 077" {
  grep -qF 'umask 077' "$TEMPLATE"
}

@test "template sets file permissions to 600" {
  grep -qF 'chmod 600' "$TEMPLATE"
}

# ---------------------------------------------------------------------------
# Fixture — skip scenario (no targets / manager=none)
# ---------------------------------------------------------------------------

@test "skip fixture exits with status 0" {
  run bash "$FIXTURE_SKIP"
  assert_success
  assert_output --partial "No secret file targets configured"
}

@test "skip fixture does not create any files" {
  bash "$FIXTURE_SKIP"
  assert [ ! -d "$HOME/.aws" ]
  assert [ ! -d "$HOME/.docker" ]
}

# ---------------------------------------------------------------------------
# Fixture — deploy scenario
# ---------------------------------------------------------------------------

@test "fixture deploys .aws/credentials with correct content" {
  bash "$FIXTURE"
  assert_file_exists "$HOME/.aws/credentials"
  run cat "$HOME/.aws/credentials"
  assert_output --partial "aws_access_key_id = AKIAEXAMPLE"
}

@test "fixture deploys .docker/config.json with correct content" {
  bash "$FIXTURE"
  assert_file_exists "$HOME/.docker/config.json"
  run cat "$HOME/.docker/config.json"
  assert_output --partial '"auths"'
}

@test "fixture sets file permissions to 600" {
  bash "$FIXTURE"
  run stat -c '%a' "$HOME/.aws/credentials"
  assert_output "600"
}

@test "fixture creates parent directory with mode 700" {
  bash "$FIXTURE"
  run stat -c '%a' "$HOME/.aws"
  assert_output "700"
}

@test "fixture outputs deployment status for each entry" {
  run bash "$FIXTURE"
  assert_success
  assert_output --partial "==> aws-credentials:"
  assert_output --partial "==> docker-auth:"
  assert_output --partial "secret file deploy complete."
}

# ---------------------------------------------------------------------------
# Deploy-state recording
# ---------------------------------------------------------------------------

@test "template wires secret-deploy-state record after each write" {
  grep -qF 'record_state secretFile' "$TEMPLATE"
}

@test "template guards record_state when helper is absent" {
  grep -qF '[ -x "${deploy_state}" ] || return 0' "$TEMPLATE"
}

@test "fixture invokes deploy-state helper when present" {
  mkdir -p "$HOME/.local/bin"
  cat > "$HOME/.local/bin/secret-deploy-state" <<'EOS'
#!/bin/bash
echo "$@" >> "${HOME}/.record.log"
EOS
  chmod +x "$HOME/.local/bin/secret-deploy-state"

  run bash "$FIXTURE"
  assert_success

  run cat "$HOME/.record.log"
  assert_output --partial "record secretFile aws-credentials ${HOME}/.aws/credentials"
  assert_output --partial "record secretFile docker-auth ${HOME}/.docker/config.json"
}

@test "fixture is best-effort when deploy-state helper is missing" {
  # No helper installed → deployment must still succeed.
  run bash "$FIXTURE"
  assert_success
  assert_file_exists "$HOME/.aws/credentials"
}

@test "record_state does not consume parent stdin" {
  # Regression for the chezmoi 'has changed since chezmoi last wrote
  # it' overwrite prompt being starved when the deploy helper (or any
  # subprocess it spawns) accidentally reads from the controlling TTY.
  mkdir -p "$HOME/.local/bin"
  # A helper that NAIVELY reads from stdin (the worst-case future
  # regression) — the </dev/null guard in record_state must shield
  # the parent shell from it.
  cat > "$HOME/.local/bin/secret-deploy-state" <<'EOS'
#!/bin/bash
cat >/dev/null
EOS
  chmod +x "$HOME/.local/bin/secret-deploy-state"

  run bash -c '
    bash "'"$FIXTURE"'" >/dev/null
    IFS= read -r line
    printf "AFTER:%s\n" "$line"
  ' <<<'sentinel-survives'
  assert_success
  assert_output --partial "AFTER:sentinel-survives"
}

@test "template closes stdin when invoking deploy-state helper" {
  grep -qF '"${deploy_state}" record "$1" "$2" "$3" </dev/null' "$TEMPLATE"
}

@test "template closes stdin at script level (exec </dev/null)" {
  # Any descendant of a chezmoi run script (mise, ghq/git, gpg,
  # python3, jq) could otherwise consume the controlling TTY and
  # starve chezmoi's overwrite prompt.
  grep -qF 'exec </dev/null' "$TEMPLATE"
}

@test "all chezmoi run script templates close stdin at script level" {
  repo_root="$(cd "${BATS_TEST_DIRNAME}/../.." && pwd)"
  missing=()
  for f in "$repo_root"/home/run_*.sh.tmpl "$repo_root"/home/run_*.sh; do
    [ -e "$f" ] || continue
    grep -qF 'exec </dev/null' "$f" || missing+=("$f")
  done
  if [ "${#missing[@]}" -gt 0 ]; then
    printf 'Missing exec </dev/null in:\n%s\n' "${missing[@]}" >&2
    return 1
  fi
}

# ---------------------------------------------------------------------------
# Rendered template — attachment bytes, several entries, file mode
# ---------------------------------------------------------------------------

# add_secret <label> <printf format>: stores an attachment for the "local"
# manager and adds an entry that deploys it to ~/deployed/<label>.
add_secret() {
  mkdir -p "$BATS_TEST_TMPDIR/secrets/$1"
  # shellcheck disable=SC2059
  printf "$2" > "$BATS_TEST_TMPDIR/secrets/$1/content"
  ENTRIES="${ENTRIES:+${ENTRIES},}
    \"$1\": { \"item\": \"$1\", \"target\": \"deployed/$1\", \"attachment\": \"content\" }"
}

render_secrets() {
  RENDERED="$BATS_TEST_TMPDIR/rendered.sh"
  printf '{ "data": { "secret": { "manager": "local", "local_dir": "%s", "files": {%s } } } }\n' \
    "$BATS_TEST_TMPDIR/secrets" "$ENTRIES" > "$BATS_TEST_TMPDIR/config.json"
  chezmoi execute-template --file "$TEMPLATE" \
    --config "$BATS_TEST_TMPDIR/config.json" --config-format json \
    --source "$BATS_TEST_DIRNAME/../../home" --destination "$HOME" > "$RENDERED"
}

# Octal permission bits, with GNU stat or BSD stat (macOS).
file_mode() {
  stat -c '%a' "$1" 2>/dev/null || stat -f '%Lp' "$1"
}

assert_deployed() {
  run cmp "$BATS_TEST_TMPDIR/secrets/$1/content" "$HOME/deployed/$1"
  assert_success
  run file_mode "$HOME/deployed/$1"
  assert_output "600"
}

@test "rendered script deploys an attachment without a final newline unchanged" {
  add_secret only 'TOKEN=dummy'
  render_secrets

  run --separate-stderr bash "$RENDERED"
  assert_success
  assert_output --partial "secret file deploy complete."
  assert_equal "$stderr" ""
  assert_deployed only
}

@test "rendered script deploys an attachment with a final newline unchanged" {
  add_secret only 'TOKEN=dummy\n'
  render_secrets

  run bash "$RENDERED"
  assert_success
  assert_deployed only
}

@test "rendered script keeps several entries apart, with and without a final newline" {
  add_secret a-without 'A=1\nB=2'
  add_secret b-with 'C=3\n'
  add_secret c-without 'D=4'
  add_secret d-with 'E=5\n'
  render_secrets

  run --separate-stderr bash "$RENDERED"
  assert_success
  assert_equal "$stderr" ""
  for label in a-without b-with c-without d-with; do
    assert_deployed "$label"
  done
}

@test "rendered script keeps the bytes that a shell could change" {
  add_secret blank-lines '\n\nA=1\n\n\n'
  add_secret empty ''
  add_secret end-mark 'A=1\n.'
  add_secret end-mark-line 'A=1\n.\n'
  add_secret spaces '  A=1  \n\t'
  # shellcheck disable=SC2016
  add_secret special '\\n $HOME `id` "double" it'\''s ) %%s é\r\n'
  render_secrets

  run bash "$RENDERED"
  assert_success
  for label in blank-lines empty end-mark end-mark-line spaces special; do
    assert_deployed "$label"
  done
}

@test "rendered script makes the file private before it writes the content" {
  add_secret existing 'NEW=1'
  add_secret fresh 'NEW=1'
  render_secrets
  mkdir -p "$HOME/deployed" "$BATS_TEST_TMPDIR/bin"
  printf 'OLD=1\n' > "$HOME/deployed/existing"
  chmod 644 "$HOME/deployed/existing"

  # Records the mode and the content that each file has when chmod is called.
  cat > "$BATS_TEST_TMPDIR/bin/chmod" <<EOS
#!/bin/bash
printf '%s %s [%s]\n' "\${2##*/}" "\$(stat -c '%a' "\$2" 2>/dev/null || stat -f '%Lp' "\$2")" "\$(cat "\$2")" >> "$BATS_TEST_TMPDIR/chmod.log"
exec "$(command -v chmod)" "\$@"
EOS
  chmod +x "$BATS_TEST_TMPDIR/bin/chmod"

  umask 022
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" run bash "$RENDERED"
  assert_success
  assert_deployed existing
  assert_deployed fresh

  run cat "$BATS_TEST_TMPDIR/chmod.log"
  assert_line --index 0 "existing 644 [OLD=1]"
  assert_line --index 1 "fresh 600 []"
}
