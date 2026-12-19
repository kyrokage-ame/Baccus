#include "baccus_drm.h"
#include "baccus_aes128.h"
#include "baccus_sha256.h"
void *memcpy(void *dst, const void *src, size_t n);
void *memmove(void *dst, const void *src, size_t n);
void *memset(void *dst, int c, size_t n);
int memcmp(const void *a, const void *b, size_t n);
int strcmp(const char *a, const char *b);

static const BaccusDrmKeySystem key_systems[] = {
    {"org.w3.clearkey", NULL, "ClearKey",
     {0x10,0x77,0xef,0xec,0xc0,0xb2,0x4d,0x02,0xac,0xe3,0x3c,0x1e,0x52,0xe2,0xfb,0x4b},
     BACCUS_DRM_SCHEME_CENC | BACCUS_DRM_SCHEME_CBCS,
     BACCUS_DRM_SESSION_TEMPORARY,
     BACCUS_DRM_CAP_DECRYPT_IN_CORE | BACCUS_DRM_CAP_CLEARKEY_JSON,
     BACCUS_DRM_ROBUSTNESS_SW, "JWK JSON, oct keys"},
    {"com.huawei.wiseplay", "com.wiseplay.drm", "ChinaDRM (WisePlay)",
     {0x3d,0x5e,0x6d,0x35,0x9b,0x9a,0x41,0xe8,0xb8,0x43,0xdd,0x3c,0x6e,0x72,0xc4,0x2c},
     BACCUS_DRM_SCHEME_CENC | BACCUS_DRM_SCHEME_CBCS,
     BACCUS_DRM_SESSION_TEMPORARY | BACCUS_DRM_SESSION_PERSISTENT_LICENSE,
     BACCUS_DRM_CAP_DECRYPT_IN_CORE | BACCUS_DRM_CAP_WRAPPED_LICENSE | BACCUS_DRM_CAP_PERSISTENT,
     BACCUS_DRM_ROBUSTNESS_SW, "Baccus wrapped license; proprietary license via platform CDM bridge"},
    {"app.kyrokageame.baccus.drm", NULL, "Baccus DRM",
     {0xba,0xcc,0x05,0x10,0x1e,0x7a,0x4b,0x00,0x9d,0x72,0x6d,0x01,0x00,0x00,0x00,0x01},
     BACCUS_DRM_SCHEME_CENC | BACCUS_DRM_SCHEME_CBCS,
     BACCUS_DRM_SESSION_TEMPORARY | BACCUS_DRM_SESSION_PERSISTENT_LICENSE |
     BACCUS_DRM_SESSION_PERSISTENT_USAGE_RECORD,
     BACCUS_DRM_CAP_DECRYPT_IN_CORE | BACCUS_DRM_CAP_WRAPPED_LICENSE |
     BACCUS_DRM_CAP_PERSISTENT | BACCUS_DRM_CAP_DISTINCTIVE_ID,
     BACCUS_DRM_ROBUSTNESS_SW, "Baccus wrapped license"},
    {"com.widevine.alpha", NULL, "Widevine",
     {0xed,0xef,0x8b,0xa9,0x79,0xd6,0x4a,0xce,0xa3,0xc8,0x27,0xdc,0xd5,0x1d,0x21,0xed},
     BACCUS_DRM_SCHEME_CENC | BACCUS_DRM_SCHEME_CBCS,
     BACCUS_DRM_SESSION_TEMPORARY | BACCUS_DRM_SESSION_PERSISTENT_LICENSE |
     BACCUS_DRM_SESSION_PERSISTENT_USAGE_RECORD,
     BACCUS_DRM_CAP_BRIDGE_ONLY | BACCUS_DRM_CAP_PERSISTENT | BACCUS_DRM_CAP_DISTINCTIVE_ID,
     BACCUS_DRM_ROBUSTNESS_HW_ALL, "platform CDM"},
    {"com.microsoft.playready", "com.microsoft.playready.recommendation", "PlayReady",
     {0x9a,0x04,0xf0,0x79,0x98,0x40,0x42,0x86,0xab,0x92,0xe6,0x5b,0xe0,0x88,0x5f,0x95},
     BACCUS_DRM_SCHEME_CENC | BACCUS_DRM_SCHEME_CBCS,
     BACCUS_DRM_SESSION_TEMPORARY | BACCUS_DRM_SESSION_PERSISTENT_LICENSE |
     BACCUS_DRM_SESSION_PERSISTENT_USAGE_RECORD,
     BACCUS_DRM_CAP_BRIDGE_ONLY | BACCUS_DRM_CAP_PERSISTENT | BACCUS_DRM_CAP_DISTINCTIVE_ID,
     BACCUS_DRM_ROBUSTNESS_HW_ALL, "platform CDM"},
    {"com.apple.fps", "com.apple.fps.1_0", "FairPlay",
     {0x94,0xce,0x86,0xfb,0x07,0xff,0x4f,0x43,0xad,0xb8,0x93,0xd2,0xfa,0x96,0x8c,0xa2},
     BACCUS_DRM_SCHEME_CBCS,
     BACCUS_DRM_SESSION_TEMPORARY | BACCUS_DRM_SESSION_PERSISTENT_LICENSE,
     BACCUS_DRM_CAP_BRIDGE_ONLY | BACCUS_DRM_CAP_PERSISTENT | BACCUS_DRM_CAP_DISTINCTIVE_ID,
     BACCUS_DRM_ROBUSTNESS_HW_ALL, "platform CDM"}
};

int baccus_drm_key_system_count(void) {
    return (int)(sizeof(key_systems) / sizeof(key_systems[0]));
}

const BaccusDrmKeySystem *baccus_drm_key_system_at(int index) {
    if (index < 0 || index >= baccus_drm_key_system_count()) return NULL;
    return &key_systems[index];
}

const BaccusDrmKeySystem *baccus_drm_key_system_find(const char *key_system) {
    int i;
    if (!key_system) return NULL;
    for (i = 0; i < baccus_drm_key_system_count(); i++) {
        if (strcmp(key_systems[i].key_system, key_system) == 0) return &key_systems[i];
        if (key_systems[i].alias && strcmp(key_systems[i].alias, key_system) == 0) return &key_systems[i];
    }
    return NULL;
}

const BaccusDrmKeySystem *baccus_drm_key_system_find_by_system_id(const unsigned char system_id[16]) {
    int i;
    if (!system_id) return NULL;
    for (i = 0; i < baccus_drm_key_system_count(); i++) {
        if (memcmp(key_systems[i].system_id, system_id, 16) == 0) return &key_systems[i];
    }
    return NULL;
}

int baccus_drm_key_system_supports(const char *key_system, unsigned int scheme,
                                   unsigned int session_type, int robustness) {
    const BaccusDrmKeySystem *ks = baccus_drm_key_system_find(key_system);
    if (!ks) return 0;
    if (scheme && !(ks->schemes & scheme)) return 0;
    if (session_type && !(ks->session_types & session_type)) return 0;
    if (robustness > ks->max_robustness) return 0;
    return 1;
}

void baccus_drm_wipe(void *ptr, size_t len) {
    volatile unsigned char *p = (volatile unsigned char *)ptr;
    size_t i;
    if (!ptr) return;
    for (i = 0; i < len; i++) p[i] = 0;
}

static int subsamples_valid(size_t len, const BaccusDrmSubsample *subsamples, size_t count) {
    size_t total = 0;
    size_t i;
    if (!subsamples) return count == 0;
    for (i = 0; i < count; i++) {
        total += subsamples[i].clear_bytes + subsamples[i].protected_bytes;
        if (total > len) return 0;
    }
    return total == len;
}

static void iv_counter_init(unsigned char counter[16], const unsigned char *iv, size_t iv_len) {
    memset(counter, 0, 16);
    memcpy(counter, iv, iv_len);
}

static void counter_increment(unsigned char counter[16]) {
    int i;
    for (i = 15; i >= 0; i--) {
        counter[i]++;
        if (counter[i] != 0) break;
    }
}

int baccus_drm_cenc_crypt(const unsigned char key[16], const unsigned char *iv, size_t iv_len,
                          const unsigned char *in, unsigned char *out, size_t len,
                          const BaccusDrmSubsample *subsamples, size_t subsample_count) {
    BaccusAes128 aes;
    unsigned char counter[16];
    unsigned char keystream[16];
    size_t keystream_pos = 16;
    size_t pos = 0;
    size_t i;
    if (!key || !iv || !in || !out) return BACCUS_DRM_ERR_ARG;
    if (iv_len != 8 && iv_len != 16) return BACCUS_DRM_ERR_ARG;
    if (!subsamples_valid(len, subsamples, subsample_count)) return BACCUS_DRM_ERR_ARG;
    if (!subsamples) {
        BaccusDrmSubsample whole;
        whole.clear_bytes = 0;
        whole.protected_bytes = len;
        return baccus_drm_cenc_crypt(key, iv, iv_len, in, out, len, &whole, 1);
    }
    baccus_aes128_init(&aes, key);
    iv_counter_init(counter, iv, iv_len);
    for (i = 0; i < subsample_count; i++) {
        size_t j;
        if (subsamples[i].clear_bytes) {
            memmove(out + pos, in + pos, subsamples[i].clear_bytes);
            pos += subsamples[i].clear_bytes;
        }
        for (j = 0; j < subsamples[i].protected_bytes; j++) {
            if (keystream_pos >= 16) {
                baccus_aes128_encrypt_block(&aes, counter, keystream);
                counter_increment(counter);
                keystream_pos = 0;
            }
            out[pos] = (unsigned char)(in[pos] ^ keystream[keystream_pos++]);
            pos++;
        }
    }
    baccus_aes128_wipe(&aes);
    baccus_drm_wipe(keystream, sizeof(keystream));
    return BACCUS_DRM_OK;
}

static int cbcs_crypt(const unsigned char key[16], const unsigned char *iv, size_t iv_len,
                      unsigned int crypt_byte_block, unsigned int skip_byte_block, int encrypt,
                      const unsigned char *in, unsigned char *out, size_t len,
                      const BaccusDrmSubsample *subsamples, size_t subsample_count) {
    BaccusAes128 aes;
    unsigned char chain[16];
    unsigned char block[16];
    size_t block_offsets[16];
    size_t block_len = 0;
    unsigned long long block_index = 0;
    size_t pos = 0;
    size_t i;
    if (!key || !iv || !in || !out) return BACCUS_DRM_ERR_ARG;
    if (iv_len != 8 && iv_len != 16) return BACCUS_DRM_ERR_ARG;
    if (!subsamples_valid(len, subsamples, subsample_count)) return BACCUS_DRM_ERR_ARG;
    if (crypt_byte_block == 0 && skip_byte_block == 0) crypt_byte_block = 1;
    if (!subsamples) {
        BaccusDrmSubsample whole;
        whole.clear_bytes = 0;
        whole.protected_bytes = len;
        return cbcs_crypt(key, iv, iv_len, crypt_byte_block, skip_byte_block, encrypt,
                          in, out, len, &whole, 1);
    }
    baccus_aes128_init(&aes, key);
    iv_counter_init(chain, iv, iv_len);
    for (i = 0; i < subsample_count; i++) {
        size_t j;
        if (subsamples[i].clear_bytes) {
            memmove(out + pos, in + pos, subsamples[i].clear_bytes);
            pos += subsamples[i].clear_bytes;
        }
        for (j = 0; j < subsamples[i].protected_bytes; j++) {
            block[block_len] = in[pos];
            block_offsets[block_len] = pos;
            block_len++;
            pos++;
            if (block_len == 16) {
                unsigned int cycle = crypt_byte_block + skip_byte_block;
                int do_crypt = crypt_byte_block > 0 &&
                               (block_index % cycle) < crypt_byte_block;
                unsigned char result[16];
                size_t b;
                if (do_crypt && encrypt) {
                    unsigned char xored[16];
                    for (b = 0; b < 16; b++) xored[b] = (unsigned char)(block[b] ^ chain[b]);
                    baccus_aes128_encrypt_block(&aes, xored, result);
                    memcpy(chain, result, 16);
                } else if (do_crypt) {
                    unsigned char plain[16];
                    baccus_aes128_decrypt_block(&aes, block, plain);
                    for (b = 0; b < 16; b++) result[b] = (unsigned char)(plain[b] ^ chain[b]);
                    memcpy(chain, block, 16);
                } else {
                    memcpy(result, block, 16);
                }
                for (b = 0; b < 16; b++) out[block_offsets[b]] = result[b];
                block_len = 0;
                block_index++;
            }
        }
    }
    {
        size_t b;
        for (b = 0; b < block_len; b++) out[block_offsets[b]] = block[b];
    }
    baccus_aes128_wipe(&aes);
    baccus_drm_wipe(block, sizeof(block));
    baccus_drm_wipe(chain, sizeof(chain));
    return BACCUS_DRM_OK;
}

int baccus_drm_cbcs_decrypt(const unsigned char key[16], const unsigned char *iv, size_t iv_len,
                            unsigned int crypt_byte_block, unsigned int skip_byte_block,
                            const unsigned char *in, unsigned char *out, size_t len,
                            const BaccusDrmSubsample *subsamples, size_t subsample_count) {
    return cbcs_crypt(key, iv, iv_len, crypt_byte_block, skip_byte_block, 0,
                      in, out, len, subsamples, subsample_count);
}

int baccus_drm_cbcs_encrypt(const unsigned char key[16], const unsigned char *iv, size_t iv_len,
                            unsigned int crypt_byte_block, unsigned int skip_byte_block,
                            const unsigned char *in, unsigned char *out, size_t len,
                            const BaccusDrmSubsample *subsamples, size_t subsample_count) {
    return cbcs_crypt(key, iv, iv_len, crypt_byte_block, skip_byte_block, 1,
                      in, out, len, subsamples, subsample_count);
}

int baccus_drm_key_wrap(const unsigned char kek[16], const unsigned char key[16],
                        unsigned char wrapped[24]) {
    BaccusAes128 aes;
    unsigned char a[8];
    unsigned char r[16];
    unsigned char block[16];
    int i, j;
    if (!kek || !key || !wrapped) return BACCUS_DRM_ERR_ARG;
    memset(a, 0xa6, 8);
    memcpy(r, key, 16);
    baccus_aes128_init(&aes, kek);
    for (j = 0; j <= 5; j++) {
        for (i = 1; i <= 2; i++) {
            unsigned long long t = (unsigned long long)(2 * j + i);
            int b;
            memcpy(block, a, 8);
            memcpy(block + 8, r + (i - 1) * 8, 8);
            baccus_aes128_encrypt_block(&aes, block, block);
            memcpy(a, block, 8);
            for (b = 7; b >= 0 && t; b--) {
                a[b] ^= (unsigned char)(t & 0xff);
                t >>= 8;
            }
            memcpy(r + (i - 1) * 8, block + 8, 8);
        }
    }
    memcpy(wrapped, a, 8);
    memcpy(wrapped + 8, r, 16);
    baccus_aes128_wipe(&aes);
    baccus_drm_wipe(r, sizeof(r));
    baccus_drm_wipe(block, sizeof(block));
    return BACCUS_DRM_OK;
}

int baccus_drm_key_unwrap(const unsigned char kek[16], const unsigned char wrapped[24],
                          unsigned char key[16]) {
    BaccusAes128 aes;
    unsigned char a[8];
    unsigned char r[16];
    unsigned char block[16];
    int i, j;
    unsigned char diff = 0;
    if (!kek || !wrapped || !key) return BACCUS_DRM_ERR_ARG;
    memcpy(a, wrapped, 8);
    memcpy(r, wrapped + 8, 16);
    baccus_aes128_init(&aes, kek);
    for (j = 5; j >= 0; j--) {
        for (i = 2; i >= 1; i--) {
            unsigned long long t = (unsigned long long)(2 * j + i);
            int b;
            for (b = 7; b >= 0 && t; b--) {
                a[b] ^= (unsigned char)(t & 0xff);
                t >>= 8;
            }
            memcpy(block, a, 8);
            memcpy(block + 8, r + (i - 1) * 8, 8);
            baccus_aes128_decrypt_block(&aes, block, block);
            memcpy(a, block, 8);
            memcpy(r + (i - 1) * 8, block + 8, 8);
        }
    }
    for (i = 0; i < 8; i++) diff |= (unsigned char)(a[i] ^ 0xa6);
    baccus_aes128_wipe(&aes);
    baccus_drm_wipe(block, sizeof(block));
    if (diff != 0) {
        baccus_drm_wipe(r, sizeof(r));
        return BACCUS_DRM_ERR_UNWRAP;
    }
    memcpy(key, r, 16);
    baccus_drm_wipe(r, sizeof(r));
    return BACCUS_DRM_OK;
}

static int software_unwrap(void *ctx, const unsigned char wrapped[24], unsigned char key[16]) {
    BaccusDrmSoftwareDevice *dev = (BaccusDrmSoftwareDevice *)ctx;
    return baccus_drm_key_unwrap(dev->kek, wrapped, key);
}

static int software_wrap(void *ctx, const unsigned char key[16], unsigned char wrapped[24]) {
    BaccusDrmSoftwareDevice *dev = (BaccusDrmSoftwareDevice *)ctx;
    return baccus_drm_key_wrap(dev->kek, key, wrapped);
}

static int software_sign(void *ctx, const unsigned char *data, size_t data_len,
                         unsigned char signature[32]) {
    BaccusDrmSoftwareDevice *dev = (BaccusDrmSoftwareDevice *)ctx;
    if (!dev->has_issuer_key) return BACCUS_DRM_ERR_DEVICE;
    baccus_hmac_sha256(dev->issuer_key, 32, data, data_len, signature);
    return BACCUS_DRM_OK;
}

static int software_verify(void *ctx, const unsigned char *data, size_t data_len,
                           const unsigned char signature[32]) {
    unsigned char expected[32];
    unsigned char diff = 0;
    int i;
    int rc = software_sign(ctx, data, data_len, expected);
    if (rc != BACCUS_DRM_OK) return rc;
    for (i = 0; i < 32; i++) diff |= (unsigned char)(expected[i] ^ signature[i]);
    baccus_drm_wipe(expected, sizeof(expected));
    return diff == 0 ? BACCUS_DRM_OK : BACCUS_DRM_ERR_SIGNATURE;
}

static int software_device_id(void *ctx, unsigned char out[16]) {
    BaccusDrmSoftwareDevice *dev = (BaccusDrmSoftwareDevice *)ctx;
    memcpy(out, dev->id, 16);
    return BACCUS_DRM_OK;
}

void baccus_drm_software_device_init(BaccusDrmSoftwareDevice *dev,
                                     const unsigned char kek[16],
                                     const unsigned char issuer_key[32],
                                     const unsigned char device_id[16],
                                     BaccusDrmDevice *out) {
    memset(dev, 0, sizeof(*dev));
    if (kek) memcpy(dev->kek, kek, 16);
    if (issuer_key) {
        memcpy(dev->issuer_key, issuer_key, 32);
        dev->has_issuer_key = 1;
    }
    if (device_id) memcpy(dev->id, device_id, 16);
    memset(out, 0, sizeof(*out));
    out->ctx = dev;
    out->unwrap_key = software_unwrap;
    out->wrap_key = software_wrap;
    out->verify_signature = software_verify;
    out->sign = software_sign;
    out->device_id = software_device_id;
}

static void put_u32(unsigned char *p, unsigned int v) {
    p[0] = (unsigned char)(v >> 24);
    p[1] = (unsigned char)(v >> 16);
    p[2] = (unsigned char)(v >> 8);
    p[3] = (unsigned char)v;
}

static void put_u64(unsigned char *p, unsigned long long v) {
    int i;
    for (i = 0; i < 8; i++) p[i] = (unsigned char)(v >> (56 - i * 8));
}

static unsigned int get_u32(const unsigned char *p) {
    return ((unsigned int)p[0] << 24) | ((unsigned int)p[1] << 16) |
           ((unsigned int)p[2] << 8) | (unsigned int)p[3];
}

static unsigned long long get_u64(const unsigned char *p) {
    unsigned long long v = 0;
    int i;
    for (i = 0; i < 8; i++) v = (v << 8) | p[i];
    return v;
}

int baccus_drm_license_issue(BaccusDrmDevice *issuer, const BaccusDrmLicenseInfo *info,
                             const unsigned char content_key[16],
                             unsigned char out[BACCUS_DRM_LICENSE_LEN]) {
    int rc;
    if (!issuer || !info || !content_key || !out) return BACCUS_DRM_ERR_ARG;
    if (!issuer->wrap_key || !issuer->sign) return BACCUS_DRM_ERR_DEVICE;
    if (info->scheme != BACCUS_DRM_SCHEME_CENC && info->scheme != BACCUS_DRM_SCHEME_CBCS) {
        return BACCUS_DRM_ERR_ARG;
    }
    memset(out, 0, BACCUS_DRM_LICENSE_LEN);
    memcpy(out, "BDL1", 4);
    out[4] = 1;
    out[5] = (unsigned char)info->scheme;
    memcpy(out + 8, info->kid, 16);
    memcpy(out + 24, info->license_id, 16);
    memcpy(out + 40, info->issuer_id, 16);
    memcpy(out + 56, info->device_id, 16);
    put_u64(out + 72, info->not_before);
    put_u64(out + 80, info->expires);
    put_u32(out + 88, info->policy_flags);
    put_u32(out + 92, info->max_width);
    put_u32(out + 96, info->max_height);
    rc = issuer->wrap_key(issuer->ctx, content_key, out + 100);
    if (rc != BACCUS_DRM_OK) return rc;
    rc = issuer->sign(issuer->ctx, out, 124, out + 124);
    if (rc != BACCUS_DRM_OK) {
        memset(out, 0, BACCUS_DRM_LICENSE_LEN);
        return rc;
    }
    return BACCUS_DRM_OK;
}

static int id_in_list(const unsigned char id[16], const unsigned char (*list)[16], size_t count) {
    size_t i;
    for (i = 0; i < count; i++) {
        if (memcmp(id, list[i], 16) == 0) return 1;
    }
    return 0;
}

static int id_is_zero(const unsigned char id[16]) {
    unsigned char diff = 0;
    int i;
    for (i = 0; i < 16; i++) diff |= id[i];
    return diff == 0;
}

int baccus_drm_license_verify(BaccusDrmDevice *device, const unsigned char *license, size_t license_len,
                              const BaccusDrmVerifyOptions *options,
                              BaccusDrmLicenseInfo *info_out,
                              unsigned char content_key_out[16]) {
    BaccusDrmLicenseInfo info;
    int rc;
    if (!device || !license || !options) return BACCUS_DRM_ERR_ARG;
    if (!device->verify_signature || !device->unwrap_key) return BACCUS_DRM_ERR_DEVICE;
    if (license_len != BACCUS_DRM_LICENSE_LEN) return BACCUS_DRM_ERR_FORMAT;
    if (memcmp(license, "BDL1", 4) != 0 || license[4] != 1) return BACCUS_DRM_ERR_FORMAT;
    if (license[5] != BACCUS_DRM_SCHEME_CENC && license[5] != BACCUS_DRM_SCHEME_CBCS) {
        return BACCUS_DRM_ERR_FORMAT;
    }
    rc = device->verify_signature(device->ctx, license, 124, license + 124);
    if (rc != BACCUS_DRM_OK) return rc == BACCUS_DRM_ERR_SIGNATURE ? rc : BACCUS_DRM_ERR_SIGNATURE;
    memset(&info, 0, sizeof(info));
    info.scheme = license[5];
    memcpy(info.kid, license + 8, 16);
    memcpy(info.license_id, license + 24, 16);
    memcpy(info.issuer_id, license + 40, 16);
    memcpy(info.device_id, license + 56, 16);
    info.not_before = get_u64(license + 72);
    info.expires = get_u64(license + 80);
    info.policy_flags = get_u32(license + 88);
    info.max_width = get_u32(license + 92);
    info.max_height = get_u32(license + 96);
    if (info_out) *info_out = info;
    if (options->now < info.not_before) return BACCUS_DRM_ERR_NOT_YET_VALID;
    if (info.expires != 0 && options->now >= info.expires) return BACCUS_DRM_ERR_EXPIRED;
    if (id_in_list(info.license_id, options->revoked_license_ids, options->revoked_license_count)) {
        return BACCUS_DRM_ERR_REVOKED;
    }
    if (id_in_list(info.kid, options->revoked_kids, options->revoked_kid_count)) {
        return BACCUS_DRM_ERR_REVOKED;
    }
    if (!id_is_zero(info.device_id)) {
        unsigned char own_id[16];
        if (!device->device_id) return BACCUS_DRM_ERR_DEVICE;
        rc = device->device_id(device->ctx, own_id);
        if (rc != BACCUS_DRM_OK) return BACCUS_DRM_ERR_DEVICE;
        if (memcmp(own_id, info.device_id, 16) != 0) return BACCUS_DRM_ERR_POLICY;
    }
    if ((options->require_policy_flags & ~info.policy_flags) != 0) return BACCUS_DRM_ERR_POLICY;
    if ((info.policy_flags & BACCUS_DRM_POLICY_HDCP_REQUIRED) && !options->hdcp_active) {
        return BACCUS_DRM_ERR_POLICY;
    }
    if ((info.policy_flags & BACCUS_DRM_POLICY_OUTPUT_PROTECTION) && !options->output_protected) {
        return BACCUS_DRM_ERR_POLICY;
    }
    if (info.max_width && options->width > info.max_width) return BACCUS_DRM_ERR_POLICY;
    if (info.max_height && options->height > info.max_height) return BACCUS_DRM_ERR_POLICY;
    if (content_key_out) {
        rc = device->unwrap_key(device->ctx, license + 100, content_key_out);
        if (rc != BACCUS_DRM_OK) return BACCUS_DRM_ERR_UNWRAP;
    }
    return BACCUS_DRM_OK;
}

static int base64url_value(char c) {
    if (c >= 'A' && c <= 'Z') return c - 'A';
    if (c >= 'a' && c <= 'z') return c - 'a' + 26;
    if (c >= '0' && c <= '9') return c - '0' + 52;
    if (c == '-') return 62;
    if (c == '_') return 63;
    return -1;
}

int baccus_drm_base64url_decode(const char *in, size_t in_len, unsigned char *out, size_t out_cap,
                                size_t *out_len) {
    size_t i;
    size_t produced = 0;
    unsigned int acc = 0;
    int acc_bits = 0;
    if (!in || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    while (in_len > 0 && in[in_len - 1] == '=') in_len--;
    for (i = 0; i < in_len; i++) {
        int v = base64url_value(in[i]);
        if (v < 0) return BACCUS_DRM_ERR_FORMAT;
        acc = (acc << 6) | (unsigned int)v;
        acc_bits += 6;
        if (acc_bits >= 8) {
            acc_bits -= 8;
            if (produced >= out_cap) return BACCUS_DRM_ERR_BUFFER;
            out[produced++] = (unsigned char)(acc >> acc_bits);
        }
    }
    if (acc_bits >= 6) return BACCUS_DRM_ERR_FORMAT;
    *out_len = produced;
    return BACCUS_DRM_OK;
}

int baccus_drm_base64url_encode(const unsigned char *in, size_t in_len, char *out, size_t out_cap,
                                size_t *out_len) {
    static const char alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_";
    size_t i;
    size_t produced = 0;
    if (!in || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    for (i = 0; i < in_len; i += 3) {
        size_t remain = in_len - i;
        unsigned int v = (unsigned int)in[i] << 16;
        int chars = 2;
        if (remain > 1) { v |= (unsigned int)in[i + 1] << 8; chars = 3; }
        if (remain > 2) { v |= in[i + 2]; chars = 4; }
        if (produced + (size_t)chars >= out_cap) return BACCUS_DRM_ERR_BUFFER;
        out[produced++] = alphabet[(v >> 18) & 63];
        out[produced++] = alphabet[(v >> 12) & 63];
        if (chars > 2) out[produced++] = alphabet[(v >> 6) & 63];
        if (chars > 3) out[produced++] = alphabet[v & 63];
    }
    if (produced >= out_cap) return BACCUS_DRM_ERR_BUFFER;
    out[produced] = '\0';
    *out_len = produced;
    return BACCUS_DRM_OK;
}

static int json_next_string(const char *json, size_t json_len, size_t *pos,
                            const char **str, size_t *str_len) {
    size_t i = *pos;
    while (i < json_len && json[i] != '"') i++;
    if (i >= json_len) return 0;
    i++;
    *str = json + i;
    *str_len = 0;
    while (i < json_len && json[i] != '"') {
        if (json[i] == '\\') return -1;
        i++;
        (*str_len)++;
    }
    if (i >= json_len) return -1;
    *pos = i + 1;
    return 1;
}

int baccus_drm_clearkey_parse(const char *json, size_t json_len,
                              BaccusDrmClearKey *keys, size_t key_cap, size_t *key_count) {
    size_t pos = 0;
    size_t count = 0;
    int have_kid = 0;
    int have_key = 0;
    BaccusDrmClearKey current;
    if (!json || !keys || !key_count) return BACCUS_DRM_ERR_ARG;
    memset(&current, 0, sizeof(current));
    for (;;) {
        const char *str;
        size_t str_len;
        int found = json_next_string(json, json_len, &pos, &str, &str_len);
        int is_kid;
        int is_key;
        if (found == 0) break;
        if (found < 0) return BACCUS_DRM_ERR_FORMAT;
        is_kid = str_len == 3 && memcmp(str, "kid", 3) == 0;
        is_key = str_len == 1 && str[0] == 'k';
        if (!is_kid && !is_key) continue;
        found = json_next_string(json, json_len, &pos, &str, &str_len);
        if (found <= 0) return BACCUS_DRM_ERR_FORMAT;
        if (is_kid) {
            size_t decoded = 0;
            memset(current.kid, 0, sizeof(current.kid));
            if (baccus_drm_base64url_decode(str, str_len, current.kid, 16, &decoded) != BACCUS_DRM_OK) {
                return BACCUS_DRM_ERR_FORMAT;
            }
            if (decoded == 0 || decoded > 16) return BACCUS_DRM_ERR_FORMAT;
            current.kid_len = decoded;
            have_kid = 1;
        } else {
            size_t decoded = 0;
            if (baccus_drm_base64url_decode(str, str_len, current.key, 16, &decoded) != BACCUS_DRM_OK) {
                return BACCUS_DRM_ERR_FORMAT;
            }
            if (decoded != 16) return BACCUS_DRM_ERR_FORMAT;
            have_key = 1;
        }
        if (have_kid && have_key) {
            if (count >= key_cap) return BACCUS_DRM_ERR_BUFFER;
            keys[count++] = current;
            memset(&current, 0, sizeof(current));
            have_kid = 0;
            have_key = 0;
        }
    }
    if (count == 0) return BACCUS_DRM_ERR_FORMAT;
    *key_count = count;
    return BACCUS_DRM_OK;
}

int baccus_drm_pssh_parse(const unsigned char *box, size_t box_len, BaccusDrmPssh *out) {
    unsigned long long size;
    size_t offset;
    unsigned int version;
    if (!box || !out) return BACCUS_DRM_ERR_ARG;
    if (box_len < 32) return BACCUS_DRM_ERR_FORMAT;
    if (memcmp(box + 4, "pssh", 4) != 0) return BACCUS_DRM_ERR_FORMAT;
    size = get_u32(box);
    offset = 8;
    if (size == 1) {
        if (box_len < 40) return BACCUS_DRM_ERR_FORMAT;
        size = get_u64(box + 8);
        offset = 16;
    } else if (size == 0) {
        size = box_len;
    }
    if (size > box_len || size < offset + 24) return BACCUS_DRM_ERR_FORMAT;
    version = box[offset];
    if (version > 1) return BACCUS_DRM_ERR_FORMAT;
    memset(out, 0, sizeof(*out));
    out->version = version;
    memcpy(out->system_id, box + offset + 4, 16);
    offset += 20;
    if (version == 1) {
        unsigned int kid_count;
        unsigned int i;
        if (offset + 4 > size) return BACCUS_DRM_ERR_FORMAT;
        kid_count = get_u32(box + offset);
        offset += 4;
        if (offset + (size_t)kid_count * 16 > size) return BACCUS_DRM_ERR_FORMAT;
        for (i = 0; i < kid_count && i < BACCUS_DRM_MAX_PSSH_KIDS; i++) {
            memcpy(out->kids[i], box + offset + (size_t)i * 16, 16);
        }
        out->kid_count = kid_count < BACCUS_DRM_MAX_PSSH_KIDS ? kid_count : BACCUS_DRM_MAX_PSSH_KIDS;
        offset += (size_t)kid_count * 16;
    }
    if (offset + 4 > size) return BACCUS_DRM_ERR_FORMAT;
    out->data_len = get_u32(box + offset);
    offset += 4;
    if (offset + out->data_len > size) return BACCUS_DRM_ERR_FORMAT;
    out->data_offset = offset;
    return BACCUS_DRM_OK;
}
