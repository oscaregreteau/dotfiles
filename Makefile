# Neovim setup (macOS, Homebrew). `make` does everything and is safe to re-run.

export PATH := /opt/homebrew/bin:/usr/local/bin:$(PATH)

CONFIG_SRC  := $(CURDIR)/nvim/.config/nvim
CONFIG_HOME := $(if $(XDG_CONFIG_HOME),$(XDG_CONFIG_HOME),$(HOME)/.config)
CONFIG_DST  := $(CONFIG_HOME)/nvim
DATA_DIR    := $(if $(XDG_DATA_HOME),$(XDG_DATA_HOME),$(HOME)/.local/share)/nvim
CACHE_DIR   := $(if $(XDG_CACHE_HOME),$(XDG_CACHE_HOME),$(HOME)/.cache)/nvim

# What `make` downloads: plugins, Mason tools, treesitter parsers (and the compiled Lua cache)
DOWNLOADS := $(DATA_DIR)/lazy $(DATA_DIR)/mason $(DATA_DIR)/site/parser \
             $(DATA_DIR)/site/parser-info $(DATA_DIR)/site/queries $(CACHE_DIR)/luac

# command:formula, installed only when the command is missing
TOOLS := nvim:neovim git:git rg:ripgrep fd:fd node:node tree-sitter:tree-sitter-cli \
         lazygit:lazygit glab:glab gh:gh kubectl:kubernetes-cli uv:uv
FONT  := font-jetbrains-mono-nerd-font

# Language servers, formatters and linters used by the config
MASON := pyright ruff lua-language-server stylua shfmt prettier taplo sqlfluff \
         markdownlint-cli2 markdown-toc

.DEFAULT_GOAL := setup
.PHONY: setup deps link plugins parsers tools update clean help

setup: ## Install everything (default)
	@$(MAKE) --no-print-directory deps
	@$(MAKE) --no-print-directory link
	@$(MAKE) --no-print-directory plugins
	@$(MAKE) --no-print-directory tools
	@$(MAKE) --no-print-directory parsers
	@echo "Done. Run: nvim"

deps: ## Install missing command-line tools and the font with Homebrew
	@xcode-select -p >/dev/null 2>&1 || { echo "Run first: xcode-select --install"; exit 1; }
	@command -v brew >/dev/null || { echo "Install Homebrew first: https://brew.sh"; exit 1; }
	@missing=; for t in $(TOOLS); do \
		command -v $${t%%:*} >/dev/null || missing="$$missing $${t##*:}"; \
	done; \
	if [ -n "$$missing" ]; then echo "Installing:$$missing"; brew install $$missing; \
	else echo "Command-line tools: ok"; fi
	@brew list --cask $(FONT) >/dev/null 2>&1 || brew install --cask $(FONT)

link: ## Link ~/.config/nvim to this repo (an existing config is backed up)
	@mkdir -p "$(CONFIG_HOME)"
	@if [ "$$(readlink "$(CONFIG_DST)")" = "$(CONFIG_SRC)" ]; then \
		echo "Config link: ok"; \
	else \
		if [ -e "$(CONFIG_DST)" ] || [ -L "$(CONFIG_DST)" ]; then \
			backup="$(CONFIG_DST).bak.$$(date +%Y%m%d%H%M%S)"; \
			mv "$(CONFIG_DST)" "$$backup" && echo "Old config moved to $$backup"; \
		fi; \
		ln -s "$(CONFIG_SRC)" "$(CONFIG_DST)" && echo "Linked $(CONFIG_DST)"; \
	fi

plugins: ## Install the plugins at the versions in lazy-lock.json
	@echo "Plugins..."
	@# A first start can rewrite lazy-lock.json with newer commits, so put it back before restoring
	@lock="$(CONFIG_SRC)/lazy-lock.json"; tmp=$$(mktemp); cp "$$lock" "$$tmp"; \
	nvim --headless "+Lazy! install" +qa; \
	cp "$$tmp" "$$lock"; rm -f "$$tmp"
	@nvim --headless "+Lazy! restore" +qa
	@echo

parsers: ## Install the treesitter parsers
	@echo "Treesitter parsers..."
	@# Loading the plugin starts the installs; wait until every parser is there
	@nvim --headless "+Lazy! load nvim-treesitter" "+lua \
		local want, missing = LazyVim.opts('nvim-treesitter').ensure_installed, {}; \
		local ok = vim.wait(300000, function() \
			local have = require('nvim-treesitter').get_installed('parsers'); \
			missing = vim.tbl_filter(function(l) return not vim.tbl_contains(have, l) end, want); \
			return #missing == 0 end, 500); \
		if not ok then print('Missing parsers: ' .. table.concat(missing, ' ')) end; \
		vim.cmd(ok and 'qa!' or 'cq')"
	@echo

tools: ## Install the language servers, formatters and linters with Mason
	@echo "Mason tools..."
	@# The config installs some of these itself on load, so skip those and wait for all of them
	@nvim --headless "+Lazy! load mason.nvim" "+lua \
		local mr, missing = require('mason-registry'), {}; \
		local pkgs = {}; \
		mr.refresh(function() vim.schedule(function() \
			for name in ('$(MASON)'):gmatch('%S+') do \
				local p = mr.get_package(name); \
				pkgs[#pkgs + 1] = p; \
				if not p:is_installed() and not p:is_installing() then p:install() end \
			end end) end); \
		local ok = vim.wait(300000, function() \
			missing = vim.tbl_filter(function(p) return p:is_installing() or not p:is_installed() end, pkgs); \
			local busy = vim.tbl_filter(function(p) return p:is_installing() end, pkgs); \
			return #pkgs > 0 and #busy == 0 end, 500); \
		for _, p in ipairs(missing) do print('Not installed: ' .. p.name .. ' (see :MasonLog)') end; \
		vim.cmd((ok and #missing == 0) and 'qa!' or 'cq')"
	@echo

update: ## Update plugins (rewrites lazy-lock.json) and parsers
	@nvim --headless "+Lazy! sync" +qa
	@$(MAKE) --no-print-directory parsers

clean: ## Remove the downloaded plugins, parsers and Mason tools (`make` reinstalls them)
	@for d in $(DOWNLOADS); do \
		if [ -e "$$d" ]; then rm -rf "$$d" && echo "Removed $$d"; fi; \
	done

help: ## List the targets
	@awk -F ':.*## ' '/^[a-z]+:.*## / {printf "  %-9s %s\n", $$1, $$2}' $(MAKEFILE_LIST)
