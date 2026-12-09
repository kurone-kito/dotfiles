#!/usr/bin/env bats
#
# Tests for scripts/check-idd-runtime-pins.py (dotfiles issue #688): the
# read-only consistency check between the user-global IDD inventory and the
# chezmoi source. Every case works on a copy of the source in
# BATS_TEST_TMPDIR, so the checkout is never modified. The release and the
# commit are read from the inventory, so a re-import does not edit this file.
# The checker itself is headless and needs no network access or GitHub
# mutation.

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'

  REPO_ROOT="$BATS_TEST_DIRNAME/../.."
  CHECKER="$REPO_ROOT/scripts/check-idd-runtime-pins.py"
  SRC="$BATS_TEST_TMPDIR/src"
  INVENTORY="$REPO_ROOT/.github/idd/user-global-source.json"

  read -r RELEASE COMMIT < <(python3 -I -c \
    'import json, sys; d = json.load(open(sys.argv[1], encoding="utf-8")); print(d["release"], d["upstream"]["commit"])' \
    "$INVENTORY")
  # A release that the inventory never names, used to make a split source.
  OTHER_RELEASE='0.0.1'
  OTHER_COMMIT='0123456789abcdef0123456789abcdef01234567'

  mkdir -p "$SRC/.github/idd" "$SRC/home/.chezmoitemplates" "$SRC/home/dot_local/bin" \
    "$SRC/home/dot_claude" "$SRC/home/dot_codex" "$SRC/home/dot_config/opencode" \
    "$SRC/home/dot_copilot" "$SRC/home/dot_gemini" "$SRC/home/dot_grok" \
    "$SRC/home/dot_agents"
  cp "$REPO_ROOT/.github/idd/config.json" "$INVENTORY" "$SRC/.github/idd/"
  cp "$REPO_ROOT/home/.chezmoitemplates/idd-user-global-entry" "$SRC/home/.chezmoitemplates/"
  cp "$REPO_ROOT/home/dot_local/bin/"executable_idd-* "$SRC/home/dot_local/bin/"
  cp -R "$REPO_ROOT/home/dot_claude/skills" "$SRC/home/dot_claude/"
  cp -R "$REPO_ROOT/home/dot_agents/skills" "$SRC/home/dot_agents/"
  cp "$REPO_ROOT/home/dot_claude/CLAUDE.md.tmpl" "$SRC/home/dot_claude/"
  cp "$REPO_ROOT/home/dot_codex/AGENTS.md.tmpl" "$SRC/home/dot_codex/"
  cp "$REPO_ROOT/home/dot_config/opencode/AGENTS.md.tmpl" "$SRC/home/dot_config/opencode/"
  cp "$REPO_ROOT/home/dot_copilot/copilot-instructions.md.tmpl" "$SRC/home/dot_copilot/"
  cp "$REPO_ROOT/home/dot_gemini/GEMINI.md.tmpl" "$SRC/home/dot_gemini/"
  cp "$REPO_ROOT/home/dot_grok/AGENTS.md.tmpl" "$SRC/home/dot_grok/"
}

# Print a sorted digest listing of every regular file under a directory, so a
# test can prove the tree was not written to. Python hashes the files, because
# sha256sum is not installed on every host.
tree_digest() {
  python3 -I -c '
import hashlib, os, sys
root = sys.argv[1]
lines = []
for d, _, files in os.walk(root):
  for f in files:
    p = os.path.join(d, f)
    with open(p, "rb") as h:
      lines.append("%s  %s" % (hashlib.sha256(h.read()).hexdigest(), os.path.relpath(p, root)))
print("\n".join(sorted(lines)))
' "$1"
}

# In-place sed without -i, because BSD and GNU sed disagree about its suffix.
# Usage: sed_in_place EXPRESSION FILE
sed_in_place() {
  sed "$1" "$2" > "$2.tmp" && mv "$2.tmp" "$2"
}

@test "the current checkout is consistent" {
  run python3 -I "$CHECKER" --source-root "$REPO_ROOT"
  assert_success
  assert_output --partial "idd-runtime-pins: consistent (release $RELEASE, commit $COMMIT"
}

@test "each wrapper variant pinned to another commit is rejected" {
  local wrapper
  for wrapper in executable_idd-activation executable_idd-activation.ps1 \
    executable_idd-effective-config executable_idd-effective-config.ps1; do
    cp "$REPO_ROOT/home/dot_local/bin/$wrapper" "$SRC/home/dot_local/bin/$wrapper"
    sed_in_place "s/$COMMIT/$OTHER_COMMIT/g" "$SRC/home/dot_local/bin/$wrapper"
    run python3 -I "$CHECKER" --source-root "$SRC"
    assert_failure 1
    assert_output --partial "FAIL home/dot_local/bin/$wrapper: pins idd-skill commit $OTHER_COMMIT"
    cp "$REPO_ROOT/home/dot_local/bin/$wrapper" "$SRC/home/dot_local/bin/$wrapper"
  done
}

@test "a launcher that drops its package spec is rejected" {
  sed_in_place 's#^exec npx .*#exec npx --yes idd-activation "$@"#' \
    "$SRC/home/dot_local/bin/executable_idd-activation"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL home/dot_local/bin/executable_idd-activation: npx launch does not pass the exact package spec'
}

@test "a repository helper pin for another commit is rejected even when versions agree" {
  python3 -I - "$SRC/.github/idd/config.json" "$COMMIT" "$OTHER_COMMIT" <<'PY'
import json, sys
path, old, new = sys.argv[1], sys.argv[2], sys.argv[3]
data = json.load(open(path, encoding='utf-8'))
data['helperRuntime']['packageSpec'] = data['helperRuntime']['packageSpec'].replace(old, new)
json.dump(data, open(path, 'w', encoding='utf-8'), indent=2)
PY
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL .github/idd/config.json: helperRuntime.packageSpec does not match the inventory commit'
}

@test "a package spec quoted only in a comment does not satisfy the launch rule" {
  sed_in_place 's#^exec npx .*#exec npx --yes idd-activation "$@"#' \
    "$SRC/home/dot_local/bin/executable_idd-activation"
  printf '# https://codeload.github.com/kurone-kito/idd-skill/tar.gz/%s\n' "$COMMIT" \
    >> "$SRC/home/dot_local/bin/executable_idd-activation"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'npx launch does not pass the exact package spec'
}

@test "a package spec placed in an inline comment does not satisfy the launch rule" {
  sed_in_place "s#^exec npx .*#exec npx --yes idd-activation \"\$@\" \# https://codeload.github.com/kurone-kito/idd-skill/tar.gz/$COMMIT#" \
    "$SRC/home/dot_local/bin/executable_idd-activation"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL home/dot_local/bin/executable_idd-activation: npx launch does not pass the exact package spec'
}

@test "a launcher that runs another package with the spec only in a comment is rejected" {
  sed_in_place "s#^exec npx .*#exec npx --yes other-package \"\$@\" \# $COMMIT#" \
    "$SRC/home/dot_local/bin/executable_idd-activation"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL home/dot_local/bin/executable_idd-activation: npx launch does not pass the exact package spec'
}

@test "a missing expected wrapper is diagnosed" {
  rm "$SRC/home/dot_local/bin/executable_idd-effective-config.cmd"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL home/dot_local/bin/executable_idd-effective-config.cmd: expected wrapper is missing'
}

@test "an unlisted wrapper is rejected" {
  printf 'echo extra\n' > "$SRC/home/dot_local/bin/executable_idd-extra"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL home/dot_local/bin/executable_idd-extra: unlisted wrapper'
}

@test "an inventory that names another upstream repository is rejected" {
  python3 -I - "$SRC/.github/idd/user-global-source.json" <<'PY'
import json, sys
path = sys.argv[1]
data = json.load(open(path, encoding='utf-8'))
data['upstream']['repository'] = 'example/other-distribution'
json.dump(data, open(path, 'w', encoding='utf-8'), indent=2)
PY
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL .github/idd/user-global-source.json: upstream.repository must be kurone-kito/idd-skill'
}

@test "an inventory whose tag does not match its release is rejected" {
  python3 -I - "$SRC/.github/idd/user-global-source.json" <<'PY'
import json, sys
path = sys.argv[1]
data = json.load(open(path, encoding='utf-8'))
data['upstream']['tag'] = 'v0.0.1'
json.dump(data, open(path, 'w', encoding='utf-8'), indent=2)
PY
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL .github/idd/user-global-source.json: upstream.tag must be v'
}

@test "help exits successfully" {
  run python3 -I "$CHECKER" --help
  assert_success
  assert_output --partial 'usage:'
}

@test "the short -p and the --package= forms of the exact spec are accepted" {
  sed_in_place "s#--package \"https://#-p \"https://#" "$SRC/home/dot_local/bin/executable_idd-activation"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_success
  sed_in_place "s#-p \"https://#--package=\"https://#" "$SRC/home/dot_local/bin/executable_idd-activation"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_success
}

@test "an npx launch after a shell separator is checked as well" {
  printf 'if true; then npx --yes other-package; fi\n' >> "$SRC/home/dot_local/bin/executable_idd-activation"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL home/dot_local/bin/executable_idd-activation: npx launch does not pass the exact package spec'
}

@test "each npx launch on a line must carry the spec, not only a later one" {
  sed_in_place "s#^exec npx .*#exec npx --yes other-package \"\$@\"; npx --yes --package \"https://codeload.github.com/kurone-kito/idd-skill/tar.gz/$COMMIT\" idd-activation \"\$@\"#" \
    "$SRC/home/dot_local/bin/executable_idd-activation"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL home/dot_local/bin/executable_idd-activation: npx launch does not pass the exact package spec'
}

@test "a repository config that is not a JSON object is rejected" {
  printf '[]\n' > "$SRC/.github/idd/config.json"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL .github/idd/config.json: config must be a JSON object'
}

@test "a repository iddVersion naming another release is rejected" {
  sed_in_place "s/\"iddVersion\": \"$RELEASE\"/\"iddVersion\": \"$OTHER_RELEASE\"/" "$SRC/.github/idd/config.json"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL .github/idd/config.json: iddVersion is'
}

@test "a malformed inventory fails closed" {
  printf '{ "schemaVersion": 1,\n' > "$SRC/.github/idd/user-global-source.json"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  assert_output --partial 'FAIL .github/idd/user-global-source.json: malformed JSON'
}

@test "a source root that is not a directory is a usage error" {
  run python3 -I "$CHECKER" --source-root "$BATS_TEST_TMPDIR/absent"
  assert_failure 2
  assert_output --partial 'source root is not a directory'
}

@test "the checker writes nothing to valid or invalid source trees" {
  local before after
  before="$(tree_digest "$SRC")"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_success
  after="$(tree_digest "$SRC")"
  assert_equal "$after" "$before"

  printf '\nlocal edit\n' >> "$SRC/home/.chezmoitemplates/idd-user-global-entry"
  before="$(tree_digest "$SRC")"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure 1
  after="$(tree_digest "$SRC")"
  assert_equal "$after" "$before"
}

@test "the checker never consults the operator's installed home" {
  local bogus_home="$BATS_TEST_TMPDIR/bogus-home"
  mkdir -p "$bogus_home/.local/share/idd-skill" "$bogus_home/.claude/skills"
  printf '9.9.9\n' > "$bogus_home/.local/share/idd-skill/current"
  run env HOME="$bogus_home" XDG_DATA_HOME="$bogus_home/.local/share" \
    python3 -I "$CHECKER" --source-root "$REPO_ROOT"
  assert_success
  assert_output --partial 'consistent'
}

@test "an entry-text template whose digest differs from the inventory is rejected" {
  printf '\nlocal edit\n' >> "$SRC/home/.chezmoitemplates/idd-user-global-entry"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure
  assert_output --partial 'FAIL home/.chezmoitemplates/idd-user-global-entry: digest differs from upstream.entryTextSha256'
}

@test "an inventory without upstream.entryTextSha256 is rejected" {
  python3 -I - "$SRC/.github/idd/user-global-source.json" <<'PY'
import json, sys
path = sys.argv[1]
data = json.load(open(path, encoding='utf-8'))
del data['upstream']['entryTextSha256']
json.dump(data, open(path, 'w', encoding='utf-8'), indent=2)
PY
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure
  assert_output --partial 'FAIL .github/idd/user-global-source.json: upstream.entryTextSha256 must be a SHA-256 hex digest'
}

@test "a harness template that drops the shared entry text is rejected" {
  sed_in_place 's#{{ template "idd-user-global-entry" . }}#plain text#' "$SRC/home/dot_gemini/GEMINI.md.tmpl"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure
  assert_output --partial 'FAIL home/dot_gemini/GEMINI.md.tmpl: does not include the shared entry text'
}

@test "a Claude entry that drops the installer import of the current link is rejected" {
  sed_in_place 's#\.local/share/idd-skill/current/user-global/entry\.md#.local/share/idd-skill/0.18.0/user-global/entry.md#' "$SRC/home/dot_claude/CLAUDE.md.tmpl"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure
  assert_output --partial 'FAIL home/dot_claude/CLAUDE.md.tmpl: does not import .local/share/idd-skill/current/user-global/entry.md'
}

# The removed path is assembled at runtime so this file does not repeat it.
@test "a template that includes a path under the removed payload is rejected" {
  removed="dot_local/share"'/idd-skill/'
  printf '%s\n' "{{ include \"${removed}0.18.0/user-global/entry.md\" }}" > "$SRC/home/dot_copilot/extra.tmpl"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure
  assert_output --partial "FAIL home/dot_copilot/extra.tmpl: includes a path under the removed payload ${removed}"
}

@test "an extensionless shared template that includes the removed payload is rejected" {
  removed="dot_local/share"'/idd-skill/'
  printf '%s\n' "{{ include \"${removed}0.18.0/user-global/entry.md\" }}" > "$SRC/home/.chezmoitemplates/extra-include"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure
  assert_output --partial "FAIL home/.chezmoitemplates/extra-include: includes a path under the removed payload ${removed}"
}

@test "a symbolic link in place of the shared entry text is rejected" {
  rm "$SRC/home/.chezmoitemplates/idd-user-global-entry"
  ln -s "$REPO_ROOT/home/dot_codex/AGENTS.md.tmpl" "$SRC/home/.chezmoitemplates/idd-user-global-entry"
  run python3 -I "$CHECKER" --source-root "$SRC"
  assert_failure
  assert_output --partial 'FAIL home/.chezmoitemplates/idd-user-global-entry: symbolic link is not allowed in the source tree'
}
