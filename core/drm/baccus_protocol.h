#ifndef BACCUS_PROTOCOL_H
#define BACCUS_PROTOCOL_H
#include "baccus_drm.h"
#ifdef __cplusplus
extern "C" {
#endif

#define BACCUS_PROTOCOL_MAX_KIDS 16
#define BACCUS_PROTOCOL_MAX_KEYS 16
#define BACCUS_PROTOCOL_STR_LEN 64
#define BACCUS_PROTOCOL_URL_LEN 256
#define BACCUS_PROTOCOL_CONTENT_ID_LEN 128

enum {
    BACCUS_PROTOCOL_KIND_UNKNOWN = 0,
    BACCUS_PROTOCOL_KIND_WIDEVINE = 1,
    BACCUS_PROTOCOL_KIND_PLAYREADY = 2,
    BACCUS_PROTOCOL_KIND_FAIRPLAY = 3,
    BACCUS_PROTOCOL_KIND_CLEARKEY = 4,
    BACCUS_PROTOCOL_KIND_OTHER = 5
};

enum {
    BACCUS_WV_MSG_LICENSE_REQUEST = 1,
    BACCUS_WV_MSG_LICENSE = 2,
    BACCUS_WV_MSG_ERROR_RESPONSE = 3,
    BACCUS_WV_MSG_SERVICE_CERTIFICATE_REQUEST = 4,
    BACCUS_WV_MSG_SERVICE_CERTIFICATE = 5
};

enum {
    BACCUS_WV_ALGORITHM_UNENCRYPTED = 0,
    BACCUS_WV_ALGORITHM_AESCTR = 1
};

enum {
    BACCUS_WV_REQUEST_NEW = 1,
    BACCUS_WV_REQUEST_RENEWAL = 2,
    BACCUS_WV_REQUEST_RELEASE = 3
};

enum {
    BACCUS_WV_KEY_SIGNING = 1,
    BACCUS_WV_KEY_CONTENT = 2,
    BACCUS_WV_KEY_KEY_CONTROL = 3,
    BACCUS_WV_KEY_OPERATOR_SESSION = 4,
    BACCUS_WV_KEY_ENTITLEMENT = 5,
    BACCUS_WV_KEY_OEM_CONTENT = 6
};

typedef struct {
    int has_algorithm;
    unsigned int algorithm;
    unsigned char kids[BACCUS_PROTOCOL_MAX_KIDS][16];
    size_t kid_lens[BACCUS_PROTOCOL_MAX_KIDS];
    size_t kid_count;
    char provider[BACCUS_PROTOCOL_STR_LEN];
    unsigned char content_id[BACCUS_PROTOCOL_CONTENT_ID_LEN];
    size_t content_id_len;
    int has_content_id;
    char track_type[BACCUS_PROTOCOL_STR_LEN];
    char policy[BACCUS_PROTOCOL_STR_LEN];
    int has_crypto_period_index;
    unsigned int crypto_period_index;
    int has_grouped_license;
    size_t grouped_license_offset;
    size_t grouped_license_len;
    int has_protection_scheme;
    unsigned int protection_scheme;
    unsigned int scheme;
    int has_crypto_period_seconds;
    unsigned int crypto_period_seconds;
    size_t unknown_field_count;
} BaccusWvPsshData;

int baccus_wv_pssh_data_parse(const unsigned char *data, size_t data_len, BaccusWvPsshData *out);
int baccus_wv_pssh_data_build(const BaccusWvPsshData *in, unsigned char *out, size_t out_cap,
                              size_t *out_len);

typedef struct {
    unsigned int type;
    size_t msg_offset;
    size_t msg_len;
    int has_signature;
    size_t signature_offset;
    size_t signature_len;
    int has_session_key;
    size_t session_key_offset;
    size_t session_key_len;
    int has_session_key_type;
    unsigned int session_key_type;
    size_t unknown_field_count;
} BaccusWvSignedMessage;

int baccus_wv_signed_message_parse(const unsigned char *data, size_t data_len,
                                   BaccusWvSignedMessage *out);
int baccus_wv_signed_message_build(unsigned int type,
                                   const unsigned char *msg, size_t msg_len,
                                   const unsigned char *signature, size_t signature_len,
                                   const unsigned char *session_key, size_t session_key_len,
                                   unsigned char *out, size_t out_cap, size_t *out_len);

typedef struct {
    int has_client_id;
    size_t client_id_offset;
    size_t client_id_len;
    int has_encrypted_client_id;
    size_t encrypted_client_id_offset;
    size_t encrypted_client_id_len;
    size_t pssh_data_count;
    BaccusWvPsshData pssh;
    int has_pssh;
    int has_license_type;
    unsigned int license_type;
    unsigned char request_id[32];
    size_t request_id_len;
    int has_type;
    unsigned int type;
    int has_request_time;
    unsigned long long request_time;
    int has_protocol_version;
    unsigned int protocol_version;
    size_t unknown_field_count;
} BaccusWvLicenseRequest;

typedef struct {
    const unsigned char *pssh_data;
    size_t pssh_data_len;
    int has_license_type;
    unsigned int license_type;
    const unsigned char *request_id;
    size_t request_id_len;
    unsigned int type;
    int has_request_time;
    unsigned long long request_time;
    int has_protocol_version;
    unsigned int protocol_version;
    const unsigned char *client_id;
    size_t client_id_len;
    const unsigned char *encrypted_client_id;
    size_t encrypted_client_id_len;
} BaccusWvLicenseRequestParams;

int baccus_wv_license_request_parse(const unsigned char *data, size_t data_len,
                                    BaccusWvLicenseRequest *out);
int baccus_wv_license_request_build(const BaccusWvLicenseRequestParams *params,
                                    unsigned char *out, size_t out_cap, size_t *out_len);
int baccus_wv_license_request_build_signed(const BaccusWvLicenseRequestParams *params,
                                           const unsigned char *signature, size_t signature_len,
                                           unsigned char *out, size_t out_cap, size_t *out_len);

typedef struct {
    unsigned char id[32];
    size_t id_len;
    unsigned char iv[16];
    size_t iv_len;
    size_t key_offset;
    size_t key_len;
    int has_type;
    unsigned int type;
    int has_level;
    unsigned int level;
    int has_required_hdcp;
    unsigned int required_hdcp;
} BaccusWvKeyContainer;

typedef struct {
    unsigned char request_id[32];
    size_t request_id_len;
    unsigned char session_id[32];
    size_t session_id_len;
    int has_license_type;
    unsigned int license_type;
    int has_version;
    unsigned int version;
    int has_can_play;
    int can_play;
    int has_can_persist;
    int can_persist;
    int has_can_renew;
    int can_renew;
    int has_license_duration;
    long long license_duration_seconds;
    int has_playback_duration;
    long long playback_duration_seconds;
    int has_renewal_delay;
    long long renewal_delay_seconds;
    BaccusWvKeyContainer keys[BACCUS_PROTOCOL_MAX_KEYS];
    size_t key_count;
    int has_license_start_time;
    long long license_start_time;
    size_t unknown_field_count;
} BaccusWvLicense;

int baccus_wv_license_parse(const unsigned char *data, size_t data_len, BaccusWvLicense *out);

typedef struct {
    size_t record_count;
    size_t header_record_count;
    int has_embedded_license_store;
    char version[BACCUS_PROTOCOL_STR_LEN];
    unsigned char kids[BACCUS_PROTOCOL_MAX_KIDS][16];
    size_t kid_count;
    char algid[BACCUS_PROTOCOL_STR_LEN];
    int has_keylen;
    unsigned int keylen;
    char la_url[BACCUS_PROTOCOL_URL_LEN];
    char lui_url[BACCUS_PROTOCOL_URL_LEN];
    unsigned char ds_id[32];
    size_t ds_id_len;
    unsigned char checksum[16];
    size_t checksum_len;
    int has_custom_attributes;
    char decryptor_setup[BACCUS_PROTOCOL_STR_LEN];
} BaccusPrHeader;

int baccus_pr_object_parse(const unsigned char *data, size_t data_len, BaccusPrHeader *out);
int baccus_pr_wrmheader_parse(const char *xml, size_t xml_len, BaccusPrHeader *out);
int baccus_pr_object_build(const unsigned char (*kids)[16], size_t kid_count,
                           const char *algid, const char *la_url, const char *version,
                           unsigned char *out, size_t out_cap, size_t *out_len);
void baccus_pr_kid_to_uuid(const unsigned char kid_raw[16], unsigned char uuid[16]);
void baccus_pr_uuid_to_kid(const unsigned char uuid[16], unsigned char kid_raw[16]);

typedef struct {
    int has_kid;
    unsigned char kid[16];
    char la_url[BACCUS_PROTOCOL_URL_LEN];
    char client_version[BACCUS_PROTOCOL_STR_LEN];
    char license_nonce[BACCUS_PROTOCOL_STR_LEN];
    int has_client_time;
    unsigned long long client_time;
    int has_content_header;
} BaccusPrChallenge;

int baccus_pr_challenge_parse(const char *xml, size_t xml_len, BaccusPrChallenge *out);
int baccus_pr_acquire_license_build(const char *challenge_xml, size_t challenge_len,
                                    char *out, size_t out_cap, size_t *out_len);

typedef struct {
    int is_fault;
    size_t license_count;
    size_t first_license_offset;
    size_t first_license_len;
    size_t first_license_decoded_len;
    int has_error_code;
    unsigned int error_code;
    char fault_string[BACCUS_PROTOCOL_URL_LEN];
} BaccusPrLicenseResponse;

int baccus_pr_license_response_parse(const char *xml, size_t xml_len,
                                     BaccusPrLicenseResponse *out);

typedef struct {
    char original_format[5];
    char scheme_type[5];
    int has_scheme;
    unsigned int scheme;
    unsigned int scheme_version;
    int has_tenc;
    unsigned int tenc_version;
    int default_is_protected;
    unsigned int per_sample_iv_size;
    unsigned char default_kid[16];
    unsigned int crypt_byte_block;
    unsigned int skip_byte_block;
    unsigned char constant_iv[16];
    size_t constant_iv_len;
} BaccusFpSinf;

int baccus_fp_sinf_parse(const unsigned char *data, size_t data_len, BaccusFpSinf *out);

typedef struct {
    char content_id[BACCUS_PROTOCOL_URL_LEN];
    char method[BACCUS_PROTOCOL_STR_LEN];
    char key_format[BACCUS_PROTOCOL_STR_LEN];
    char key_format_versions[BACCUS_PROTOCOL_STR_LEN];
    unsigned char iv[16];
    int has_iv;
} BaccusFpKeyRef;

int baccus_fp_skd_uri_parse(const char *uri, size_t uri_len, BaccusFpKeyRef *out);
int baccus_fp_hls_key_line_parse(const char *line, size_t line_len, BaccusFpKeyRef *out);
int baccus_fp_spc_request_build_form(const unsigned char *spc, size_t spc_len,
                                     char *out, size_t out_cap, size_t *out_len);
int baccus_fp_spc_request_build_json(const unsigned char *spc, size_t spc_len,
                                     char *out, size_t out_cap, size_t *out_len);
int baccus_fp_ckc_response_parse_json(const char *json, size_t json_len,
                                      unsigned char *ckc, size_t ckc_cap, size_t *ckc_len);
int baccus_fp_certificate_check(const unsigned char *der, size_t der_len, size_t *cert_len);

typedef struct {
    const BaccusDrmKeySystem *key_system;
    int kind;
    BaccusWvPsshData widevine;
    BaccusPrHeader playready;
    BaccusFpSinf fairplay;
    size_t data_offset;
    size_t data_len;
} BaccusProtocolInitData;

int baccus_protocol_pssh_box_parse(const unsigned char *box, size_t box_len,
                                   BaccusProtocolInitData *out);

int baccus_protocol_base64_decode(const char *in, size_t in_len,
                                  unsigned char *out, size_t out_cap, size_t *out_len);
int baccus_protocol_base64_encode(const unsigned char *in, size_t in_len,
                                  char *out, size_t out_cap, size_t *out_len);

typedef struct {
    const char *key_system;
    const char *robustness;
    int level;
    int rank;
    const char *tier;
    int requires_hardware;
} BaccusProtocolRobustness;

int baccus_protocol_robustness_count(void);
const BaccusProtocolRobustness *baccus_protocol_robustness_at(int index);
const BaccusProtocolRobustness *baccus_protocol_robustness_find(const char *key_system,
                                                               const char *robustness);

enum {
    BACCUS_PROTOCOL_REJECT_NONE = 0,
    BACCUS_PROTOCOL_REJECT_UNKNOWN_KEY_SYSTEM = 1,
    BACCUS_PROTOCOL_REJECT_NO_BRIDGE = 2,
    BACCUS_PROTOCOL_REJECT_ROBUSTNESS = 3,
    BACCUS_PROTOCOL_REJECT_SESSION_TYPE = 4,
    BACCUS_PROTOCOL_REJECT_DISTINCTIVE_ID = 5,
    BACCUS_PROTOCOL_REJECT_PERSISTENT_STATE = 6,
    BACCUS_PROTOCOL_REJECT_INIT_DATA_TYPE = 7,
    BACCUS_PROTOCOL_REJECT_SCHEME = 8
};

typedef struct {
    int bridge_present;
    int max_level;
    int distinctive_identifier;
    int persistent_state;
} BaccusProtocolPlatform;

typedef struct {
    const char *key_system;
    const char *init_data_type;
    unsigned int session_type;
    unsigned int scheme;
    const char *video_robustness;
    const char *audio_robustness;
    int distinctive_identifier_required;
    int persistent_state_required;
} BaccusProtocolRequest;

typedef struct {
    int accepted;
    int reject_reason;
    int granted_level;
    int granted_rank;
    const char *granted_robustness;
    const char *granted_tier;
} BaccusProtocolNegotiation;

int baccus_protocol_negotiate(const BaccusProtocolPlatform *platform,
                              const BaccusProtocolRequest *request,
                              BaccusProtocolNegotiation *out);

#ifdef __cplusplus
}
#endif
#endif
