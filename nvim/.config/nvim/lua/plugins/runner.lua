-- Code runner keys (logic in util/runner.lua). They hang from snacks.nvim only
-- to merge into its `keys`; the terminal toggles live in terminal.lua.
return {
  {
    "folke/snacks.nvim",
    keys = {
      -- RUN GROUP ==> <leader> + r (name shown in which-key)
      { "<leader>r", "", desc = "+run" },

      -- RUN COMMAND ==> <leader> + r + r  (alias: F5), see util/runner.lua
      {
        "<leader>rr",
        function()
          require("util.runner").run()
        end,
        desc = "Execute file",
      },
      { "<F5>", "<leader>rr", remap = true, desc = "Execute file" },

      -- ARGS RUNNER ==> <leader> + r + a  (alias: F6)
      {
        "<leader>ra",
        function()
          require("util.runner").run_with_args()
        end,
        desc = "Run with args",
      },
      { "<F6>", "<leader>ra", remap = true, desc = "Run with args" },

      -- PROCESS LIST ==> <leader> + r + l: what the runner launched, to show,
      -- kill (<C-x>) or restart (<C-e>) it, see util/runner_procs.lua
      {
        "<leader>rl",
        function()
          require("util.runner").processes()
        end,
        desc = "Run processes",
      },
    },
  },
}
