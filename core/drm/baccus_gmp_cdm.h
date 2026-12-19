#ifndef BACCUS_GMP_CDM_H
#define BACCUS_GMP_CDM_H
#include "baccus_drm.h"
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif

#define BACCUS_GMP_CDM_MODULE_VERSION 4
#define BACCUS_GMP_CDM_INTERFACE_VERSION 10
#define BACCUS_GMP_CDM_HOST_VERSION 10
#define BACCUS_GMP_MAX_SESSIONS 8
#define BACCUS_GMP_MAX_KEYS_PER_SESSION 16
#define BACCUS_GMP_SESSION_ID_LEN 16

enum {
    BACCUS_GMP_SESSION_TEMPORARY = 0,
    BACCUS_GMP_SESSION_PERSISTENT_LICENSE = 1,
    BACCUS_GMP_SESSION_PERSISTENT_USAGE_RECORD = 2
};

enum {
    BACCUS_GMP_INIT_DATA_CENC = 0,
    BACCUS_GMP_INIT_DATA_KEY_IDS = 1,
    BACCUS_GMP_INIT_DATA_WEBM = 2
};

enum {
    BACCUS_GMP_MESSAGE_LICENSE_REQUEST = 0,
    BACCUS_GMP_MESSAGE_LICENSE_RENEWAL = 1,
    BACCUS_GMP_MESSAGE_LICENSE_RELEASE = 2,
    BACCUS_GMP_MESSAGE_INDIVIDUALIZATION_REQUEST = 3
};

enum {
    BACCUS_GMP_KEY_USABLE = 0,
    BACCUS_GMP_KEY_INTERNAL_ERROR = 1,
    BACCUS_GMP_KEY_EXPIRED = 2,
    BACCUS_GMP_KEY_OUTPUT_RESTRICTED = 3,
    BACCUS_GMP_KEY_OUTPUT_DOWNSCALED = 4,
    BACCUS_GMP_KEY_STATUS_PENDING = 5,
    BACCUS_GMP_KEY_RELEASED = 6
};

enum {
    BACCUS_GMP_DECRYPT_SUCCESS = 0,
    BACCUS_GMP_DECRYPT_NO_KEY = 1,
    BACCUS_GMP_DECRYPT_ERROR = 2
};

typedef struct {
    void *ctx;
    void (*on_session_message)(void *ctx, const char *session_id, int message_type,
                               const unsigned char *message, size_t message_len);
    void (*on_keys_change)(void *ctx, const char *session_id,
                           const unsigned char *kid, size_t kid_len, int key_status);
    void (*on_expiration_change)(void *ctx, const char *session_id,
                                 unsigned long long expires_unix_seconds);
} BaccusGmpHost;

typedef struct {
    unsigned char kid[16];
    size_t kid_len;
    unsigned char key[16];
    unsigned long long expires;
    int status;
    int used;
} BaccusGmpKey;

typedef struct {
    char session_id[BACCUS_GMP_SESSION_ID_LEN];
    int session_type;
    int active;
    BaccusGmpKey keys[BACCUS_GMP_MAX_KEYS_PER_SESSION];
} BaccusGmpSession;

typedef struct {
    const BaccusDrmKeySystem *key_system;
    BaccusGmpHost host;
    BaccusDrmDevice *device;
    int allow_distinctive_identifier;
    int allow_persistent_state;
    int use_hw_secure_codecs;
    unsigned long long now_unix_seconds;
    unsigned int next_session_number;
    BaccusGmpSession sessions[BACCUS_GMP_MAX_SESSIONS];
} BaccusGmpCdm;

typedef struct {
    const unsigned char *data;
    size_t data_len;
    const unsigned char *key_id;
    size_t key_id_len;
    const unsigned char *iv;
    size_t iv_len;
    const BaccusDrmSubsample *subsamples;
    size_t subsample_count;
    unsigned int scheme;
    unsigned int crypt_byte_block;
    unsigned int skip_byte_block;
} BaccusGmpEncryptedBuffer;

int baccus_gmp_cdm_create(const char *key_system, const BaccusGmpHost *host,
                          BaccusDrmDevice *device, BaccusGmpCdm *out);
int baccus_gmp_cdm_initialize(BaccusGmpCdm *cdm, int allow_distinctive_identifier,
                              int allow_persistent_state, int use_hw_secure_codecs);
void baccus_gmp_cdm_set_time(BaccusGmpCdm *cdm, unsigned long long now_unix_seconds);
int baccus_gmp_cdm_create_session_and_generate_request(
    BaccusGmpCdm *cdm, int session_type, int init_data_type,
    const unsigned char *init_data, size_t init_data_len,
    char *session_id_out, size_t session_id_cap);
int baccus_gmp_cdm_update_session(BaccusGmpCdm *cdm, const char *session_id,
                                  const unsigned char *response, size_t response_len);
int baccus_gmp_cdm_close_session(BaccusGmpCdm *cdm, const char *session_id);
int baccus_gmp_cdm_remove_session(BaccusGmpCdm *cdm, const char *session_id);
int baccus_gmp_cdm_decrypt(BaccusGmpCdm *cdm, const BaccusGmpEncryptedBuffer *buffer,
                           unsigned char *out);
void baccus_gmp_cdm_destroy(BaccusGmpCdm *cdm);

#ifdef __cplusplus
}
#endif
#endif
