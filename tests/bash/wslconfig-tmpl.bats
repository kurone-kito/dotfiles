#!/usr/bin/env bats
# Tests for data.wsl.memory and data.wsl.swap: the rendered Windows-side
# .wslconfig template home/dot_wslconfig.tmpl and the re-emit in
# .chezmoi.toml.tmpl. Both carry the same inline validation, so one case
# table drives both. Every render passes an explicit --config, so the
# maintainer's own chezmoi data can never leak into a test.
# cspell:words wslconfig

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'
  load 'helpers/bats-file/load'

  REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  FILE_TEMPLATE="$REPO_ROOT/home/dot_wslconfig.tmpl"
  CONFIG_TEMPLATE="$REPO_ROOT/.chezmoi.toml.tmpl"
  TMP_CONFIG="$BATS_TEST_TMPDIR/chezmoi.toml"
  TMP_HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$TMP_HOME"
}

# $1: TOML body written under [data], for example "wsl.memory = \"8GB\"".
_write_config() {
  printf '[data]\n%s\n' "$1" > "$TMP_CONFIG"
}

# Renders the .wslconfig template to stdout.
_render_file() {
  chezmoi execute-template --file "$FILE_TEMPLATE" \
    --config "$TMP_CONFIG" --config-format toml \
    --source "$REPO_ROOT" --destination "$TMP_HOME" </dev/null
}

# What `chezmoi init` writes back, without the comment lines. The render goes
# to a file first so that this function's status is chezmoi's, not the status
# of the filter after it.
_render_config() {
  chezmoi execute-template --init --file "$CONFIG_TEMPLATE" \
    --config "$TMP_CONFIG" --config-format toml \
    --promptString git.name="Test User" \
    --promptString git.email="test@example.com" \
    --promptString git.signingkey="" \
    --promptString secret.manager="none" \
    --source "$REPO_ROOT" --destination "$TMP_HOME" \
    > "$BATS_TEST_TMPDIR/init.out" </dev/null || return $?
  grep -v '^#' "$BATS_TEST_TMPDIR/init.out"
}

# $1: expected outcome, "ok" or "fail:<key>". $2: exit status. $3: output.
# $4: the label used in messages. A refusal must name its key in the output.
_assert_outcome() {
  local expect="$1" status="$2" output="$3" label="$4"
  if [ "$expect" = ok ]; then
    if [ "$status" -ne 0 ]; then
      echo "$label: expected a render, got status $status: $output" >&2
      return 1
    fi
    return 0
  fi
  local key="${expect#fail:}"
  if [ "$status" -eq 0 ]; then
    echo "$label: expected a refusal naming $key, got a render" >&2
    return 1
  fi
  if [[ "$output" != *"$key"* ]]; then
    echo "$label: the message does not name $key: $output" >&2
    return 1
  fi
  return 0
}

# $1: TOML body under [data]. $2: "ok" or "fail:<key>". Checks both templates.
_check_row() {
  _write_config "$1"
  run _render_file
  _assert_outcome "$2" "$status" "$output" "file" || return 1
  run _render_config
  _assert_outcome "$2" "$status" "$output" "config" || return 1
}

# The rendered file for no data.wsl table, which must match the file that
# was renamed to home/dot_wslconfig.tmpl (the base commit's content).
@test "without data.wsl the rendered file is byte-identical to the base file" {
  _write_config ""
  _render_file > "$BATS_TEST_TMPDIR/out.txt"
  cat > "$BATS_TEST_TMPDIR/expected.txt" <<'EOF'
[experimental]
autoMemoryReclaim=gradual
sparseVhd=true

[general]
instanceIdleTimeout=-1

[wsl2]
autoProxy=true
dnsTunneling=true
networkingMode=mirrored
virtiofs=true
vmIdleTimeout=-1
EOF
  run cmp -s "$BATS_TEST_TMPDIR/expected.txt" "$BATS_TEST_TMPDIR/out.txt"
  assert_success
}

# Each row is "TOML body under [data]|outcome". The outcome is ok, or
# fail:<key> for a refusal whose message names that key. Both templates get
# every row.
@test "data.wsl values are accepted or refused the same way in both templates" {
  local body outcome
  while IFS='|' read -r body outcome; do
    [ -n "$body" ] || continue
    if ! _check_row "$body" "$outcome"; then
      echo "failed row: $body | $outcome" >&2
      return 1
    fi
  done <<'TABLE'
wsl.memory = "8GB"|ok
wsl.memory = "512MB"|ok
wsl.memory = 8|fail:data.wsl.memory
wsl.memory = 0|fail:data.wsl.memory
wsl.memory = "8"|fail:data.wsl.memory
wsl.memory = ""|fail:data.wsl.memory
wsl.memory = "0"|fail:data.wsl.memory
wsl.memory = "8gb"|fail:data.wsl.memory
wsl.memory = "8 GB"|fail:data.wsl.memory
wsl.memory = "2.5GB"|fail:data.wsl.memory
wsl.memory = "0GB"|fail:data.wsl.memory
wsl.memory = "-8GB"|fail:data.wsl.memory
wsl.memory = "08GB"|fail:data.wsl.memory
wsl.memory = "8TB"|fail:data.wsl.memory
wsl.memory = true|fail:data.wsl.memory
wsl.memory = { size = "8GB" }|fail:data.wsl.memory
wsl.swap = "4GB"|ok
wsl.swap = "512MB"|ok
wsl.swap = "0"|ok
wsl.swap = 4|fail:data.wsl.swap
wsl.swap = 0|fail:data.wsl.swap
wsl.swap = "4"|fail:data.wsl.swap
wsl.swap = ""|fail:data.wsl.swap
wsl.swap = "4gb"|fail:data.wsl.swap
wsl.swap = "4 GB"|fail:data.wsl.swap
wsl.swap = "2.5GB"|fail:data.wsl.swap
wsl.swap = "0GB"|fail:data.wsl.swap
wsl.swap = "0MB"|fail:data.wsl.swap
wsl.swap = "-4GB"|fail:data.wsl.swap
wsl.swap = "04GB"|fail:data.wsl.swap
wsl.swap = "4TB"|fail:data.wsl.swap
wsl.swap = true|fail:data.wsl.swap
wsl.swap = { size = "4GB" }|fail:data.wsl.swap
wsl = "8GB"|fail:data.wsl
wsl.processors = 4|ok
TABLE
}

@test "memory and swap lines are written only when set, in the documented order" {
  _write_config 'wsl.memory = "8GB"
wsl.swap = "4GB"'
  _render_file > "$BATS_TEST_TMPDIR/out.txt"
  cat > "$BATS_TEST_TMPDIR/expected.txt" <<'EOF'
[experimental]
autoMemoryReclaim=gradual
sparseVhd=true

[general]
instanceIdleTimeout=-1

[wsl2]
autoProxy=true
dnsTunneling=true
memory=8GB
networkingMode=mirrored
swap=4GB
virtiofs=true
vmIdleTimeout=-1
EOF
  run cmp -s "$BATS_TEST_TMPDIR/expected.txt" "$BATS_TEST_TMPDIR/out.txt"
  assert_success
}

@test "memory alone writes one memory line and no swap line" {
  _write_config 'wsl.memory = "8GB"'
  run _render_file
  assert_success
  assert_output --partial 'dnsTunneling=true
memory=8GB
networkingMode=mirrored'
  refute_output --partial 'swap='
}

@test "swap alone writes one swap line and no memory line" {
  _write_config 'wsl.swap = "4GB"'
  run _render_file
  assert_success
  assert_output --partial 'networkingMode=mirrored
swap=4GB
virtiofs=true'
  refute_output --partial 'memory='
}

@test "swap of 0 renders as swap=0 and survives a re-render of the re-emitted config" {
  _write_config 'wsl.swap = "0"'
  run _render_file
  assert_success
  assert_output --partial 'swap=0'

  run _render_config
  assert_success
  assert_output --partial 'swap = "0"'
  cp "$BATS_TEST_TMPDIR/init.out" "$TMP_CONFIG"
  run _render_file
  assert_success
  assert_output --partial 'swap=0'
}

@test "processors alone renders the default file and re-emits no data.wsl table" {
  _write_config 'wsl.processors = 4'
  _render_file > "$BATS_TEST_TMPDIR/out.txt"
  cat > "$BATS_TEST_TMPDIR/expected.txt" <<'EOF'
[experimental]
autoMemoryReclaim=gradual
sparseVhd=true

[general]
instanceIdleTimeout=-1

[wsl2]
autoProxy=true
dnsTunneling=true
networkingMode=mirrored
virtiofs=true
vmIdleTimeout=-1
EOF
  run cmp -s "$BATS_TEST_TMPDIR/expected.txt" "$BATS_TEST_TMPDIR/out.txt"
  assert_success

  run _render_config
  assert_success
  refute_output --partial '[data.wsl]'
}

@test "with no wsl key the config re-emits no data.wsl table" {
  _write_config 'git.name = "Test User"'
  run _render_config
  assert_success
  refute_output --partial '[data.wsl]'
}

@test "both keys are re-emitted under one data.wsl table as quoted strings" {
  _write_config 'wsl.memory = "512MB"
wsl.swap = "4GB"'
  run _render_config
  assert_success
  assert_output --partial '[data.wsl]
memory = "512MB"
swap = "4GB"'
}
