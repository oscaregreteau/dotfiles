-- Clicks on the status bar: the branch name opens the branch menu, the MR
-- number opens the MR in the browser, [pull all] fast-forwards every local
-- branch, [terminal] opens / hides the terminal.
--
-- Not done with lualine's on_click: with a global status bar, Neovim also runs
-- those click handlers when you press on a window separator, which broke
-- dragging the line between the file tree and History (and opened the menu).
-- Here only clicks on the status bar's own row are handled; everything else
-- (separators, windows) keeps Neovim's normal mouse behaviour.

local M = {}

function M.branch_menu()
  Snacks.picker.git_branches({
    title = "Checkout branch",
    layout = { preset = "select" },
    format = function(item)
      return {
        { item.current and "* " or "  ", "SnacksPickerGitBranchCurrent" },
        { item.detached and "(detached HEAD)" or item.branch or "", "SnacksPickerGitBranch" },
      }
    end,
  })
end

-- screen columns [first, last] of `text` in the evaluated status bar
local function find(str, text)
  if not text or text == "" then
    return
  end
  local s, e = str:find(text, 1, true)
  if not s then
    return
  end
  -- byte offsets -> display columns (1-based)
  return vim.fn.strdisplaywidth(str:sub(1, s - 1)) + 1, vim.fn.strdisplaywidth(str:sub(1, e))
end

local function on_statusline(mouse)
  return vim.o.laststatus == 3 and mouse.screenrow == vim.o.lines - vim.o.cmdheight
end

vim.keymap.set("n", "<LeftMouse>", function()
  local mouse = vim.fn.getmousepos()
  if not on_statusline(mouse) then
    return "<LeftMouse>"
  end
  local ok, eval = pcall(vim.api.nvim_eval_statusline, vim.o.statusline, {})
  if not ok then
    return "<LeftMouse>"
  end
  local col = mouse.screencol
  -- [terminal] button on the right: search from the end of the bar
  local ts = eval.str:find("[terminal]", 1, true)
  if ts then
    local first = vim.fn.strdisplaywidth(eval.str:sub(1, ts - 1)) + 1
    if col >= first and col <= first + #"[terminal]" - 1 then
      vim.schedule(require("utils.terminal").toggle)
      return ""
    end
  end
  local ps, pe = find(eval.str, "[pull all]")
  if ps and col >= ps and col <= pe then
    vim.schedule(function()
      require("utils.git_pull_all").run()
    end)
    return ""
  end
  local branch = vim.trim(vim.fn.system({ "git", "branch", "--show-current" }))
  local bs, be = find(eval.str, vim.v.shell_error == 0 and branch or nil)
  if bs and col >= bs and col <= be then
    vim.schedule(M.branch_menu)
    return ""
  end
  local ms, me = find(eval.str, require("utils.mr_status").get())
  if ms and col >= ms and col <= me then
    vim.schedule(require("utils.mr_status").open)
    return ""
  end
  return "<LeftMouse>"
end, { expr = true, desc = "Status bar clicks (branch menu, MR)" })

return M
