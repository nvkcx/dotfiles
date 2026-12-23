-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- How diagnostic messages are shown (see lua/util/diagnostic_mode.lua)
vim.keymap.set("n", "<leader>uV", function()
  require("util.diagnostic_mode").pick()
end, { desc = "Diagnostics Virtual Text" })

-- Escape also clears native multicursors. LazyVim does this on main but not in
-- 16.0.3; remove once a newer LazyVim release is installed.
vim.keymap.set({ "i", "n", "s" }, "<esc>", function()
  if vim.fn.mode() == "n" then
    vim.api.nvim_buf_clear_namespace(0, vim.api.nvim_create_namespace("nvim.multicursor"), 0, -1)
  end
  vim.cmd("noh")
  LazyVim.cmp.actions.snippet_stop()
  return "<esc>"
end, { expr = true, desc = "Escape and Clear hlsearch" })
