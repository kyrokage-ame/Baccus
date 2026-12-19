#include "baccus_gmp_cdm.h"

void *memcpy(void *dst, const void *src, size_t n);
void *memmove(void *dst, const void *src, size_t n);
void *memset(void *dst, int c, size_t n);
int memcmp(const void *a, const void *b, size_t n);
int strcmp(const char *a, const char *b);
size_t strlen(const char *s);

static int is_clearkey(const BaccusGmpCdm *cdm) {
    return strcmp(cdm->key_system->key_system, "org.w3.clearkey") == 0;
}

static BaccusGmpSession *find_session(BaccusGmpCdm *cdm, const char *session_id) {
    int i;
    if (!cdm || !session_id) return NULL;
    for (i = 0; i < BACCUS_GMP_MAX_SESSIONS; i++) {
        if (cdm->sessions[i].active && strcmp(cdm->sessions[i].session_id, session_id) == 0) {
            return &cdm->sessions[i];
        }
    }
    return NULL;
}

static void format_session_id(char *out, size_t cap, unsigned int number) {
    char digits[12];
    size_t len = 0;
    size_t i;
    if (number == 0) digits[len++] = '0';
    while (number > 0) {
        digits[len++] = (char)('0' + number % 10);
        number /= 10;
    }
    if (len + 1 > cap) len = cap - 1;
    for (i = 0; i < len; i++) out[i] = digits[len - 1 - i];
    out[len] = '\0';
}

int baccus_gmp_cdm_create(const char *key_system, const BaccusGmpHost *host,
                          BaccusDrmDevice *device, BaccusGmpCdm *out) {
    const BaccusDrmKeySystem *ks;
    if (!key_system || !out) return BACCUS_DRM_ERR_ARG;
    ks = baccus_drm_key_system_find(key_system);
    if (!ks) return BACCUS_DRM_ERR_UNSUPPORTED;
    if (!(ks->caps & BACCUS_DRM_CAP_DECRYPT_IN_CORE)) return BACCUS_DRM_ERR_UNSUPPORTED;
    memset(out, 0, sizeof(*out));
    out->key_system = ks;
    if (host) out->host = *host;
    out->device = device;
    out->next_session_number = 1;
    return BACCUS_DRM_OK;
}

int baccus_gmp_cdm_initialize(BaccusGmpCdm *cdm, int allow_distinctive_identifier,
                              int allow_persistent_state, int use_hw_secure_codecs) {
    if (!cdm) return BACCUS_DRM_ERR_ARG;
    cdm->allow_distinctive_identifier = allow_distinctive_identifier;
    cdm->allow_persistent_state = allow_persistent_state;
    cdm->use_hw_secure_codecs = use_hw_secure_codecs;
    return BACCUS_DRM_OK;
}

void baccus_gmp_cdm_set_time(BaccusGmpCdm *cdm, unsigned long long now_unix_seconds) {
    if (cdm) cdm->now_unix_seconds = now_unix_seconds;
}

static size_t build_clearkey_request(const unsigned char (*kids)[16], size_t kid_count,
                                     int session_type, unsigned char *out, size_t out_cap) {
    const char *prefix = "{\"kids\":[";
    const char *suffix = session_type == BACCUS_GMP_SESSION_PERSISTENT_LICENSE
                             ? "],\"type\":\"persistent-license\"}"
                             : "],\"type\":\"temporary\"}";
    size_t pos = 0;
    size_t i;
    size_t len = strlen(prefix);
    if (pos + len >= out_cap) return 0;
    memcpy(out + pos, prefix, len);
    pos += len;
    for (i = 0; i < kid_count; i++) {
        char encoded[32];
        size_t encoded_len = 0;
        if (i > 0) {
            if (pos + 1 >= out_cap) return 0;
            out[pos++] = ',';
        }
        if (baccus_drm_base64url_encode(kids[i], 16, encoded, sizeof(encoded), &encoded_len) != BACCUS_DRM_OK) {
            return 0;
        }
        if (pos + encoded_len + 2 >= out_cap) return 0;
        out[pos++] = '"';
        memcpy(out + pos, encoded, encoded_len);
        pos += encoded_len;
        out[pos++] = '"';
    }
    len = strlen(suffix);
    if (pos + len >= out_cap) return 0;
    memcpy(out + pos, suffix, len);
    pos += len;
    return pos;
}

int baccus_gmp_cdm_create_session_and_generate_request(
    BaccusGmpCdm *cdm, int session_type, int init_data_type,
    const unsigned char *init_data, size_t init_data_len,
    char *session_id_out, size_t session_id_cap) {
    BaccusGmpSession *session = NULL;
    unsigned char kids[BACCUS_DRM_MAX_PSSH_KIDS][16];
    size_t kid_count = 0;
    unsigned char message[1024];
    size_t message_len = 0;
    int i;
    if (!cdm || !init_data || !session_id_out || session_id_cap < 2) return BACCUS_DRM_ERR_ARG;
    if (session_type == BACCUS_GMP_SESSION_PERSISTENT_LICENSE ||
        session_type == BACCUS_GMP_SESSION_PERSISTENT_USAGE_RECORD) {
        if (!cdm->allow_persistent_state) return BACCUS_DRM_ERR_POLICY;
        if (!(cdm->key_system->caps & BACCUS_DRM_CAP_PERSISTENT)) return BACCUS_DRM_ERR_UNSUPPORTED;
    } else if (session_type != BACCUS_GMP_SESSION_TEMPORARY) {
        return BACCUS_DRM_ERR_ARG;
    }
    if (init_data_type == BACCUS_GMP_INIT_DATA_CENC) {
        BaccusDrmPssh pssh;
        int rc = baccus_drm_pssh_parse(init_data, init_data_len, &pssh);
        if (rc != BACCUS_DRM_OK) return rc;
        kid_count = pssh.kid_count;
        memcpy(kids, pssh.kids, sizeof(kids));
    } else if (init_data_type == BACCUS_GMP_INIT_DATA_KEY_IDS) {
        if (init_data_len >= sizeof(message)) return BACCUS_DRM_ERR_BUFFER;
        memcpy(message, init_data, init_data_len);
        message_len = init_data_len;
    } else {
        return BACCUS_DRM_ERR_UNSUPPORTED;
    }
    for (i = 0; i < BACCUS_GMP_MAX_SESSIONS; i++) {
        if (!cdm->sessions[i].active) {
            session = &cdm->sessions[i];
            break;
        }
    }
    if (!session) return BACCUS_DRM_ERR_BUFFER;
    memset(session, 0, sizeof(*session));
    format_session_id(session->session_id, sizeof(session->session_id), cdm->next_session_number++);
    session->session_type = session_type;
    session->active = 1;
    if (message_len == 0) {
        if (is_clearkey(cdm)) {
            message_len = build_clearkey_request(
                (const unsigned char (*)[16])kids, kid_count, session_type, message, sizeof(message));
            if (message_len == 0) {
                session->active = 0;
                return BACCUS_DRM_ERR_BUFFER;
            }
        } else {
            size_t pos = 0;
            if (5 + kid_count * 16 > sizeof(message)) {
                session->active = 0;
                return BACCUS_DRM_ERR_BUFFER;
            }
            memcpy(message, "BDR1", 4);
            pos = 4;
            message[pos++] = (unsigned char)kid_count;
            for (i = 0; (size_t)i < kid_count; i++) {
                memcpy(message + pos, kids[i], 16);
                pos += 16;
            }
            message_len = pos;
        }
    }
    format_session_id(session_id_out, session_id_cap, cdm->next_session_number - 1);
    if (cdm->host.on_session_message) {
        cdm->host.on_session_message(cdm->host.ctx, session->session_id,
                                     BACCUS_GMP_MESSAGE_LICENSE_REQUEST, message, message_len);
    }
    return BACCUS_DRM_OK;
}

static int session_add_key(BaccusGmpCdm *cdm, BaccusGmpSession *session,
                           const unsigned char *kid, size_t kid_len,
                           const unsigned char key[16], unsigned long long expires) {
    int i;
    BaccusGmpKey *slot = NULL;
    for (i = 0; i < BACCUS_GMP_MAX_KEYS_PER_SESSION; i++) {
        if (session->keys[i].used && session->keys[i].kid_len == kid_len &&
            memcmp(session->keys[i].kid, kid, kid_len) == 0) {
            slot = &session->keys[i];
            break;
        }
        if (!session->keys[i].used && !slot) slot = &session->keys[i];
    }
    if (!slot) return BACCUS_DRM_ERR_BUFFER;
    memset(slot, 0, sizeof(*slot));
    memcpy(slot->kid, kid, kid_len);
    slot->kid_len = kid_len;
    memcpy(slot->key, key, 16);
    slot->expires = expires;
    slot->status = BACCUS_GMP_KEY_USABLE;
    slot->used = 1;
    if (cdm->host.on_keys_change) {
        cdm->host.on_keys_change(cdm->host.ctx, session->session_id, kid, kid_len, slot->status);
    }
    return BACCUS_DRM_OK;
}

int baccus_gmp_cdm_update_session(BaccusGmpCdm *cdm, const char *session_id,
                                  const unsigned char *response, size_t response_len) {
    BaccusGmpSession *session;
    if (!cdm || !response) return BACCUS_DRM_ERR_ARG;
    session = find_session(cdm, session_id);
    if (!session) return BACCUS_DRM_ERR_ARG;
    if (is_clearkey(cdm)) {
        BaccusDrmClearKey keys[BACCUS_DRM_MAX_CLEARKEY_KEYS];
        size_t count = 0;
        size_t i;
        int rc = baccus_drm_clearkey_parse((const char *)response, response_len, keys,
                                           BACCUS_DRM_MAX_CLEARKEY_KEYS, &count);
        if (rc != BACCUS_DRM_OK) return rc;
        for (i = 0; i < count; i++) {
            rc = session_add_key(cdm, session, keys[i].kid, keys[i].kid_len, keys[i].key, 0);
            if (rc != BACCUS_DRM_OK) return rc;
        }
        baccus_drm_wipe(keys, sizeof(keys));
        return BACCUS_DRM_OK;
    }
    if (!cdm->device) return BACCUS_DRM_ERR_DEVICE;
    {
        BaccusDrmVerifyOptions options;
        BaccusDrmLicenseInfo info;
        unsigned char content_key[16];
        int rc;
        memset(&options, 0, sizeof(options));
        options.now = cdm->now_unix_seconds;
        if (session->session_type == BACCUS_GMP_SESSION_PERSISTENT_LICENSE) {
            options.require_policy_flags = BACCUS_DRM_POLICY_PERSISTENT;
        }
        if (response_len == 0
            || response_len % BACCUS_DRM_LICENSE_LEN != 0)
            return BACCUS_DRM_ERR_FORMAT;
        {
            size_t offset;
            for (offset = 0; offset < response_len;
                 offset += BACCUS_DRM_LICENSE_LEN) {
                rc = baccus_drm_license_verify(cdm->device,
                    response + offset, BACCUS_DRM_LICENSE_LEN,
                    &options, &info, content_key);
                if (rc != BACCUS_DRM_OK) {
                    baccus_drm_wipe(content_key, sizeof(content_key));
                    return rc;
                }
                rc = session_add_key(cdm, session, info.kid, 16,
                    content_key, info.expires);
                baccus_drm_wipe(content_key, sizeof(content_key));
                if (rc != BACCUS_DRM_OK) return rc;
                if (cdm->host.on_expiration_change) {
                    cdm->host.on_expiration_change(cdm->host.ctx,
                        session->session_id, info.expires);
                }
            }
        }
        return BACCUS_DRM_OK;
    }
}

int baccus_gmp_cdm_close_session(BaccusGmpCdm *cdm, const char *session_id) {
    BaccusGmpSession *session = find_session(cdm, session_id);
    if (!session) return BACCUS_DRM_ERR_ARG;
    baccus_drm_wipe(session, sizeof(*session));
    return BACCUS_DRM_OK;
}

int baccus_gmp_cdm_remove_session(BaccusGmpCdm *cdm, const char *session_id) {
    BaccusGmpSession *session = find_session(cdm, session_id);
    int i;
    if (!session) return BACCUS_DRM_ERR_ARG;
    if (cdm->host.on_keys_change) {
        for (i = 0; i < BACCUS_GMP_MAX_KEYS_PER_SESSION; i++) {
            if (session->keys[i].used) {
                cdm->host.on_keys_change(cdm->host.ctx, session->session_id,
                                         session->keys[i].kid, session->keys[i].kid_len,
                                         BACCUS_GMP_KEY_RELEASED);
            }
        }
    }
    return baccus_gmp_cdm_close_session(cdm, session_id);
}

int baccus_gmp_cdm_decrypt(BaccusGmpCdm *cdm, const BaccusGmpEncryptedBuffer *buffer,
                           unsigned char *out) {
    int i, j;
    if (!cdm || !buffer || !buffer->data || !buffer->key_id || !buffer->iv || !out) {
        return BACCUS_GMP_DECRYPT_ERROR;
    }
    for (i = 0; i < BACCUS_GMP_MAX_SESSIONS; i++) {
        BaccusGmpSession *session = &cdm->sessions[i];
        if (!session->active) continue;
        for (j = 0; j < BACCUS_GMP_MAX_KEYS_PER_SESSION; j++) {
            BaccusGmpKey *key = &session->keys[j];
            int rc;
            if (!key->used || key->kid_len != buffer->key_id_len ||
                memcmp(key->kid, buffer->key_id, buffer->key_id_len) != 0) {
                continue;
            }
            if (key->expires != 0 && cdm->now_unix_seconds >= key->expires) {
                key->status = BACCUS_GMP_KEY_EXPIRED;
                if (cdm->host.on_keys_change) {
                    cdm->host.on_keys_change(cdm->host.ctx, session->session_id,
                                             key->kid, key->kid_len, key->status);
                }
                return BACCUS_GMP_DECRYPT_NO_KEY;
            }
            if (buffer->scheme == BACCUS_DRM_SCHEME_CENC) {
                rc = baccus_drm_cenc_crypt(key->key, buffer->iv, buffer->iv_len,
                                           buffer->data, out, buffer->data_len,
                                           buffer->subsamples, buffer->subsample_count);
            } else if (buffer->scheme == BACCUS_DRM_SCHEME_CBCS) {
                rc = baccus_drm_cbcs_decrypt(key->key, buffer->iv, buffer->iv_len,
                                             buffer->crypt_byte_block, buffer->skip_byte_block,
                                             buffer->data, out, buffer->data_len,
                                             buffer->subsamples, buffer->subsample_count);
            } else {
                return BACCUS_GMP_DECRYPT_ERROR;
            }
            return rc == BACCUS_DRM_OK ? BACCUS_GMP_DECRYPT_SUCCESS : BACCUS_GMP_DECRYPT_ERROR;
        }
    }
    return BACCUS_GMP_DECRYPT_NO_KEY;
}

void baccus_gmp_cdm_destroy(BaccusGmpCdm *cdm) {
    if (cdm) baccus_drm_wipe(cdm, sizeof(*cdm));
}
