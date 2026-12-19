#include "baccus_aes128.h"
void *memcpy(void *dst, const void *src, size_t n);
void *memmove(void *dst, const void *src, size_t n);
void *memset(void *dst, int c, size_t n);
int memcmp(const void *a, const void *b, size_t n);
int strcmp(const char *a, const char *b);

static unsigned char xtime(unsigned char x) {
    return (unsigned char)((x << 1) ^ ((x & 0x80) ? 0x1b : 0x00));
}

static unsigned char rotl8(unsigned char x, int n) {
    return (unsigned char)((x << n) | (x >> (8 - n)));
}

static void build_sboxes(BaccusAes128 *ctx) {
    unsigned char exp_table[256];
    unsigned char log_table[256];
    unsigned char x = 1;
    int i;
    for (i = 0; i < 255; i++) {
        exp_table[i] = x;
        log_table[x] = (unsigned char)i;
        x = (unsigned char)(xtime(x) ^ x);
    }
    exp_table[255] = exp_table[0];
    for (i = 0; i < 256; i++) {
        unsigned char inv = i == 0 ? 0 : exp_table[255 - log_table[i]];
        unsigned char s = (unsigned char)(inv ^ rotl8(inv, 1) ^ rotl8(inv, 2) ^ rotl8(inv, 3) ^ rotl8(inv, 4) ^ 0x63);
        ctx->sbox[i] = s;
        ctx->inv_sbox[s] = (unsigned char)i;
    }
}

void baccus_aes128_init(BaccusAes128 *ctx, const unsigned char key[16]) {
    static const unsigned char rcon[10] = {0x01,0x02,0x04,0x08,0x10,0x20,0x40,0x80,0x1b,0x36};
    int i;
    build_sboxes(ctx);
    memcpy(ctx->round_key, key, 16);
    for (i = 4; i < 44; i++) {
        unsigned char t[4];
        memcpy(t, ctx->round_key + (i - 1) * 4, 4);
        if ((i % 4) == 0) {
            unsigned char first = t[0];
            t[0] = (unsigned char)(ctx->sbox[t[1]] ^ rcon[i / 4 - 1]);
            t[1] = ctx->sbox[t[2]];
            t[2] = ctx->sbox[t[3]];
            t[3] = ctx->sbox[first];
        }
        ctx->round_key[i * 4 + 0] = (unsigned char)(ctx->round_key[(i - 4) * 4 + 0] ^ t[0]);
        ctx->round_key[i * 4 + 1] = (unsigned char)(ctx->round_key[(i - 4) * 4 + 1] ^ t[1]);
        ctx->round_key[i * 4 + 2] = (unsigned char)(ctx->round_key[(i - 4) * 4 + 2] ^ t[2]);
        ctx->round_key[i * 4 + 3] = (unsigned char)(ctx->round_key[(i - 4) * 4 + 3] ^ t[3]);
    }
}

static void add_round_key(unsigned char state[16], const unsigned char *rk) {
    int i;
    for (i = 0; i < 16; i++) state[i] ^= rk[i];
}

static void sub_bytes(unsigned char state[16], const unsigned char *box) {
    int i;
    for (i = 0; i < 16; i++) state[i] = box[state[i]];
}

static void shift_rows(unsigned char s[16]) {
    unsigned char t;
    t = s[1]; s[1] = s[5]; s[5] = s[9]; s[9] = s[13]; s[13] = t;
    t = s[2]; s[2] = s[10]; s[10] = t; t = s[6]; s[6] = s[14]; s[14] = t;
    t = s[15]; s[15] = s[11]; s[11] = s[7]; s[7] = s[3]; s[3] = t;
}

static void inv_shift_rows(unsigned char s[16]) {
    unsigned char t;
    t = s[13]; s[13] = s[9]; s[9] = s[5]; s[5] = s[1]; s[1] = t;
    t = s[2]; s[2] = s[10]; s[10] = t; t = s[6]; s[6] = s[14]; s[14] = t;
    t = s[3]; s[3] = s[7]; s[7] = s[11]; s[11] = s[15]; s[15] = t;
}

static void mix_columns(unsigned char s[16]) {
    int c;
    for (c = 0; c < 4; c++) {
        unsigned char *a = s + c * 4;
        unsigned char a0 = a[0], a1 = a[1], a2 = a[2], a3 = a[3];
        a[0] = (unsigned char)(xtime(a0) ^ (xtime(a1) ^ a1) ^ a2 ^ a3);
        a[1] = (unsigned char)(a0 ^ xtime(a1) ^ (xtime(a2) ^ a2) ^ a3);
        a[2] = (unsigned char)(a0 ^ a1 ^ xtime(a2) ^ (xtime(a3) ^ a3));
        a[3] = (unsigned char)((xtime(a0) ^ a0) ^ a1 ^ a2 ^ xtime(a3));
    }
}

static void inv_mix_columns(unsigned char s[16]) {
    int c;
    for (c = 0; c < 4; c++) {
        unsigned char *a = s + c * 4;
        unsigned char a0 = a[0], a1 = a[1], a2 = a[2], a3 = a[3];
        unsigned char x0 = xtime(a0), x1 = xtime(a1), x2 = xtime(a2), x3 = xtime(a3);
        unsigned char y0 = xtime(x0), y1 = xtime(x1), y2 = xtime(x2), y3 = xtime(x3);
        unsigned char z0 = xtime(y0), z1 = xtime(y1), z2 = xtime(y2), z3 = xtime(y3);
        a[0] = (unsigned char)((z0 ^ y0 ^ x0) ^ (z1 ^ x1 ^ a1) ^ (z2 ^ y2 ^ a2) ^ (z3 ^ a3));
        a[1] = (unsigned char)((z0 ^ a0) ^ (z1 ^ y1 ^ x1) ^ (z2 ^ x2 ^ a2) ^ (z3 ^ y3 ^ a3));
        a[2] = (unsigned char)((z0 ^ y0 ^ a0) ^ (z1 ^ a1) ^ (z2 ^ y2 ^ x2) ^ (z3 ^ x3 ^ a3));
        a[3] = (unsigned char)((z0 ^ x0 ^ a0) ^ (z1 ^ y1 ^ a1) ^ (z2 ^ a2) ^ (z3 ^ y3 ^ x3));
    }
}

void baccus_aes128_encrypt_block(const BaccusAes128 *ctx, const unsigned char in[16], unsigned char out[16]) {
    unsigned char s[16];
    int round;
    memcpy(s, in, 16);
    add_round_key(s, ctx->round_key);
    for (round = 1; round < 10; round++) {
        sub_bytes(s, ctx->sbox);
        shift_rows(s);
        mix_columns(s);
        add_round_key(s, ctx->round_key + round * 16);
    }
    sub_bytes(s, ctx->sbox);
    shift_rows(s);
    add_round_key(s, ctx->round_key + 160);
    memcpy(out, s, 16);
}

void baccus_aes128_decrypt_block(const BaccusAes128 *ctx, const unsigned char in[16], unsigned char out[16]) {
    unsigned char s[16];
    int round;
    memcpy(s, in, 16);
    add_round_key(s, ctx->round_key + 160);
    for (round = 9; round >= 1; round--) {
        inv_shift_rows(s);
        sub_bytes(s, ctx->inv_sbox);
        add_round_key(s, ctx->round_key + round * 16);
        inv_mix_columns(s);
    }
    inv_shift_rows(s);
    sub_bytes(s, ctx->inv_sbox);
    add_round_key(s, ctx->round_key);
    memcpy(out, s, 16);
}

void baccus_aes128_wipe(BaccusAes128 *ctx) {
    volatile unsigned char *p = (volatile unsigned char *)ctx;
    size_t i;
    for (i = 0; i < sizeof(*ctx); i++) p[i] = 0;
}
