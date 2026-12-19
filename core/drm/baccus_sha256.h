#ifndef BACCUS_SHA256_H
#define BACCUS_SHA256_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
    unsigned int state[8];
    unsigned long long total_len;
    unsigned char block[64];
    size_t block_len;
} BaccusSha256;
void baccus_sha256_init(BaccusSha256 *ctx);
void baccus_sha256_update(BaccusSha256 *ctx, const unsigned char *data, size_t len);
void baccus_sha256_final(BaccusSha256 *ctx, unsigned char out[32]);
void baccus_sha256(const unsigned char *data, size_t len, unsigned char out[32]);
void baccus_hmac_sha256(const unsigned char *key, size_t key_len,
                        const unsigned char *data, size_t data_len,
                        unsigned char out[32]);
#ifdef __cplusplus
}
#endif
#endif
