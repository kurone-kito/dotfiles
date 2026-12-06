#!/usr/bin/env bats
# Static checks for the Neovim and Vim format and lint configuration (issue
# #770): ESLint and prettier are removed, and Biome runs only in a project that
# has a Biome config file. These checks read the files; they need neither
# Neovim nor the plugins.

bats_require_minimum_version 1.5.0

setup() {
  load 'helpers/bats-support/load'
  load 'helpers/bats-assert/load'

  REPO_ROOT="$BATS_TEST_DIRNAME/../.."
  FORMAT_LUA="$REPO_ROOT/home/dot_config/nvim/lua/plugins/format.lua"
  LSP_LUA="$REPO_ROOT/home/dot_config/nvim/lua/plugins/lsp.lua"
  VIMRC="$REPO_ROOT/home/dot_vimrc"
}

# Prints a Lua table from the line that matches the pattern (argument 2) to the
# first closing brace at the start of a line, for the file in argument 1.
table_body() {
  awk -v pat="$2" '$0 ~ pat { p = 1 } p { print } p && /^ *\}/ { exit }' "$1"
}

@test "no eslint or prettier entries remain in the nvim or vim config" {
  run grep -rn -i -E 'eslint|prettier' "$REPO_ROOT/home/dot_config/nvim" "$VIMRC"
  assert_failure
}

@test "conform formatters_by_ft does not use require_cwd" {
  run table_body "$FORMAT_LUA" 'formatters_by_ft = \{'
  assert_success
  refute_output --partial 'require_cwd'
}

@test "conform registers biome_formatter for the JavaScript family and JSON" {
  local ft
  for ft in javascript typescript javascriptreact typescriptreact json jsonc; do
    run grep -E "^ *${ft} = biome_formatter,\$" "$FORMAT_LUA"
    assert_success
  done
}

@test "nvim-lint linters_by_ft holds no biomejs or eslint_d entry" {
  run table_body "$FORMAT_LUA" 'lint\.linters_by_ft = \{'
  assert_success
  refute_output --partial 'biomejs'
  refute_output --partial 'eslint_d'
}

@test "Biome runs only where a Biome config root exists" {
  run grep -F '.biome.json' "$FORMAT_LUA"
  assert_success
  run grep -F 'vim.fs.root' "$FORMAT_LUA"
  assert_success
  run grep -F 'ignore_errors = true' "$FORMAT_LUA"
  assert_success
}

@test "the bare lint.try_lint() call is removed" {
  run grep -F 'try_lint()' "$FORMAT_LUA"
  assert_failure
}

@test "the eslint language server is removed and ts_ls is kept" {
  run grep -F 'eslint' "$LSP_LUA"
  assert_failure
  run grep -F '"ts_ls"' "$LSP_LUA"
  assert_success
}

@test "vim keeps stylelint for CSS" {
  run grep -F "'css': ['stylelint']" "$VIMRC"
  assert_success
}
