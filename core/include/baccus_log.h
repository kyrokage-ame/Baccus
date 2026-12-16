#ifndef BACCUS_LOG_H
#define BACCUS_LOG_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
int baccus_log_install(const char *dir);
void baccus_log_write(const char *message);
void baccus_log_mark_ready(void);
int baccus_log_crash_pending(void);
int baccus_log_report(char *out, size_t out_size);
#ifdef __cplusplus
}
#endif
#endif
