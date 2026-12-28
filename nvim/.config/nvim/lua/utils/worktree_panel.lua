-- Clickable worktree panel, on the far left of the file tree.
--
--   click / Enter  switch nvim to that worktree
--   a or [+ add]   add a worktree      x   remove the one under the cursor
--   r              refresh             q   hide (Space g w shows it again)
--
-- Hidden by default; Space g w shows it (then it follows the file tree) or hides it.

local M = {}

local WIDTH = 24
local ns = vim.api.nvim_create_namespace("worktree_panel")
local state = { enabled = false, buf = nil, win = nil, rows = {} } -- off until Space g w

local function wt()
  return require("utils.worktrees")
end

local function is_open()
  return state.win and vim.api.nvim_win_is_valid(state.win)
end

local function shorten(str, max)
  if vim.fn.strdisplaywidth(str) <= max then
    return str
  end
  return vim.fn.strcharpart(str, 0, max - 1) .. "…"
end

function M.refresh()
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then
    return
  end
  local lines, hls = {}, {}
  state.rows = {}
  local width = is_open() and vim.api.nvim_win_get_width(state.win) or WIDTH
  local items = wt().list()
  if #items == 0 then
    lines = { " Not a git repository" }
  end
  for _, item in ipairs(items) do
    -- line 1: folder name, line 2: branch (dimmed)
    local name = vim.fn.fnamemodify(item.path, ":t")
    local mark = item.current and "* " or "  "
    lines[#lines + 1] = mark .. shorten(name, width - 3)
    hls[#lines] = item.current and "SnacksPickerGitBranchCurrent" or "Directory"
    state.rows[#lines] = item
    lines[#lines + 1] = "  " .. shorten(item.name, width - 3)
    hls[#lines] = "Comment"
    state.rows[#lines] = item
    lines[#lines + 1] = ""
  end
  if #items > 0 then
    lines[#lines + 1] = "  [+ add worktree]"
    hls[#lines] = "DiagnosticOk"
    state.rows[#lines] = "add"
  end
  vim.bo[state.buf].modifiable = true
  vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
  vim.bo[state.buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
  for row, group in pairs(hls) do
    vim.api.nvim_buf_set_extmark(state.buf, ns, row - 1, 0, { end_row = row - 1, end_col = #lines[row], hl_group = group })
  end
end

local function current_row()
  return state.rows[vim.api.nvim_win_get_cursor(0)[1]]
end

local function activate()
  local row = current_row()
  if row == "add" then
    wt().add(M.refresh)
  elseif type(row) == "table" and not row.current then
    wt().switch(row.path)
  end
end

local function remove()
  local row = current_row()
  if type(row) == "table" then
    wt().remove(row, M.refresh)
  end
end

local function create_buf()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "worktree_panel"
  local map = function(lhs, fn, desc)
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true, desc = desc })
  end
  map("<CR>", activate, "Switch to worktree")
  -- a click first moves the cursor to the clicked line, then this runs
  map("<LeftRelease>", activate, "Switch to worktree")
  map("a", function()
    wt().add(M.refresh)
  end, "Add worktree")
  map("x", remove, "Remove worktree")
  map("r", M.refresh, "Refresh")
  map("q", M.hide, "Hide worktrees")
  return buf
end

local function setup_win(win)
  local wo = vim.wo[win]
  wo.number = false
  wo.relativenumber = false
  wo.signcolumn = "no"
  wo.foldcolumn = "0"
  wo.statuscolumn = ""
  wo.wrap = false
  wo.cursorline = true
  wo.spell = false
  wo.list = false
  wo.winfixwidth = true
  wo.winfixbuf = true
  wo.winbar = "%#Title# WORKTREES"
end

-- (re)open the panel as the leftmost full-height column
function M.open()
  if not state.enabled then
    return
  end
  M.close()
  vim.fn.system({ "git", "rev-parse", "--git-dir" })
  if vim.v.shell_error ~= 0 then
    return -- not in a git repository
  end
  local explorer = Snacks.picker.get({ source = "explorer" })[1]
  local root = explorer and explorer.layout and explorer.layout.root.win
  local root_width = root and vim.api.nvim_win_is_valid(root) and vim.api.nvim_win_get_width(root)
  state.buf = state.buf and vim.api.nvim_buf_is_valid(state.buf) and state.buf or create_buf()
  state.win = vim.api.nvim_open_win(state.buf, false, { split = "left", win = -1, width = WIDTH })
  setup_win(state.win)
  M.refresh()
  -- the new column takes room from the file tree: give it back
  if root_width and vim.api.nvim_win_is_valid(root) then
    vim.api.nvim_win_set_width(root, root_width)
  end
end

function M.close()
  if is_open() then
    -- closing gives our columns to the file tree: keep its width
    local explorer = Snacks.picker.get({ source = "explorer" })[1]
    local root = explorer and explorer.layout and explorer.layout.root.win
    local width = root and vim.api.nvim_win_is_valid(root) and vim.api.nvim_win_get_width(root)
    pcall(vim.api.nvim_win_close, state.win, true)
    if width and vim.api.nvim_win_is_valid(root) then
      vim.api.nvim_win_set_width(root, width)
    end
  end
  state.win = nil
end

function M.hide()
  state.enabled = false
  M.close()
end

-- Space g w
function M.toggle()
  if is_open() then
    M.hide()
  else
    state.enabled = true
    M.open()
  end
end

vim.api.nvim_create_autocmd({ "FocusGained", "DirChanged" }, {
  group = vim.api.nvim_create_augroup("worktree_panel", { clear = true }),
  callback = function()
    if is_open() then
      vim.schedule(M.refresh)
    end
  end,
})

return M
