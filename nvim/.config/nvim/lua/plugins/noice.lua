-- noice's "mini" view (LSP progress, short messages like the :w "written"
-- line) is a rectangular float as wide as its longest line, blended at 30%
-- by default: every code line under that rectangle looked dimmed, even far
-- from the actual text. Fully transparent background: only the message
-- characters cover the code.
-- Long messages (the full path in "file" 10L, 200B) also crossed the whole
-- screen: cap the width at 50% of the columns and wrap instead of cutting.
-- max_width must be a number (noice does math.min on it, "50%" errors), so it
-- is computed once at startup; wrap is required, noice defaults it to false.
--
-- The :w message still broke the view: "message-right" pads every line with
-- spaces up to the widest message, ignoring max_width, so next to a long
-- "~/dev/.../Variables.java" 13L, 163B the short LSP progress lines
-- ("✔ Publish Diagnostics jdtls") got wider than the window and wrapped in
-- pieces. The native message is skipped and replaced by one with just the
-- file name ("Variables.java 13L, 163B"): the full path is already in the
-- statusline. The replacement has no quotes, so the skip filter (which
-- matches the quoted path) leaves it alone and LazyVim's "%d+L, %d+B" route
-- still sends it to mini.
return {
  "folke/noice.nvim",
  opts = function(_, opts)
    opts.routes = opts.routes or {}
    -- Must run before LazyVim's route, which would show it in mini.
    table.insert(opts.routes, 1, {
      filter = { event = "msg_show", find = '^".-" .*%d+L, %d+B' },
      opts = { skip = true },
    })

    vim.api.nvim_create_autocmd("BufWritePost", {
      group = vim.api.nvim_create_augroup("nivek_short_write_msg", { clear = true }),
      callback = function(ev)
        if vim.bo[ev.buf].buftype ~= "" then
          return
        end
        local msg = string.format(
          "%s %dL, %dB",
          vim.fn.fnamemodify(ev.match, ":t"),
          vim.api.nvim_buf_line_count(ev.buf),
          math.max(vim.fn.getfsize(ev.match), 0)
        )
        vim.api.nvim_echo({ { msg } }, false, {})
      end,
    })

    opts.views = vim.tbl_deep_extend("force", opts.views or {}, {
      mini = {
        size = { max_width = math.floor(vim.o.columns * 0.5) },
        win_options = { winblend = 100, wrap = true },
      },
    })
  end,
}
