-- Space t: quick terminal at the bottom (git commit, push, ...), same key hides it.
-- LazyVim's test keys (Space t ...) move to Space T ... to free Space t.

-- "<leader>t..." -> "<leader>T..."
local function move_test_keys(_, keys)
  for _, key in ipairs(keys or {}) do
    if type(key) == "table" and type(key[1]) == "string" then
      key[1] = key[1]:gsub("^<leader>t", "<leader>T")
    end
  end
  return keys
end

return {
  { "nvim-neotest/neotest", optional = true, keys = move_test_keys },
  { "mfussenegger/nvim-dap", optional = true, keys = move_test_keys },
  {
    "folke/which-key.nvim",
    opts = { spec = { { "<leader>T", group = "test" } } },
  },
  {
    "folke/snacks.nvim",
    keys = {
      {
        "<leader>t",
        function()
          require("utils.terminal").toggle()
        end,
        desc = "Terminal (toggle)",
      },
    },
  },
}
