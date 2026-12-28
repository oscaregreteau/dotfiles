-- "Pull all": fetch, then fast-forward every local branch to its upstream.
-- Never merges or rebases: a branch that has its own commits is left alone.
--
-- Started from the [pull all] button on the status bar (see
-- statusline_clicks.lua) or with P in the git History panel.

local M = {}

local pulling = false

local function run(cwd, args)
  local res = vim.system(vim.list_extend({ "git", "-C", cwd }, args), { text = true }):wait()
  return res.code == 0, vim.trim((res.stderr or "") .. (res.stdout or ""))
end

local function update_branches(cwd)
  local updated, diverged, gone, failed = {}, {}, {}, {}
  local _, refs_out = run(cwd, {
    "for-each-ref",
    "refs/heads",
    "--format=%(refname:short)%09%(upstream)%09%(upstream:track)%09%(worktreepath)",
  })
  for line in refs_out:gmatch("[^\n]+") do
    local branch, upstream, track, wt = line:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t?(.*)$")
    if branch and upstream ~= "" then
      if track:find("gone") then
        gone[#gone + 1] = branch
      elseif track:find("behind") and track:find("ahead") then
        diverged[#diverged + 1] = branch
      elseif track:find("behind") then
        local ok, msg
        if wt ~= "" then
          -- checked out (here or in another worktree): fast-forward its files too
          ok, msg = run(wt, { "merge", "--ff-only", "--quiet", upstream })
        else
          ok, msg = run(cwd, { "fetch", "--quiet", ".", upstream .. ":refs/heads/" .. branch })
        end
        if ok then
          updated[#updated + 1] = branch
        else
          failed[#failed + 1] = branch .. ": " .. (msg:match("[^\n]+") or "error")
        end
      end
    end
  end
  return updated, diverged, gone, failed
end

local function report(updated, diverged, gone, failed)
  local lines = {}
  local function add(title, items)
    if #items > 0 then
      lines[#lines + 1] = title .. "\n  " .. table.concat(items, "\n  ")
    end
  end
  add("Updated:", updated)
  add("Not updated, has its own commits (pull it by hand):", diverged)
  add("Remote branch deleted:", gone)
  add("Failed:", failed)
  if #lines == 0 then
    lines = { "All local branches are up to date" }
  end
  local level = #failed > 0 and vim.log.levels.WARN or vim.log.levels.INFO
  vim.notify(table.concat(lines, "\n"), level, { title = "Pull all branches" })
end

local function set_pulling(value)
  pulling = value
  pcall(function()
    require("lualine").refresh({ place = { "statusline" } })
  end)
end

-- is `dir` in a git repository with at least one commit? Cached per folder,
-- because the status bar asks on every redraw.
local repo_cache = {}
local function is_repo(dir)
  if repo_cache[dir] == nil then
    vim.fn.system({ "git", "-C", dir, "rev-parse", "--verify", "--quiet", "HEAD" })
    repo_cache[dir] = vim.v.shell_error == 0
  end
  return repo_cache[dir]
end
vim.api.nvim_create_autocmd({ "DirChanged", "FocusGained" }, {
  group = vim.api.nvim_create_augroup("git_pull_all", { clear = true }),
  callback = function()
    repo_cache = {}
  end,
})

-- text of the status bar button (hidden outside a git repository)
function M.label()
  if not pulling and not is_repo(vim.fn.getcwd()) then
    return ""
  end
  return pulling and "[pulling...]" or "[pull all]"
end

---@param cwd? string repository folder (default: current directory)
function M.run(cwd)
  if pulling then
    return
  end
  cwd = cwd or vim.fn.getcwd()
  set_pulling(true)
  vim.system({ "git", "-C", cwd, "fetch", "--all", "--prune", "--quiet" }, { text = true }, function(res)
    vim.schedule(function()
      if res.code ~= 0 then
        set_pulling(false)
        vim.notify(vim.trim(res.stderr or ""), vim.log.levels.ERROR, { title = "git fetch --all" })
        return
      end
      report(update_branches(cwd))
      set_pulling(false)
      vim.cmd("checktime")
      require("utils.git_sidebar").refresh()
    end)
  end)
end

return M
