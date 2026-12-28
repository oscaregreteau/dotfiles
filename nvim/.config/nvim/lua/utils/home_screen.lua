-- Back to the start screen (the LazyVim dashboard) when the last file is closed
-- while the file tree is open, instead of the tree stretching over the whole
-- screen. Covers both ways of closing a file:
--   :q (or closing the window)  -> a new window right of the tree shows the start screen
--   Space b d (delete buffer)   -> the empty window that is left shows it

local M = {}

-- windows that are part of the side panels, not where files are edited
local SIDE = {
  snacks_layout_box = true,
  snacks_picker_list = true,
  snacks_picker_input = true,
  git_sidebar_log = true,
  worktree_panel = true,
}

local function is_side(win)
  return SIDE[vim.bo[vim.api.nvim_win_get_buf(win)].filetype] == true
end

local function is_float(win)
  return vim.api.nvim_win_get_config(win).relative ~= ""
end

-- normal (non-floating) windows, split into side panels and the rest
local function windows()
  local side, main = {}, {}
  for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
    if not is_float(win) then
      table.insert(is_side(win) and side or main, win)
    end
  end
  return side, main
end

local function is_empty(buf)
  return vim.api.nvim_buf_get_name(buf) == ""
    and vim.bo[buf].buftype == ""
    and not vim.bo[buf].modified
    and vim.api.nvim_buf_line_count(buf) == 1
    and vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1] == ""
end

-- is any file still open in a buffer?
local function has_files()
  for _, buf in ipairs(vim.api.nvim_list_bufs()) do
    if vim.bo[buf].buflisted and vim.bo[buf].buftype == "" and vim.api.nvim_buf_get_name(buf) ~= "" then
      return true
    end
  end
  return false
end

local function show_dashboard(win)
  vim.api.nvim_set_current_win(win)
  Snacks.dashboard.open({ win = win, buf = vim.api.nvim_win_get_buf(win) })
end

local function exiting()
  return vim.v.exiting ~= vim.NIL
end

local group = vim.api.nvim_create_augroup("home_screen", { clear = true })

-- :q on the last file window: the side panels would take the whole screen
vim.api.nvim_create_autocmd("WinClosed", {
  group = group,
  callback = function(ev)
    local closed = tonumber(ev.match)
    if not (closed and vim.api.nvim_win_is_valid(closed)) or is_float(closed) or is_side(closed) then
      return
    end
    -- widths of the side panels before Neovim gives them the freed space
    local widths = {}
    for _, win in ipairs((windows())) do
      widths[win] = vim.api.nvim_win_get_width(win)
    end
    vim.schedule(function()
      if exiting() then
        return
      end
      local side, main = windows()
      if #main > 0 or #side == 0 then
        return
      end
      vim.cmd("botright vnew")
      local new = vim.api.nvim_get_current_win()
      for win, width in pairs(widths) do
        if vim.api.nvim_win_is_valid(win) then
          vim.api.nvim_win_set_width(win, width)
        end
      end
      show_dashboard(new)
    end)
  end,
})

-- Space b d on the last file: the window is left with an empty buffer
vim.api.nvim_create_autocmd("BufDelete", {
  group = group,
  callback = function(ev)
    -- closing the start screen itself (q) must not bring it back
    if vim.bo[ev.buf].filetype == "snacks_dashboard" or vim.bo[ev.buf].buftype ~= "" then
      return
    end
    vim.schedule(function()
      if exiting() or has_files() then
        return
      end
      local side, main = windows()
      if #side == 0 then
        return
      end
      for _, win in ipairs(main) do
        if is_empty(vim.api.nvim_win_get_buf(win)) then
          show_dashboard(win)
          return
        end
      end
    end)
  end,
})

return M
