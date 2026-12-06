-- Biome is opt-in per project: it runs only where a Biome config file exists.
-- Elsewhere these filetypes fall back to the attached language server.
local function biome_root(bufnr)
  return vim.fs.root(bufnr, { "biome.json", "biome.jsonc", ".biome.json", ".biome.jsonc" })
end

local function biome_formatter(bufnr)
  if biome_root(bufnr) then
    return { "biome" }
  end
  return {}
end

local js_filetypes = {
  javascript = true,
  typescript = true,
  javascriptreact = true,
  typescriptreact = true,
}

return {
  -- Formatter
  {
    "stevearc/conform.nvim",
    event = "BufWritePre",
    cmd = "ConformInfo",
    keys = {
      {
        "<leader>cf",
        function()
          require("conform").format({ async = true, lsp_fallback = true })
        end,
        desc = "Format buffer",
      },
    },
    opts = {
      formatters_by_ft = {
        javascript = biome_formatter,
        typescript = biome_formatter,
        javascriptreact = biome_formatter,
        typescriptreact = biome_formatter,
        json = biome_formatter,
        jsonc = biome_formatter,
        lua = { "stylua" },
      },
      format_on_save = {
        timeout_ms = 3000,
        lsp_fallback = true,
      },
    },
  },

  -- Linter
  {
    "mfussenegger/nvim-lint",
    event = { "BufReadPre", "BufNewFile" },
    config = function()
      local lint = require("lint")
      lint.linters_by_ft = {
        -- Biome lints the JavaScript family from the autocmd below, per project.
      }
      vim.api.nvim_create_autocmd({ "BufEnter", "BufWritePost", "InsertLeave" }, {
        group = vim.api.nvim_create_augroup("NvimLint", { clear = true }),
        callback = function()
          local bufnr = vim.api.nvim_get_current_buf()
          if vim.bo[bufnr].buftype ~= "" or not js_filetypes[vim.bo[bufnr].filetype] then
            return
          end
          local root = biome_root(bufnr)
          if root then
            lint.try_lint("biomejs", { cwd = root, ignore_errors = true })
          end
        end,
      })
    end,
  },
}
