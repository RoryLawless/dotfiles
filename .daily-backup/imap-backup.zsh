#!/bin/zsh
# Daily IMAP backup, run by the com.rory.imap-backup.daily LaunchAgent. Sends a
# Pushover notification if any step fails.
# Usage: imap-backup.zsh [env-file]

env_file=${1:-$HOME/.imap-email-backup/imap-backup.env}
credentials=$HOME/.daily-backup

run_backup() (
  set -euo pipefail
  source "$env_file"
  password=$(/usr/bin/security find-generic-password -w -a "$IMAP_EMAIL" \
    -s "${IMAP_KEYCHAIN_SERVICE:-imap-backup}")
  IMAP_BACKUP_PASSWORD=$password /opt/homebrew/bin/imap-backup single backup \
    --email "$IMAP_EMAIL" --server "$IMAP_SERVER" \
    --password-environment-variable IMAP_BACKUP_PASSWORD \
    --path "$IMAP_BACKUP_DIR" --refresh
)

# The token and user key go to curl on stdin, which keeps them out of `ps`
notify_failure() {
  printf 'form-string = "token=%s"\nform-string = "user=%s"\n' \
    "$(<$credentials/pushover-token)" "$(<$credentials/pushover-user)" |
    /usr/bin/curl --silent --show-error --fail --max-time 30 --config - \
      --form-string "title=IMAP backup failed." \
      --form-string "message=Exit status $1. See ~/.imap-email-backup/logs/imap-backup.stderr.log" \
      https://api.pushover.net/1/messages.json >/dev/null
}

run_backup
rc=$?
(( rc == 0 )) || notify_failure $rc
exit $rc
