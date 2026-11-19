-- <leader>uV ==> menu to pick how diagnostic messages are shown. The default
-- comes from plugins/lspconfig.lua; the choice lasts for the session only.
-- (<leader>uv is csvview's toggle in csv/tsv buffers.)
local M = {}

-- LazyVim's virtual_text defaults, used by the end-of-line modes
local VT = { spacing = 4, source = "if_many", prefix = "●" }

local modes = {
  {
    id = "current",
    label = "Current line",
    desc = "message at the end of the cursor line",
    cfg = { virtual_text = vim.tbl_extend("force", VT, { current_line = true }), virtual_lines = false },
  },
  {
    id = "all",
    label = "All lines",
    desc = "message at the end of every line",
    cfg = { virtual_text = VT, virtual_lines = false },
  },
  {
    id = "below",
    label = "Below cursor",
    desc = "full message on its own lines under the cursor line",
    cfg = { virtual_text = false, virtual_lines = { current_line = true } },
  },
  {
    id = "off",
    label = "Off",
    desc = "only the sign and the underline",
    cfg = { virtual_text = false, virtual_lines = false },
  },
}

-- Active mode, read back from vim.diagnostic.config()
local function active()
  local c = vim.diagnostic.config() or {}
  local vt, vl = c.virtual_text, c.virtual_lines
  if vl then
    return "below"
  elseif vt then
    return (type(vt) == "table" and vt.current_line) and "current" or "all"
  end
  return "off"
end

function M.pick()
  local current = active()
  local width = 0
  for _, m in ipairs(modes) do
    width = math.max(width, #m.label)
  end
  vim.ui.select(modes, {
    prompt = "Diagnostics · virtual text",
    format_item = function(m, chunks)
      if not chunks then
        return m.label .. " " .. m.desc
      end
      local on = m.id == current
      return {
        { on and "● " or "○ ", on and "DiagnosticOk" or "Comment" },
        { m.label .. string.rep(" ", width - #m.label + 2) },
        { m.desc, "Comment" },
      }
    end,
  }, function(m)
    if m then
      vim.diagnostic.config(m.cfg)
    end
  end)
end

return M
