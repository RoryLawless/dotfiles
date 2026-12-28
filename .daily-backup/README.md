# Daily backup

borgmatic backs up the home directory every day at 19:00. The LaunchAgent
`com.borg.backup` starts `~/Applications/BorgBackup.app`, which runs borgmatic.
macOS attributes file access to the app, so only the app needs Full Disk Access
for Messages and the protected preference files.

## Files

`~/.daily-backup/borgmatic.yaml` is the borgmatic configuration and is tracked.
It includes the repository address from `repositories.yaml`, which is untracked
and mode 600.
`~/.config/borgmatic/config.yaml` is a symlink to it, created by the install
script, so borgmatic needs no `-c`.
The Pushover application token and user key are in `pushover-token` and
`pushover-user` in the same directory, one value per file, untracked and mode
600. The configuration reads them with `{credential file ...}`.
`~/.daily-backup/borg-exclude` holds the include and exclude patterns and is
tracked. `~/Library/LaunchAgents/com.borg.backup.plist` is the schedule and is
tracked too. `borg-backup.c` is the source of the app and `build-app.sh` builds
and signs it. Output goes to `~/Library/Logs/borg/borg-backup-out.log` and
`borg-backup-err.log`.

## Coverage

The home-directory backup includes `~/repos`, including Git metadata and
uncommitted work. Under `~/Library`, it includes Messages, Preferences,
LaunchAgents, Fonts, and `Application Support/Positron/User`. borgmatic also
stores a SQL dump of the Messages database. A failed dump may only appear in
the error log, so check it occasionally. Other
Application Support directories remain excluded. The filename exclusions in
`borg-exclude` (including `*.log`, `*.cache`, and `*.out`) still apply inside
repositories. Repository caches and dependencies can increase backup size.

The backup includes `~/.config/pixi/manifests/`. Pixi recreates the global tool
environments in `~/.config/pixi/envs/` when the dotfiles installer runs, so the
backup excludes that directory.

## Schedule

At 19:00 the app runs this, with `/opt/homebrew/bin` on PATH:

    /opt/homebrew/bin/borgmatic --config /Users/rory/.daily-backup/borgmatic.yaml create prune compact check

The arguments are set in `borg-backup.c`, not in the plist. After changing them,
run `zsh ~/.daily-backup/build-app.sh`, then remove the app from Full Disk Access
and add it again, because rebuilding changes its signature.

`prune` applies the retention policy and `compact` reclaims space. Check the
registration and the last exit status with:

    launchctl print gui/$(id -u)/com.borg.backup

## Commands

Validate the configuration:

    borgmatic config validate

Check the patterns against a synthetic local archive. This touches nothing
live:

    zsh ~/.config/dotfiles/tests/test-backup.zsh

Run a backup now. Use launchd so that the app's Full Disk Access applies. A
`borgmatic create` from a terminal cannot read Messages unless the terminal has
its own access:

    launchctl kickstart gui/$(id -u)/com.borg.backup

List archives, list files in the latest one, and restore a path from it:

    borgmatic repo-list
    borgmatic list --archive latest --path Users/rory/Documents
    borgmatic extract --archive latest --path Users/rory/Documents --destination ~/tmp/restore

Restore the Messages dump to a separate file. Without `--restore-path` this
replaces the live database. Create `~/tmp` first:

    borgmatic restore --archive latest --database messages --restore-path ~/tmp/chat-restored.db

Keep `BORG_PASSPHRASE` unset so the passphrase command in the configuration is
used.

## New machine

Install borgmatic from the Brewfile and restore `repositories.yaml`, `pushover-token`
and `pushover-user` with mode 600.
Build the app, then add `~/Applications/BorgBackup.app` under System Settings >
Privacy & Security > Full Disk Access. Register the plist, which the dotfiles
checkout puts in place:

    zsh ~/.daily-backup/build-app.sh
    mkdir -p ~/Library/Logs/borg
    launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/com.borg.backup.plist

The Keychain item that the passphrase command reads and SSH access to the
backup host must also exist.
