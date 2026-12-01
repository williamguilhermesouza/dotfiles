return {
	{
		"dracula/vim",
		name = "dracula",
		lazy = false,
		priority = 1000,
		config = function()
			local ok = pcall(function()
				vim.cmd("colorscheme dracula")
			end)
			if not ok then
				vim.notify("Colorscheme 'dracula' not found. Using default theme.", vim.log.levels.WARN)
			end
		end,
	},
}
