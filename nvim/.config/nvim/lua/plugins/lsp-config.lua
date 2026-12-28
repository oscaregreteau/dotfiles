return {
  "neovim/nvim-lspconfig",
  dependencies = {
    { "mason-org/mason-lspconfig.nvim", version = "1.*" },
  },
  config = function()
    local capabilities = {
      workspace = {
        didChangeWatchedFiles = {
          dynamicRegistration = true,
        },
      },
      general = {
        positionEncodings = { "utf-16" },
      },
      offsetEncoding = { "utf-16" },
    }
    capabilities = require("blink.cmp").get_lsp_capabilities(capabilities)

    vim.lsp.config("pyright", {
      settings = {
        pyright = {
          disableOrganizeImports = true,
        },
        python = {
          autoImportCompletions = true,
        },
      },
      capabilities = capabilities,
    })

    vim.lsp.config("lua_ls", {
      settings = {
        Lua = {
          format = {
            enable = true,
            defaultConfig = {
              indent_style = "space",
              indent_size = "2",
            },
          },
          completion = {
            callSnippet = "Replace",
          },
        },
      },
      capabilities = capabilities,
    })

    vim.lsp.config("ruff", {
      capabilities = capabilities,
    })

    vim.api.nvim_create_autocmd("LspAttach", {
      callback = function(args)
        local map = function(keys, func, desc)
          vim.keymap.set("n", keys, func, { buffer = args.buf, desc = desc })
        end
        map("gd", vim.lsp.buf.definition, "Go to Definition")
        map("gD", vim.lsp.buf.type_definition, "Go to Type Definition")
        map("gr", vim.lsp.buf.references, "Go to References")
        map("gK", vim.lsp.buf.hover, "Hover Docs")
        -- Neovim maps K to hover if the LSP attaches before keymaps.lua loads; K moves up here
        pcall(vim.keymap.del, "n", "K", { buffer = args.buf })
        map("<leader>ca", vim.lsp.buf.code_action, "Code Action")
        map("<leader>rn", vim.lsp.buf.rename, "Rename")
        map("]d", vim.diagnostic.goto_next, "Next Diagnostic")
        map("[d", vim.diagnostic.goto_prev, "Prev Diagnostic")
        map("<leader>cd", vim.diagnostic.open_float, "Line Diagnostics")
      end,
    })

    vim.lsp.enable({
      "pyright",
      "ruff",
      "lua_ls",
    })
  end,
}
