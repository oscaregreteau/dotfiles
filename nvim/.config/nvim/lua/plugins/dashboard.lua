-- Start screen: replace "Projects" (p) by "Open Folder" (o), which asks for a
-- folder path (Tab completes it), moves nvim there and opens the file tree.

local function open_folder()
  vim.ui.input({
    prompt = "Open folder (e.g. ~/Projects/my-app): ",
    completion = "dir",
  }, function(path)
    path = path and vim.trim(path) or ""
    if path == "" then
      return
    end
    -- accept "~/x", "/abs/x", and paths relative to the current folder or to ~
    local dir
    for _, candidate in ipairs({ vim.fn.expand(path), vim.fn.expand("~/" .. path) }) do
      local full = vim.fn.fnamemodify(candidate, ":p"):gsub("/$", "")
      if vim.fn.isdirectory(full) == 1 then
        dir = full
        break
      end
    end
    if not dir then
      vim.notify("Not a folder: " .. path, vim.log.levels.ERROR)
      return
    end
    local explorer = Snacks.picker.get({ source = "explorer" })[1]
    if explorer then
      explorer:close()
    end
    vim.cmd.cd(vim.fn.fnameescape(dir))
    vim.schedule(function()
      Snacks.explorer({ cwd = dir })
    end)
  end)
end

return {
  "folke/snacks.nvim",
  opts = function(_, opts)
    local keys = vim.tbl_get(opts, "dashboard", "preset", "keys")
    if type(keys) ~= "table" then
      return
    end
    local item = { icon = "", key = "o", desc = "Open Folder", action = open_folder }
    for i, key in ipairs(keys) do
      if key.key == "p" then
        keys[i] = item
        return
      end
    end
    table.insert(keys, 3, item)
  end,
}
