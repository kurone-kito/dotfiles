#!/usr/bin/env node
// Install the pinned idd-skill user-global payload into the current home.
//
// The upstream installer owns the data root, `receipt.json` and the skill
// dispatch files on each machine, and chezmoi manages none of them (roadmap
// #781, and "Receipt ownership on chezmoi-managed homes" in the upstream
// docs/user-global-install.md). `chezmoi apply` runs this script when the pin
// in .github/idd/user-global-source.json changes. Both platform wrappers,
// home/run_onchange_after_zz-install-idd-skill.{sh,ps1}.tmpl, call it, so the
// logic exists once.
//
// Steps:
//   1. Clone the pinned tag into a temporary directory, and check the tag
//      object, the commit and the package version against the pin.
//   2. Move aside what an earlier chezmoi source deployed and the installer
//      would refuse or leave unrecorded. Nothing is deleted.
//   3. Run `--distribution prepare` and the installer from the clone, and check
//      with `--distribution inspect` that a session can bind.
//   4. When that fails, put back what step 2 moved.
//
// It never binds a session. The managed blocks in ~/.claude/CLAUDE.md and
// ~/.codex/AGENTS.md stay rendered by chezmoi: they equal what the installer
// would write, so it keeps them and does not record them.
//
// Usage: node scripts/install-idd-skill-user-global.mjs [--dry-run] [--fresh]
//   --dry-run         print the paths that would move aside; change nothing
//   --fresh           move the whole old payload aside, also one that looks
//                     sound, for a state that the installer keeps refusing;
//                     every session then has to bind again
//   --check-node      only exit 0 when this Node.js is supported (wrappers)
//   --source <repo>   clone from this URL or path instead of GitHub (tests)
//   --pin <file>      read this pin record instead of the repository's (tests)
import { spawn } from 'node:child_process';
import { createHash } from 'node:crypto';
import {
  cpSync,
  lstatSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  realpathSync,
  renameSync,
  rmSync,
  symlinkSync,
} from 'node:fs';
import { homedir, tmpdir } from 'node:os';
import { dirname, isAbsolute, join, relative, resolve, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const HARNESSES = 'claude,codex';
const NODE_FLOOR = '22.23.5+, 24.2.0+, or 26+';
const DATA_ROOT = ['.local', 'share', 'idd-skill'];
const SKILL_DIRS = ['.claude', '.agents'].flatMap((root) =>
  ['issue-authoring', 'idd-spec-audit'].map((name) => [root, 'skills', name]),
);
// chezmoi renders these, so a receipt that records one belongs to an install
// from before that, and the installer refuses the file as user-edited.
const CHEZMOI_ENTRIES = [
  ['.claude', 'CLAUDE.md'],
  ['.codex', 'AGENTS.md'],
];

// A Git hook sets these to its own repository, and they win over `git -C`.
const GIT_REPOSITORY_VARIABLES = [
  ...['GIT_DIR', 'GIT_WORK_TREE', 'GIT_COMMON_DIR', 'GIT_INDEX_FILE', 'GIT_PREFIX'],
  ...['GIT_OBJECT_DIRECTORY', 'GIT_ALTERNATE_OBJECT_DIRECTORIES', 'GIT_NAMESPACE'],
];

class Stop extends Error {}

/** The same clauses as the launchers' probe (tests/bash/fixtures/idd-node-floor.tsv). */
export function meetsNodeFloor(version) {
  const [a, b, c] = version.split('.').map(Number);
  return (
    (a === 22 && (b > 23 || (b === 23 && c >= 5))) ||
    (a === 24 && b >= 2) ||
    a >= 26
  );
}

function stat(path) {
  return lstatSync(path, { throwIfNoEntry: false });
}

/** Refuse a link on the way from the home directory down to `parts`. */
function refuseLinks(home, parts) {
  let path = home;
  for (const part of parts) {
    path = join(path, part);
    if (stat(path)?.isSymbolicLink()) {
      throw new Stop(`${path} is a link; replace it with a real directory`);
    }
  }
}

function filesUnder(dir) {
  return readdirSync(dir, { withFileTypes: true }).flatMap((entry) => {
    const path = join(dir, entry.name);
    return entry.isDirectory() ? filesUnder(path) : [{ path, entry }];
  });
}

/** The receipt's entries by path, or null when the installer cannot build on it. */
function usableReceipt(home, dataRoot) {
  let entries;
  try {
    ({ entries } = JSON.parse(
      readFileSync(join(dataRoot, 'receipt.json'), 'utf8'),
    ));
  } catch {
    return null;
  }
  if (!Array.isArray(entries)) return null;
  const byPath = new Map(entries.map((entry) => [entry?.path, entry]));
  if (byPath.get(join(dataRoot, 'current'))?.kind !== 'link') return null;
  if (CHEZMOI_ENTRIES.some((parts) => byPath.has(join(home, ...parts)))) {
    return null;
  }
  return byPath;
}

/**
 * The directories to move aside, as path parts below the home directory.
 *
 * The data root moves when it has no receipt the installer can build on. A
 * skill directory moves unless the receipt lists every file in it with the
 * bytes it has now. With `fresh`, no receipt counts, so all of them move.
 */
export function planMoves(home, { fresh = false } = {}) {
  const dataRoot = join(home, ...DATA_ROOT);
  for (const parts of [DATA_ROOT, ...SKILL_DIRS]) refuseLinks(home, parts);
  const receipt = fresh ? null : usableReceipt(home, dataRoot);
  const moves = stat(dataRoot) && !receipt ? [DATA_ROOT] : [];
  for (const parts of SKILL_DIRS) {
    const dir = join(home, ...parts);
    const found = stat(dir);
    if (!found) continue;
    const owned =
      receipt !== null &&
      found.isDirectory() &&
      filesUnder(dir).every(
        ({ path, entry }) =>
          entry.isFile() &&
          receipt.get(path)?.sha256 ===
            createHash('sha256').update(readFileSync(path)).digest('hex'),
      );
    if (!owned) moves.push(parts);
  }
  return moves;
}

/** The installer checks its lock itself, but only after the old copies moved. */
function refuseLock(home) {
  const dir = join(home, '.local', 'share');
  const lock = stat(dir) && readdirSync(dir).find((name) => /^\.idd-user-global-.*\.lock$/.test(name));
  if (lock) {
    throw new Stop(
      `${join(dir, lock)} exists, so another session may be installing or preparing; try again after it finishes, and remove the lock only when its process is gone`,
    );
  }
}

/** Move a directory, also to another filesystem. A failure leaves `from` whole. */
export function moveDirectory(from, to, rename = renameSync) {
  const rest = `${from}.moved-${process.pid}`;
  try {
    rename(from, to);
    return;
  } catch (error) {
    if (error.code !== 'EXDEV') throw error;
  }
  try {
    cpSync(from, to, { recursive: true, verbatimSymlinks: true, preserveTimestamps: true });
    // One rename takes the original away, so it is never half deleted in place.
    renameSync(from, rest);
  } catch (error) {
    rmSync(to, { recursive: true, force: true });
    throw error;
  }
  try {
    rmSync(rest, { recursive: true, force: true, maxRetries: 3 });
  } catch (error) {
    console.error(`idd-skill: delete ${rest} by hand; its copy is at ${to} (${error.message})`);
  }
}

/**
 * Move each directory into `aside`, and return a function that undoes it. What
 * a failed install wrote in the meantime moves to `<aside>-failed`.
 */
function moveAside(home, moves, aside) {
  const done = [];
  const move = (from, to) => {
    mkdirSync(dirname(to), { recursive: true, mode: 0o700 });
    moveDirectory(from, to);
  };
  const undo = () => {
    for (const parts of done.splice(0).reverse()) {
      const from = join(home, ...parts);
      const to = join(aside, ...parts);
      try {
        if (stat(from)) move(from, join(`${aside}-failed`, ...parts));
        move(to, from);
        console.error(`idd-skill: moved back ${from}`);
      } catch (error) {
        console.error(`idd-skill: cannot move back ${from}; it stays at ${to} (${error.message})`);
      }
    }
  };
  try {
    for (const parts of moves) {
      const from = join(home, ...parts);
      const to = join(aside, ...parts);
      move(from, to);
      done.push(parts);
      console.log(`idd-skill: moved aside ${from} -> ${to}`);
    }
  } catch (error) {
    undo();
    throw new Stop(`cannot move the old copies aside: ${error.message}`);
  }
  return undo;
}

/** The caller's environment without its Git repository, plus `extra`. */
function childEnv(extra) {
  const env = { ...process.env, ...extra };
  for (const name of GIT_REPOSITORY_VARIABLES) delete env[name];
  return env;
}

// A signal becomes an ordinary failure, so that the moved copies go back and the
// clone is deleted before the script ends. It ends a running Git. An upstream
// CLI runs in its own process group and finishes its step first, because a killed
// one leaves its lock behind. That takes seconds, but minutes on Windows.
let runningGit = null;
let interrupted = null;
function catchSignals() {
  for (const signal of ['SIGINT', 'SIGTERM', 'SIGHUP']) {
    process.on(signal, () => {
      if (!interrupted) console.error('idd-skill: stopping after the current step');
      interrupted = signal;
      runningGit?.kill(signal);
    });
  }
}

function run(command, args, options) {
  return new Promise((done, fail) => {
    const output = { stdout: '', stderr: '' };
    const child = spawn(command, args, {
      stdio: ['ignore', 'pipe', 'pipe'],
      detached: command !== 'git',
      windowsHide: true,
      ...options,
    });
    if (command === 'git') runningGit = child;
    for (const name of ['stdout', 'stderr']) {
      child[name].setEncoding('utf8').on('data', (text) => {
        output[name] += text;
      });
    }
    child.on('error', (error) => fail(new Stop(`cannot run ${command}: ${error.message}`)));
    child.on('close', (status) => done({ status, ...output }));
  }).finally(() => {
    runningGit = null;
  });
}

async function runOrStop(label, command, args, options) {
  const { status, stdout, stderr } = await run(command, args, options);
  if (interrupted) throw new Stop(`${label} was interrupted (${interrupted})`);
  if (status !== 0) {
    throw new Stop(`${label} failed (exit ${status})\n${stderr || stdout}`.trimEnd());
  }
  return stdout.trim();
}

async function clonePinned(pin, source, workDir) {
  const { release, upstream } = pin;
  const checkout = join(workDir, 'idd-skill');
  const env = childEnv({ GIT_TERMINAL_PROMPT: '0' });
  // No operator hook runs in the clone, and the files keep the commit's bytes:
  // prepare refuses a checkout that differs from its commit. The generated git
  // profiles can rewrite https://github.com/<owner>/ to SSH; git applies the
  // longest match, so rewriting the whole URL to itself keeps it as given.
  const config = [
    `url.${source}.insteadOf=${source}`,
    `core.hooksPath=${join(workDir, 'no-hooks')}`,
    'core.autocrlf=false',
    'advice.detachedHead=false',
  ].flatMap((value) => ['-c', value]);
  await runOrStop('git clone', 'git', [
    ...['clone', '--quiet', '--depth', '1', ...config],
    ...['--branch', upstream.tag, '--', source, checkout],
  ], { env });
  const parse = (rev) =>
    runOrStop('git rev-parse', 'git', ['-C', checkout, 'rev-parse', '--verify', rev], { env });
  const { version } = JSON.parse(readFileSync(join(checkout, 'package.json'), 'utf8'));
  for (const [name, actual, expected] of [
    ['tag object', await parse(`refs/tags/${upstream.tag}`), upstream.tagObject],
    ['tag commit', await parse(`refs/tags/${upstream.tag}^{commit}`), upstream.commit],
    ['checkout', await parse('HEAD'), upstream.commit],
    ['package version', version, release],
  ]) {
    if (actual !== expected) {
      throw new Stop(`the ${name} is ${actual}, but the pin says ${expected}`);
    }
  }
  return checkout;
}

function resolveHome() {
  // On Windows, chezmoi and homedir() both go by USERPROFILE, whatever HOME says.
  const home = (process.platform !== 'win32' && process.env.HOME) || homedir();
  if (!isAbsolute(home) || resolve(home) === resolve(sep)) {
    throw new Stop(`HOME is not a usable directory: "${home}"`);
  }
  // The installer refuses a linked home, and chezmoi renders the path as given,
  // so the real path would not match the managed block.
  if (stat(home)?.isSymbolicLink()) {
    throw new Stop(`the home directory ${home} is a link, which the installer does not support`);
  }
  const dataHome = process.env.XDG_DATA_HOME;
  // The Claude Code entry that chezmoi renders imports the default data root.
  if (dataHome && isAbsolute(dataHome) && relative(join(home, '.local', 'share'), dataHome)) {
    throw new Stop(
      `XDG_DATA_HOME is ${dataHome}, but this setup supports only ${join(home, '.local', 'share')}`,
    );
  }
  return resolve(home);
}

/** The installer publishes `current` as a directory link, which Windows can deny. */
function checkDirectoryLinks(workDir) {
  try {
    symlinkSync(workDir, join(workDir, 'link-check'), 'dir');
  } catch (error) {
    throw new Stop(
      `cannot create a directory symbolic link (${error.message}); on Windows, turn on Developer Mode or run from an elevated shell`,
    );
  }
}

async function main() {
  const { values } = parseArgs({
    options: {
      'dry-run': { type: 'boolean', default: false },
      fresh: { type: 'boolean', default: false },
      'check-node': { type: 'boolean', default: false },
      source: { type: 'string', default: 'https://github.com/kurone-kito/idd-skill.git' },
      pin: {
        type: 'string',
        default: join(
          dirname(fileURLToPath(import.meta.url)),
          ...['..', '.github', 'idd', 'user-global-source.json'],
        ),
      },
    },
  });
  if (!meetsNodeFloor(process.versions.node)) {
    throw new Stop(`needs Node.js ${NODE_FLOOR} (found: v${process.versions.node})`);
  }
  if (values['check-node']) return;
  const pin = JSON.parse(readFileSync(values.pin, 'utf8'));
  const home = resolveHome();
  let moves = planMoves(home, { fresh: values.fresh });
  if (values['dry-run']) {
    for (const parts of moves) console.log(`would move aside ${join(home, ...parts)}`);
    console.log(`would install idd-skill ${pin.release} (${pin.upstream.commit})`);
    return;
  }

  catchSignals();
  const workDir = mkdtempSync(join(tmpdir(), 'idd-skill-install-'));
  try {
    checkDirectoryLinks(workDir);
    // The network step comes first, so an offline run moves nothing.
    const checkout = await clonePinned(pin, values.source, workDir);
    const stamp = new Date().toISOString().replace(/[-:]|\.\d+/g, '');
    const aside = join(home, '.local', 'state', 'dotfiles', 'idd-skill-aside', `${stamp}-${process.pid}`);
    // Another run can have finished during the clone, so plan again.
    refuseLock(home);
    moves = planMoves(home, { fresh: values.fresh });
    const undo = moveAside(home, moves, aside);

    const session = `dotfiles-chezmoi-${pin.upstream.commit.slice(0, 8)}`;
    // Outside a Git repository, so no repository's own pin takes part. Chezmoi
    // renders ~/.codex/AGENTS.md, so another CODEX_HOME takes no part either.
    const options = { cwd: workDir, env: childEnv({ HOME: home, CODEX_HOME: undefined }) };
    const onboard = [join(checkout, 'scripts', 'idd-onboard.mjs')];
    const distribution = [...onboard, '--session-id', session, '--distribution'];
    try {
      // The installer refuses to create these parents.
      for (const parts of [['.local', 'share'], ['.claude'], ['.agents']]) {
        mkdirSync(join(home, ...parts), { recursive: true });
      }
      // The installer starts PowerShell for its file reads on Windows. One apply
      // took over 12 minutes there, and a silent one looks hung.
      if (process.platform === 'win32') {
        console.log('idd-skill: installing the payload; this can take more than ten minutes on Windows');
      }
      // Prepare comes first: when it fails, an installed payload is untouched.
      await runOrStop('idd-skill prepare', process.execPath, [
        ...distribution,
        ...['prepare', '--source', checkout, '--allow-root', checkout],
      ], options);
      await runOrStop('the idd-skill installer', process.execPath, [
        ...onboard,
        ...['--install-user-global', '--harness', HARNESSES],
      ], options);
      const { verdict, recovery } = JSON.parse(
        await runOrStop('idd-skill inspect', process.execPath, [...distribution, 'inspect'], options),
      );
      if (verdict !== 'coherent-candidate') {
        throw new Stop(`the installed payload is not ready to bind: verdict ${verdict}, recovery ${recovery}`);
      }
    } catch (error) {
      undo();
      // Not done by itself: the refusal can also mean that another session
      // holds the lock of a healthy payload.
      if (!values.fresh && !interrupted && stat(join(home, ...DATA_ROOT))) {
        error.message += `\nIf this repeats while no other session installs or prepares, start over with: node "${fileURLToPath(import.meta.url)}" --fresh`;
      }
      throw error;
    }
    console.log(`idd-skill: installed ${pin.release} (${pin.upstream.commit})`);
  } finally {
    try {
      rmSync(workDir, { recursive: true, force: true, maxRetries: 3 });
    } catch (error) {
      console.error(`idd-skill: delete ${workDir} by hand (${error.message})`);
    }
  }
}

// import.meta.url is a real path, and the chezmoi source directory may be a link.
if (process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)) {
  try {
    await main();
  } catch (error) {
    // A file system error names its call and path; only a defect needs a trace.
    if (!(error instanceof Stop) && !error.syscall) throw error;
    console.error(`idd-skill: ${error.message}`);
    process.exitCode = 1;
  }
}
