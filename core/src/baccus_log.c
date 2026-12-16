#include "baccus_log.h"
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#ifndef _WIN32
#include <unistd.h>
#endif

static char log_path[1024];
static char state_path[1024];
static int pending;

static void path_join(char *out, size_t size, const char *dir,
                      const char *name) {
    snprintf(out, size, "%s/%s", dir && dir[0] ? dir : ".", name);
}

static void write_state(const char *stage) {
    FILE *f;
    if (!state_path[0]) return;
    f = fopen(state_path, "w");
    if (!f) return;
    fprintf(f, "stage=%s\nupdated=%ld\n", stage, (long)time(NULL));
    fclose(f);
}

void baccus_log_write(const char *message) {
    FILE *f;
    long size = 0;
    if (!log_path[0]) return;
    f = fopen(log_path, "a+");
    if (!f) return;
    fseek(f, 0, SEEK_END);
    size = ftell(f);
    if (size > 4194304) {
        char old_path[1040];
        fclose(f);
        snprintf(old_path, sizeof(old_path), "%s.old", log_path);
        remove(old_path);
        rename(log_path, old_path);
        f = fopen(log_path, "a");
        if (!f) return;
    }
    fprintf(f, "%ld pid=%d %s\n", (long)time(NULL),
#ifdef _WIN32
            0,
#else
            (int)getpid(),
#endif
            message ? message : "");
    fclose(f);
}

static void on_signal(int sig) {
    char buf[64];
    snprintf(buf, sizeof(buf), "signal %d", sig);
    baccus_log_write(buf);
    write_state("crash");
    signal(sig, SIG_DFL);
    raise(sig);
}

int baccus_log_install(const char *dir) {
#ifdef _WIN32
    static const int signals[] = {SIGABRT, SIGFPE, SIGILL, SIGSEGV};
#else
    static const int signals[] = {SIGABRT, SIGBUS, SIGFPE, SIGILL,
                                  SIGSEGV, SIGTRAP};
#endif
    size_t i;
    FILE *f;
    char line[128] = "";
    path_join(log_path, sizeof(log_path), dir, "baccus-log.txt");
    path_join(state_path, sizeof(state_path), dir,
              "baccus-startup-state.txt");
    f = fopen(state_path, "r");
    if (f) {
        if (fgets(line, sizeof(line), f)
            && strstr(line, "stage=ready") == NULL
            && strstr(line, "stage=") != NULL)
            pending = 1;
        fclose(f);
    }
    for (i = 0; i < sizeof(signals) / sizeof(signals[0]); i++)
        signal(signals[i], on_signal);
    write_state("running");
    baccus_log_write("launch");
    return pending;
}

void baccus_log_mark_ready(void) {
    pending = 0;
    write_state("ready");
}

int baccus_log_crash_pending(void) {
    return pending;
}

static size_t append_tail(char *out, size_t out_size, size_t used,
                          const char *path, long limit) {
    FILE *f = fopen(path, "rb");
    long size;
    size_t want;
    if (!f || used + 1 >= out_size) {
        if (f) fclose(f);
        return used;
    }
    fseek(f, 0, SEEK_END);
    size = ftell(f);
    want = (size_t)(size > limit ? limit : size);
    if (want > out_size - used - 1) want = out_size - used - 1;
    fseek(f, size - (long)want, SEEK_SET);
    used += fread(out + used, 1, want, f);
    fclose(f);
    out[used] = '\0';
    return used;
}

int baccus_log_report(char *out, size_t out_size) {
    size_t used;
    char old_path[1040];
    if (!out || out_size < 64) return 0;
    used = (size_t)snprintf(out, out_size,
                            "Baccus 1.0\n--- log ---\n");
    used = append_tail(out, out_size, used, log_path, 196608);
    snprintf(old_path, sizeof(old_path), "%s.old", log_path);
    if (used + 24 < out_size)
        used += (size_t)snprintf(out + used, out_size - used,
                                 "\n--- previous log ---\n");
    used = append_tail(out, out_size, used, old_path, 65536);
    return (int)used;
}
