#!/usr/bin/env bash
# =============================================================================
# bootstrap.sh — first install on a machine
#
#   curl -fsSL https://raw.githubusercontent.com/jaredsrobertson/dotfiles-2/main/.config/dotfiles/bootstrap.sh | bash
#   bash bootstrap.sh [repo-url]
#
# Clones the repository as a bare repo into ~/.dotfiles and checks it out into
# $HOME. Files that are in the way are moved to ~/.dotfiles-backup/<time>/,
# never overwritten. Everything after that is `dots`:
#
#   ~/.local/bin/dots setup
#
# Already installed? Use `dots update`.
# =============================================================================
set -uo pipefail

REPO="${1:-https://github.com/jaredsrobertson/dotfiles-2.git}"
GIT_DIR="$HOME/.dotfiles"
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"

die() { printf 'bootstrap: %s\n' "$*" >&2; exit 1; }
dotfiles() { git --git-dir="$GIT_DIR" --work-tree="$HOME" "$@"; }

command -v git >/dev/null || die "git is not installed"
cd "$HOME" || die "cannot enter $HOME"      # git prints paths relative to the current directory
[[ ! -e "$GIT_DIR" ]] || die "$GIT_DIR exists: this machine is set up. Run: dots update"

echo "Cloning $REPO -> $GIT_DIR"
git clone --bare "$REPO" "$GIT_DIR" || die "clone failed"
dotfiles config status.showUntrackedFiles no

# Move aside every file the checkout would overwrite.
moved=0
while IFS= read -r -d '' f; do
    if [[ -e "$HOME/$f" || -L "$HOME/$f" ]]; then
        mkdir -p "$BACKUP/$(dirname "$f")"
        mv "$HOME/$f" "$BACKUP/$f" || die "could not move $HOME/$f aside"
        moved=$((moved + 1))
    fi
done < <(dotfiles ls-tree -r -z --name-only HEAD)
(( moved )) && echo "Moved $moved existing file(s) to $BACKUP"

dotfiles checkout || die "checkout failed"
echo "Checked out into $HOME"
echo
echo "Next:  ~/.local/bin/dots setup"
