-- Quick terminal at the bottom, in the current project folder.
-- Space t or the [terminal] button on the status bar shows / hides it.
local M = {}

function M.toggle()
  Snacks.terminal.toggle(nil, {
    cwd = vim.fn.getcwd(),
    win = { position = "bottom", height = 0.3 },
  })
end

return M
