#ifndef BACCUS_LIGHT_H
#define BACCUS_LIGHT_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
    unsigned char *buf;
    size_t cap;
    size_t used;
} BaccusArena;
void baccus_arena_init(BaccusArena *a, unsigned char *buf, size_t cap);
void *baccus_arena_alloc(BaccusArena *a, size_t n, size_t align);
void baccus_arena_reset(BaccusArena *a);
size_t baccus_arena_used(const BaccusArena *a);
typedef struct {
    char key[64];
    long value;
    unsigned long tick;
    int used;
} BaccusLruEntry;
typedef struct {
    BaccusLruEntry entries[64];
    int cap;
    int count;
    unsigned long tick;
    long hits;
    long misses;
} BaccusLru;
void baccus_lru_init(BaccusLru *c, int cap);
int baccus_lru_get(BaccusLru *c, const char *key, long *out);
void baccus_lru_put(BaccusLru *c, const char *key, long value);
void baccus_image_decode_size(int w, int h, int max_px, int *out_w, int *out_h);
long baccus_image_decoded_bytes(int w, int h, int max_px);
int baccus_sqlite_pragmas(char *out, size_t out_len, long cache_kb);
int baccus_light_selftest(void);
#ifdef __cplusplus
}
#endif
#endif
