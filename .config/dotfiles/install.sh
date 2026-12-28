#!/bin/zsh
# Bootstrap these dotfiles on a new Mac. Safe to rerun.
#
#   zsh <(curl -fsSL https://raw.githubusercontent.com/RoryLawless/dotfiles/main/.config/dotfiles/install.sh)
#
# Files that the first checkout would overwrite are moved to ~/.cfg-backup.

set -euo pipefail

repo=https://github.com/RoryLawless/dotfiles.git
git_dir="$HOME/.cfg"
config() { git --git-dir="$git_dir" --work-tree="$HOME" "$@"; }

# 1. Command Line Tools provide git until Homebrew's git is installed.
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Installing Xcode Command Line Tools; rerun this script when the installer finishes."
  xcode-select --install
  exit 1
fi

# 2. Clone over HTTPS so no SSH key is needed yet. A bare clone has no fetch
#    refspec and no upstream, and `config pull` fails without them.
if [[ ! -d $git_dir ]]; then
  git clone --bare "$repo" "$git_dir"
fi

# A bare clone has no index until its first checkout. Keep a marker as well
# so interruption during checkout can be recovered on the next run.
checkout_pending="$git_dir/dotfiles-checkout-pending"
if [[ ! -f $git_dir/index || -e $checkout_pending ]]; then
  touch "$checkout_pending"
  config config remote.origin.fetch '+refs/heads/*:refs/remotes/origin/*'
  config fetch origin
  config branch --set-upstream-to=origin/main main

  # Git can replace a file or symlink where the checkout needs a directory.
  # Check directory paths before backing up any tracked destinations.
  config ls-tree -rdz --full-tree --name-only HEAD | while IFS= read -r -d '' directory; do
    parent="$HOME/$directory"
    if [[ -L $parent || ( -e $parent && ! -d $parent ) ]]; then
      print -ru2 -- "Checkout needs a directory at $parent. Move this file or symlink aside and rerun the installer."
      exit 1
    fi
  done

  # Move aside anything the checkout would overwrite, then check out.
  mkdir -p "$HOME/.cfg-backup"
  backup=$(mktemp -d "$HOME/.cfg-backup/checkout.XXXXXX")
  config ls-tree -rz --full-tree --name-only HEAD | while IFS= read -r -d '' f; do
    [[ -e $HOME/$f || -L $HOME/$f ]] || continue
    mkdir -p "$backup/${f:h}"
    mv "$HOME/$f" "$backup/$f"
  done
  [[ ! -d $backup ]] || echo "Pre-existing files moved to $backup"
  config checkout HEAD -- :/
  rm "$checkout_pending"
fi
config config status.showUntrackedFiles no

# 3. Machine-specific files that git should ignore. Append only what is missing.
exclude="$git_dir/info/exclude"
for rule in \
  .config/zsh/local.zsh \
  .config/zsh/.zsh_sessions/ \
  .config/git/config.local \
  .config/emacs/elpa/ \
  .config/emacs/auto-save-list/ \
  .config/emacs/eln-cache/ \
  .config/borgmatic/config.yaml \
  .daily-backup/repositories.yaml \
  .daily-backup/pushover-token \
  .daily-backup/pushover-user \
  .Renviron \
  .cfg-backup/
do
  grep -qxF -- "$rule" "$exclude" 2>/dev/null || echo "$rule" >> "$exclude"
done

# 4. Homebrew and the Brewfile. Apple Silicon uses /opt/homebrew, Intel /usr/local.
brew_prefix=/opt/homebrew
[[ $(uname -m) == arm64 ]] || brew_prefix=/usr/local
if [[ ! -x $brew_prefix/bin/brew ]]; then
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$($brew_prefix/bin/brew shellenv zsh)"

# borgbackup-fuse builds against macFUSE, and the Brewfile lists it before the cask.
brew list --cask macfuse >/dev/null 2>&1 || brew install --cask macfuse ||
  print -ru2 -- 'Warning: macFUSE did not install.'

# A failure here should not stop the local setup below.
brew bundle install --file="$HOME/.config/homebrew/Brewfile" ||
  print -ru2 -- 'Warning: some Brewfile entries failed. Rerun this script after fixing them.'

# Homebrew can leave share group-writable, which makes compinit warn.
chmod go-w "$brew_prefix/share" ||
  print -ru2 -- "Warning: could not remove group write access from $brew_prefix/share."

# Restore the tracked global tools and their zsh completion links.
zsh "$HOME/.config/dotfiles/sync-pixi.zsh" ||
  print -ru2 -- 'Warning: Pixi tools were not restored. Rerun sync-pixi.zsh later.'

# 5. Untracked local files: templates if absent, and the symlink that lets
#    borgmatic find its configuration without -c.
[[ -f $HOME/.config/zsh/local.zsh ]] || cat > "$HOME/.config/zsh/local.zsh" <<'EOF'
# ~/.config/zsh/local.zsh
# Machine-specific settings. Not tracked in the dotfiles repo.
# Sourced near the end of .zshrc, so anything here overrides the tracked config.
EOF

[[ -f $HOME/.config/git/config.local ]] || cat > "$HOME/.config/git/config.local" <<'EOF'
[user]
    name = Rory Lawless
    email =
    signingkey = ~/.ssh/git-personal
EOF

mkdir -p "$HOME/.config/borgmatic" "$HOME/Library/Logs/borg"
[[ -L $HOME/.config/borgmatic/config.yaml ]] ||
  ln -s "$HOME/.daily-backup/borgmatic.yaml" "$HOME/.config/borgmatic/config.yaml"

cat <<'EOF'

Done. Finish by hand (details in ~/.config/dotfiles/README.md):
  - Fill in ~/.config/git/config.local.
  - Restore ~/.ssh/git-personal (the commit signing key), then switch origin to SSH.
  - Restore ~/.Renviron and the three files listed in ~/.daily-backup/README.md, then set up backups.
  - Install R with `rig add release` if this machine has no R installation.
  - Open a new terminal.
EOF
