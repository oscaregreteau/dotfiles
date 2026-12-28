-- Show who last changed the current line, as virtual text at the end of the line
return {
  {
    "f-person/git-blame.nvim",
    event = "VeryLazy",
    opts = {
      enabled = true,
      message_template = "  <author>, <date> - <summary>",
      message_when_not_committed = "  Not committed yet",
      date_format = "%r",
      delay = 1000,
    },
    keys = {
      { "<leader>uB", "<cmd>GitBlameToggle<cr>", desc = "Toggle Inline Git Blame" },
    },
  },
}
