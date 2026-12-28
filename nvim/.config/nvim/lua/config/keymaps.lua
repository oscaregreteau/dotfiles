-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

vim.g.mapleader = " "
local keymap = vim.keymap

-- Movement
keymap.set({ "n", "v" }, "J", "5jzz", { desc = "Move down 5 rows" })
keymap.set({ "n", "v" }, "K", "5kzz", { desc = "Move up 5 rows" })
keymap.set({ "n", "v" }, "<C-j>", "5kzz", { desc = "Move up 5 rows" })

-- Better beginning/end of line
keymap.set({ "n", "v" }, "H", "^", { desc = "Go to first non-blank character" })
keymap.set({ "n", "v" }, "L", "$", { desc = "Go to end of line" })

-- Stay centered when jumping
keymap.set("n", "<C-d>", "<C-d>zz", { desc = "Scroll down and center" })
keymap.set("n", "<C-u>", "<C-u>zz", { desc = "Scroll up and center" })
keymap.set("n", "n", "nzzzv", { desc = "Next search result centered" })
keymap.set("n", "N", "Nzzzv", { desc = "Prev search result centered" })

-- Better indenting in visual mode (stay in visual)
keymap.set("v", "<", "<gv", { desc = "Indent left and reselect" })
keymap.set("v", ">", ">gv", { desc = "Indent right and reselect" })

-- Move lines up/down in visual mode
keymap.set("v", "<A-j>", ":m '>+1<CR>gv=gv", { desc = "Move selection down" })
keymap.set("v", "<A-k>", ":m '<-2<CR>gv=gv", { desc = "Move selection up" })

-- Buffers
keymap.set("n", "<Tab>", "<cmd>bnext<cr>", { desc = "Next buffer" })
keymap.set("n", "<S-Tab>", "<cmd>bprev<cr>", { desc = "Prev buffer" })

-- Utils
keymap.set("n", "<leader>cx", "<cmd>source %<cr>", { desc = "Source Current File" })
keymap.set("n", "<leader>zz", function()
  require("llm").llm_with_picker()
end, { desc = "Start LLM Chat" })

-- Comment block
keymap.set({ "n", "v" }, "<leader>cb", function()
  require("utils.comment_block").comment_block()
end, { desc = "Create/wrap comment block" })

-- Debugger
keymap.set("n", "<leader>db", "<cmd>DapToggleBreakpoint<cr>", { desc = "Toggle Breakpoint" })
keymap.set("n", "<leader>dc", "<cmd>DapContinue<cr>", { desc = "Start/Continue Debugger" })
keymap.set("n", "<leader>do", "<cmd>DapStepOver<cr>", { desc = "Step Over" })
keymap.set("n", "<leader>di", "<cmd>DapStepInto<cr>", { desc = "Step Into" })
keymap.set("n", "<leader>dt", "<cmd>DapTerminate<cr>", { desc = "Terminate Debugger" })

-- Git worktrees side panel (left of the file tree): show / hide
keymap.set("n", "<leader>gw", function()
  require("utils.worktree_panel").toggle()
end, { desc = "Git Worktrees panel" })
