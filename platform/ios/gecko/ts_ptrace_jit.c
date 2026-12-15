#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#ifndef PT_ATTACHEXC
#define PT_ATTACHEXC 14
#endif
#ifndef PT_DETACH
#define PT_DETACH 11
#endif

int ptrace(int request, pid_t pid, caddr_t addr, int data);

int main(int argc, char *argv[]) {
    if (argc != 2) return 2;
    pid_t pid = (pid_t)strtol(argv[1], NULL, 10);
    if (pid <= 0) return 2;
    if (ptrace(PT_ATTACHEXC, pid, 0, 0) != 0) {
        fprintf(stderr, "PT_ATTACHEXC %d: %s\n", pid, strerror(errno));
        return 1;
    }
    int status = 0;
    waitpid(pid, &status, 0);
    if (ptrace(PT_DETACH, pid, 0, 0) != 0) {
        fprintf(stderr, "PT_DETACH %d: %s\n", pid, strerror(errno));
        return 1;
    }
    return 0;
}
