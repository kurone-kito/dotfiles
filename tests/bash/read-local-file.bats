#!/usr/bin/env bats
# The Windows branch of .chezmoitemplates/read-local-file, and the SSH key
# reader built on it. A stand-in powershell.exe runs pwsh, so these cases run
# on Unix; Windows PowerShell 5.1 itself runs only on Windows.

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'

  command -v chezmoi > /dev/null || skip 'chezmoi is not installed'
  command -v pwsh > /dev/null || skip 'pwsh is not installed'

  REPO_HOME="$(cd "$BATS_TEST_DIRNAME/../../home" && pwd)"
  SECRETS="$BATS_TEST_TMPDIR/secrets"
  mkdir -p "$SECRETS/item" "$BATS_TEST_TMPDIR/bin"
  printf '#!/bin/sh\nexec "%s" "$@"\n' "$(command -v pwsh)" \
    > "$BATS_TEST_TMPDIR/bin/powershell.exe"
  chmod +x "$BATS_TEST_TMPDIR/bin/powershell.exe"
  printf '{ "data": { "secret": { "manager": "local", "local_dir": "%s" } } }\n' \
    "$SECRETS" > "$BATS_TEST_TMPDIR/config.json"
}

# render <template name> <dict key> <value>: writes the output of the shared
# template, as chezmoi on Windows would make it, to $BATS_TEST_TMPDIR/out.
render() {
  printf '{{- template "%s" dict "item" "item" "%s" "%s" "ctx" . -}}' "$1" "$2" "$3" \
    > "$BATS_TEST_TMPDIR/probe.tmpl"
  PATH="$BATS_TEST_TMPDIR/bin:$PATH" chezmoi execute-template \
    --file "$BATS_TEST_TMPDIR/probe.tmpl" \
    --config "$BATS_TEST_TMPDIR/config.json" --config-format json \
    --override-data '{"chezmoi":{"os":"windows"}}' \
    --source "$REPO_HOME" --destination "$BATS_TEST_TMPDIR/destination" \
    > "$BATS_TEST_TMPDIR/out"
}

@test "the Windows reader adds no newline" {
  local content
  for content in 'TOKEN=x' 'TOKEN=x\n' 'A=1\nB=2\n\n' ''; do
    # shellcheck disable=SC2059
    printf "$content" > "$SECRETS/item/content"
    render read-local-file filename content
    cmp "$SECRETS/item/content" "$BATS_TEST_TMPDIR/out"
  done
}

@test "the Windows reader fails when the file is missing" {
  run render read-local-file filename absent
  assert_failure
}

@test "the SSH key reader on Windows ends the key with one newline" {
  local content
  for content in 'KEY' 'KEY\n'; do
    # shellcheck disable=SC2059
    printf "$content" > "$SECRETS/item/private"
    render get-ssh-key type private
    cmp <(printf 'KEY\n') "$BATS_TEST_TMPDIR/out"
  done
}
