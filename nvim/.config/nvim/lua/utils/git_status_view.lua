-- A more readable Snacks "Git Status" picker (Space g s):
--   list   : "staged / not staged / new" + kind of change + file name, folder dimmed
--   preview: plain file title and hunk separators (no icons, no boxes)
-- Tab (or a) stages / unstages the file, from the list or the preview.

local M = {}

local KIND = {
  M = "modified",
  A = "added",
  D = "deleted",
  R = "renamed",
  C = "copied",
  U = "conflict",
  T = "type",
}

local function state_of(status)
  local x, y = status:sub(1, 1), status:sub(2, 2)
  if status == "??" then
    return "new", "SnacksPickerGitStatusUntracked", ""
  end
  if status == "!!" then
    return "ignored", "Comment", ""
  end
  if x == "U" or y == "U" or status == "AA" or status == "DD" then
    return "conflict", "DiagnosticError", "conflict"
  end
  if x ~= " " and y ~= " " then
    return "partly", "DiagnosticWarn", KIND[y] or KIND[x] or ""
  end
  if x ~= " " then
    return "staged", "DiagnosticOk", KIND[x] or ""
  end
  return "unstaged", "DiagnosticWarn", KIND[y] or ""
end

---@param item snacks.picker.Item
function M.format(item)
  local status = item.status or "  "
  local label, hl, kind = state_of(status)
  local path = item.rename and (item.rename .. " -> " .. item.file) or item.file
  local dir, name = path:match("^(.*)/([^/]+/?)$")
  return {
    { ("%-9s"):format(label), hl },
    { ("%-9s"):format(kind), "Comment" },
    { name or path, "SnacksPickerFile" },
    { dir and ("  " .. dir) or "", "Comment" },
  }
end

local patched = false
-- Simpler diff preview: "name  folder/" title, and "── context" hunk separators
function M.patch_preview()
  if patched then
    return
  end
  patched = true
  local D = require("snacks.picker.util.diff")
  D.format_block_header = function(ctx)
    local block = ctx.block
    local path = block.rename and (block.rename.from .. " -> " .. block.rename.to) or block.file
    local dir, name = path:match("^(.*/)([^/]+)$")
    return {
      { { " " .. (name or path), "Title" }, { dir and ("  " .. dir) or "", "Comment" } },
      {},
    }
  end
  D.format_hunk_header = function(parse)
    local header = { { " ── ", "Comment" } }
    Snacks.picker.highlight.extend(header, vim.deepcopy(parse.context or {}))
    return { {}, header }
  end
end

-- Clickable buttons above the list, for the selected file:
--   [+ stage] or [- unstage] (depending on its status)   [x discard]
local function picker()
  return Snacks.picker.get({ source = "git_status" })[1]
end

function _G.GitStatusStage()
  local p = picker()
  if p then
    p:action("git_stage")
  end
end

function _G.GitStatusDiscard()
  local p = picker()
  if p then
    p:action("git_restore") -- asks for confirmation first
  end
end

function _G.GitStatusBar()
  local p = picker()
  local item = p and p:current()
  if not (item and item.status) then
    return ""
  end
  -- same rule as Snacks' git_stage: fully staged -> unstage, otherwise stage
  local staged = item.status:sub(2, 2) == " " and item.status ~= "??"
  local stage = staged and "%#DiagnosticWarn#[- unstage]" or "%#DiagnosticOk#[+ stage]"
  local bar = " %@v:lua.GitStatusStage@" .. stage .. "%X"
  if item.status ~= "??" and not staged then
    bar = bar .. "  %@v:lua.GitStatusDiscard@%#DiagnosticError#[x discard]%X"
  end
  return bar .. "%#Normal#"
end

M.winbar = "%{%v:lua.GitStatusBar()%}"

return M
