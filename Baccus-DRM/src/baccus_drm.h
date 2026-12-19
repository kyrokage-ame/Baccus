#ifndef BACCUS_DRM_H
#define BACCUS_DRM_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif

#define BACCUS_DRM_KEY_LEN 16
#define BACCUS_DRM_KID_LEN 16
#define BACCUS_DRM_WRAPPED_KEY_LEN 24
#define BACCUS_DRM_LICENSE_LEN 156
#define BACCUS_DRM_MAX_CLEARKEY_KEYS 16
#define BACCUS_DRM_MAX_PSSH_KIDS 16

enum {
    BACCUS_DRM_OK = 0,
    BACCUS_DRM_ERR_ARG = -1,
    BACCUS_DRM_ERR_UNSUPPORTED = -2,
    BACCUS_DRM_ERR_FORMAT = -3,
    BACCUS_DRM_ERR_SIGNATURE = -4,
    BACCUS_DRM_ERR_EXPIRED = -5,
    BACCUS_DRM_ERR_NOT_YET_VALID = -6,
    BACCUS_DRM_ERR_REVOKED = -7,
    BACCUS_DRM_ERR_POLICY = -8,
    BACCUS_DRM_ERR_UNWRAP = -9,
    BACCUS_DRM_ERR_DEVICE = -10,
    BACCUS_DRM_ERR_BUFFER = -11
};

enum {
    BACCUS_DRM_SCHEME_CENC = 1,
    BACCUS_DRM_SCHEME_CBCS = 2
};

enum {
    BACCUS_DRM_SESSION_TEMPORARY = 1,
    BACCUS_DRM_SESSION_PERSISTENT_LICENSE = 2,
    BACCUS_DRM_SESSION_PERSISTENT_USAGE_RECORD = 4
};

enum {
    BACCUS_DRM_CAP_DECRYPT_IN_CORE = 1,
    BACCUS_DRM_CAP_BRIDGE_ONLY = 2,
    BACCUS_DRM_CAP_CLEARKEY_JSON = 4,
    BACCUS_DRM_CAP_WRAPPED_LICENSE = 8,
    BACCUS_DRM_CAP_PERSISTENT = 16,
    BACCUS_DRM_CAP_DISTINCTIVE_ID = 32
};

enum {
    BACCUS_DRM_ROBUSTNESS_SW = 1,
    BACCUS_DRM_ROBUSTNESS_HW_CRYPTO = 2,
    BACCUS_DRM_ROBUSTNESS_HW_DECODE = 3,
    BACCUS_DRM_ROBUSTNESS_HW_ALL = 4
};

enum {
    BACCUS_DRM_POLICY_PERSISTENT = 1,
    BACCUS_DRM_POLICY_OFFLINE = 2,
    BACCUS_DRM_POLICY_HDCP_REQUIRED = 4,
    BACCUS_DRM_POLICY_OUTPUT_PROTECTION = 8
};

typedef struct {
    const char *key_system;
    const char *alias;
    const char *name;
    unsigned char system_id[16];
    unsigned int schemes;
    unsigned int session_types;
    unsigned int caps;
    int max_robustness;
    const char *license_format;
} BaccusDrmKeySystem;

int baccus_drm_key_system_count(void);
const BaccusDrmKeySystem *baccus_drm_key_system_at(int index);
const BaccusDrmKeySystem *baccus_drm_key_system_find(const char *key_system);
const BaccusDrmKeySystem *baccus_drm_key_system_find_by_system_id(const unsigned char system_id[16]);
int baccus_drm_key_system_supports(const char *key_system, unsigned int scheme,
                                   unsigned int session_type, int robustness);

typedef struct {
    size_t clear_bytes;
    size_t protected_bytes;
} BaccusDrmSubsample;

int baccus_drm_cenc_crypt(const unsigned char key[16], const unsigned char *iv, size_t iv_len,
                          const unsigned char *in, unsigned char *out, size_t len,
                          const BaccusDrmSubsample *subsamples, size_t subsample_count);
int baccus_drm_cbcs_decrypt(const unsigned char key[16], const unsigned char *iv, size_t iv_len,
                            unsigned int crypt_byte_block, unsigned int skip_byte_block,
                            const unsigned char *in, unsigned char *out, size_t len,
                            const BaccusDrmSubsample *subsamples, size_t subsample_count);
int baccus_drm_cbcs_encrypt(const unsigned char key[16], const unsigned char *iv, size_t iv_len,
                            unsigned int crypt_byte_block, unsigned int skip_byte_block,
                            const unsigned char *in, unsigned char *out, size_t len,
                            const BaccusDrmSubsample *subsamples, size_t subsample_count);

int baccus_drm_key_wrap(const unsigned char kek[16], const unsigned char key[16],
                        unsigned char wrapped[24]);
int baccus_drm_key_unwrap(const unsigned char kek[16], const unsigned char wrapped[24],
                          unsigned char key[16]);

typedef struct BaccusDrmDevice BaccusDrmDevice;
struct BaccusDrmDevice {
    void *ctx;
    int (*unwrap_key)(void *ctx, const unsigned char wrapped[24], unsigned char key[16]);
    int (*wrap_key)(void *ctx, const unsigned char key[16], unsigned char wrapped[24]);
    int (*verify_signature)(void *ctx, const unsigned char *data, size_t data_len,
                            const unsigned char signature[32]);
    int (*sign)(void *ctx, const unsigned char *data, size_t data_len,
                unsigned char signature[32]);
    int (*device_id)(void *ctx, unsigned char out[16]);
};

typedef struct {
    unsigned char kek[16];
    unsigned char issuer_key[32];
    unsigned char id[16];
    int has_issuer_key;
} BaccusDrmSoftwareDevice;

void baccus_drm_software_device_init(BaccusDrmSoftwareDevice *dev,
                                     const unsigned char kek[16],
                                     const unsigned char issuer_key[32],
                                     const unsigned char device_id[16],
                                     BaccusDrmDevice *out);

typedef struct {
    unsigned char kid[16];
    unsigned char license_id[16];
    unsigned char issuer_id[16];
    unsigned char device_id[16];
    unsigned long long not_before;
    unsigned long long expires;
    unsigned int policy_flags;
    unsigned int max_width;
    unsigned int max_height;
    unsigned int scheme;
} BaccusDrmLicenseInfo;

typedef struct {
    unsigned long long now;
    unsigned int require_policy_flags;
    unsigned int width;
    unsigned int height;
    int hdcp_active;
    int output_protected;
    const unsigned char (*revoked_license_ids)[16];
    size_t revoked_license_count;
    const unsigned char (*revoked_kids)[16];
    size_t revoked_kid_count;
} BaccusDrmVerifyOptions;

int baccus_drm_license_issue(BaccusDrmDevice *issuer, const BaccusDrmLicenseInfo *info,
                             const unsigned char content_key[16],
                             unsigned char out[BACCUS_DRM_LICENSE_LEN]);
int baccus_drm_license_verify(BaccusDrmDevice *device, const unsigned char *license, size_t license_len,
                              const BaccusDrmVerifyOptions *options,
                              BaccusDrmLicenseInfo *info_out,
                              unsigned char content_key_out[16]);

typedef struct {
    unsigned char kid[16];
    size_t kid_len;
    unsigned char key[16];
} BaccusDrmClearKey;

int baccus_drm_clearkey_parse(const char *json, size_t json_len,
                              BaccusDrmClearKey *keys, size_t key_cap, size_t *key_count);
int baccus_drm_base64url_decode(const char *in, size_t in_len, unsigned char *out, size_t out_cap,
                                size_t *out_len);
int baccus_drm_base64url_encode(const unsigned char *in, size_t in_len, char *out, size_t out_cap,
                                size_t *out_len);

typedef struct {
    unsigned char system_id[16];
    unsigned char kids[BACCUS_DRM_MAX_PSSH_KIDS][16];
    size_t kid_count;
    size_t data_offset;
    size_t data_len;
    unsigned int version;
} BaccusDrmPssh;

int baccus_drm_pssh_parse(const unsigned char *box, size_t box_len, BaccusDrmPssh *out);

void baccus_drm_wipe(void *ptr, size_t len);

#ifdef __cplusplus
}
#endif
#endif
