-- Git worktrees panel (Space g w)
--
--   Enter   switch nvim to that worktree (changes the working directory,
--           reopens the file tree there)
--   Ctrl-a  add a worktree (new or existing branch)
--   Ctrl-x  remove the selected worktree (asks first; git refuses if it
--           has uncommitted changes)

local M = {}

local function git(args, cwd)
  local out = vim.fn.systemlist(vim.list_extend({ "git", "-C", cwd or vim.fn.getcwd() }, args))
  return out, vim.v.shell_error == 0
end

local function notify(out, ok, title)
  vim.notify(table.concat(out, "\n"), ok and vim.log.levels.INFO or vim.log.levels.ERROR, { title = title })
end

-- `git worktree list --porcelain` -> items
local function list()
  local out, ok = git({ "worktree", "list", "--porcelain" })
  if not ok then
    return {}
  end
  local current = git({ "rev-parse", "--show-toplevel" })[1]
  local items, wt = {}, nil
  for _, line in ipairs(out) do
    local key, value = line:match("^(%S+)%s?(.*)$")
    if key == "worktree" then
      wt = { path = value }
      items[#items + 1] = wt
    elseif wt and key == "HEAD" then
      wt.head = value:sub(1, 9)
    elseif wt and key == "branch" then
      wt.branch = value:gsub("^refs/heads/", "")
    elseif wt and key == "detached" then
      wt.detached = true
    elseif wt and (key == "locked" or key == "prunable" or key == "bare") then
      wt[key] = true
    end
  end
  for i, item in ipairs(items) do
    item.main = i == 1
    item.current = item.path == current
    item.name = item.branch or ("(detached " .. (item.head or "?") .. ")")
    item.text = item.name .. " " .. item.path
    item.file = item.path
  end
  return items
end

local function format(item)
  -- the main worktree with its full path, the others by folder name
  local path = item.main and vim.fn.fnamemodify(item.path, ":~") or vim.fn.fnamemodify(item.path, ":t")
  local tags = {}
  if item.main then
    tags[#tags + 1] = "main"
  end
  if item.locked then
    tags[#tags + 1] = "locked"
  end
  if item.prunable then
    tags[#tags + 1] = "missing"
  end
  return {
    { item.current and "* " or "  ", "SnacksPickerGitBranchCurrent" },
    { ("%-34s"):format(item.name), item.current and "SnacksPickerGitBranchCurrent" or "SnacksPickerGitBranch" },
    { " " .. path, "Comment" },
    { #tags > 0 and ("  [" .. table.concat(tags, ", ") .. "]") or "", "DiagnosticWarn" },
  }
end

-- move nvim (working directory + file tree) to another worktree
local function switch(path)
  local explorer = Snacks.picker.get({ source = "explorer" })[1]
  if explorer then
    explorer:close()
  end
  vim.cmd.cd(vim.fn.fnameescape(path))
  vim.notify("Now in " .. vim.fn.fnamemodify(path, ":~"), vim.log.levels.INFO, { title = "Worktree" })
  if explorer then
    vim.schedule(function()
      Snacks.explorer({ cwd = path })
    end)
  end
  vim.schedule(function()
    require("utils.worktree_panel").refresh()
  end)
end

-- default folder for a new worktree: <repo>-worktrees/<branch> next to the repo
local function default_path(branch)
  local main = list()[1]
  local root = main and main.path or vim.fn.getcwd()
  local name = branch:gsub("/", "-")
  return vim.fn.fnamemodify(root, ":h") .. "/" .. vim.fn.fnamemodify(root, ":t") .. "-worktrees/" .. name
end

---@param on_done? fun() called after the worktree was added
local function add(on_done)
  vim.ui.input({ prompt = "Branch for the new worktree (existing or new): " }, function(branch)
    if not branch or branch == "" then
      return
    end
    vim.ui.input({ prompt = "Folder: ", default = default_path(branch) }, function(path)
      if not path or path == "" then
        return
      end
      local _, has_branch = git({ "show-ref", "--verify", "--quiet", "refs/heads/" .. branch })
      local args = has_branch and { "worktree", "add", path, branch } or { "worktree", "add", "-b", branch, path }
      local out, ok = git(args)
      notify(out, ok, "git worktree add")
      if on_done then
        on_done()
      end
    end)
  end)
end

---@param on_done? fun() called after the worktree was removed
local function remove(item, on_done)
  if not item then
    return
  end
  if item.main then
    vim.notify("The main worktree can't be removed", vim.log.levels.WARN)
    return
  end
  if item.current then
    vim.notify("Switch to another worktree before removing this one", vim.log.levels.WARN)
    return
  end
  local msg = ("Remove the worktree %s (%s)? The branch is kept."):format(vim.fn.fnamemodify(item.path, ":~"), item.name)
  Snacks.picker.util.confirm(msg, function()
    local out, ok = git({ "worktree", "remove", item.path })
    notify(#out > 0 and out or { "Removed " .. item.path }, ok, "git worktree remove")
    if on_done then
      on_done()
    end
  end)
end

M.list, M.switch, M.add, M.remove = list, switch, add, remove

-- menu version (the side panel is in utils/worktree_panel.lua)
function M.open()
  local _, in_repo = git({ "rev-parse", "--git-dir" })
  if not in_repo then
    vim.notify("Not in a git repository", vim.log.levels.WARN)
    return
  end
  Snacks.picker.pick({
    title = "Worktrees   Enter: switch  Ctrl-a: add  Ctrl-x: remove",
    finder = list,
    format = format,
    layout = { preset = "select" },
    sort = { fields = { "idx" } },
    confirm = function(picker, item)
      picker:close()
      if item and not item.current then
        switch(item.path)
      end
    end,
    actions = {
      worktree_add = function(picker)
        add(function()
          picker:find()
        end)
      end,
      worktree_remove = function(picker, item)
        remove(item, function()
          picker:find()
        end)
      end,
    },
    win = {
      input = {
        keys = {
          ["<c-a>"] = { "worktree_add", mode = { "n", "i" } },
          ["<c-x>"] = { "worktree_remove", mode = { "n", "i" } },
        },
      },
    },
  })
end

return M
