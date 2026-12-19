#include "baccus_sha256.h"
void *memcpy(void *dst, const void *src, size_t n);
void *memmove(void *dst, const void *src, size_t n);
void *memset(void *dst, int c, size_t n);
int memcmp(const void *a, const void *b, size_t n);
int strcmp(const char *a, const char *b);

static const unsigned int k_table[64] = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
};

#define ROTR(x, n) (((x) >> (n)) | ((x) << (32 - (n))))

static void compress(BaccusSha256 *ctx, const unsigned char block[64]) {
    unsigned int w[64];
    unsigned int a, b, c, d, e, f, g, h;
    int i;
    for (i = 0; i < 16; i++) {
        w[i] = ((unsigned int)block[i * 4] << 24) | ((unsigned int)block[i * 4 + 1] << 16) |
               ((unsigned int)block[i * 4 + 2] << 8) | (unsigned int)block[i * 4 + 3];
    }
    for (i = 16; i < 64; i++) {
        unsigned int s0 = ROTR(w[i - 15], 7) ^ ROTR(w[i - 15], 18) ^ (w[i - 15] >> 3);
        unsigned int s1 = ROTR(w[i - 2], 17) ^ ROTR(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    a = ctx->state[0]; b = ctx->state[1]; c = ctx->state[2]; d = ctx->state[3];
    e = ctx->state[4]; f = ctx->state[5]; g = ctx->state[6]; h = ctx->state[7];
    for (i = 0; i < 64; i++) {
        unsigned int s1 = ROTR(e, 6) ^ ROTR(e, 11) ^ ROTR(e, 25);
        unsigned int ch = (e & f) ^ (~e & g);
        unsigned int t1 = h + s1 + ch + k_table[i] + w[i];
        unsigned int s0 = ROTR(a, 2) ^ ROTR(a, 13) ^ ROTR(a, 22);
        unsigned int maj = (a & b) ^ (a & c) ^ (b & c);
        unsigned int t2 = s0 + maj;
        h = g; g = f; f = e; e = d + t1; d = c; c = b; b = a; a = t1 + t2;
    }
    ctx->state[0] += a; ctx->state[1] += b; ctx->state[2] += c; ctx->state[3] += d;
    ctx->state[4] += e; ctx->state[5] += f; ctx->state[6] += g; ctx->state[7] += h;
}

void baccus_sha256_init(BaccusSha256 *ctx) {
    ctx->state[0] = 0x6a09e667u; ctx->state[1] = 0xbb67ae85u;
    ctx->state[2] = 0x3c6ef372u; ctx->state[3] = 0xa54ff53au;
    ctx->state[4] = 0x510e527fu; ctx->state[5] = 0x9b05688cu;
    ctx->state[6] = 0x1f83d9abu; ctx->state[7] = 0x5be0cd19u;
    ctx->total_len = 0;
    ctx->block_len = 0;
}

void baccus_sha256_update(BaccusSha256 *ctx, const unsigned char *data, size_t len) {
    ctx->total_len += len;
    while (len > 0) {
        size_t take = 64 - ctx->block_len;
        if (take > len) take = len;
        memcpy(ctx->block + ctx->block_len, data, take);
        ctx->block_len += take;
        data += take;
        len -= take;
        if (ctx->block_len == 64) {
            compress(ctx, ctx->block);
            ctx->block_len = 0;
        }
    }
}

void baccus_sha256_final(BaccusSha256 *ctx, unsigned char out[32]) {
    unsigned long long bit_len = ctx->total_len * 8;
    unsigned char pad = 0x80;
    unsigned char zero = 0x00;
    unsigned char len_bytes[8];
    int i;
    baccus_sha256_update(ctx, &pad, 1);
    while (ctx->block_len != 56) baccus_sha256_update(ctx, &zero, 1);
    for (i = 0; i < 8; i++) len_bytes[i] = (unsigned char)(bit_len >> (56 - i * 8));
    {
        unsigned long long saved = ctx->total_len;
        baccus_sha256_update(ctx, len_bytes, 8);
        ctx->total_len = saved;
    }
    for (i = 0; i < 8; i++) {
        out[i * 4] = (unsigned char)(ctx->state[i] >> 24);
        out[i * 4 + 1] = (unsigned char)(ctx->state[i] >> 16);
        out[i * 4 + 2] = (unsigned char)(ctx->state[i] >> 8);
        out[i * 4 + 3] = (unsigned char)ctx->state[i];
    }
}

void baccus_sha256(const unsigned char *data, size_t len, unsigned char out[32]) {
    BaccusSha256 ctx;
    baccus_sha256_init(&ctx);
    baccus_sha256_update(&ctx, data, len);
    baccus_sha256_final(&ctx, out);
}

void baccus_hmac_sha256(const unsigned char *key, size_t key_len,
                        const unsigned char *data, size_t data_len,
                        unsigned char out[32]) {
    unsigned char key_block[64];
    unsigned char pad[64];
    unsigned char inner[32];
    BaccusSha256 ctx;
    size_t i;
    memset(key_block, 0, sizeof(key_block));
    if (key_len > 64) {
        baccus_sha256(key, key_len, key_block);
    } else if (key_len > 0) {
        memcpy(key_block, key, key_len);
    }
    for (i = 0; i < 64; i++) pad[i] = (unsigned char)(key_block[i] ^ 0x36);
    baccus_sha256_init(&ctx);
    baccus_sha256_update(&ctx, pad, 64);
    baccus_sha256_update(&ctx, data, data_len);
    baccus_sha256_final(&ctx, inner);
    for (i = 0; i < 64; i++) pad[i] = (unsigned char)(key_block[i] ^ 0x5c);
    baccus_sha256_init(&ctx);
    baccus_sha256_update(&ctx, pad, 64);
    baccus_sha256_update(&ctx, inner, 32);
    baccus_sha256_final(&ctx, out);
    memset(key_block, 0, sizeof(key_block));
    memset(pad, 0, sizeof(pad));
}
