# dotfiles

My Neovim (LazyVim), tmux and zsh configs, for macOS.

## Neovim

Needs the Xcode command-line tools and [Homebrew](https://brew.sh).

```sh
make         # install everything and link ~/.config/nvim to this repo
make update  # update the plugins and parsers
make clean   # remove the downloaded plugins, parsers and tools
make help    # list all the targets
```

An existing `~/.config/nvim` is backed up first. Plugin versions are pinned in `lazy-lock.json`.

## tmux and zsh

`make` does not set these up. Link them by hand, after moving away any existing file:

```sh
mkdir -p ~/.config
ln -s "$PWD/tmux/.config/tmux" ~/.config/tmux
ln -s "$PWD/zsh/.zshrc" ~/.zshrc
```

- tmux needs [TPM](https://github.com/tmux-plugins/tpm) in `~/.tmux/plugins/tpm`, plus `sesh`, `fzf` and `lazygit`.
- zsh needs [Oh My Zsh](https://ohmyz.sh), `zoxide`, `atuin`, `direnv`, `sesh` and `fzf`.
- Settings that should stay out of git go in `~/.zshrc.local`.
