-- No Nerd Font needed: replace every icon glyph with plain text so the UI
-- renders cleanly with a regular font (e.g. Menlo in macOS Terminal).

local function blank(tbl)
  local ret = {}
  for k in pairs(tbl) do
    ret[k] = ""
  end
  return ret
end

return {
  -- LazyVim's shared icons (diagnostics, git, dap, completion kinds, ...)
  {
    "LazyVim/LazyVim",
    opts = function(_, opts)
      -- LazyVim isn't set up yet, so this returns its default icons
      local defaults = require("lazyvim.config").icons
      opts.icons = {
        misc = { dots = "..." },
        ft = blank(defaults.ft),
        dap = {
          Stopped = { "> ", "DiagnosticWarn", "DapStoppedLine" },
          Breakpoint = "B ",
          BreakpointCondition = "C ",
          BreakpointRejected = { "R ", "DiagnosticError" },
          LogPoint = "L ",
        },
        diagnostics = { Error = "E ", Warn = "W ", Hint = "H ", Info = "I " },
        git = { added = "+", modified = "~", removed = "-" },
        kinds = blank(defaults.kinds),
      }
    end,
  },

  -- Fallback for anything still asking for a file icon: a plain letter
  { "nvim-mini/mini.icons", opts = { style = "ascii" } },

  {
    "folke/snacks.nvim",
    opts = function(_, opts)
      local kinds = blank(require("lazyvim.config").icons.kinds)
      opts.picker = vim.tbl_deep_extend("force", opts.picker or {}, {
        prompt = "> ",
        icons = {
          files = { enabled = false, dir = "> ", dir_open = "v ", file = "  " },
          keymaps = { nowait = "! " },
          undo = { saved = "S " },
          ui = { live = "~ ", selected = "* ", unselected = "  " },
          git = {
            commit = "",
            staged = "+",
            added = "A",
            deleted = "D",
            ignored = "!",
            modified = "M",
            renamed = "R",
            unmerged = "U",
            untracked = "?",
          },
          diagnostics = { Error = "E ", Warn = "W ", Hint = "H ", Info = "I " },
          lsp = { unavailable = "-", enabled = "on ", disabled = "off ", attached = "* " },
          kinds = kinds,
        },
        sources = {
          explorer = {
            -- "> folder" / "v folder" instead of folder icons
            format = function(item, picker)
              local F = Snacks.picker.format
              local ret = {}
              if item.parent then
                vim.list_extend(ret, F.tree(item, picker))
              end
              if item.status then
                vim.list_extend(ret, F.file_git_status(item, picker))
              end
              if item.severity then
                vim.list_extend(ret, F.severity(item, picker))
              end
              local marker = item.dir and (item.open and "v " or "> ") or "  "
              ret[#ret + 1] = { marker, "SnacksPickerDirectory", virtual = true }
              vim.list_extend(ret, F.filename(item, picker))
              return ret
            end,
          },
        },
      })
      -- text prompts (Open folder, new branch name, ...)
      opts.input = vim.tbl_deep_extend("force", opts.input or {}, { icon = "* " })
      opts.notifier = vim.tbl_deep_extend("force", opts.notifier or {}, {
        icons = { error = "E ", warn = "W ", info = "I ", debug = "D ", trace = "T " },
      })
      local keys = vim.tbl_get(opts, "dashboard", "preset", "keys")
      if type(keys) == "table" then
        for _, key in ipairs(keys) do
          key.icon = ""
        end
      end
    end,
  },

  {
    "nvim-lualine/lualine.nvim",
    opts = function(_, opts)
      opts.options = opts.options or {}
      opts.options.section_separators = { left = "", right = "" }
      -- show the status bar everywhere, the start screen included
      opts.options.disabled_filetypes = { statusline = {} }
      opts.options.component_separators = { left = "", right = "" }
      local s = opts.sections or {}
      -- clicking the branch / MR number: see lua/utils/statusline_clicks.lua
      require("utils.statusline_clicks")
      s.lualine_b = {
        { "branch", icon = "" },
        -- MR/PR number of the branch
        {
          function()
            return require("utils.mr_status").get()
          end,
        },
      }
      -- right side: no diff counts, position or clock
      s.lualine_x = {}
      -- clickable button: fast-forward every local branch (see utils/git_pull_all.lua)
      s.lualine_y = {
        function()
          return require("utils.git_pull_all").label()
        end,
      }
      -- clickable button that opens / hides the terminal (see statusline_clicks.lua)
      s.lualine_z = { function() return "[terminal]" end }
      if s.lualine_c then
        -- LazyVim's order: root_dir, diagnostics, filetype icon, pretty_path, ...
        local c = {}
        local after_filetype = false
        for i, comp in ipairs(s.lualine_c) do
          if i == 1 then
            c[#c + 1] = LazyVim.lualine.root_dir({ icon = "" })
          elseif type(comp) == "table" and comp[1] == "filetype" then
            after_filetype = true -- drop the filetype icon
          elseif after_filetype then
            after_filetype = false
            c[#c + 1] = { LazyVim.lualine.pretty_path({ readonly_icon = " [RO]" }) }
          else
            c[#c + 1] = comp
          end
        end
        s.lualine_c = c
      end
    end,
  },

  {
    "akinsho/bufferline.nvim",
    opts = {
      options = {
        show_buffer_icons = false,
        show_buffer_close_icons = false,
        show_close_icon = false,
        buffer_close_icon = "x",
        close_icon = "x",
        modified_icon = "+",
        left_trunc_marker = "<",
        right_trunc_marker = ">",
      },
    },
  },

  {
    "folke/which-key.nvim",
    opts = {
      icons = {
        mappings = false,
        breadcrumb = ">",
        separator = "->",
        group = "+",
        ellipsis = "...",
        keys = {
          Up = "Up ",
          Down = "Down ",
          Left = "Left ",
          Right = "Right ",
          C = "C-",
          M = "M-",
          D = "D-",
          S = "S-",
          CR = "CR ",
          Esc = "Esc ",
          ScrollWheelDown = "ScrollDown ",
          ScrollWheelUp = "ScrollUp ",
          NL = "NL ",
          BS = "BS ",
          Space = "Space ",
          Tab = "Tab ",
          F1 = "F1",
          F2 = "F2",
          F3 = "F3",
          F4 = "F4",
          F5 = "F5",
          F6 = "F6",
          F7 = "F7",
          F8 = "F8",
          F9 = "F9",
          F10 = "F10",
          F11 = "F11",
          F12 = "F12",
        },
      },
    },
  },

  {
    "folke/noice.nvim",
    optional = true,
    opts = {
      cmdline = {
        format = {
          cmdline = { icon = ">" },
          search_down = { icon = "/" },
          search_up = { icon = "?" },
          filter = { icon = "$" },
          lua = { icon = "lua" },
          help = { icon = "help" },
          input = { icon = ">" },
        },
      },
      format = {
        level = { icons = { error = "E", warn = "W", info = "I" } },
      },
    },
  },

  {
    "folke/trouble.nvim",
    optional = true,
    opts = function(_, opts)
      opts.icons = vim.tbl_deep_extend("force", opts.icons or {}, {
        indent = { fold_open = "v ", fold_closed = "> " },
        folder_closed = "> ",
        folder_open = "v ",
        kinds = blank(require("lazyvim.config").icons.kinds),
      })
    end,
  },

  {
    "folke/todo-comments.nvim",
    optional = true,
    opts = {
      keywords = {
        FIX = { icon = "! " },
        TODO = { icon = "* " },
        HACK = { icon = "! " },
        WARN = { icon = "W " },
        PERF = { icon = "P " },
        NOTE = { icon = "N " },
        TEST = { icon = "T " },
      },
    },
  },

  {
    "MeanderingProgrammer/render-markdown.nvim",
    optional = true,
    opts = {
      heading = { icons = { "# ", "## ", "### ", "#### ", "##### ", "###### " } },
      checkbox = { unchecked = { icon = "[ ] " }, checked = { icon = "[x] " } },
      code = { language_icon = false },
      link = { enabled = false },
    },
  },
}
