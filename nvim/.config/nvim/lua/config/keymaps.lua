-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- How diagnostic messages are shown (see lua/util/diagnostic_mode.lua)
vim.keymap.set("n", "<leader>uV", function()
  require("util.diagnostic_mode").pick()
end, { desc = "Diagnostics Virtual Text" })
