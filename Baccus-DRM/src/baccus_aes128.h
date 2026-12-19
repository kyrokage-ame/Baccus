#ifndef BACCUS_AES128_H
#define BACCUS_AES128_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
    unsigned char round_key[176];
    unsigned char sbox[256];
    unsigned char inv_sbox[256];
} BaccusAes128;
void baccus_aes128_init(BaccusAes128 *ctx, const unsigned char key[16]);
void baccus_aes128_encrypt_block(const BaccusAes128 *ctx, const unsigned char in[16], unsigned char out[16]);
void baccus_aes128_decrypt_block(const BaccusAes128 *ctx, const unsigned char in[16], unsigned char out[16]);
void baccus_aes128_wipe(BaccusAes128 *ctx);
#ifdef __cplusplus
}
#endif
#endif
