-- Session management. The snacks dashboard picks this up automatically:
-- press `s` on the dashboard to restore the session for the current directory.
return {
	{
		"folke/persistence.nvim",
		event = "BufReadPre", -- only start saving once a real file is opened
		opts = {},
		init = function()
			-- Close terminal buffers before saving so running processes
			-- (pwsh, lazygit, ...) don't block session serialization on exit.
			vim.api.nvim_create_autocmd("User", {
				pattern = "PersistenceSavePre",
				group = vim.api.nvim_create_augroup("user_persistence_close_terminals", { clear = true }),
				callback = function()
					for _, buf in ipairs(vim.api.nvim_list_bufs()) do
						if vim.bo[buf].buftype == "terminal" then
							pcall(vim.api.nvim_buf_delete, buf, { force = true })
						end
					end
				end,
			})
		end,
		keys = {
			{
				"<leader>ws",
				function()
					require("persistence").load()
				end,
				desc = "Restore Session (cwd)",
			},
			{
				"<leader>wS",
				function()
					require("persistence").select()
				end,
				desc = "Select Session",
			},
			{
				"<leader>wl",
				function()
					require("persistence").load({ last = true })
				end,
				desc = "Restore Last Session",
			},
			{
				"<leader>wd",
				function()
					require("persistence").stop()
				end,
				desc = "Don't Save Current Session",
			},
		},
	},
}
