-- VSCode-like git History panel under the Snacks explorer.
--
-- Shows the commit graph of the current branch, its upstream and the default
-- branch (master/main). Commits are "+" markers on a continuous line, blue on
-- the current branch and magenta on master; one line per commit, with a
-- coloured "master" / "origin/master" label on the right where they are.
--
-- Opened/closed together with the explorer (see lua/plugins/snacks.lua).
-- Keys: <CR>/double-click open changes, right-click or m commit menu,
--       r refresh, P pull all branches (also [pull all] on the status bar), q close

local M = {}

local state = {
  cwd = nil,
  buf = nil,
  win = nil,
}

local HEIGHT = 0.4 -- share of the sidebar height
local ns = vim.api.nvim_create_namespace("git_sidebar")

-- ANSI colour -> highlight group (git draws lanes with these colours)
local PALETTE = {
  [31] = "#f7768e", -- red
  [32] = "#9ece6a", -- green
  [33] = "#e0af68", -- yellow
  [34] = "#7aa2f7", -- blue
  [35] = "#bb9af7", -- magenta
  [36] = "#7dcfff", -- cyan
  [37] = "#c0caf5", -- white
  [90] = "#6b7089", -- grey
  [91] = "#ff9e64", -- bright red / orange
  [92] = "#73daca", -- bright green
  [93] = "#ffd866", -- bright yellow
  [94] = "#2ac3de", -- bright blue
  [95] = "#ff7eb6", -- bright magenta / pink
  [96] = "#b4f9f8", -- bright cyan
}

local function set_hl()
  for code, color in pairs(PALETTE) do
    vim.api.nvim_set_hl(0, "GitSide" .. code, { fg = color })
    vim.api.nvim_set_hl(0, "GitSide" .. code .. "Bold", { fg = color, bold = true })
  end
  -- commit markers: current branch (blue) vs default branch (magenta), like VSCode
  vim.api.nvim_set_hl(0, "GitSideBranch", { fg = PALETTE[34], bold = true })
  vim.api.nvim_set_hl(0, "GitSideBase", { fg = PALETTE[35], bold = true })
  vim.api.nvim_set_hl(0, "GitSideTitle", { link = "Title", default = true })
end

local function git(args)
  local cmd = vim.list_extend({ "git", "-C", state.cwd or vim.fn.getcwd() }, args)
  local out = vim.fn.systemlist(cmd)
  return out, vim.v.shell_error == 0
end

local function ref_exists(ref)
  local _, ok = git({ "rev-parse", "--verify", "--quiet", ref })
  return ok
end

-- HEAD, its upstream, and the default branch (local + remote)
local function refs()
  state.default_ref = nil
  local list = { "HEAD" }
  local upstream, ok = git({ "rev-parse", "--abbrev-ref", "@{upstream}" })
  if ok and upstream[1] then
    list[#list + 1] = upstream[1]
  end
  local default
  local origin_head, has_origin = git({ "symbolic-ref", "--short", "refs/remotes/origin/HEAD" })
  if has_origin and origin_head[1] then
    list[#list + 1] = origin_head[1] -- e.g. origin/master
    state.default_ref = origin_head[1]
    default = origin_head[1]:gsub("^origin/", "")
  else
    for _, name in ipairs({ "master", "main" }) do
      if ref_exists(name) then
        default = name
        break
      end
    end
  end
  if default and ref_exists(default) then
    list[#list + 1] = default
    state.default_ref = state.default_ref or default
  end
  return list
end

-- Strip ANSI escapes, returning plain text + highlight ranges
local function parse_ansi(line)
  local text, hls = {}, {}
  local col, fg, bold = 0, nil, false
  local i = 1
  while i <= #line do
    local s, e, codes = line:find("^\27%[([%d;]*)m", i)
    if s then
      for code in (codes == "" and "0" or codes):gmatch("%d+") do
        code = tonumber(code)
        if code == 0 then
          fg, bold = nil, false
        elseif code == 1 then
          bold = true
        elseif code == 22 then
          bold = false
        elseif code == 39 then
          fg = nil
        elseif PALETTE[code] then
          fg = code
        end
      end
      i = e + 1
    else
      local next_esc = line:find("\27", i, true) or (#line + 1)
      local chunk = line:sub(i, next_esc - 1)
      text[#text + 1] = chunk
      if fg then
        hls[#hls + 1] = { col, col + #chunk, "GitSide" .. fg .. (bold and "Bold" or "") }
      end
      col = col + #chunk
      i = next_esc
    end
  end
  return table.concat(text), hls
end

-- Graph characters -> continuous box-drawing lines
local GRAPH = { ["|"] = "│", ["/"] = "╱", ["\\"] = "╲" }

-- Branch/tag names drawn as coloured "pills" on the right, like VSCode
local PILL = {
  head = { fg = "#000000", bg = "#7aa2f7", bold = true }, -- current branch
  remote_same = { fg = "#000000", bg = "#bb9af7", bold = true }, -- its remote, same commit
  remote = { fg = "#000000", bg = "#ff9e64", bold = true }, -- other remote branches
  branch = { fg = "#000000", bg = "#9ece6a", bold = true }, -- other local branches
  tag = { fg = "#000000", bg = "#e0af68", bold = true },
}

local function set_pill_hl()
  for kind, spec in pairs(PILL) do
    vim.api.nvim_set_hl(0, "GitSidePill_" .. kind, spec)
  end
  vim.api.nvim_set_hl(0, "GitSideHeadSubject", { bold = true })
end

local function shorten(str, max)
  if vim.fn.strdisplaywidth(str) <= max then
    return str
  end
  return vim.fn.strcharpart(str, 0, max - 1) .. "…"
end

-- "%D" decorations -> pills, only for the default branch (master / origin/master).
-- When master and origin/master sit on the same commit, only origin/master is shown.
local function parse_refs(deco)
  local pills = {}
  local default = state.default_ref and state.default_ref:gsub("^[^/]+/", "")
  if deco == "" or not default then
    return pills
  end
  local local_pill, has_remote = nil, false
  for ref in deco:gmatch("[^,]+") do
    ref = vim.trim(ref):gsub("^HEAD %-> ", "")
    local remote, name = ref:match("^([^/]+)/(.+)$")
    if ref == default then
      local_pill = { " " .. ref .. " ", "GitSidePill_branch" }
    elseif remote and state.remotes[remote] and name == default then
      has_remote = true
      pills[#pills + 1] = { " " .. ref .. " ", "GitSidePill_remote" }
    end
  end
  if local_pill and not has_remote then
    table.insert(pills, 1, local_pill)
  end
  return pills
end

-- run git (slow): only on refresh, never on resize
local function fetch()
  state.remotes = {}
  for _, r in ipairs(git({ "remote" })) do
    state.remotes[r] = true
  end

  local args = {
    "log",
    "--graph",
    "--color=always",
    "--max-count=200",
    "--date-order",
    -- hash (hidden, kept for actions) | decorations | subject
    "--format=%h%x1f%D%x1f%s",
  }
  local out, ok = git(vim.list_extend(args, refs()))
  -- commits only on the current branch (not yet in master)
  local own = {}
  if ok and state.default_ref then
    for _, h in ipairs(git({ "rev-list", "--max-count=1000", state.default_ref .. "..HEAD" })) do
      own[h:sub(1, 7)] = true
    end
  end
  state.data = {
    out = out,
    ok = ok,
    own = own,
    head_hash = (git({ "rev-parse", "--short=7", "HEAD" })[1] or ""):sub(1, 7),
    head_name = ok and git({ "rev-parse", "--abbrev-ref", "HEAD" })[1] or nil,
  }
end

-- lay out the cached git output for the current panel width (fast)
local last_width
local function draw()
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf) and state.data) then
    return
  end
  set_pill_hl()
  local out, ok, own, head_hash = state.data.out, state.data.ok, state.data.own, state.data.head_hash
  local width = (state.win and vim.api.nvim_win_is_valid(state.win)) and vim.api.nvim_win_get_width(state.win) or 40

  local lines, all_hls, all_pills = {}, {}, {}
  state.hashes = {}
  if not ok then
    lines = { " Not a git repository" }
  else
    local hash, mark_col, mark_hl
    for n, raw in ipairs(out) do
      local text, hls = parse_ansi(raw)
      local s, e, h, deco, subject = text:find("(%x+)\31([^\31]*)\31(.*)$")
      local graph_end = s and (s - 1) or #(text:match("^[%s|/\\_*]*") or "")
      if s then
        hash = h
        mark_col = nil
      end
      state.hashes[n] = hash

      -- graph: "*" -> "+", lines -> box drawing; the lane under a commit takes its colour
      local prefix = text:sub(1, graph_end)
      local new, starts, ends, overrides = {}, {}, {}, {}
      local pos = 0
      for i = 1, #prefix do
        local c = prefix:sub(i, i)
        local ch = c
        if c == "*" and s then
          ch = "+"
          mark_col = i
          mark_hl = own[hash:sub(1, 7)] and "GitSideBranch" or "GitSideBase"
          overrides[i] = mark_hl
        elseif GRAPH[c] then
          ch = GRAPH[c]
          if i == mark_col and c == "|" then
            overrides[i] = mark_hl
          end
        end
        starts[i], ends[i] = pos, pos + #ch
        new[#new + 1] = ch
        pos = pos + #ch
      end
      local mapped = {}
      for _, hl in ipairs(hls) do
        if hl[1] < graph_end then
          local first, last = hl[1] + 1, math.min(hl[2], graph_end)
          if not overrides[first] then
            mapped[#mapped + 1] = { starts[first], ends[last], hl[3] }
          end
        end
      end
      for i, group in pairs(overrides) do
        mapped[#mapped + 1] = { starts[i], ends[i], group }
      end

      local graph = table.concat(new)
      local line = graph
      if s then
        local pills = parse_refs(deco)
        local pills_w = 0
        for _, p in ipairs(pills) do
          pills_w = pills_w + vim.fn.strdisplaywidth(p[1]) + 1
        end
        local avail = width - vim.fn.strdisplaywidth(graph) - pills_w - 1
        local subj = avail >= 4 and shorten(subject, avail) or ""
        line = graph .. subj
        if hash:sub(1, 7) == head_hash then
          mapped[#mapped + 1] = { #graph, #line, "GitSideHeadSubject" }
        end
        local virt = {}
        for _, p in ipairs(pills) do
          virt[#virt + 1] = { " ", "Normal" }
          virt[#virt + 1] = p
        end
        all_pills[n] = virt
      end
      lines[n] = line
      all_hls[n] = mapped
    end
  end

  vim.bo[state.buf].modifiable = true
  vim.api.nvim_buf_set_lines(state.buf, 0, -1, false, lines)
  vim.bo[state.buf].modifiable = false
  vim.api.nvim_buf_clear_namespace(state.buf, ns, 0, -1)
  for n, hls in pairs(all_hls) do
    for _, h in ipairs(hls) do
      pcall(vim.api.nvim_buf_set_extmark, state.buf, ns, n - 1, h[1], { end_col = h[2], hl_group = h[3] })
    end
  end
  for n, virt in pairs(all_pills) do
    if #virt > 0 then
      vim.api.nvim_buf_set_extmark(state.buf, ns, n - 1, 0, { virt_text = virt, virt_text_pos = "right_align" })
    end
  end

  if state.win and vim.api.nvim_win_is_valid(state.win) then
    last_width = vim.api.nvim_win_get_width(state.win)
  end
end

local function render()
  if not (state.buf and vim.api.nvim_buf_is_valid(state.buf)) then
    return
  end
  fetch()
  draw()
end

-- coalesce bursts of events (save + focus + ...) into one refresh
local timer = vim.uv.new_timer()
function M.refresh()
  timer:stop()
  timer:start(150, 0, vim.schedule_wrap(render))
end

---------------------------------------------------------------------------
-- Commit actions (Enter, right-click menu, or "m")
---------------------------------------------------------------------------

local function after_change(out, ok, title)
  vim.notify(table.concat(out, "\n"), ok and vim.log.levels.INFO or vim.log.levels.ERROR, { title = title })
  vim.cmd("checktime")
  render()
end

-- show text (a commit, a diff) in the main code window
local function show_scratch(name, lines, ft)
  if state.win and vim.api.nvim_get_current_win() == state.win then
    vim.cmd("wincmd p")
  end
  if vim.bo[vim.api.nvim_get_current_buf()].buftype ~= "" then
    vim.cmd("botright vsplit")
  end
  local buf = vim.api.nvim_create_buf(false, true)
  vim.api.nvim_buf_set_name(buf, name .. "#" .. buf)
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = ft or "git"
  vim.bo[buf].bufhidden = "wipe"
  vim.api.nvim_win_set_buf(0, buf)
  vim.keymap.set("n", "q", "<cmd>bwipeout<cr>", { buffer = buf, desc = "Close" })
end

local function confirm(msg)
  return vim.fn.confirm(msg, "&Yes\n&No", 2) == 1
end

local function list(args)
  local out, ok = git(args)
  return ok and vim.tbl_filter(function(l)
    return l ~= ""
  end, out) or {}
end

local actions = {}

function actions.open_changes(hash)
  show_scratch("commit://" .. hash, git({ "show", "--stat", "--patch", hash }), "git")
end

function actions.checkout(hash)
  local branches = list({ "branch", "--all", "--format=%(refname:short)", "--points-at", hash })
  branches = vim.tbl_filter(function(b)
    return not b:match("/HEAD$") and b ~= "origin"
  end, branches)
  if #branches == 0 then
    vim.notify("No branch points at this commit: use Checkout (Detached)", vim.log.levels.WARN)
    return
  end
  vim.ui.select(branches, { prompt = "Checkout branch" }, function(branch)
    if not branch then
      return
    end
    local remote_name = branch:match("^[^/]+/(.+)$")
    local args = { "checkout", branch }
    if remote_name and #list({ "branch", "--list", remote_name }) == 0 and branch:match("^origin/") then
      args = { "checkout", "--track", branch } -- remote branch: create the local one
    end
    local out, ok = git(args)
    after_change(out, ok, "git checkout")
  end)
end

function actions.checkout_detached(hash)
  local out, ok = git({ "checkout", "--detach", hash })
  after_change(out, ok, "git checkout --detach")
end

function actions.create_branch(hash)
  vim.ui.input({ prompt = "New branch name: " }, function(name)
    if not name or name == "" then
      return
    end
    local out, ok = git({ "switch", "-c", name, hash })
    after_change(out, ok, "git switch -c")
  end)
end

function actions.create_tag(hash)
  vim.ui.input({ prompt = "New tag name: " }, function(name)
    if not name or name == "" then
      return
    end
    local out, ok = git({ "tag", name, hash })
    after_change(out, ok, "git tag")
  end)
end

function actions.delete_tag(hash)
  local tags = list({ "tag", "--points-at", hash })
  if #tags == 0 then
    vim.notify("No tag on this commit", vim.log.levels.WARN)
    return
  end
  vim.ui.select(tags, { prompt = "Delete tag (local only)" }, function(tag)
    if tag and confirm("Delete local tag '" .. tag .. "'?") then
      local out, ok = git({ "tag", "-d", tag })
      after_change(out, ok, "git tag -d")
    end
  end)
end

function actions.cherry_pick(hash)
  local subject = list({ "log", "-1", "--format=%s", hash })[1] or hash
  if confirm("Cherry-pick '" .. subject .. "' onto the current branch?") then
    local out, ok = git({ "cherry-pick", hash })
    after_change(out, ok, "git cherry-pick")
  end
end

function actions.compare_remote(hash)
  local upstream = list({ "rev-parse", "--abbrev-ref", "@{upstream}" })[1]
  if not upstream then
    vim.notify("The current branch has no remote branch", vim.log.levels.WARN)
    return
  end
  show_scratch("diff://" .. hash .. ".." .. upstream, git({ "diff", hash, upstream }), "diff")
end

function actions.compare_merge_base(hash)
  local base_ref = state.default_ref or "HEAD"
  local base = list({ "merge-base", hash, base_ref })[1]
  if not base then
    vim.notify("No merge base with " .. base_ref, vim.log.levels.WARN)
    return
  end
  show_scratch("diff://merge-base.." .. hash, git({ "diff", base, hash }), "diff")
end

function actions.compare_with(hash)
  local refs_list = list({ "for-each-ref", "--sort=-committerdate", "--format=%(refname:short)", "refs/heads", "refs/remotes", "refs/tags" })
  vim.ui.select(refs_list, { prompt = "Compare with" }, function(ref)
    if ref then
      show_scratch("diff://" .. hash .. ".." .. ref, git({ "diff", hash, ref }), "diff")
    end
  end)
end

function actions.copy_hash(hash)
  local full = list({ "rev-parse", hash })[1] or hash
  vim.fn.setreg("+", full)
  vim.notify("Copied " .. full)
end

function actions.copy_message(hash)
  local msg = git({ "log", "-1", "--format=%B", hash })
  vim.fn.setreg("+", vim.trim(table.concat(msg, "\n")))
  vim.notify("Copied the commit message")
end

local MENU = {
  { "Open Changes", "open_changes" },
  "-",
  { "Checkout", "checkout" },
  { "Checkout (Detached)", "checkout_detached" },
  "-",
  { "Create Branch...", "create_branch" },
  "-",
  { "Create Tag...", "create_tag" },
  { "Delete Tag", "delete_tag" },
  "-",
  { "Cherry Pick", "cherry_pick" },
  "-",
  { "Compare with Remote", "compare_remote" },
  { "Compare with Merge Base", "compare_merge_base" },
  { "Compare with...", "compare_with" },
  "-",
  { "Copy Commit Hash", "copy_hash" },
  { "Copy Commit Message", "copy_message" },
}

local function current_hash()
  return (state.hashes or {})[vim.api.nvim_win_get_cursor(0)[1]]
end

function M.action(name)
  local hash = current_hash()
  if hash and actions[name] then
    actions[name](hash)
  end
end

-- native right-click menu (the "]" prefix hides it from the menu bar)
local function define_menu()
  pcall(vim.cmd, "aunmenu ]GitCommit")
  local sep = 0
  for _, item in ipairs(MENU) do
    if item == "-" then
      sep = sep + 1
      vim.cmd(("nnoremenu ]GitCommit.-sep%d- <Nop>"):format(sep))
    else
      local label = item[1]:gsub("([ .\\|])", "\\%1")
      vim.cmd(("nnoremenu <silent> ]GitCommit.%s <Cmd>lua require('utils.git_sidebar').action('%s')<CR>"):format(label, item[2]))
    end
  end
end

local function right_click()
  local mouse = vim.fn.getmousepos()
  if mouse.winid == state.win and mouse.line > 0 then
    vim.api.nvim_set_current_win(state.win)
    vim.api.nvim_win_set_cursor(state.win, { mouse.line, 0 })
  end
  if current_hash() then
    vim.cmd("popup ]GitCommit")
  end
end

-- keyboard version of the menu
local function select_menu()
  if not current_hash() then
    return
  end
  local items = vim.tbl_filter(function(i)
    return i ~= "-"
  end, MENU)
  vim.ui.select(items, {
    prompt = "Commit",
    format_item = function(i)
      return i[1]
    end,
  }, function(item)
    if item then
      M.action(item[2])
    end
  end)
end

local function create_buf()
  local buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  vim.bo[buf].filetype = "git_sidebar_log"
  local map = function(lhs, fn, desc)
    vim.keymap.set("n", lhs, fn, { buffer = buf, nowait = true, desc = desc })
  end
  map("r", M.refresh, "Refresh")
  map("q", M.close, "Close history")
  map("<CR>", function()
    M.action("open_changes")
  end, "Open changes")
  map("<2-LeftMouse>", function()
    M.action("open_changes")
  end, "Open changes")
  map("m", select_menu, "Commit menu")
  map("P", function()
    require("utils.git_pull_all").run(state.cwd)
  end, "Pull all local branches")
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
  wo.winbar = ""
end

---@param root_win number the explorer's root split window
---@param cwd string
-- Watch .git for branch switches and new commits (HEAD, refs), from nvim,
-- lazygit or a terminal, and refresh the history when they change.
local function stop_watch()
  if state.watcher then
    state.watcher:stop()
    state.watcher:close()
    state.watcher = nil
  end
end

local function start_watch()
  stop_watch()
  local git_dir = git({ "rev-parse", "--absolute-git-dir" })[1]
  if not git_dir or vim.fn.isdirectory(git_dir) == 0 then
    return
  end
  local watcher = vim.uv.new_fs_event()
  if not watcher then
    return
  end
  watcher:start(git_dir, {}, function(err, filename)
    if not err and filename and (filename == "HEAD" or filename == "ORIG_HEAD" or filename == "packed-refs"
      or filename == "COMMIT_EDITMSG" or filename == "FETCH_HEAD") then
      vim.schedule(M.refresh)
    end
  end)
  state.watcher = watcher
end

function M.open(root_win, cwd)
  M.close()
  if not (root_win and vim.api.nvim_win_is_valid(root_win)) then
    return
  end
  -- no History panel outside a git repository (or in one without any commit)
  state.cwd = cwd
  if not ref_exists("HEAD") then
    return
  end
  set_hl()
  define_menu()
  local total = vim.api.nvim_win_get_height(root_win)
  state.buf = create_buf()
  state.win = vim.api.nvim_open_win(state.buf, false, {
    split = "below",
    win = root_win,
    height = math.max(5, math.floor(total * HEIGHT)),
  })
  setup_win(state.win)
  render()
  start_watch()
  -- splitting halves the explorer: give it back its share
  vim.api.nvim_win_set_height(root_win, total - math.max(5, math.floor(total * HEIGHT)) - 1)
end

function M.close()
  stop_watch()
  if state.win and vim.api.nvim_win_is_valid(state.win) then
    pcall(vim.api.nvim_win_close, state.win, true)
  end
  if state.buf and vim.api.nvim_buf_is_valid(state.buf) then
    pcall(vim.api.nvim_buf_delete, state.buf, { force = true })
  end
  state.win, state.buf = nil, nil
end

-- Right-click: global mapping, because the click usually comes from another
-- window (a buffer-local mapping would only work once History has the focus).
-- Elsewhere it falls back to Neovim's normal right-click menu.
vim.keymap.set("n", "<RightMouse>", function()
  local mouse = vim.fn.getmousepos()
  if state.win and mouse.winid == state.win then
    right_click()
  elseif require("utils.explorer_menu").handle(mouse) then
    return -- file explorer: New File / New Folder menu
  else
    vim.api.nvim_feedkeys(vim.keycode("<RightMouse>"), "n", false)
  end
end, { desc = "Right-click menu" })

local group = vim.api.nvim_create_augroup("git_sidebar", { clear = true })
vim.api.nvim_create_autocmd({ "FocusGained", "BufWritePost", "TermClose", "TermLeave", "ShellCmdPost" }, {
  group = group,
  callback = function()
    if state.buf then
      M.refresh()
    end
  end,
})
vim.api.nvim_create_autocmd("WinResized", {
  group = group,
  callback = function()
    if state.win and vim.api.nvim_win_is_valid(state.win)
      and vim.api.nvim_win_get_width(state.win) ~= last_width then
      vim.schedule(draw)
    end
  end,
})
-- keep the lane colours after a colorscheme change
vim.api.nvim_create_autocmd("ColorScheme", { group = group, callback = set_hl })

return M
