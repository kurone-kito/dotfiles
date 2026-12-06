-- Editor options (migrated from vimrc with NeoVim-specific additions)
local opt = vim.opt

-- Appearance
opt.background = "dark"
opt.cursorline = true
opt.number = true
opt.signcolumn = "yes"
opt.termguicolors = true
opt.title = true
opt.showmode = false -- shown by statusline instead

-- Encoding (utf-8 is default in NeoVim; fileencodings still useful)
opt.fileencodings = { "utf-8", "sjis", "cp932", "euc-jp", "iso-2022-jp" }
opt.fileformats = { "unix", "dos", "mac" }

-- Indentation
opt.expandtab = true
opt.shiftwidth = 2
opt.tabstop = 2
opt.smartindent = true

-- Search
opt.gdefault = true
opt.ignorecase = true
opt.smartcase = true

-- Editing
opt.backspace = { "indent", "eol", "start" }
-- On WSL, select the clip.exe provider before enabling unnamedplus. Without
-- it, Neovim probes `xsel -o -b` at startup when DISPLAY is set, and that
-- probe can block on WSL. Keep this assignment above the clipboard option.
-- clip.exe copies and powershell.exe pastes; both ship with Windows.
if vim.fn.has("wsl") == 1 then
  local function copy(lines, regtype)
    -- Neovim passes a linewise register with a trailing empty item, which is
    -- not a line of its own; drop it before adding the final newline.
    local items = vim.deepcopy(lines)
    if regtype == "V" and items[#items] == "" then
      table.remove(items)
    end
    local text = table.concat(items, "\n")
    if regtype == "V" then
      text = text .. "\n"
    end
    -- Same two-wait bound as paste. A failed or timed-out copy warns, so the
    -- user knows the Windows clipboard did not change.
    local ok, job = pcall(vim.system, { "clip.exe" }, { stdin = text })
    local waited, result = false, nil
    if ok then
      waited, result = pcall(function()
        return job:wait(2500)
      end)
    end
    if not ok or not waited or not result or result.code ~= 0 or (result.signal or 0) ~= 0 then
      vim.notify("clip.exe could not copy to the Windows clipboard", vim.log.levels.WARN)
    end
  end

  local function paste()
    local ok, job = pcall(vim.system, {
      "powershell.exe",
      "-NoLogo",
      "-NoProfile",
      "-Command",
      "[Console]::OutputEncoding = New-Object System.Text.UTF8Encoding $false; [Console]::Out.Write([string](Get-Clipboard -Raw))",
    })
    if not ok then
      return { { "" }, "v" }
    end
    -- wait() can run a second interval after SIGKILL, and returns nil when
    -- that second wait expires. Two 2.5 s waits keep one paste within 5 s.
    local waited, result = pcall(function()
      return job:wait(2500)
    end)
    if not waited or not result or result.code ~= 0 or (result.signal or 0) ~= 0 then
      return { { "" }, "v" }
    end
    local output = result.stdout or ""
    if output == "" then
      return { { "" }, "v" }
    end
    local lines = vim.split(output, "\n", { plain = true })
    for i, line in ipairs(lines) do
      lines[i] = (line:gsub("\r$", ""))
    end
    local regtype = output:sub(-1) == "\n" and "V" or "v"
    return { lines, regtype }
  end

  vim.g.clipboard = {
    name = "WSL clip.exe",
    cache_enabled = 0,
    copy = { ["+"] = copy, ["*"] = copy },
    paste = { ["+"] = paste, ["*"] = paste },
  }
end
opt.clipboard = "unnamedplus"
opt.showmatch = true
opt.modeline = true
opt.modelines = 4
opt.exrc = true

-- Files
opt.undofile = true
opt.swapfile = false
opt.backup = false

-- Completion
opt.completeopt = { "menu", "menuone", "noselect" }

-- Splits
opt.splitbelow = true
opt.splitright = true

-- Scroll
opt.scrolloff = 8
opt.sidescrolloff = 8
