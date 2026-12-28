# Dotfiles

A bare Git repository at `~/.cfg` with the home directory as its work tree.
`.zshrc` defines `config` as the git command for it:

    config status
    config add .config/zsh/.zshrc
    config commit -m "Message"
    config push

`config status` shows tracked files only. `config ls-files` lists them.
Commits are signed with the SSH key at `~/.ssh/git-personal`.

## What is where

`~/.zshenv` is the only zsh file in the home directory. It sets the XDG
variables and points `ZDOTDIR` at `~/.config/zsh`, which holds `.zprofile`
(Homebrew, PATH, tool environment variables) and `.zshrc` (interactive setup).
`XDG_CACHE_HOME` is set explicitly to `~/.cache`, the default, because
`.zshrc` and `sync-pixi.zsh` build cache paths from it, and processes that
never read `.zshenv` fall back to the same directory. A launchd job reads shell
files only if it starts a shell: the IMAP job runs a login zsh, which reads
`.zshenv` and `.zprofile`, and the Borg job starts no shell.
`~/.config/zsh/local.zsh` is untracked and is sourced near the end of `.zshrc`
for machine-specific settings.

`~/.config/git` holds the git config, global attributes and global ignore.
Identity and signing key are in `config.local` next to them, untracked.

`~/.config/homebrew` holds the Brewfile and `brew.env`. Emacs, air,
jarl and cookiecutter are configured under `~/.config` as well. Positron
settings are tracked at
`~/Library/Application Support/Positron/User/settings.json`, and the borg and
imap-backup LaunchAgents at `~/Library/LaunchAgents/com.borg.backup.plist` and
`com.rory.imap-backup.daily.plist`.

`~/.Rprofile` sets the R package repositories and interactive options.

`~/.daily-backup` holds the borg backup patterns and its own README.

Six files hold secrets or machine-specific settings and are excluded from
git in `~/.cfg/info/exclude`: `~/.Renviron`,
`~/.config/zsh/local.zsh` and `~/.config/git/config.local`, plus
`repositories.yaml`, `pushover-token` and `pushover-user` in `~/.daily-backup`. The install script maintains the exclude list.
`~/.imap-email-backup` holds the imap-backup configuration and mail data and
is never added to the repository.

API keys are stored in the login Keychain under their variable names, not in a
file. Add one with `security add-generic-password -a "$USER" -s NAME -w`, and
run a command that needs it with `with-keys NAME command`.

## New machine

    zsh <(curl -fsSL https://raw.githubusercontent.com/RoryLawless/dotfiles/main/.config/dotfiles/install.sh)

The script installs the Command Line Tools if they are missing and clones the
repository over HTTPS. Before moving any files, it checks the parent directories
of tracked paths and stops if it finds a symlink or a non-directory. It moves
existing files at checkout destinations to `~/.cfg-backup/checkout.*`, checks
out, writes the exclude rules, installs Homebrew, runs `brew bundle`, restores
Pixi tools and completion links, writes templates for `local.zsh` and
`config.local`, and creates the borgmatic config symlink and backup log
directory. Rerun the script to resume an interrupted first checkout. Each
checkout attempt uses its own backup directory. Once the checkout exists,
`zsh ~/.config/dotfiles/install.sh` runs the same steps and is safe to repeat.

Then finish by hand:

1. Fill in the email and signing key in `~/.config/git/config.local`.
2. Restore `~/.ssh/git-personal` and add it to the SSH agent.
3. Switch the remote to SSH:
   `config remote set-url origin git@github.com:RoryLawless/dotfiles.git`
4. Restore `~/.Renviron`, and the backup's `repositories.yaml`, `pushover-token`
   and `pushover-user` in `~/.daily-backup`, with mode 600. Add any API keys to
   the Keychain.
5. Register the Borg LaunchAgent as described in `~/.daily-backup/README.md`
   and set up the IMAP LaunchAgent as described below.
6. Install R with `rig add release` if the machine has no R installation.
   Installing `r-rig` alone does not install R.
7. Open a new terminal.

### IMAP backup

The Brewfile installs `imap-backup`. The LaunchAgent runs
`~/.daily-backup/imap-backup.zsh`, which sends a Pushover notification if the
backup fails, using `pushover-token` and `pushover-user` from the same
directory. The plist and script use `/opt/homebrew` and `/Users/rory`. Adjust
the paths before registering the job if your Homebrew prefix or home directory
differs.

To test the notification, give the script an env file that does not exist:

```sh
zsh ~/.daily-backup/imap-backup.zsh /nonexistent
```

Create `~/.imap-email-backup/logs`. Restore
`~/.imap-email-backup/imap-backup.env` with mode 600. It contains these shell
assignments, using your own account, server hostname, and backup directory.

```sh
IMAP_EMAIL='you@example.com'
IMAP_SERVER='imap.example.com'
IMAP_BACKUP_DIR="$HOME/.imap-email-backup/mail"
```

Create the directory named by `IMAP_BACKUP_DIR` and restore any existing mail
backup there. Restore the generic password in your login Keychain with the
account set to `IMAP_EMAIL` and service set to `imap-backup`. If the Keychain
item uses a different service, set `IMAP_KEYCHAIN_SERVICE` to that name in the
env file. The job reads the password from the Keychain.

Lint and register the plist from your macOS login session, then verify it is
loaded.

```sh
plist="$HOME/Library/LaunchAgents/com.rory.imap-backup.daily.plist"
plutil -lint "$plist" &&
  launchctl bootstrap "gui/$(id -u)" "$plist" &&
  launchctl print "gui/$(id -u)/com.rory.imap-backup.daily"
```

The job is scheduled for 17:30. After it runs, check the last exit status with
`launchctl print` and the logs under `~/.imap-email-backup/logs/`.

### Pixi global tools

`~/.config/pixi/manifests/pixi-global.toml` records the global tools and
exposed command names. Keep changes made by `pixi global install`,
`uninstall`, or `expose` in the dotfiles repository. This manifest records
package requirements, not an exact lock of installed versions.

The installer restores these tools automatically. To repeat this separately:

```sh
zsh ~/.config/dotfiles/sync-pixi.zsh
```

The helper runs `pixi global sync`, links package-provided zsh completions,
and invalidates the completion dump when links change. Homebrew manages
Pixi itself; Pixi manages Air, Jarl, Ruff, Ty, DuckDB, Quarto, Marimo, the
Python language server, and the cookiecutter-data-science CLI.

Set `PIXI_HOME` before installing environments. Moving existing environment
directories can leave absolute interpreter and activation paths pointing to
the old location; `global sync` alone may not repair those paths. Reinstall
the affected packages with `pixi global install --force-reinstall`, preserving
any explicit exposure mappings (such as `pylsp`).

### R package updater

`~/.local/bin/rupdate` checks for R package updates and installs them with pak.
It updates package copies in their existing writable libraries and marks
updates in read-only libraries as skipped. Pak can use dependencies from other
active libraries. The dry run lists candidate package updates. Pak may also
update dependencies during installation.

R excludes core packages such as `stats` from the update check. Recommended
packages such as `MASS` can be installed separately from the copy shipped with
R, so both copies can appear in the update list.

On each new machine, install its dependencies and generate the Rapp launcher
by running this in R:

```r
install.packages(c("Rapp", "pak"))
Rapp::install_pkg_cli_apps("Rapp")
```

The launcher is installed in `~/.local/bin`, which the zsh configuration
already adds to `PATH`. Track the `rupdate` script, but regenerate the `Rapp`
launcher on each machine rather than tracking it in Git.

```sh
rupdate             # Check for updates and install them
rupdate --dry-run   # List updates without installing
rupdate --help      # Show help
```

## Checks

```sh
(
    set -e
    for file in ~/.zshenv ~/.config/zsh/.zprofile ~/.config/zsh/.zshrc \
        ~/.config/dotfiles/install.sh ~/.config/dotfiles/sync-pixi.zsh \
        ~/.config/dotfiles/tests/test-backup.zsh ~/.daily-backup/imap-backup.zsh; do
        zsh -n "$file"
    done
    emacs --batch -l ~/.config/emacs/init.el
    zsh ~/.config/dotfiles/tests/test-backup.zsh
)
```
