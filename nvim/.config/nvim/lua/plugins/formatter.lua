return {
  "stevearc/conform.nvim",
  opts = {
    notify_on_error = false,
    format_on_save = {
      timeout_ms = 500,
      lsp_format = "fallback",
    },
    formatters_by_ft = {
      lua = { "stylua" },
      rust = { "rustfmt" },
      toml = { "taplo" },
      python = { "ruff_fix", "ruff_organize_imports", "ruff_format" },
      markdown = { "prettier" },
      json = { "prettier" },
      yaml = { "prettier" },
    },
  },
}
