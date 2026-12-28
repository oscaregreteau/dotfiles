---@module 'snacks'

require("utils.git_status_view") -- defines the Git Status buttons

-- Click handler for the explorer's "collapse all" button
-- Deep folders: scroll the tree sideways just enough that the selected
-- folder's contents stay readable (at least ~20 characters of their names).
local function explorer_align(picker)
  local win = picker.list and picker.list.win and picker.list.win.win
  if not (win and vim.api.nvim_win_is_valid(win)) then
    return
  end
  local item = picker:current()
  local depth = 0
  local it = item and item.parent
  while it do
    depth = depth + 1
    it = it.parent
  end
  -- keep ~20 characters readable: of the children for an open folder, of the
  -- item itself otherwise (so collapsing a folder scrolls back).
  -- Each level is a 2-column tree guide, then the "> " marker.
  local level = (item and item.dir and item.open) and depth + 1 or depth
  local leftcol = math.max(0, level * 2 + 2 + 20 - vim.api.nvim_win_get_width(win))
  vim.api.nvim_win_call(win, function()
    -- Neovim scrolls back to keep the cursor visible: put it on the last
    -- character of the name (the tree guides are virtual text before it)
    local row = vim.api.nvim_win_get_cursor(win)[1]
    local line = vim.api.nvim_buf_get_lines(0, row - 1, row, false)[1] or ""
    vim.api.nvim_win_set_cursor(win, { row, math.max(0, #line - 1) })
    if vim.fn.winsaveview().leftcol ~= leftcol then
      vim.fn.winrestview({ leftcol = leftcol })
    end
  end)
end

function _G.ExplorerCollapseAll()
  local picker = Snacks.picker.get({ source = "explorer" })[1]
  if picker then
    picker:action("explorer_close_all")
  end
end

return {
  "folke/snacks.nvim",
  lazy = false,
  ---@type snacks.Config
  opts = {
    debug = { enabled = true },
    explorer = { enabled = true },
    notifier = { enabled = true },
    rename = { enabled = true },
    gitbrowse = { enabled = true },
    -- macOS Terminal has no inline-image protocol
    image = { enabled = false },
    picker = {
      enabled = true,
      sources = {
        -- Space g s: readable status list; Tab or a stages / unstages a file
        git_status = {
          title = "Git Status   Tab/a: stage/unstage",
          ignored = false, -- don't list git-ignored files (caches, venvs, ...)
          format = function(item)
            return require("utils.git_status_view").format(item)
          end,
          on_show = function()
            require("utils.git_status_view").patch_preview()
          end,
          on_change = function()
            vim.cmd.redrawstatus({ bang = true }) -- update the buttons for the new file
          end,
          win = {
            list = {
              keys = { ["a"] = "git_stage", ["<Tab>"] = "git_stage" },
              -- clickable [+ stage] / [- unstage] and [x discard] buttons
              wo = { winbar = "%{%v:lua.GitStatusBar()%}" },
            },
            preview = {
              keys = { ["a"] = "git_stage", ["<Tab>"] = "git_stage" },
            },
          },
        },
        explorer = {
          win = {
            list = {
              wo = {
                winbar = "%=%#Comment#%@v:lua.ExplorerCollapseAll@[-] collapse all%X ",
                scrolloff = 0, -- lets an opened folder sit on the very first line
              },
            },
          },
          -- VSCode-like git History panel under the file tree,
          -- and a clickable "collapse all" button above it (or press Z)
          on_show = function(picker)
            -- re-apply the sideways scroll after every redraw of the tree
            local list = picker.list
            -- and when a folder is opened, scroll it to the top of the tree
            -- so that its contents are fully visible below it
            local render = list.render
            local was_open, busy = {}, false
            list.render = function(self, ...)
              render(self, ...)
              local item = picker:current()
              if item and item.dir and not busy then
                if item.open and not was_open[item.file] then
                  busy = true
                  self:_scroll(self.cursor, true, true)
                  busy = false
                end
                was_open[item.file] = item.open
              end
              explorer_align(picker)
            end
            vim.schedule(function()
              require("utils.git_sidebar").open(picker.layout.root.win, picker:cwd())
              require("utils.worktree_panel").open() -- worktrees, left of the tree
            end)
          end,
          on_change = function(picker)
            explorer_align(picker)
          end,
          on_close = function()
            require("utils.git_sidebar").close()
            require("utils.worktree_panel").close()
          end,
        },
      },
      -- Include hidden and gitignored files everywhere by default
      hidden = true,
      ignored = true,
      -- ...but never show these noisy folders
      exclude = {
        ".venv",
        "node_modules",
        ".git",
        "__pycache__",
        ".mypy_cache",
        ".ruff_cache",
        ".pytest_cache",
        ".DS_Store",
      },
      win = {
        input = {
          keys = {
            ["<C-n>"] = { "preview_scroll_down", mode = { "i", "n" } },
            ["<C-p>"] = { "preview_scroll_up", mode = { "i", "n" } },
          },
        },
      },
    },
  },
  -- Tip: in grep, press <C-g> to toggle live mode.
  -- Type `lua$` to filter for lua files, <C-g> again to go back.
  keys = {
    --
    -- Git
    --
    {
      "<leader>gR",
      function()
        Snacks.gitbrowse()
      end,
      desc = "Browse Git Repo",
    },
    {
      "<leader>gg",
      function()
        Snacks.terminal("lazygit")
      end,
      desc = "Open Lazygit",
    },
    --
    -- Pickers
    --
    {
      "<leader><leader>",
      function()
        Snacks.picker.smart({ hidden = true, ignored = true, filter = { cwd = true } })
      end,
      desc = "Find Files (Smart)",
    },
    {
      "<leader>ff",
      function()
        Snacks.picker.files({ hidden = true, ignored = true })
      end,
      desc = "Find Files",
    },
    {
      "<leader>sg",
      function()
        Snacks.picker.grep({ hidden = true, ignored = true })
      end,
      desc = "Grep",
    },
    {
      "<leader>sw",
      function()
        Snacks.picker.grep_word({ hidden = true, ignored = true })
      end,
      desc = "Grep Word Under Cursor",
    },
    {
      "<leader>fc",
      function()
        Snacks.picker.files({ cwd = vim.fn.stdpath("config"), hidden = true })
      end,
      desc = "Find Config File",
    },
  },
}
