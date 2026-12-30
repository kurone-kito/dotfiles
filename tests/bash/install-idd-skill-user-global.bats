#!/usr/bin/env bats
#
# Tests for scripts/install-idd-skill-user-global.mjs and its two chezmoi
# wrappers (#784, #787). Every case runs in a HOME below BATS_TEST_TMPDIR, so
# the operator's home is never read or written.
#
# Most cases install from a small fake upstream repository whose installer only
# records that it ran. They check what this repository decides: which paths move
# aside, and that a failure puts them back. One case installs the real pinned
# release, so it needs network access and a supported Node.js.

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'
  load 'helpers/bats-file/load'

  REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
  INSTALL="$REPO_ROOT/scripts/install-idd-skill-user-global.mjs"
  PIN="$REPO_ROOT/.github/idd/user-global-source.json"

  export HOME="$BATS_TEST_TMPDIR/home"
  unset XDG_DATA_HOME XDG_CONFIG_HOME CODEX_HOME
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_PREFIX
  unset GIT_OBJECT_DIRECTORY GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_NAMESPACE
  DATA_ROOT="$HOME/.local/share/idd-skill"
  ASIDE="$HOME/.local/state/dotfiles/idd-skill-aside"
  mkdir -p "$HOME"
}

# Create the fake upstream repository and the pin that names it.
make_upstream() {
  UPSTREAM="$BATS_TEST_TMPDIR/upstream"
  FAKE_PIN="$BATS_TEST_TMPDIR/pin.json"
  mkdir -p "$UPSTREAM/scripts"
  echo '{ "version": "9.9.9", "type": "module" }' > "$UPSTREAM/package.json"
  cat > "$UPSTREAM/scripts/idd-onboard.mjs" <<'JS'
import { appendFileSync, mkdirSync } from 'node:fs';
const args = process.argv.slice(2);
appendFileSync(`${process.env.HOME}/calls`, `${args.join(' ')}\n`);
const root = `${process.env.HOME}/.local/share/idd-skill`;
if (args.includes('--install-user-global') && process.env.FAKE_REFUSE) {
  console.error('idd-onboard: refuse: fake refusal');
  process.exit(1);
}
if (args.includes('prepare') && process.env.FAKE_PREPARE_FAILS) process.exit(1);
if (args.includes('prepare') && process.env.FAKE_PREPARE_SLOW) {
  await new Promise((done) => setTimeout(done, 2000));
  appendFileSync(`${process.env.HOME}/calls`, 'finished\n');
}
if (args.includes('--install-user-global')) mkdirSync(`${root}/9.9.9`, { recursive: true });
if (args.includes('inspect')) {
  const verdict = process.env.FAKE_VERDICT ?? 'coherent-candidate';
  console.log(JSON.stringify({ verdict, recovery: 'none' }));
}
JS
  git -C "$UPSTREAM" init -q
  git -C "$UPSTREAM" add -A
  git -C "$UPSTREAM" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -qm fake
  git -C "$UPSTREAM" -c user.name=t -c user.email=t@example.com -c tag.gpgsign=false tag -a v9.9.9 -m fake
  write_pin "$(git -C "$UPSTREAM" rev-parse v9.9.9)" "$(git -C "$UPSTREAM" rev-parse HEAD)"
}

# $1: tag object, $2: commit
write_pin() {
  printf '{ "release": "9.9.9", "upstream": { "tag": "v9.9.9", "tagObject": "%s", "commit": "%s" } }\n' \
    "$1" "$2" > "$FAKE_PIN"
}

run_install() {
  run --separate-stderr node "$INSTALL" --source "file://$UPSTREAM" --pin "$FAKE_PIN" "$@"
}

# Put a file with content "$2" at "$1", creating its directories.
put() {
  mkdir -p "$(dirname "$1")"
  printf '%s\n' "$2" > "$1"
}

# Write a receipt that owns the current link and each file given.
write_receipt() {
  python3 -I - "$DATA_ROOT" "$@" <<'PY'
import hashlib, json, os, sys
root, files = sys.argv[1], sys.argv[2:]
os.makedirs(root, exist_ok=True)
entries = [{"kind": "link", "path": f"{root}/current", "target": f"{root}/1.0.0"}]
for path in files:
  with open(path, "rb") as handle:
    digest = hashlib.sha256(handle.read()).hexdigest()
  entries.append({"kind": "file", "path": path, "sha256": digest})
with open(f"{root}/receipt.json", "w", encoding="utf-8") as handle:
  json.dump({"version": 1, "entries": entries}, handle)
PY
}

# The one timestamped directory of this run's moved paths.
aside_dir() {
  local dirs=("$ASIDE"/*)
  [ "${#dirs[@]}" -eq 1 ] || return 1
  printf '%s\n' "${dirs[0]}"
}

@test "an empty home installs, prepares and inspects without moving anything" {
  make_upstream
  run_install
  assert_success
  assert_output --partial 'installed 9.9.9'
  [ ! -e "$ASIDE" ]
  [ -d "$HOME/.claude" ] && [ -d "$HOME/.agents" ] && [ -d "$HOME/.local/share" ]
  run cat "$HOME/calls"
  assert_line --index 0 --regexp '^--session-id dotfiles-chezmoi-[0-9a-f]{8} --distribution prepare --source .+ --allow-root .+$'
  assert_line --index 1 '--install-user-global --harness claude,codex'
  assert_line --index 2 --regexp ' --distribution inspect$'
  refute_output --partial 'bind'
}

@test "copies without a receipt move aside with their bytes" {
  make_upstream
  put "$DATA_ROOT/0.18.0/payload" payload
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" edited
  put "$HOME/.agents/skills/idd-spec-audit/references/report-template.md" reference
  put "$HOME/.claude/skills/other/SKILL.md" other
  run_install
  assert_success
  local aside
  aside="$(aside_dir)"
  [ "$(cat "$aside/.local/share/idd-skill/0.18.0/payload")" = payload ]
  [ "$(cat "$aside/.claude/skills/issue-authoring/SKILL.md")" = edited ]
  [ "$(cat "$aside/.agents/skills/idd-spec-audit/references/report-template.md")" = reference ]
  [ "$(cat "$HOME/.claude/skills/other/SKILL.md")" = other ]
  [ ! -e "$HOME/.claude/skills/issue-authoring" ]
}

@test "what the receipt owns stays in place" {
  make_upstream
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" owned
  write_receipt "$HOME/.claude/skills/issue-authoring/SKILL.md"
  run_install
  assert_success
  [ ! -e "$ASIDE" ]
  [ "$(cat "$HOME/.claude/skills/issue-authoring/SKILL.md")" = owned ]
}

@test "a skill directory with an edited or an unlisted file moves aside, and the data root stays" {
  make_upstream
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" owned
  put "$HOME/.agents/skills/issue-authoring/SKILL.md" owned
  write_receipt "$HOME/.claude/skills/issue-authoring/SKILL.md" "$HOME/.agents/skills/issue-authoring/SKILL.md"
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" edited
  put "$HOME/.agents/skills/issue-authoring/references/contract.md" unlisted
  run_install
  assert_success
  [ -e "$DATA_ROOT/receipt.json" ]
  local aside
  aside="$(aside_dir)"
  [ "$(cat "$aside/.claude/skills/issue-authoring/SKILL.md")" = edited ]
  [ "$(cat "$aside/.agents/skills/issue-authoring/references/contract.md")" = unlisted ]
}

@test "a receipt that records a chezmoi-rendered entry file moves aside with the data root" {
  make_upstream
  put "$HOME/.codex/AGENTS.md" rendered
  write_receipt "$HOME/.codex/AGENTS.md"
  run_install
  assert_success
  [ -e "$(aside_dir)/.local/share/idd-skill/receipt.json" ]
  [ "$(cat "$HOME/.codex/AGENTS.md")" = rendered ]
}

@test "a malformed receipt moves aside with the data root" {
  make_upstream
  put "$DATA_ROOT/receipt.json" '{ not json'
  run_install
  assert_success
  [ -e "$(aside_dir)/.local/share/idd-skill/receipt.json" ]
}

@test "nothing moves while another session holds the lock of the payload" {
  make_upstream
  put "$DATA_ROOT/0.18.0/payload" payload
  mkdir "$HOME/.local/share/.idd-user-global-0123.lock"
  run_install
  assert_failure 1
  assert_stderr --partial '.idd-user-global-0123.lock exists'
  [ ! -e "$ASIDE" ]
  [ ! -e "$HOME/calls" ]
}

@test "a refused owned payload stays in place, and --fresh moves all of it aside" {
  make_upstream
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" owned
  write_receipt "$HOME/.claude/skills/issue-authoring/SKILL.md"
  FAKE_REFUSE=1 run_install
  assert_failure 1
  assert_stderr --partial 'fake refusal'
  assert_stderr --partial 'start over with'
  [ ! -e "$ASIDE" ]
  [ -e "$DATA_ROOT/receipt.json" ]

  FAKE_REFUSE=1 run_install --fresh
  assert_failure 1
  refute_stderr --partial 'start over with'
  [ -e "$DATA_ROOT/receipt.json" ]
  [ "$(cat "$HOME/.claude/skills/issue-authoring/SKILL.md")" = owned ]

  rm -r "$ASIDE"
  run_install --fresh
  assert_success
  local aside
  aside="$(aside_dir)"
  [ -e "$aside/.local/share/idd-skill/receipt.json" ]
  [ "$(cat "$aside/.claude/skills/issue-authoring/SKILL.md")" = owned ]
}

# Run moveDirectory with a rename that fails. $1: error code, $2: from, $3: to
# The first argument stands in for the script path, so that main() does not run.
move_failing_with() {
  run node --input-type=module -e '
    import { pathToFileURL } from "node:url";
    const [, script, code, from, to] = process.argv.slice(1);
    const { moveDirectory } = await import(pathToFileURL(script));
    moveDirectory(from, to, () => { throw Object.assign(new Error(code), { code }); });
  ' "$REPO_ROOT/scripts" "$INSTALL" "$@"
}

@test "a move to another filesystem copies, keeps links as they are, and removes the original last" {
  local from="$BATS_TEST_TMPDIR/from" to="$BATS_TEST_TMPDIR/to"
  put "$from/1.0.0/payload" payload
  ln -s 1.0.0 "$from/current"
  move_failing_with EXDEV "$from" "$to"
  assert_success
  assert_output ''
  [ -z "$(ls -d "$from"*)" ]
  [ "$(cat "$to/1.0.0/payload")" = payload ]
  [ "$(readlink "$to/current")" = 1.0.0 ]

  # Any other error leaves both sides alone.
  move_failing_with EACCES "$to" "$from"
  assert_failure
  assert_output --partial EACCES
  [ ! -e "$from" ]
  [ "$(cat "$to/1.0.0/payload")" = payload ]
}

@test "a git profile that rewrites the owner URL does not change the clone" {
  make_upstream
  git config --file "$HOME/.gitconfig" "url.file://$BATS_TEST_TMPDIR/absent/.insteadOf" "file://$BATS_TEST_TMPDIR/"
  run git ls-remote "file://$UPSTREAM"
  assert_failure
  run_install
  assert_success
}

@test "a refused install puts the moved paths back and fails" {
  make_upstream
  put "$DATA_ROOT/0.18.0/payload" payload
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" copy
  FAKE_REFUSE=1 run_install
  assert_failure 1
  assert_stderr --partial 'fake refusal'
  [ "$(cat "$DATA_ROOT/0.18.0/payload")" = payload ]
  [ "$(cat "$HOME/.claude/skills/issue-authoring/SKILL.md")" = copy ]
}

@test "a failed prepare puts the old payload back before the installer runs" {
  make_upstream
  put "$DATA_ROOT/0.18.0/payload" payload
  FAKE_PREPARE_FAILS=1 run_install
  assert_failure 1
  assert_stderr --partial 'idd-skill prepare failed'
  [ "$(ls "$DATA_ROOT")" = 0.18.0 ]
  run cat "$HOME/calls"
  refute_output --partial '--install-user-global'
}

@test "a signal lets prepare finish, puts the old payload back and deletes the clone" {
  make_upstream
  put "$DATA_ROOT/0.18.0/payload" payload
  mkdir "$BATS_TEST_TMPDIR/tmp"
  # Job control gives the script a process group of its own.
  set -m
  TMPDIR="$BATS_TEST_TMPDIR/tmp" FAKE_PREPARE_SLOW=1 \
    node "$INSTALL" --source "file://$UPSTREAM" --pin "$FAKE_PIN" 2> "$BATS_TEST_TMPDIR/stderr" 3>&- &
  local pid=$! tries=0 status=0
  set +m
  until [ -e "$HOME/calls" ] || [ "$tries" -ge 100 ]; do
    sleep 0.1
    tries=$((tries + 1))
  done
  [ ! -e "$DATA_ROOT" ]
  # To the whole group, as Ctrl+C does.
  kill -TERM -- "-$pid"
  wait "$pid" || status=$?
  [ "$status" -eq 1 ]
  assert_file_contains "$BATS_TEST_TMPDIR/stderr" 'prepare was interrupted (SIGTERM)'
  run cat "$HOME/calls"
  assert_line --index 1 finished
  refute_output --partial '--install-user-global'
  [ "$(cat "$DATA_ROOT/0.18.0/payload")" = payload ]
  [ -z "$(ls -A "$BATS_TEST_TMPDIR/tmp")" ]
}

@test "a host that denies directory links is refused before the clone" {
  make_upstream
  put "$DATA_ROOT/0.18.0/payload" payload
  cat > "$BATS_TEST_TMPDIR/no-links.mjs" <<'JS'
import fs from 'node:fs';
import { syncBuiltinESMExports } from 'node:module';
fs.symlinkSync = () => {
  throw Object.assign(new Error('not permitted'), { code: 'EPERM', syscall: 'symlink' });
};
syncBuiltinESMExports();
JS
  run --separate-stderr node --import "file://$BATS_TEST_TMPDIR/no-links.mjs" "$INSTALL" \
    --source "file://$BATS_TEST_TMPDIR/absent" --pin "$FAKE_PIN"
  assert_failure 1
  assert_stderr --partial 'Developer Mode'
  [ ! -e "$ASIDE" ]
}

@test "a clone that cannot be deleted does not change the result" {
  make_upstream
  cat > "$BATS_TEST_TMPDIR/busy.mjs" <<'JS'
import fs from 'node:fs';
import { syncBuiltinESMExports } from 'node:module';
fs.rmSync = (path) => {
  throw Object.assign(new Error(`busy ${path}`), { code: 'EBUSY', syscall: 'rm' });
};
syncBuiltinESMExports();
JS
  run --separate-stderr node --import "file://$BATS_TEST_TMPDIR/busy.mjs" "$INSTALL" \
    --source "file://$UPSTREAM" --pin "$FAKE_PIN"
  assert_success
  assert_output --partial 'installed 9.9.9'
  assert_stderr --partial 'by hand (busy '
}

@test "a home directory that is a link is refused before the clone" {
  make_upstream
  ln -s "$HOME" "$BATS_TEST_TMPDIR/linked-home"
  HOME="$BATS_TEST_TMPDIR/linked-home" run_install
  assert_failure 1
  assert_stderr --partial 'linked-home is a link'
  [ ! -e "$HOME/calls" ]
}

@test "a parent directory that cannot be created puts the old payload back" {
  make_upstream
  put "$DATA_ROOT/0.18.0/payload" payload
  cat > "$BATS_TEST_TMPDIR/full-disk.mjs" <<'JS'
import fs from 'node:fs';
import { syncBuiltinESMExports } from 'node:module';
const { mkdirSync } = fs;
fs.mkdirSync = (path, options) => {
  if (!path.endsWith('.agents')) return mkdirSync(path, options);
  throw Object.assign(new Error('no space left'), { code: 'ENOSPC', syscall: 'mkdir' });
};
syncBuiltinESMExports();
JS
  run --separate-stderr node --import "file://$BATS_TEST_TMPDIR/full-disk.mjs" "$INSTALL" \
    --source "file://$UPSTREAM" --pin "$FAKE_PIN"
  assert_failure 1
  assert_stderr --partial 'idd-skill: moved back'
  assert_stderr --partial 'idd-skill: no space left'
  [ "$(cat "$DATA_ROOT/0.18.0/payload")" = payload ]
  [ ! -e "$HOME/calls" ]
}

@test "the repository of a calling Git hook does not take part" {
  make_upstream
  git init -q "$BATS_TEST_TMPDIR/caller"
  GIT_DIR="$BATS_TEST_TMPDIR/caller/.git" GIT_WORK_TREE="$BATS_TEST_TMPDIR/caller" run_install
  assert_success
}

@test "a failure after the install puts the old payload back and keeps the new one apart" {
  make_upstream
  put "$DATA_ROOT/0.18.0/payload" payload
  FAKE_VERDICT=migration-required run_install
  assert_failure 1
  [ "$(ls "$DATA_ROOT")" = 0.18.0 ]
  [ -d "$(echo "$ASIDE"/*-failed)/.local/share/idd-skill/9.9.9" ]
}

@test "a CODEX_HOME does not reach the installer" {
  make_upstream
  sed_script='s/^const args = .*/&\nif (process.env.CODEX_HOME !== undefined) process.exit(3);/'
  sed "$sed_script" "$UPSTREAM/scripts/idd-onboard.mjs" > "$BATS_TEST_TMPDIR/checked.mjs"
  mv "$BATS_TEST_TMPDIR/checked.mjs" "$UPSTREAM/scripts/idd-onboard.mjs"
  git -C "$UPSTREAM" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -qam checked
  git -C "$UPSTREAM" -c user.name=t -c user.email=t@example.com -c tag.gpgsign=false tag -f -a v9.9.9 -m fake
  write_pin "$(git -C "$UPSTREAM" rev-parse v9.9.9)" "$(git -C "$UPSTREAM" rev-parse HEAD)"
  CODEX_HOME="$BATS_TEST_TMPDIR/codex" run_install
  assert_success
}

@test "an install that no session can bind to fails" {
  make_upstream
  FAKE_VERDICT=migration-required run_install
  assert_failure 1
  assert_stderr --partial 'verdict migration-required'
}

@test "a tag object, a commit or a version that differs from the pin fails before anything moves" {
  make_upstream
  local other=0123456789abcdef0123456789abcdef01234567 tag commit
  tag="$(git -C "$UPSTREAM" rev-parse v9.9.9)"
  commit="$(git -C "$UPSTREAM" rev-parse HEAD)"
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" copy

  write_pin "$other" "$commit"
  run_install
  assert_failure 1
  assert_stderr --partial 'the tag object is'

  write_pin "$tag" "$other"
  run_install
  assert_failure 1
  assert_stderr --partial 'the tag commit is'

  write_pin "$tag" "$commit"
  sed 's/"release": "9.9.9"/"release": "9.9.8"/' "$FAKE_PIN" > "$FAKE_PIN.tmp" && mv "$FAKE_PIN.tmp" "$FAKE_PIN"
  run_install
  assert_failure 1
  assert_stderr --partial 'the package version is'

  [ ! -e "$ASIDE" ]
  [ ! -e "$HOME/calls" ]
}

@test "an unreachable source fails before anything moves" {
  make_upstream
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" copy
  run --separate-stderr node "$INSTALL" --source "file://$BATS_TEST_TMPDIR/absent" --pin "$FAKE_PIN"
  assert_failure 1
  assert_stderr --partial 'git clone failed'
  [ "$(cat "$HOME/.claude/skills/issue-authoring/SKILL.md")" = copy ]
}

@test "a link at the data root, a skill directory or a parent of one is refused" {
  make_upstream
  local target="$BATS_TEST_TMPDIR/target" link
  for link in .local/share/idd-skill .claude/skills/issue-authoring .agents; do
    rm -rf "$HOME"
    mkdir -p "$target" "$(dirname "$HOME/$link")"
    ln -s "$target" "$HOME/$link"
    run_install
    assert_failure 1
    assert_stderr --partial "$HOME/$link is a link"
    [ -L "$HOME/$link" ]
  done
}

@test "a relative HOME, a root HOME and another XDG_DATA_HOME are refused" {
  make_upstream
  HOME=relative run_install
  assert_failure 1
  assert_stderr --partial 'HOME is not a usable directory'
  HOME=/ run_install
  assert_failure 1
  assert_stderr --partial 'HOME is not a usable directory'
  XDG_DATA_HOME="$BATS_TEST_TMPDIR/data" run_install
  assert_failure 1
  assert_stderr --partial 'supports only'
  XDG_DATA_HOME="$HOME/.local/share" run_install
  assert_success
}

@test "a dry run lists the moves and changes nothing" {
  make_upstream
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" copy
  run_install --dry-run
  assert_success
  assert_line "would move aside $HOME/.claude/skills/issue-authoring"
  assert_line --partial 'would install idd-skill 9.9.9'
  [ ! -e "$ASIDE" ]
  [ ! -e "$HOME/calls" ]
}

@test "the script also runs through a link to its checkout" {
  ln -s "$REPO_ROOT" "$BATS_TEST_TMPDIR/linked"
  run node "$BATS_TEST_TMPDIR/linked/scripts/install-idd-skill-user-global.mjs" --dry-run
  assert_success
  assert_output --partial "would install idd-skill $(jq -r .release "$PIN")"
}

@test "the Node.js floor follows the shared witness file" {
  run node --input-type=module -e '
    import { readFileSync } from "node:fs";
    import { pathToFileURL } from "node:url";
    const { meetsNodeFloor } = await import(pathToFileURL(process.argv[2]));
    let checked = 0;
    for (const line of readFileSync(process.argv[3], "utf8").split("\n")) {
      const [kind, version] = line.split("\t");
      if (kind !== "accept" && kind !== "reject") continue;
      checked += 1;
      if (meetsNodeFloor(version) !== (kind === "accept")) console.log(`${kind} ${version}`);
    }
    console.log(`checked ${checked}`);
  ' "$REPO_ROOT/scripts" "$INSTALL" "$REPO_ROOT/tests/bash/fixtures/idd-node-floor.tsv"
  assert_success
  assert_output 'checked 15'
}

@test "the pinned release installs over the copies chezmoi used to deploy" {
  local entry="$REPO_ROOT/home/.chezmoitemplates/idd-user-global-entry"
  mkdir -p "$HOME/.claude" "$HOME/.codex"
  # The managed blocks as the two templates render them, with own text below.
  printf '%s\n' '<!-- idd-skill:user-global:begin -->' \
    "@$HOME/.local/share/idd-skill/current/user-global/entry.md" \
    '<!-- idd-skill:user-global:end -->' '' 'own text' > "$HOME/.claude/CLAUDE.md"
  { echo '<!-- idd-skill:user-global:begin -->'; cat "$entry"
    printf '%s\n' '<!-- idd-skill:user-global:end -->' '' 'own text'; } > "$HOME/.codex/AGENTS.md"
  cp -R "$HOME/.claude/CLAUDE.md" "$HOME/.codex/AGENTS.md" "$BATS_TEST_TMPDIR/"
  put "$DATA_ROOT/0.18.0/user-global/entry.md" copy
  ln -s "$DATA_ROOT/0.18.0" "$DATA_ROOT/current"
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" copy

  run --separate-stderr node "$INSTALL"
  assert_success
  [ "$(readlink "$DATA_ROOT/current")" = "$DATA_ROOT/$(jq -r .release "$PIN")" ]
  cmp "$HOME/.claude/CLAUDE.md" "$BATS_TEST_TMPDIR/CLAUDE.md"
  cmp "$HOME/.codex/AGENTS.md" "$BATS_TEST_TMPDIR/AGENTS.md"
  run jq -r '.entries[].path' "$DATA_ROOT/receipt.json"
  assert_line "$HOME/.claude/skills/issue-authoring/SKILL.md"
  refute_line "$HOME/.claude/CLAUDE.md"
  refute_line "$HOME/.codex/AGENTS.md"

  # A second run is a no-op for the installed state.
  cp "$DATA_ROOT/receipt.json" "$BATS_TEST_TMPDIR/receipt.json"
  run --separate-stderr node "$INSTALL"
  assert_success
  refute_output --partial 'moved aside'
  cmp "$DATA_ROOT/receipt.json" "$BATS_TEST_TMPDIR/receipt.json"

  # A prepared set of the pinned release that lost its manifest is repaired.
  local manifest
  manifest="$DATA_ROOT/prepared/$(jq -r .upstream.commit "$PIN")/manifest.json"
  rm "$manifest"
  run --separate-stderr node "$INSTALL"
  assert_success
  refute_output --partial 'moved aside'
  [ -e "$manifest" ]
}

# Render a wrapper with an empty config, from a source path with a quote, a
# space and a non-ASCII character in it.
render_wrapper() {
  local source="$BATS_TEST_TMPDIR/it's あ here"
  mkdir -p "$source/home" "$source/.github/idd"
  cp "$PIN" "$source/.github/idd/"
  echo '{ "data": {} }' > "$BATS_TEST_TMPDIR/config.json"
  chezmoi execute-template --file "$REPO_ROOT/home/run_onchange_after_zz-install-idd-skill.$1.tmpl" \
    --config "$BATS_TEST_TMPDIR/config.json" --config-format json \
    --source "$source/home" --destination "$HOME"
}

@test "the POSIX wrapper names the pin and runs the script with the Node.js on PATH" {
  render_wrapper sh > "$BATS_TEST_TMPDIR/wrapper.sh"
  run grep '^# idd-skill pin: ' "$BATS_TEST_TMPDIR/wrapper.sh"
  assert_output "# idd-skill pin: $(jq -r '.upstream | "\(.tag) \(.tagObject) \(.commit)"' "$PIN")"

  local bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
  printf '#!/bin/sh\nprintf "%%s\\n" "$@"\nexit 7\n' > "$bin/node"
  # A mise that manages no Node.js, so the one on PATH answers on every host.
  printf '#!/bin/sh\nexit 1\n' > "$bin/mise"
  chmod +x "$bin/node" "$bin/mise"
  run env PATH="$bin:/usr/bin:/bin" CHEZMOI_SOURCE_DIR="$BATS_TEST_TMPDIR/it's あ here/home" \
    bash "$BATS_TEST_TMPDIR/wrapper.sh"
  assert_failure 7
  assert_output "$BATS_TEST_TMPDIR/it's あ here/home/../scripts/install-idd-skill-user-global.mjs"
}

@test "the POSIX wrapper takes the supported Node.js when mise has another one" {
  render_wrapper sh > "$BATS_TEST_TMPDIR/wrapper.sh"
  local bin="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$bin"
  printf '#!/bin/sh\nexit 1\n' > "$BATS_TEST_TMPDIR/old-node"
  printf '#!/bin/sh\necho "%s"\n' "$BATS_TEST_TMPDIR/old-node" > "$bin/mise"
  printf '#!/bin/sh\necho "supported $#"\n' > "$bin/node"
  chmod +x "$bin/node" "$bin/mise" "$BATS_TEST_TMPDIR/old-node"
  run env PATH="$bin:/usr/bin:/bin" CHEZMOI_SOURCE_DIR=/source/home bash "$BATS_TEST_TMPDIR/wrapper.sh"
  assert_success
  assert_output 'supported 1'
}

@test "the POSIX wrapper skips the payload when neither Node.js nor mise exists" {
  render_wrapper sh > "$BATS_TEST_TMPDIR/wrapper.sh"
  assert_file_contains "$BATS_TEST_TMPDIR/wrapper.sh" '^# Node.js source: found '
  mkdir "$BATS_TEST_TMPDIR/empty"
  run env PATH="$BATS_TEST_TMPDIR/empty" "$(command -v bash)" "$BATS_TEST_TMPDIR/wrapper.sh"
  assert_success
  assert_output --partial 'skipping the user-global payload'
}

@test "the PowerShell wrapper names the same pin and script, and stays ASCII" {
  render_wrapper ps1 > "$BATS_TEST_TMPDIR/wrapper.ps1"
  run cat "$BATS_TEST_TMPDIR/wrapper.ps1"
  assert_line "# idd-skill pin: $(jq -r '.upstream | "\(.tag) \(.tagObject) \(.commit)"' "$PIN")"
  assert_line '$script = "$env:CHEZMOI_SOURCE_DIR/../scripts/install-idd-skill-user-global.mjs"'
  # Windows PowerShell 5.1 would garble any other byte in a script without a BOM.
  run env LC_ALL=C grep -n '[^ -~]' "$BATS_TEST_TMPDIR/wrapper.ps1"
  assert_failure 1
}

@test "both wrappers sort after every other script" {
  # chezmoi runs the after scripts in the order of their target names, and one
  # that fails stops the rest.
  run bash -c 'cd "$1/home" && ls run_*after_* | sed -E "s/^run_([a-z]+_)?after_//" | LC_ALL=C sort | tail -n 2' _ "$REPO_ROOT"
  assert_output 'zz-install-idd-skill.ps1.tmpl
zz-install-idd-skill.sh.tmpl'
}

@test "chezmoi apply installs once per pin and leaves its own entry files alone" {
  # A source with only the files this route needs, so that no other run script
  # of the repository can run.
  local source="$BATS_TEST_TMPDIR/source" file
  mkdir -p "$source/scripts" "$source/.github/idd" "$source/home/dot_claude" "$source/home/dot_codex"
  echo home > "$source/.chezmoiroot"
  cp "$INSTALL" "$source/scripts/"
  cp "$PIN" "$source/.github/idd/"
  cp -R "$REPO_ROOT/home/.chezmoitemplates" "$source/home/"
  cp "$REPO_ROOT/home/run_onchange_after_zz-install-idd-skill.sh.tmpl" "$source/home/"
  cp "$REPO_ROOT/home/dot_claude/CLAUDE.md.tmpl" "$source/home/dot_claude/"
  cp "$REPO_ROOT/home/dot_codex/AGENTS.md.tmpl" "$source/home/dot_codex/"
  put "$HOME/.claude/skills/issue-authoring/SKILL.md" copy
  echo '{ "data": {} }' > "$BATS_TEST_TMPDIR/config.json"
  local apply=(chezmoi apply --no-tty --config "$BATS_TEST_TMPDIR/config.json" --config-format json
    --persistent-state "$BATS_TEST_TMPDIR/state.db" --cache "$BATS_TEST_TMPDIR/cache"
    --source "$source" --destination "$HOME")

  run "${apply[@]}"
  assert_success
  assert_output --partial 'moved aside'
  assert_output --partial "idd-skill: installed $(jq -r .release "$PIN")"

  # The second apply neither runs the installer nor finds a file it must ask about.
  run "${apply[@]}"
  assert_success
  assert_output ''
  run "${apply[@]/#apply/verify}"
  assert_success
}
