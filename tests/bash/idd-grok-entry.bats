#!/usr/bin/env bats
# Regression coverage for the Grok Build global entry template (dotfiles #753).
# Grok Build reads ~/.grok/AGENTS.md, which the chezmoi source renders from
# home/dot_grok/AGENTS.md.tmpl. That template carries the same managed block as
# the Codex entry. The checks are text-only: no chezmoi command runs, so no
# Bitwarden prompt can appear. The release comes from the payload pointer, so a
# bumped payload fails here until the Grok template names the new release.

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'

  REPO_ROOT="$BATS_TEST_DIRNAME/../.."
  GROK_TEMPLATE="$REPO_ROOT/home/dot_grok/AGENTS.md.tmpl"
  CODEX_TEMPLATE="$REPO_ROOT/home/dot_codex/AGENTS.md.tmpl"
}

@test "the Grok entry template carries the begin and end markers once each" {
  [ -f "$GROK_TEMPLATE" ]
  run grep -c '^<!-- idd-skill:user-global:begin -->$' "$GROK_TEMPLATE"
  assert_output '1'
  run grep -c '<!-- idd-skill:user-global:end -->$' "$GROK_TEMPLATE"
  assert_output '1'
}

@test "the Grok managed block matches the Codex managed block in structure" {
  local grok_block codex_block
  grok_block=$(sed -n '/idd-skill:user-global:begin/,/idd-skill:user-global:end/p' "$GROK_TEMPLATE")
  codex_block=$(sed -n '/idd-skill:user-global:begin/,/idd-skill:user-global:end/p' "$CODEX_TEMPLATE")
  [ -n "$grok_block" ] || fail "no managed block in the Grok template"
  assert_equal "$grok_block" "$codex_block"
}

@test "the Grok entry includes the vendored entry path of the payload release" {
  local version
  version=$(cat "$REPO_ROOT/home/dot_local/share/idd-skill/symlink_current")
  run grep -F "{{ include \"dot_local/share/idd-skill/$version/user-global/entry.md\" }}" "$GROK_TEMPLATE"
  assert_success
}

@test "the Grok entry template names no other payload release and no 0.17.0 path" {
  local version
  [ -f "$GROK_TEMPLATE" ] || fail "no Grok entry template"
  version=$(cat "$REPO_ROOT/home/dot_local/share/idd-skill/symlink_current")
  run grep -F '0.17.0' "$GROK_TEMPLATE"
  assert_failure
  run bash -c 'grep -oE "idd-skill/[0-9]+\.[0-9]+\.[0-9]+" "$1" | sort -u' _ "$GROK_TEMPLATE"
  assert_success
  assert_output "idd-skill/$version"
}
