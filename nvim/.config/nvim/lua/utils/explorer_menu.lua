-- Right-click menu in the Snacks file explorer: New File / New Folder.
-- The click first selects the item under the mouse, so the new entry goes in
-- that folder (or next to that file). The right-click itself is caught by the
-- global <RightMouse> mapping in git_sidebar.lua, which calls M.handle().

local M = {}

local function explorer()
  return Snacks.picker.get({ source = "explorer" })[1]
end

-- name ending with "/" makes a folder (Snacks' explorer_add does both)
function M.new_file()
  local picker = explorer()
  if picker then
    picker:action("explorer_add")
  end
end

function M.new_folder()
  local picker = explorer()
  if not picker then
    return
  end
  Snacks.input({ prompt = "New folder name" }, function(name)
    if not name or vim.trim(name) == "" then
      return
    end
    local path = vim.fs.normalize(picker:dir() .. "/" .. vim.trim(name))
    vim.fn.mkdir(path, "p")
    require("snacks.explorer.tree"):open(path)
    require("snacks.explorer.actions").update(picker, { target = path })
  end)
end

local function define_menu()
  pcall(vim.cmd, "aunmenu ]Explorer")
  vim.cmd([[nnoremenu <silent> ]Explorer.New\ File\.\.\. <Cmd>lua require('utils.explorer_menu').new_file()<CR>]])
  vim.cmd([[nnoremenu <silent> ]Explorer.New\ Folder\.\.\. <Cmd>lua require('utils.explorer_menu').new_folder()<CR>]])
end

--- Opens the menu if the click is in the explorer's file list.
---@return boolean handled
function M.handle(mouse)
  local picker = explorer()
  local list_win = picker and picker.list and picker.list.win and picker.list.win.win
  if not (list_win and mouse.winid == list_win) then
    return false
  end
  if mouse.line > 0 then
    local idx = picker.list:row2idx(mouse.line)
    if idx and picker.list:get(idx) then
      picker.list:move(idx, true)
    end
  end
  define_menu()
  vim.cmd("popup ]Explorer")
  return true
end

return M
