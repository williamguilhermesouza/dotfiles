return {
	{
		"williamboman/mason.nvim",
		cmd = "Mason",
		opts = {
			registries = {
				"github:mason-org/mason-registry",
				"github:Crashdummyy/mason-registry",
			},
		},
	},
	{
		"williamboman/mason-lspconfig.nvim",
		event = { "BufReadPre", "BufNewFile" },
		dependencies = { "williamboman/mason.nvim" },
	},
	{
		"neovim/nvim-lspconfig",
		event = { "BufReadPre", "BufNewFile" },
		dependencies = {
			"williamboman/mason.nvim",
			"williamboman/mason-lspconfig.nvim",
			"hrsh7th/cmp-nvim-lsp",
		},
		config = function()
			local has_go = vim.fn.executable("go") == 1

			local cmp_lsp = require("cmp_nvim_lsp")
			local capabilities = cmp_lsp.default_capabilities()

			require("mason").setup()

			local ok_mason_lsp, mason_lspconfig = pcall(require, "mason-lspconfig")

			local server_configs = {
				clangd = {},
				jsonls = {
					settings = {
						json = {
							validate = { enable = true },
						},
					},
				},
				lua_ls = {
					settings = {
						Lua = {
							runtime = { version = "LuaJIT" },
							diagnostics = { globals = { "vim" } },
							-- workspace.library is managed by lazydev.nvim (lua/plugins/lazydev.lua)
							workspace = {
								checkThirdParty = false,
							},
							completion = {
								callSnippet = "Replace",
							},
							telemetry = { enable = false },
						},
					},
				},
				pyright = {
					filetypes = { "python" },
					root_markers = {
						"pyproject.toml",
						"setup.py",
						"setup.cfg",
						"requirements.txt",
						".git",
					},
					before_init = function(_, config)
						local root = config.root_dir

						if not root then
							return
						end

						local venv_python = root .. "/.venv/bin/python"

						if vim.fn.executable(venv_python) == 1 then
							config.settings.python.pythonPath = venv_python
						end
					end,
					settings = {
						python = {
							analysis = {
								typeCheckingMode = "basic",
								autoSearchPaths = true,
								useLibraryCodeForTypes = true,
							},
						},
					},
				},
				tailwindcss = {
					filetypes = {
						"html",
						"css",
						"scss",
						"javascript",
						"javascriptreact",
						"typescript",
						"typescriptreact",
						"vue",
						"svelte",
						"heex",
					},
				},
				vtsls = {
					settings = {
						typescript = {
							inlayHints = {
								parameterNames = { enabled = "all" },
								parameterTypes = { enabled = true },
								variableTypes = { enabled = true },
								propertyDeclarationTypes = { enabled = true },
								functionLikeReturnTypes = { enabled = true },
							},
						},
					},
				},
			}

			if has_go then
				server_configs.gopls = {
					filetypes = { "go", "gomod", "gowork", "gotmpl" },
					settings = {
						gopls = {
							analyses = {
								unusedparams = true,
								shadow = true,
							},
							staticcheck = true,
						},
					},
				}
			end

			local servers = vim.tbl_keys(server_configs)
			table.sort(servers)

			if ok_mason_lsp then
				mason_lspconfig.setup({
					ensure_installed = servers,
					automatic_enable = false,
				})
			end

			for _, server in ipairs(servers) do
				local opts = vim.tbl_deep_extend("force", {
					capabilities = capabilities,
				}, server_configs[server])

				local ok_config = pcall(function()
					vim.lsp.config(server, opts)
				end)
				if not ok_config then
					vim.notify("LSP config not found for: " .. server, vim.log.levels.WARN)
				else
					local ok_enable = pcall(vim.lsp.enable, server)
					if not ok_enable then
						vim.notify("Failed to enable LSP server: " .. server, vim.log.levels.WARN)
					end
				end
			end

			vim.diagnostic.config({
				float = {
					focusable = false,
					style = "minimal",
					border = "rounded",
					source = true,
					header = "",
					prefix = "",
				},
			})
		end,
	},
}
