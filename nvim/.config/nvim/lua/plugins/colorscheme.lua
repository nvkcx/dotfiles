-- Light/dark follows the terminal with no plugin. Nvim (>= 0.11) asks the
-- terminal for its background colour (OSC 11) at startup and again on every
-- theme-change notification (DEC mode 2031, kitty and tmux 3.8 send it, also
-- over SSH), and updates 'background' itself. We only map 'background' to a
-- colorscheme. Never set 'background' by hand here: an explicit value turns
-- Nvim's own detection off.
local function sync_colorscheme()
  local want = vim.o.background == "light" and "nord-snow-storm" or "nord"
  if vim.g.colors_name ~= want then
    vim.cmd.colorscheme(want)
  end
end

return {
  -- LazyVim's startup colorscheme: its default (tokyonight) would paint first.
  -- Nord dark is the baseline; the terminal's real background replaces it.
  { "LazyVim/LazyVim", opts = { colorscheme = "nord" } },
  -- LazyVim's bundled themes: never used, not even downloaded anymore
  { "folke/tokyonight.nvim", enabled = false },
  { "catppuccin/nvim", name = "catppuccin", enabled = false },

  -- dark theme (light one: colors/nord-snow-storm.lua)
  {
    "gbprod/nord.nvim",
    lazy = false,
    priority = 1000,
    init = function()
      vim.api.nvim_create_autocmd("OptionSet", {
        group = vim.api.nvim_create_augroup("nivek_background_sync", { clear = true }),
        pattern = "background",
        callback = function()
          -- autocmds don't nest: outside this callback every ColorScheme handler runs
          vim.schedule(sync_colorscheme)
        end,
      })
    end,
    opts = {
      terminal_colors = true,
      styles = {
        comments = { italic = true },
      },
      -- lighter grey for hidden files (Snacks), NonText and comments
      on_highlights = function(highlights)
        highlights.NonText = { fg = "#6C7680" }
        highlights.SnacksHidden = { fg = "#6C7680" }
        highlights.Comment = { fg = "#6C7680", italic = true }
        -- dashboard banner in Nord frost, like dev-motd
        highlights.SnacksDashboardHeader = { fg = "#88C0D0", bold = true }
        -- blink preview on the menu's surface (Pmenu) with a visible outline;
        -- the default border colour equals that surface, so it vanished
        highlights.BlinkCmpDoc = { fg = highlights.Pmenu.fg, bg = highlights.Pmenu.bg }
        highlights.BlinkCmpDocBorder = { fg = "#616e88", bg = highlights.Pmenu.bg }
      end,
    },
  },
}
