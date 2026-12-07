# dotfiles

Personal macOS dotfiles managed with [chezmoi](https://www.chezmoi.io/).

## Setup on a new machine

```bash
brew install chezmoi
chezmoi init --apply lmBored
```

## Common workflow

```bash
chezmoi status          # See differences between source and home
chezmoi diff            # Preview changes (uses delta)
chezmoi re-add          # Pull edits made in ~ back into chezmoi source
chezmoi add <file>      # Start tracking a new dotfile or ~/.config file
chezmoi apply           # Apply source state to ~
chezmoi cd              # Open a shell in ~/.local/share/chezmoi to commit & push
```
