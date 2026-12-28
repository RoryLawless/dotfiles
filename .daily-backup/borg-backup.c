/* Runs borgmatic as a child and waits for it, so that macOS attributes the
   file access to BorgBackup.app. Do not change this to exec. Keep the
   arguments in step with what the backup should do, then run build-app.sh. */
#include <errno.h>
#include <signal.h>
#include <spawn.h>
#include <stdio.h>
#include <string.h>
#include <sys/wait.h>

extern char **environ;
static pid_t child;

static void forward(int sig) { if (child > 0) kill(child, sig); }

int main(void) {
    char *args[] = {"/usr/bin/caffeinate", "-i",
                    "/opt/homebrew/bin/borgmatic",
                    "--config", "/Users/rory/.daily-backup/borgmatic.yaml",
                    "create", "prune", "compact", "check", NULL};
    int err = posix_spawn(&child, args[0], NULL, NULL, args, environ);
    if (err) {
        fprintf(stderr, "borg-backup: %s\n", strerror(err));
        return 127;
    }
    signal(SIGTERM, forward);
    signal(SIGINT, forward);

    int status;
    while (waitpid(child, &status, 0) < 0)
        if (errno != EINTR) return 1;
    return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}
