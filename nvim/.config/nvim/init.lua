local theme_state_file = vim.fn.stdpath("state") .. "/theme"
local theme_state = (vim.fn.filereadable(theme_state_file) == 1) and vim.fn.readfile(theme_state_file)[1] or nil
COLOR_SCHEME = (theme_state == "light") and "light" or "dark"
vim.g.mapleader = " "
vim.g.maplocalleader = " "
vim.g.have_nerd_font = true
local map = vim.keymap.set
vim.o.number = true
vim.o.mouse = "a"
vim.o.showmode = true
vim.o.termguicolors = true
vim.o.laststatus = 0
vim.schedule(function()
	vim.o.clipboard = "unnamedplus"
end)
vim.o.undofile = true
vim.o.ignorecase = true
vim.o.smartcase = true
local function star_search(backward)
	local line = vim.api.nvim_get_current_line()
	local pos = vim.api.nvim_win_get_cursor(0)
	local charidx = vim.fn.strchars(line:sub(1, pos[2]))
	local c = vim.fn.strcharpart(line, charidx, 1)
	if c ~= "" and vim.fn.match(c, "^\\k$") >= 0 then
		vim.cmd("normal! " .. (backward and "#" or "*"))
	else
		local pat = "\\C" .. vim.fn.escape(c, "\\")
		vim.fn.setreg("/", pat)
		vim.o.hlsearch = true
		if vim.fn.search(pat, backward and "bW" or "W") == 0 then
			vim.notify("No other " .. c .. " in this buffer", vim.log.levels.INFO)
		end
	end
end
map("n", "*", function()
	star_search(false)
end, { desc = "Search word/char under cursor" })
map("n", "#", function()
	star_search(true)
end, { desc = "Search word/char under cursor (backward)" })
vim.o.signcolumn = "yes"
vim.o.splitright = true
vim.o.splitbelow = true
vim.api.nvim_create_autocmd("FileType", {
	pattern = "*",
	callback = function()
		vim.opt_local.formatoptions:remove({ "c", "r", "o" })
	end,
})
vim.api.nvim_create_user_command("CleanAll", function()
	vim.cmd("!rm -rf $HOME/.local/share/nvim/")
	vim.cmd("!rm -rf $HOME/.local/state/nvim/")
	vim.cmd("!rm -rf $HOME/.cache/nvim/")
end, {})
vim.api.nvim_create_user_command("CacheDelete", function()
	local dirs = {
		vim.fn.stdpath("cache"),
		vim.fn.stdpath("data"),
		vim.fn.stdpath("state"),
	}
	local seen = {}
	for _, d in ipairs(dirs) do
		if d ~= "" and not seen[d] then
			seen[d] = true
			if vim.fn.isdirectory(d) == 1 then
				vim.cmd("!rm -rfv " .. vim.fn.shellescape(d))
			else
				vim.notify("Not found: " .. d, vim.log.levels.WARN)
			end
		end
	end
	vim.notify("CacheDelete done", vim.log.levels.INFO)
end, { desc = "rm -rfv nvim cache/data/state" })
vim.api.nvim_create_user_command("Config", function()
	vim.cmd("edit " .. vim.fn.stdpath("config") .. "/init.lua")
end, { desc = "Open nvim config" })
map("n", "<leader>h", function()
	local params = { uri = vim.uri_from_bufnr(0) }
	---@diagnostic disable-next-line: param-type-mismatch
	vim.lsp.buf_request(0, "textDocument/switchSourceHeader", params, function(err, result)
		if err then
			vim.notify("Error: " .. tostring(err), vim.log.levels.ERROR)
			return
		end
		if result then
			vim.cmd("edit " .. vim.uri_to_fname(result))
		else
			vim.notify("No corresponding header/source found", vim.log.levels.INFO)
		end
	end)
end, { desc = "Switch between source/header" })
map("n", "<leader>ld", function()
	vim.cmd("LeanInfoviewToggle")
end, { desc = "Toggle Lean [D]iagnostics" })
map("n", "<leader>lo", function()
	local ok, iv = pcall(require("lean.infoview").get_current_infoview)
	if ok and iv then
		if iv.window then
			local new = iv.__orientation_pref == "horizontal" and "vertical" or "horizontal"
			iv.__orientation_pref = new
			iv:close()
			iv:open()
		else
			iv:open()
		end
	end
end, { desc = "Toggle Lean infoview orientation" })
map("t", "<Esc><Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })
map("n", "<leader>q", vim.diagnostic.setloclist, { desc = "Open diagnostic [Q]uickfix list" })
map("n", "<leader>df", function()
	vim.diagnostic.open_float({ border = "single" })
end)
vim.api.nvim_create_autocmd("FileType", {
	pattern = "*",
	callback = function()
		vim.opt_local.expandtab = false
		vim.opt_local.tabstop = 4
		vim.opt_local.shiftwidth = 4
		vim.opt_local.softtabstop = 4
	end,
})
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "cpp", "c", "h", "cuda" },
	callback = function()
		vim.opt_local.expandtab = true
		vim.opt_local.tabstop = 2
		vim.opt_local.shiftwidth = 2
		vim.opt_local.softtabstop = 2
	end,
})
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "python" },
	callback = function()
		vim.opt_local.expandtab = true
		vim.opt_local.tabstop = 4
		vim.opt_local.shiftwidth = 4
		vim.opt_local.softtabstop = 4
	end,
})
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "lean" },
	callback = function(args)
		vim.opt_local.expandtab = true
		vim.opt_local.tabstop = 2
		vim.opt_local.shiftwidth = 2
		vim.opt_local.softtabstop = 2
	end,
})
vim.api.nvim_create_autocmd("QuitPre", {
	callback = function()
		if vim.bo.filetype == "lean" then
			pcall(require("lean.infoview").close_all)
		end
	end,
})
local theme_files = {
	["dark"] = "evergarden",
	["light"] = "rose-pine-dawn",
}
local ghostty_themes = {
	["light"] = "3024 Day",
}
local function apply_colorscheme()
	local name = theme_files[COLOR_SCHEME]
	if name then
		pcall(vim.cmd.colorscheme, name)
	end
	vim.api.nvim_set_hl(0, "NormalFloat", {
		link = "Normal",
	})
end
local function sync_ghostty_theme()
	local ghostty_config = vim.fn.expand("~/.config/ghostty/config")
	local lines = {}
	if vim.fn.filereadable(ghostty_config) == 1 then
		lines = vim.fn.readfile(ghostty_config)
	end
	local out = {}
	for _, line in ipairs(lines) do
		if not line:match("^%s*theme%s*=") then
			out[#out + 1] = line
		end
	end
	local theme = ghostty_themes[COLOR_SCHEME]
	if theme then
		out[#out + 1] = "theme = " .. theme
	end
	vim.fn.writefile(out, ghostty_config)
	if vim.fn.executable("pkill") == 1 then
		vim.fn.system("pkill -USR2 ghostty")
		vim.fn.system("pkill -USR2 opencode")
	end
end
local function save_theme_state()
	vim.fn.mkdir(vim.fn.fnamemodify(theme_state_file, ":h"), "p")
	vim.fn.writefile({ COLOR_SCHEME }, theme_state_file)
end
vim.api.nvim_create_autocmd("FileType", {
	pattern = { "*" },
	callback = function()
		apply_colorscheme()
	end,
})
vim.api.nvim_create_user_command("ToggleTheme", function()
	COLOR_SCHEME = (COLOR_SCHEME == "dark") and "light" or "dark"
	apply_colorscheme()
	sync_ghostty_theme()
	save_theme_state()
	vim.notify("Theme: " .. COLOR_SCHEME)
end, { desc = "Toggle between dark (evergarden) and light (rose-pine-dawn), syncing ghostty" })
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
	local lazyrepo = "https://github.com/folke/lazy.nvim.git"
	local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
	if vim.v.shell_error ~= 0 then
		error("Error cloning lazy.nvim:\n" .. out)
	end
end
---@type vim.Option
local rtp = vim.opt.rtp
rtp:prepend(lazypath)
require("lazy").setup({
	{
		"nvim-telescope/telescope.nvim",
		enabled = true,
		event = "VimEnter",
		dependencies = {
			"nvim-lua/plenary.nvim",
			{
				"nvim-telescope/telescope-fzf-native.nvim",
				build = "make",
				cond = function()
					return vim.fn.executable("make") == 1
				end,
			},
			{ "nvim-telescope/telescope-ui-select.nvim" },
		},
		config = function()
			require("telescope").setup({
				defaults = {
					layout_strategy = "vertical",
					layout_config = {
						vertical = {
							width = 0.9,
							height = 0.9,
							preview_height = 0.5,
						},
					},
				},
				extensions = {
					["ui-select"] = { require("telescope.themes").get_dropdown() },
				},
			})
			pcall(require("telescope").load_extension, "fzf")
			pcall(require("telescope").load_extension, "ui-select")
			local builtin = require("telescope.builtin")
			map("n", "<leader>s.", builtin.oldfiles, { desc = '[S]earch Recent Files ("." for repeat)' })
			map("n", "<leader>sc", builtin.commands, { desc = "[S]earch [C]ommands" })
			map("n", "<leader><leader>", builtin.buffers, { desc = "[ ] Find existing buffers" })
			map("n", "<leader>fd", builtin.find_files, { desc = "Telescope find files" })
			map("n", "<leader>rg", builtin.live_grep, { desc = "Telescope live grep" })
			map("n", "<leader>fb", builtin.buffers, { desc = "Telescope buffers" })
			vim.cmd("autocmd User TelescopePreviewerLoaded setlocal number")
			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("telescope-lsp-attach", { clear = true }),
				callback = function(event)
					local buf = event.buf
					-- stylua: ignore start
					map("n", "gd", builtin.lsp_definitions, { buffer = buf, desc = "[G]oto [D]efinition" })
					map( "n", "gi", builtin.lsp_implementations, { buffer = buf, desc = "[G]oto [I]mplementation" })
					map("n", "<leader>rr", builtin.lsp_references, { desc = "Telescope show lsp refs" })
					map( "n", "<leader>ic", builtin.lsp_incoming_calls, { desc = "Telescope show incoming calls" })
					map( "n", "<leader>ci", builtin.lsp_outgoing_calls, { desc = "Telescope show ougoing calls" })
					map( "n", "<leader>tds", builtin.lsp_document_symbols, { desc = "Telescope show document symbols" })
					map( "n", "<leader>tws", builtin.lsp_workspace_symbols, { desc = "Telescope show workspace symbols" })
					-- stylua: ignore end
				end,
			})
			map("n", "<leader>/", function()
				builtin.current_buffer_fuzzy_find(require("telescope.themes").get_dropdown({
					winblend = 10,
					previewer = false,
				}))
			end, { desc = "[/] Fuzzily search in current buffer" })
			map("n", "<leader>s/", function()
				builtin.live_grep({
					grep_open_files = true,
					prompt_title = "Live Grep in Open Files",
				})
			end, { desc = "[S]earch [/] in Open Files" })
			map("n", "<leader>sn", function()
				builtin.find_files({ cwd = vim.fn.stdpath("config") })
			end, { desc = "[S]earch [N]eovim files" })
		end,
	},
	{
		"neovim/nvim-lspconfig",
		dependencies = {
			{ "mason-org/mason.nvim", opts = {} },
			"mason-org/mason-lspconfig.nvim",
			{ "j-hui/fidget.nvim", opts = {} },
		},
		config = function()
			vim.api.nvim_create_autocmd("LspAttach", {
				group = vim.api.nvim_create_augroup("kickstart-lsp-attach", { clear = true }),
				callback = function(event)
					local map = function(keys, func, desc, mode)
						mode = mode or "n"
						vim.keymap.set(mode, keys, func, { buffer = event.buf, desc = "LSP: " .. desc })
					end
					vim.lsp.inlay_hint.enable(true, { bufnr = event.buf })
					map("K", function()
						vim.lsp.buf.hover({ border = "rounded", focusable = false })
					end, "Hover")
					map("<leader>thp", function()
						vim.lsp.buf.typehierarchy("supertypes")
					end, "Type hierarchy [P]arents")
					map("<leader>thc", function()
						vim.lsp.buf.typehierarchy("subtypes")
					end, "Type hierarchy [C]hildren")
					vim.lsp.codelens.enable(true, { bufnr = event.buf })
					map("grn", vim.lsp.buf.rename, "[R]e[n]ame")
					map("gra", vim.lsp.buf.code_action, "[G]oto Code [A]ction", { "n", "x" })
					map("grD", vim.lsp.buf.declaration, "[G]oto [D]eclaration")
					local function refs_by_kind(kind)
						local varname = vim.fn.expand("<cword>"):match("[%a_][%w_]*")
						if not varname then
							vim.notify("No identifier under cursor", vim.log.levels.WARN)
							return
						end
						if vim.fn.executable("clang-query") ~= 1 then
							vim.notify("Install clang-query for read/write references", vim.log.levels.WARN)
							return
						end
						local file = vim.fn.expand("%:p")
						local all_matcher = 'declRefExpr(to(varDecl(hasName("'
							.. varname
							.. '"))), unless(isExpansionInSystemHeader()))'
						local write_matcher = 'declRefExpr(to(varDecl(hasName("'
							.. varname
							.. '"))), hasParent(anyOf(binaryOperator(isAssignmentOperator()), unaryOperator(anyOf(hasOperatorName("++"), hasOperatorName("--"))))), unless(isExpansionInSystemHeader()))'
						local function run(m)
							return vim.fn.system({ "clang-query", file }, "match " .. m .. "\n")
						end
						local function parse(output)
							local seen, locs = {}, {}
							for line in output:gmatch("[^\n]+") do
								local f, l, c = line:match("^(.-):(%d+):(%d+): note:")
								if f and l and c then
									local key = f .. ":" .. l .. ":" .. c
									if not seen[key] then
										seen[key] = true
										locs[#locs + 1] = { filename = f, lnum = tonumber(l), col = tonumber(c) }
									end
								end
							end
							return locs
						end
						local all_locs = parse(run(all_matcher))
						local write_locs = parse(run(write_matcher))
						if #all_locs == 0 then
							vim.notify("No references to '" .. varname .. "'", vim.log.levels.INFO)
							return
						end
						local write_set = {}
						for _, w in ipairs(write_locs) do
							write_set[w.filename .. ":" .. w.lnum .. ":" .. w.col] = true
						end
						local target = {}
						for _, loc in ipairs(all_locs) do
							local key = loc.filename .. ":" .. loc.lnum .. ":" .. loc.col
							local is_write = write_set[key] ~= nil
							if (kind == 1 and is_write) or (kind ~= 1 and not is_write) then
								target[#target + 1] = loc
							end
						end
						if #target == 0 then
							vim.notify(
								"No " .. (kind == 1 and "write" or "read") .. " refs to '" .. varname .. "'",
								vim.log.levels.INFO
							)
							return
						end
						local items = {}
						for _, loc in ipairs(target) do
							items[#items + 1] = {
								filename = loc.filename,
								lnum = loc.lnum,
								col = loc.col,
							}
						end
						vim.fn.setqflist({}, " ", { items = items })
						require("telescope.builtin").quickfix()
					end
					map("<leader>rd", function()
						refs_by_kind(2)
					end, "Read references")
					map("<leader>rw", function()
						refs_by_kind(1)
					end, "Write references")
					map("<leader>lf", "<cmd>lua vim.lsp.buf.format()<CR>", "Format buffer")
					map("<leader>lf", "<cmd>lua vim.lsp.buf.format()<CR>", "Format selection", "v")
					map("<leader>rn", vim.lsp.buf.rename, "Rename")
					map("<leader>ss", "<cmd>lua vim.lsp.buf.document_symbol()<CR>", "Document symbols")
				end,
			})
			local servers = {
				clangd = {
					cmd = {
						"clangd",
						"--background-index-priority=low",
						"--pch-storage=disk",
						"--clang-tidy",
						"--background-index",
						"--query-driver",
						"--log=verbose",
						"--pretty",
					},
				},
				ts_ls = {},
				rust_analyzer = {
					settings = {
						["rust-analyzer"] = {
							check = { invocationLocation = "root" },
							cargo = { allFeatures = true },
							procMacro = { enable = true },
						},
					},
				},
				ruff = {},
				pylsp = { cmd = { "pylsp" } },
				fortls = {},
				asm_lsp = { cmd = { "asm-lsp" } },
				yamlls = {
					settings = {
						yaml = { schemaStore = { enable = true } },
						redhat = { telemetry = { enabled = false } },
					},
				},
				stylua = {},
				lua_ls = {
					on_init = function(client)
						client.server_capabilities.documentFormattingProvider = false
						if client.workspace_folders then
							local path = client.workspace_folders[1].name
							if
								path ~= vim.fn.stdpath("config")
								and (vim.uv.fs_stat(path .. "/.luarc.json") or vim.uv.fs_stat(path .. "/.luarc.jsonc"))
							then
								return
							end
						end
						client.config.settings.Lua = vim.tbl_deep_extend("force", client.config.settings.Lua, {
							runtime = {
								version = "LuaJIT",
								path = { "lua/?.lua", "lua/?/init.lua" },
							},
							workspace = {
								checkThirdParty = false,
								library = vim.tbl_extend("force", vim.api.nvim_get_runtime_file("", true), {
									"${3rd}/luv/library",
									"${3rd}/busted/library",
								}),
							},
						})
					end,
					---@type lspconfig.settings.lua_ls
					settings = {
						Lua = {
							format = { enable = false },
						},
					},
				},
			}
			for name, server in pairs(servers) do
				vim.lsp.config(name, server)
				vim.lsp.enable(name)
			end
		end,
	},
	{
		"nvim-treesitter/nvim-treesitter",
		lazy = false,
		build = ":TSUpdate",
		branch = "main",
		config = function()
			local function treesitter_try_attach(buf, language)
				if not vim.treesitter.language.add(language) then
					return
				end
				vim.treesitter.start(buf, language)
			end
			local available_parsers = require("nvim-treesitter").get_available()
			vim.api.nvim_create_autocmd("FileType", {
				callback = function(args)
					local buf, filetype = args.buf, args.match
					local language = vim.treesitter.language.get_lang(filetype)
					if not language then
						return
					end
					local installed_parsers = require("nvim-treesitter").get_installed("parsers")
					if vim.tbl_contains(installed_parsers, language) then
						treesitter_try_attach(buf, language)
					elseif vim.tbl_contains(available_parsers, language) then
						require("nvim-treesitter").install(language):await(function()
							treesitter_try_attach(buf, language)
						end)
					else
						treesitter_try_attach(buf, language)
					end
				end,
			})
		end,
	},
	{
		"saghen/blink.cmp",
		event = "VimEnter",
		version = "1.*",
		opts = {
			keymap = { preset = "default" },
			appearance = { nerd_font_variant = "mono" },
			completion = {
				documentation = { auto_show = true },
				ghost_text = { enabled = true },
			},
			sources = { default = { "lsp", "path", "snippets" } },
		},
		opts_extend = { "sources.default" },
	},
	{
		"stevearc/aerial.nvim",
		dependencies = { "nvim-tree/nvim-web-devicons" },
		opts = {
			layout = {
				width = 40,
				default_direction = "right",
			},
			filter_kind = false,
			manage_folds = true,
			link_tree = true,
		},
		config = function(_, opts)
			require("aerial").setup(opts)
			local function snap_aerial_half()
				local half = math.ceil(vim.o.columns * 40 / 100)
				for _, win in ipairs(vim.api.nvim_list_wins()) do
					local ok, buf = pcall(vim.api.nvim_win_get_buf, win)
					if ok and vim.bo[buf].filetype == "aerial" then
						pcall(vim.api.nvim_win_set_width, win, half)
					end
				end
			end
			map("n", "<leader>o", function()
				vim.cmd("AerialToggle")
				vim.schedule(snap_aerial_half)
			end, { desc = "Toggle Aerial" })
			local grp = vim.api.nvim_create_augroup("AerialHalfWidth", { clear = true })
			vim.api.nvim_create_autocmd("VimResized", {
				group = grp,
				callback = function()
					vim.schedule(snap_aerial_half)
				end,
			})
		end,
	},
	{
		"everviolet/nvim",
		name = "evergarden",
		priority = 1000,
		opts = {
			theme = {
				variant = "fall",
				accent = "green",
			},
			editor = {
				transparent_background = true,
				sign = { color = "none" },
				float = { color = "mantle", invert_border = false },
				completion = { color = "surface0" },
			},
		},
	},
	{
		"rose-pine/neovim",
		priority = 1000,
		name = "rose-pine-dawn",
		styles = {
			transparency = false,
		},
	},
	{
		"sphamba/smear-cursor.nvim",
		opts = {
			stiffess = 0.99,
			trailing_stifness = 0.99,
			distance_stop_animating = 0.5,
			damping = 0.9,
			never_draw_over_target = true,
		},
	},
	{
		"stevearc/oil.nvim",
		opts = {},
		dependencies = { { "nvim-mini/mini.icons", opts = {} } },
		lazy = false,
	},
	{
		"0xdeadf1sh/AssemblyForNeovim",
		config = function()
			require("asm").setup()
		end,
	},
	{
		"Julian/lean.nvim",
		init = function()
			vim.g.lean_config = {
				mappings = true,
				infoview = {
					auto_open = false,
					orientation = "horizontal",
					width = 1 / 3,
					height = 1 / 3,
				},
				on_imports_out_of_date = function(bufnr)
					require("lean.lsp").restart_file(bufnr)
				end,
				lsp = {
					on_attach = function(_, bufnr)
						map("n", "<leader>lf", function()
							vim.lsp.buf.format({ bufnr = bufnr })
						end, { buffer = bufnr, desc = "Format Lean" })
					end,
				},
			}
			vim.api.nvim_create_autocmd("BufEnter", {
				group = vim.api.nvim_create_augroup("lean_infoview_autoclose", { clear = true }),
				callback = function(args)
					local ft = vim.bo[args.buf].filetype
					if ft == "leaninfo" or ft == "aerial" or ft == "" then
						return
					end
					local ok, infoview = pcall(require, "lean.infoview")
					if not ok then
						return
					end
					local iv = infoview.get_current_infoview()
					if ft == "lean" then
						if iv and not iv.window then
							iv:open()
						end
					elseif iv then
						iv:close()
					end
				end,
			})
		end,
	},
	{
		"drozd324/latex-comments.nvim",
		lazy = false,
		opts = { filetypes = "all", hover = true },
	},
	checker = { enabled = true, notify = false },
})
