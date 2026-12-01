return {
  {
    "nvim-telescope/telescope.nvim",
    tag = "0.1.5",
    dependencies = { "nvim-lua/plenary.nvim" },
    config = function()
      require("telescope").setup({
        defaults = {
          preview = {
            treesitter = false,
          },
        },
      })
    end,
    keys = {
      {
        "<leader>pf",
        function()
          require("telescope.builtin").find_files()
        end,
        desc = "find on curr dir",
      },
      {
        "<C-p>",
        function()
          local builtin = require("telescope.builtin")
          local ok = pcall(builtin.git_files)
          if not ok then
            builtin.find_files()
          end
        end,
        desc = "find on git tracked files",
      },
      {
        "<leader>pws", -- search for the word under cursor project wide
        function()
          require("telescope.builtin").grep_string({ search = vim.fn.expand("<cword>") })
        end,
        desc = "search word under cursor",
      },
      {
        "<leader>pWs", -- search for the exact word project wide
        function()
          require("telescope.builtin").grep_string({ search = vim.fn.expand("<cWORD>") })
        end,
        desc = "search exact word under cursor",
      },
      {
        "<leader>ps", -- search for the input str project wide
        function()
          require("telescope.builtin").grep_string({ search = vim.fn.input("Grep > ") })
        end,
        desc = "grep search project wide",
      },
      {
        "<leader>vh", -- search nvim help docs
        function()
          require("telescope.builtin").help_tags()
        end,
        desc = "search nvim help docs",
      },
    },
  },
}
