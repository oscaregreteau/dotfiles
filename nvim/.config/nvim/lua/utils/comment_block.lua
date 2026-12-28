---@diagnostic disable: undefined-global
local M = {}

function M.comment_block()
  -- Check if we are in visual mode or normal mode
  local mode = vim.api.nvim_get_mode().mode
  local start_line, end_line

  if mode:match("[vV]") then
    -- Visual Mode: Get range
    start_line = vim.fn.line("v")
    end_line = vim.fn.line(".")
    -- Ensure start is always smaller than end
    if start_line > end_line then
      start_line, end_line = end_line, start_line
    end
    -- Exit visual mode to process
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", true)
  else
    -- Normal Mode: Just the current line
    start_line = vim.fn.line(".")
    end_line = start_line
  end

  -- 1. Get the lines and find the longest one to determine box width
  local lines = vim.api.nvim_buf_get_lines(0, start_line - 1, end_line, false)
  local max_len = 0
  for i, line in ipairs(lines) do
    lines[i] = line:gsub("^%s*(.-)%s*$", "%1") -- Trim whitespace
    if #lines[i] > max_len then
      max_len = #lines[i]
    end
  end

  -- 2. Build the block
  local middle_lines = {}
  for _, line in ipairs(lines) do
    local padding = string.rep(" ", max_len - #line)
    table.insert(middle_lines, "#  " .. line .. padding .. "  #")
  end

  local border = string.rep("#", max_len + 6) -- 6 = "#  " + "  #"

  local final_block = { border }
  for _, v in ipairs(middle_lines) do
    table.insert(final_block, v)
  end
  table.insert(final_block, border)

  -- 3. Replace the selection in the buffer
  vim.api.nvim_buf_set_lines(0, start_line - 1, end_line, false, final_block)
end

return M
