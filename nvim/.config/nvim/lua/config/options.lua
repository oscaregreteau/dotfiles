-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here

-- Pure black background, whatever the colorscheme
vim.api.nvim_create_autocmd("ColorScheme", {
  group = vim.api.nvim_create_augroup("black_background", { clear = true }),
  callback = function()
    local black = "#000000"
    for _, group in ipairs({
      "Normal",
      "NormalNC",
      "NormalFloat",
      "FloatBorder",
      "FloatTitle",
      "SignColumn",
      "FoldColumn",
      "LineNr",
      "CursorLineNr",
      "EndOfBuffer",
      "WinBar",
      "WinBarNC",
      "SnacksNormal",
      "SnacksNormalNC",
      "SnacksPicker",
      "SnacksPickerBorder",
      "SnacksPickerList",
      "SnacksPickerInput",
    }) do
      local hl = vim.api.nvim_get_hl(0, { name = group, link = false })
      hl.bg = black
      hl.ctermbg = 0
      vim.api.nvim_set_hl(0, group, hl)
    end
  end,
})

-- Plain-text fold markers (no Nerd Font needed)
vim.opt.fillchars:append({ foldopen = "v", foldclose = ">" })
