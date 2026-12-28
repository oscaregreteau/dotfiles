-- Merge request / pull request number of the current branch, for the statusline.
--   GitLab -> "!1234" (via glab), GitHub -> "#123" (via gh)
-- Looked up in the background and cached per repo+branch for 5 minutes.
-- Click it in the statusline to open the MR/PR in the browser.

local M = {}

local TTL = 5 * 60 -- seconds
local cache = {} -- key -> { text = string|nil, number = string|nil, cli = string, time = number }
local pending = {}

local heads = {} -- dir -> { root, branch, time }: avoid running git on every redraw

local function repo_and_branch()
  local dir = vim.fn.expand("%:p:h")
  if dir == "" or vim.fn.isdirectory(dir) == 0 then
    dir = vim.fn.getcwd()
  end
  local memo = heads[dir]
  if memo and os.time() - memo.time < 5 then
    return memo.root, memo.branch
  end
  local root = vim.fs.root(dir, ".git")
  local branch
  if root then
    local res = vim.system({ "git", "-C", root, "branch", "--show-current" }, { text = true }):wait()
    branch = vim.trim(res.stdout or "")
    if branch == "" then
      root, branch = nil, nil
    end
  end
  heads[dir] = { root = root, branch = branch, time = os.time() }
  return root, branch
end

local function fetch(key, root, branch)
  if pending[key] then
    return
  end
  local remote = vim.system({ "git", "-C", root, "remote", "get-url", "origin" }, { text = true }):wait()
  local url = vim.trim(remote.stdout or "")
  local cmd, cli, prefix
  if url:find("github%.com") and vim.fn.executable("gh") == 1 then
    cli, prefix = "gh", "#"
    cmd = { "gh", "pr", "list", "--head", branch, "--state", "open", "--json", "number", "--limit", "1" }
  elseif vim.fn.executable("glab") == 1 and url ~= "" then
    cli, prefix = "glab", "!"
    cmd = { "glab", "mr", "list", "--source-branch", branch, "-F", "json" }
  else
    cache[key] = { time = os.time() }
    return
  end
  pending[key] = true
  vim.system(cmd, { cwd = root, text = true, timeout = 15000 }, function(out)
    pending[key] = nil
    local number
    if out.code == 0 then
      local ok, data = pcall(vim.json.decode, out.stdout or "")
      if ok and type(data) == "table" and data[1] then
        number = tostring(data[1].iid or data[1].number or "")
      end
    end
    cache[key] = {
      number = number ~= "" and number or nil,
      text = number and number ~= "" and (prefix .. number) or nil,
      cli = cli,
      root = root,
      time = os.time(),
    }
    vim.schedule(function()
      pcall(function()
        require("lualine").refresh()
      end)
    end)
  end)
end

local function current()
  local root, branch = repo_and_branch()
  if not root then
    return
  end
  local key = root .. "@" .. branch
  local entry = cache[key]
  if not entry or os.time() - entry.time > TTL then
    fetch(key, root, branch)
  end
  return entry
end

-- statusline text, e.g. "!2229" (empty when there is no MR/PR)
function M.get()
  local entry = current()
  return entry and entry.text or ""
end

function M.open()
  local entry = current()
  if not (entry and entry.number) then
    return
  end
  local cmd = entry.cli == "gh" and { "gh", "pr", "view", entry.number, "--web" }
    or { "glab", "mr", "view", entry.number, "--web" }
  vim.system(cmd, { cwd = entry.root })
end

-- forget the cache when coming back to nvim or switching branch
vim.api.nvim_create_autocmd({ "FocusGained", "TermClose" }, {
  group = vim.api.nvim_create_augroup("mr_status", { clear = true }),
  callback = function()
    heads = {}
    for _, entry in pairs(cache) do
      entry.time = 0 -- refresh in the background, keep showing the old value meanwhile
    end
  end,
})

return M
