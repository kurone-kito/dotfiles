#!/usr/bin/env bats
# Tests for the env file deploy script.
# Exercises: graceful skip when mise/ghq are unavailable or ghq root
# fails (instead of aborting chezmoi apply under set -euo pipefail),
# and the anchored .gitignore membership check.

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'
  load 'helpers/bats-file/load'

  export HOME="$BATS_TEST_TMPDIR"
  FIXTURE="$BATS_TEST_DIRNAME/fixtures/70-deploy-env-files.sh"

  BIN_DIR="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$BIN_DIR"
  _ORIG_PATH="$PATH"
  export PATH="$BIN_DIR:$PATH"

  GHQ_ROOT_DIR="$BATS_TEST_TMPDIR/ghqroot"
  PROJECT_DIR="$GHQ_ROOT_DIR/github.com/user/sample-project"
  mkdir -p "$PROJECT_DIR"
}

teardown() {
  export PATH="$_ORIG_PATH"
}

write_working_mise_and_ghq() {
  cat > "$BIN_DIR/mise" << MOCK
#!/bin/bash
if [ "\$1" = "which" ] && [ "\$2" = "ghq" ]; then
  echo "$BIN_DIR/ghq"
  exit 0
fi
exit 1
MOCK
  chmod +x "$BIN_DIR/mise"

  cat > "$BIN_DIR/ghq" << MOCK
#!/bin/bash
if [ "\$1" = "root" ]; then
  echo "$GHQ_ROOT_DIR"
  exit 0
fi
exit 1
MOCK
  chmod +x "$BIN_DIR/ghq"
}

@test "skips gracefully when mise is not available" {
  export PATH="/usr/bin:/bin"

  run bash "$FIXTURE"
  assert_success
  assert_output --partial "mise not found; skipping."
}

@test "skips gracefully when ghq is not found via mise" {
  cat > "$BIN_DIR/mise" << 'MOCK'
#!/bin/bash
exit 1
MOCK
  chmod +x "$BIN_DIR/mise"

  run bash "$FIXTURE"
  assert_success
  assert_output --partial "ghq not found via mise; skipping."
}

@test "skips gracefully when ghq root fails, without aborting" {
  cat > "$BIN_DIR/mise" << MOCK
#!/bin/bash
if [ "\$1" = "which" ] && [ "\$2" = "ghq" ]; then
  echo "$BIN_DIR/ghq"
  exit 0
fi
exit 1
MOCK
  chmod +x "$BIN_DIR/mise"

  cat > "$BIN_DIR/ghq" << 'MOCK'
#!/bin/bash
exit 1
MOCK
  chmod +x "$BIN_DIR/ghq"

  run bash "$FIXTURE"
  assert_success
  assert_output --partial "ghq root failed; skipping."
}

@test "warns when .gitignore lists only a different filename (.env.local, not .env)" {
  write_working_mise_and_ghq
  echo ".env.local" > "$PROJECT_DIR/.gitignore"

  run bash "$FIXTURE"
  assert_success
  assert_output --partial "warn: .env not found in .gitignore"
}

@test "does not warn when .gitignore has an exact .env line" {
  write_working_mise_and_ghq
  echo ".env" > "$PROJECT_DIR/.gitignore"

  run bash "$FIXTURE"
  assert_success
  refute_output --partial "warn: .env not found in .gitignore"
}

@test "deploys the file with mode 600 when the target directory exists" {
  write_working_mise_and_ghq
  echo ".env" > "$PROJECT_DIR/.gitignore"

  run bash "$FIXTURE"
  assert_success
  assert_output --partial "done: deployed (mode 600)"
  assert_file_exists "$PROJECT_DIR/.env"
}

# ---------------------------------------------------------------------------
# Rendered template — attachment bytes, several entries, file mode
# ---------------------------------------------------------------------------

@test "rendered script keeps several .env files apart, with and without a final newline" {
  write_working_mise_and_ghq
  local repo_home="$BATS_TEST_DIRNAME/../../home"
  local secrets="$BATS_TEST_TMPDIR/secrets"
  local config="$BATS_TEST_TMPDIR/config.json"
  local rendered="$BATS_TEST_TMPDIR/rendered.sh"
  local other_dir="$GHQ_ROOT_DIR/github.com/user/other-project/app"
  mkdir -p "$secrets/a" "$secrets/b" "$secrets/c" "$other_dir"
  printf 'A=1\nB=2' > "$secrets/a/.env"
  printf 'C=3\n' > "$secrets/b/.env"
  printf 'D=4' > "$secrets/c/.env.local"
  cat > "$config" <<JSON
{ "data": {
  "secret": { "manager": "local", "local_dir": "$secrets" },
  "env": { "deploy": {
    "a": { "repo": "github.com/user/sample-project", "item": "a" },
    "b": { "repo": "github.com/user/other-project", "item": "b", "subpath": "app" },
    "c": { "repo": "github.com/user/sample-project", "item": "c", "filename": ".env.local" }
  } }
} }
JSON
  chezmoi execute-template \
    --file "$repo_home/run_onchange_after_70-deploy-env-files.sh.tmpl" \
    --config "$config" --config-format json \
    --source "$repo_home" --destination "$HOME" > "$rendered"
  printf 'OLD=1\n' > "$PROJECT_DIR/.env"
  chmod 644 "$PROJECT_DIR/.env"

  run --separate-stderr bash "$rendered"
  assert_success
  assert_output --partial "env deploy complete."
  assert_equal "$stderr" ""

  cmp "$secrets/a/.env" "$PROJECT_DIR/.env"
  cmp "$secrets/b/.env" "$other_dir/.env"
  cmp "$secrets/c/.env.local" "$PROJECT_DIR/.env.local"
  local file
  for file in "$PROJECT_DIR/.env" "$other_dir/.env" "$PROJECT_DIR/.env.local"; do
    # GNU stat, or BSD stat on macOS.
    run bash -c 'stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"' _ "$file"
    assert_output "600"
  done
}
