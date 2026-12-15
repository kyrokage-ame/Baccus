#include "baccus_light.h"
#include <stdio.h>
#include <string.h>
void baccus_arena_init(BaccusArena *a, unsigned char *buf, size_t cap) {
    a->buf = buf;
    a->cap = cap;
    a->used = 0;
}
void *baccus_arena_alloc(BaccusArena *a, size_t n, size_t align) {
    size_t off = a->used;
    if (align > 1) {
        size_t rem = off % align;
        if (rem) off += align - rem;
    }
    if (off + n > a->cap) return NULL;
    a->used = off + n;
    return a->buf + off;
}
void baccus_arena_reset(BaccusArena *a) { a->used = 0; }
size_t baccus_arena_used(const BaccusArena *a) { return a->used; }
void baccus_lru_init(BaccusLru *c, int cap) {
    memset(c, 0, sizeof(*c));
    if (cap < 1) cap = 1;
    if (cap > 64) cap = 64;
    c->cap = cap;
}
int baccus_lru_get(BaccusLru *c, const char *key, long *out) {
    int i;
    for (i = 0; i < c->cap; i++) {
        if (c->entries[i].used && strcmp(c->entries[i].key, key) == 0) {
            c->entries[i].tick = ++c->tick;
            c->hits++;
            if (out) *out = c->entries[i].value;
            return 1;
        }
    }
    c->misses++;
    return 0;
}
void baccus_lru_put(BaccusLru *c, const char *key, long value) {
    int i;
    int slot = -1;
    unsigned long oldest = 0;
    for (i = 0; i < c->cap; i++) {
        if (c->entries[i].used && strcmp(c->entries[i].key, key) == 0) {
            slot = i;
            break;
        }
        if (!c->entries[i].used) {
            slot = i;
            break;
        }
        if (slot < 0 || c->entries[i].tick < oldest) {
            oldest = c->entries[i].tick;
            slot = i;
        }
    }
    if (slot < 0) slot = 0;
    if (!c->entries[slot].used) c->count++;
    snprintf(c->entries[slot].key, sizeof(c->entries[slot].key), "%s", key);
    c->entries[slot].value = value;
    c->entries[slot].tick = ++c->tick;
    c->entries[slot].used = 1;
}
void baccus_image_decode_size(int w, int h, int max_px, int *out_w, int *out_h) {
    int scale = 1;
    if (w < 1) w = 1;
    if (h < 1) h = 1;
    if (max_px < 16) max_px = 16;
    while (w / (scale * 2) >= 1 && h / (scale * 2) >= 1 &&
           (w / (scale * 2) > max_px || h / (scale * 2) > max_px)) {
        scale *= 2;
    }
    while (w / scale > max_px || h / scale > max_px) scale *= 2;
    *out_w = w / scale;
    *out_h = h / scale;
    if (*out_w < 1) *out_w = 1;
    if (*out_h < 1) *out_h = 1;
}
long baccus_image_decoded_bytes(int w, int h, int max_px) {
    int ow, oh;
    baccus_image_decode_size(w, h, max_px, &ow, &oh);
    return (long)ow * (long)oh * 4L;
}
int baccus_sqlite_pragmas(char *out, size_t out_len, long cache_kb) {
    if (cache_kb < 64) cache_kb = 64;
    if (cache_kb > 8192) cache_kb = 8192;
    return snprintf(out, out_len,
        "PRAGMA cache_size=-%ld;PRAGMA mmap_size=0;PRAGMA journal_mode=WAL;"
        "PRAGMA synchronous=NORMAL;PRAGMA temp_store=FILE;",
        cache_kb);
}
int baccus_light_selftest(void) {
    unsigned char buf[1024];
    BaccusArena a;
    BaccusLru c;
    long v = 0;
    int ow = 0, oh = 0;
    char sql[256];
    baccus_arena_init(&a, buf, sizeof(buf));
    if (!baccus_arena_alloc(&a, 100, 16)) return 0;
    if (!baccus_arena_alloc(&a, 100, 16)) return 0;
    if (baccus_arena_used(&a) > 256) return 0;
    baccus_arena_reset(&a);
    if (baccus_arena_used(&a) != 0) return 0;
    if (baccus_arena_alloc(&a, 4096, 8)) return 0;
    baccus_lru_init(&c, 3);
    baccus_lru_put(&c, "a", 1);
    baccus_lru_put(&c, "b", 2);
    baccus_lru_put(&c, "c", 3);
    if (!baccus_lru_get(&c, "a", &v) || v != 1) return 0;
    baccus_lru_put(&c, "d", 4);
    if (baccus_lru_get(&c, "b", &v)) return 0;
    if (!baccus_lru_get(&c, "d", &v) || v != 4) return 0;
    baccus_image_decode_size(4000, 3000, 1024, &ow, &oh);
    if (ow > 1024 || oh > 1024) return 0;
    if (baccus_image_decoded_bytes(4000, 3000, 1024) >= 4000L * 3000L * 4L) return 0;
    if (baccus_sqlite_pragmas(sql, sizeof(sql), 512) <= 0) return 0;
    if (!strstr(sql, "cache_size=-512")) return 0;
    return 1;
}
