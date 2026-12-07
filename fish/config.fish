# ─────────────────────────────────────────────
# Fish configuration
# ─────────────────────────────────────────────

# Starship prompt
starship init fish | source

# Aliases
alias ls="eza --icons"
alias ll="eza -lah --icons"
alias la="eza -a --icons"
alias cat="bat"
alias grep="rg"
alias ..="cd .."
alias ...="cd ../.."

# Pacman
alias update="sudo pacman -Syu"
alias install="sudo pacman -S"
alias remove="sudo pacman -Rns"

# Clear
alias c="clear"

# History
set -U fish_greeting ""

# Editor
set -gx EDITOR nvim
set -gx VISUAL nvim