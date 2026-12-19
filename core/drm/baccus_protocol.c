#include "baccus_protocol.h"
void *memcpy(void *dst, const void *src, size_t n);
void *memmove(void *dst, const void *src, size_t n);
void *memset(void *dst, int c, size_t n);
int memcmp(const void *a, const void *b, size_t n);
int strcmp(const char *a, const char *b);
size_t strlen(const char *s);

static int copy_str(char *dst, size_t cap, const char *src, size_t len) {
    if (len >= cap) return BACCUS_DRM_ERR_BUFFER;
    memcpy(dst, src, len);
    dst[len] = '\0';
    return BACCUS_DRM_OK;
}

static int base64_value(char c) {
    if (c >= 'A' && c <= 'Z') return c - 'A';
    if (c >= 'a' && c <= 'z') return c - 'a' + 26;
    if (c >= '0' && c <= '9') return c - '0' + 52;
    if (c == '+' || c == '-') return 62;
    if (c == '/' || c == '_') return 63;
    return -1;
}

int baccus_protocol_base64_decode(const char *in, size_t in_len,
                                  unsigned char *out, size_t out_cap, size_t *out_len) {
    size_t i;
    size_t produced = 0;
    unsigned int acc = 0;
    int acc_bits = 0;
    if (!in || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    for (i = 0; i < in_len; i++) {
        int v;
        if (in[i] == '=' || in[i] == ' ' || in[i] == '\n' || in[i] == '\r' || in[i] == '\t') continue;
        v = base64_value(in[i]);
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

int baccus_protocol_base64_encode(const unsigned char *in, size_t in_len,
                                  char *out, size_t out_cap, size_t *out_len) {
    static const char alphabet[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    size_t i;
    size_t produced = 0;
    if (!in || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    for (i = 0; i < in_len; i += 3) {
        size_t remain = in_len - i;
        unsigned int v = (unsigned int)in[i] << 16;
        if (remain > 1) v |= (unsigned int)in[i + 1] << 8;
        if (remain > 2) v |= in[i + 2];
        if (produced + 4 >= out_cap) return BACCUS_DRM_ERR_BUFFER;
        out[produced++] = alphabet[(v >> 18) & 63];
        out[produced++] = alphabet[(v >> 12) & 63];
        out[produced++] = remain > 1 ? alphabet[(v >> 6) & 63] : '=';
        out[produced++] = remain > 2 ? alphabet[v & 63] : '=';
    }
    if (produced >= out_cap) return BACCUS_DRM_ERR_BUFFER;
    out[produced] = '\0';
    *out_len = produced;
    return BACCUS_DRM_OK;
}

typedef struct {
    const unsigned char *data;
    size_t len;
    size_t pos;
} PbReader;

static int pb_varint(PbReader *r, unsigned long long *value) {
    unsigned long long v = 0;
    int shift = 0;
    while (r->pos < r->len && shift < 70) {
        unsigned char b = r->data[r->pos++];
        if (shift == 63 && (b & 0x7e)) return BACCUS_DRM_ERR_FORMAT;
        v |= (unsigned long long)(b & 0x7f) << shift;
        if (!(b & 0x80)) {
            *value = v;
            return BACCUS_DRM_OK;
        }
        shift += 7;
    }
    return BACCUS_DRM_ERR_FORMAT;
}

static int pb_tag(PbReader *r, unsigned int *field, unsigned int *wire) {
    unsigned long long v;
    int rc = pb_varint(r, &v);
    if (rc != BACCUS_DRM_OK) return rc;
    if (v == 0 || (v >> 3) == 0 || (v >> 3) > 0x1fffffffULL) return BACCUS_DRM_ERR_FORMAT;
    *field = (unsigned int)(v >> 3);
    *wire = (unsigned int)(v & 7);
    if (*wire == 3 || *wire == 4 || *wire > 5) return BACCUS_DRM_ERR_FORMAT;
    return BACCUS_DRM_OK;
}

static int pb_bytes(PbReader *r, size_t *offset, size_t *len) {
    unsigned long long n;
    int rc = pb_varint(r, &n);
    if (rc != BACCUS_DRM_OK) return rc;
    if (n > r->len - r->pos) return BACCUS_DRM_ERR_FORMAT;
    *offset = r->pos;
    *len = (size_t)n;
    r->pos += (size_t)n;
    return BACCUS_DRM_OK;
}

static int pb_skip(PbReader *r, unsigned int wire) {
    unsigned long long v;
    size_t offset, len;
    switch (wire) {
    case 0: return pb_varint(r, &v);
    case 1:
        if (r->len - r->pos < 8) return BACCUS_DRM_ERR_FORMAT;
        r->pos += 8;
        return BACCUS_DRM_OK;
    case 2: return pb_bytes(r, &offset, &len);
    case 5:
        if (r->len - r->pos < 4) return BACCUS_DRM_ERR_FORMAT;
        r->pos += 4;
        return BACCUS_DRM_OK;
    default: return BACCUS_DRM_ERR_FORMAT;
    }
}

typedef struct {
    unsigned char *out;
    size_t cap;
    size_t len;
    int failed;
} PbWriter;

static void pbw_raw(PbWriter *w, const unsigned char *data, size_t len) {
    if (w->failed) return;
    if (len > w->cap - w->len) {
        w->failed = 1;
        return;
    }
    memcpy(w->out + w->len, data, len);
    w->len += len;
}

static void pbw_varint(PbWriter *w, unsigned long long v) {
    unsigned char buf[10];
    size_t n = 0;
    do {
        buf[n] = (unsigned char)(v & 0x7f);
        v >>= 7;
        if (v) buf[n] |= 0x80;
        n++;
    } while (v);
    pbw_raw(w, buf, n);
}

static void pbw_tag(PbWriter *w, unsigned int field, unsigned int wire) {
    pbw_varint(w, ((unsigned long long)field << 3) | wire);
}

static void pbw_uint(PbWriter *w, unsigned int field, unsigned long long v) {
    pbw_tag(w, field, 0);
    pbw_varint(w, v);
}

static void pbw_bytes(PbWriter *w, unsigned int field, const unsigned char *data, size_t len) {
    pbw_tag(w, field, 2);
    pbw_varint(w, len);
    pbw_raw(w, data, len);
}

static void pbw_str(PbWriter *w, unsigned int field, const char *s) {
    pbw_bytes(w, field, (const unsigned char *)s, strlen(s));
}

static int pbw_finish(PbWriter *w, size_t *out_len) {
    if (w->failed) return BACCUS_DRM_ERR_BUFFER;
    *out_len = w->len;
    return BACCUS_DRM_OK;
}

static unsigned int scheme_from_fourcc(unsigned int fourcc) {
    if (fourcc == 0x63656e63U || fourcc == 0x63656e73U) return BACCUS_DRM_SCHEME_CENC;
    if (fourcc == 0x63626373U || fourcc == 0x63626331U) return BACCUS_DRM_SCHEME_CBCS;
    return 0;
}

int baccus_wv_pssh_data_parse(const unsigned char *data, size_t data_len, BaccusWvPsshData *out) {
    PbReader r;
    if (!data || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    r.data = data;
    r.len = data_len;
    r.pos = 0;
    while (r.pos < r.len) {
        unsigned int field, wire;
        unsigned long long v;
        size_t offset, len;
        int rc = pb_tag(&r, &field, &wire);
        if (rc != BACCUS_DRM_OK) return rc;
        switch (field) {
        case 1:
            if (wire != 0) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_varint(&r, &v);
            if (rc != BACCUS_DRM_OK) return rc;
            out->has_algorithm = 1;
            out->algorithm = (unsigned int)v;
            break;
        case 2:
            if (wire != 2) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            if (len == 0 || len > 16) return BACCUS_DRM_ERR_FORMAT;
            if (out->kid_count >= BACCUS_PROTOCOL_MAX_KIDS) return BACCUS_DRM_ERR_BUFFER;
            memcpy(out->kids[out->kid_count], data + offset, len);
            out->kid_lens[out->kid_count] = len;
            out->kid_count++;
            break;
        case 3:
        case 5:
        case 6:
            if (wire != 2) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            rc = copy_str(field == 3 ? out->provider : field == 5 ? out->track_type : out->policy,
                          BACCUS_PROTOCOL_STR_LEN, (const char *)data + offset, len);
            if (rc != BACCUS_DRM_OK) return rc;
            break;
        case 4:
            if (wire != 2) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            if (len > BACCUS_PROTOCOL_CONTENT_ID_LEN) return BACCUS_DRM_ERR_BUFFER;
            memcpy(out->content_id, data + offset, len);
            out->content_id_len = len;
            out->has_content_id = 1;
            break;
        case 7:
        case 9:
        case 10:
            if (wire != 0) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_varint(&r, &v);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 7) {
                out->has_crypto_period_index = 1;
                out->crypto_period_index = (unsigned int)v;
            } else if (field == 9) {
                out->has_protection_scheme = 1;
                out->protection_scheme = (unsigned int)v;
                out->scheme = scheme_from_fourcc((unsigned int)v);
            } else {
                out->has_crypto_period_seconds = 1;
                out->crypto_period_seconds = (unsigned int)v;
            }
            break;
        case 8:
            if (wire != 2) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            out->has_grouped_license = 1;
            out->grouped_license_offset = offset;
            out->grouped_license_len = len;
            break;
        default:
            rc = pb_skip(&r, wire);
            if (rc != BACCUS_DRM_OK) return rc;
            out->unknown_field_count++;
            break;
        }
    }
    return BACCUS_DRM_OK;
}

int baccus_wv_pssh_data_build(const BaccusWvPsshData *in, unsigned char *out, size_t out_cap,
                              size_t *out_len) {
    PbWriter w;
    size_t i;
    if (!in || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    w.out = out;
    w.cap = out_cap;
    w.len = 0;
    w.failed = 0;
    if (in->has_algorithm) pbw_uint(&w, 1, in->algorithm);
    for (i = 0; i < in->kid_count; i++) {
        size_t len = in->kid_lens[i] ? in->kid_lens[i] : 16;
        pbw_bytes(&w, 2, in->kids[i], len);
    }
    if (in->provider[0]) pbw_str(&w, 3, in->provider);
    if (in->has_content_id) pbw_bytes(&w, 4, in->content_id, in->content_id_len);
    if (in->track_type[0]) pbw_str(&w, 5, in->track_type);
    if (in->policy[0]) pbw_str(&w, 6, in->policy);
    if (in->has_crypto_period_index) pbw_uint(&w, 7, in->crypto_period_index);
    if (in->has_protection_scheme) pbw_uint(&w, 9, in->protection_scheme);
    if (in->has_crypto_period_seconds) pbw_uint(&w, 10, in->crypto_period_seconds);
    return pbw_finish(&w, out_len);
}

int baccus_wv_signed_message_parse(const unsigned char *data, size_t data_len,
                                   BaccusWvSignedMessage *out) {
    PbReader r;
    if (!data || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    r.data = data;
    r.len = data_len;
    r.pos = 0;
    while (r.pos < r.len) {
        unsigned int field, wire;
        unsigned long long v;
        size_t offset, len;
        int rc = pb_tag(&r, &field, &wire);
        if (rc != BACCUS_DRM_OK) return rc;
        switch (field) {
        case 1:
        case 5:
            if (wire != 0) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_varint(&r, &v);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 1) out->type = (unsigned int)v;
            else {
                out->has_session_key_type = 1;
                out->session_key_type = (unsigned int)v;
            }
            break;
        case 2:
        case 3:
        case 4:
            if (wire != 2) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 2) {
                out->msg_offset = offset;
                out->msg_len = len;
            } else if (field == 3) {
                out->has_signature = 1;
                out->signature_offset = offset;
                out->signature_len = len;
            } else {
                out->has_session_key = 1;
                out->session_key_offset = offset;
                out->session_key_len = len;
            }
            break;
        default:
            rc = pb_skip(&r, wire);
            if (rc != BACCUS_DRM_OK) return rc;
            out->unknown_field_count++;
            break;
        }
    }
    if (out->type == 0 || out->msg_len == 0) return BACCUS_DRM_ERR_FORMAT;
    return BACCUS_DRM_OK;
}

int baccus_wv_signed_message_build(unsigned int type,
                                   const unsigned char *msg, size_t msg_len,
                                   const unsigned char *signature, size_t signature_len,
                                   const unsigned char *session_key, size_t session_key_len,
                                   unsigned char *out, size_t out_cap, size_t *out_len) {
    PbWriter w;
    if (!msg || !out || !out_len || type == 0) return BACCUS_DRM_ERR_ARG;
    if ((signature_len && !signature) || (session_key_len && !session_key)) {
        return BACCUS_DRM_ERR_ARG;
    }
    w.out = out;
    w.cap = out_cap;
    w.len = 0;
    w.failed = 0;
    pbw_uint(&w, 1, type);
    pbw_bytes(&w, 2, msg, msg_len);
    if (signature_len) pbw_bytes(&w, 3, signature, signature_len);
    if (session_key_len) pbw_bytes(&w, 4, session_key, session_key_len);
    return pbw_finish(&w, out_len);
}

static int wv_content_id_parse(const unsigned char *data, size_t data_len,
                               BaccusWvLicenseRequest *out) {
    PbReader r;
    r.data = data;
    r.len = data_len;
    r.pos = 0;
    while (r.pos < r.len) {
        unsigned int field, wire;
        size_t offset, len;
        int rc = pb_tag(&r, &field, &wire);
        if (rc != BACCUS_DRM_OK) return rc;
        if (field == 1 && wire == 2) {
            PbReader inner;
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            inner.data = data + offset;
            inner.len = len;
            inner.pos = 0;
            while (inner.pos < inner.len) {
                unsigned int f2, w2;
                unsigned long long v;
                size_t o2, l2;
                rc = pb_tag(&inner, &f2, &w2);
                if (rc != BACCUS_DRM_OK) return rc;
                if (f2 == 1 && w2 == 2) {
                    rc = pb_bytes(&inner, &o2, &l2);
                    if (rc != BACCUS_DRM_OK) return rc;
                    if (out->pssh_data_count == 0) {
                        rc = baccus_wv_pssh_data_parse(inner.data + o2, l2, &out->pssh);
                        if (rc != BACCUS_DRM_OK) return rc;
                        out->has_pssh = 1;
                    }
                    out->pssh_data_count++;
                } else if (f2 == 2 && w2 == 0) {
                    rc = pb_varint(&inner, &v);
                    if (rc != BACCUS_DRM_OK) return rc;
                    out->has_license_type = 1;
                    out->license_type = (unsigned int)v;
                } else if (f2 == 3 && w2 == 2) {
                    rc = pb_bytes(&inner, &o2, &l2);
                    if (rc != BACCUS_DRM_OK) return rc;
                    if (l2 > sizeof(out->request_id)) return BACCUS_DRM_ERR_BUFFER;
                    memcpy(out->request_id, inner.data + o2, l2);
                    out->request_id_len = l2;
                } else {
                    rc = pb_skip(&inner, w2);
                    if (rc != BACCUS_DRM_OK) return rc;
                    out->unknown_field_count++;
                }
            }
        } else {
            rc = pb_skip(&r, wire);
            if (rc != BACCUS_DRM_OK) return rc;
            out->unknown_field_count++;
        }
    }
    return BACCUS_DRM_OK;
}

int baccus_wv_license_request_parse(const unsigned char *data, size_t data_len,
                                    BaccusWvLicenseRequest *out) {
    PbReader r;
    if (!data || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    r.data = data;
    r.len = data_len;
    r.pos = 0;
    while (r.pos < r.len) {
        unsigned int field, wire;
        unsigned long long v;
        size_t offset, len;
        int rc = pb_tag(&r, &field, &wire);
        if (rc != BACCUS_DRM_OK) return rc;
        switch (field) {
        case 1:
        case 2:
        case 8:
            if (wire != 2) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 1) {
                out->has_client_id = 1;
                out->client_id_offset = offset;
                out->client_id_len = len;
            } else if (field == 8) {
                out->has_encrypted_client_id = 1;
                out->encrypted_client_id_offset = offset;
                out->encrypted_client_id_len = len;
            } else {
                rc = wv_content_id_parse(data + offset, len, out);
                if (rc != BACCUS_DRM_OK) return rc;
            }
            break;
        case 3:
        case 4:
        case 6:
            if (wire != 0) return BACCUS_DRM_ERR_FORMAT;
            rc = pb_varint(&r, &v);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 3) {
                out->has_type = 1;
                out->type = (unsigned int)v;
            } else if (field == 4) {
                out->has_request_time = 1;
                out->request_time = v;
            } else {
                out->has_protocol_version = 1;
                out->protocol_version = (unsigned int)v;
            }
            break;
        default:
            rc = pb_skip(&r, wire);
            if (rc != BACCUS_DRM_OK) return rc;
            out->unknown_field_count++;
            break;
        }
    }
    return BACCUS_DRM_OK;
}

int baccus_wv_license_request_build(const BaccusWvLicenseRequestParams *params,
                                    unsigned char *out, size_t out_cap, size_t *out_len) {
    unsigned char content_id[4096];
    unsigned char cenc_id[4096];
    PbWriter w;
    size_t cenc_len, content_len;
    if (!params || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    if (params->client_id && params->encrypted_client_id) return BACCUS_DRM_ERR_ARG;
    w.out = cenc_id;
    w.cap = sizeof(cenc_id);
    w.len = 0;
    w.failed = 0;
    if (params->pssh_data) pbw_bytes(&w, 1, params->pssh_data, params->pssh_data_len);
    if (params->has_license_type) pbw_uint(&w, 2, params->license_type);
    if (params->request_id) pbw_bytes(&w, 3, params->request_id, params->request_id_len);
    if (pbw_finish(&w, &cenc_len) != BACCUS_DRM_OK) return BACCUS_DRM_ERR_BUFFER;
    w.out = content_id;
    w.cap = sizeof(content_id);
    w.len = 0;
    w.failed = 0;
    pbw_bytes(&w, 1, cenc_id, cenc_len);
    if (pbw_finish(&w, &content_len) != BACCUS_DRM_OK) return BACCUS_DRM_ERR_BUFFER;
    w.out = out;
    w.cap = out_cap;
    w.len = 0;
    w.failed = 0;
    if (params->client_id) pbw_bytes(&w, 1, params->client_id, params->client_id_len);
    pbw_bytes(&w, 2, content_id, content_len);
    if (params->type) pbw_uint(&w, 3, params->type);
    if (params->has_request_time) pbw_uint(&w, 4, params->request_time);
    if (params->has_protocol_version) pbw_uint(&w, 6, params->protocol_version);
    if (params->encrypted_client_id) {
        pbw_bytes(&w, 8, params->encrypted_client_id, params->encrypted_client_id_len);
    }
    return pbw_finish(&w, out_len);
}

int baccus_wv_license_request_build_signed(const BaccusWvLicenseRequestParams *params,
                                           const unsigned char *signature, size_t signature_len,
                                           unsigned char *out, size_t out_cap, size_t *out_len) {
    unsigned char request[8192];
    size_t request_len;
    int rc = baccus_wv_license_request_build(params, request, sizeof(request), &request_len);
    if (rc != BACCUS_DRM_OK) return rc;
    return baccus_wv_signed_message_build(BACCUS_WV_MSG_LICENSE_REQUEST, request, request_len,
                                          signature, signature_len, NULL, 0,
                                          out, out_cap, out_len);
}

static int wv_license_id_parse(const unsigned char *data, size_t data_len, BaccusWvLicense *out) {
    PbReader r;
    r.data = data;
    r.len = data_len;
    r.pos = 0;
    while (r.pos < r.len) {
        unsigned int field, wire;
        unsigned long long v;
        size_t offset, len;
        int rc = pb_tag(&r, &field, &wire);
        if (rc != BACCUS_DRM_OK) return rc;
        if ((field == 1 || field == 2) && wire == 2) {
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            if (len > 32) return BACCUS_DRM_ERR_BUFFER;
            if (field == 1) {
                memcpy(out->request_id, data + offset, len);
                out->request_id_len = len;
            } else {
                memcpy(out->session_id, data + offset, len);
                out->session_id_len = len;
            }
        } else if ((field == 4 || field == 5) && wire == 0) {
            rc = pb_varint(&r, &v);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 4) {
                out->has_license_type = 1;
                out->license_type = (unsigned int)v;
            } else {
                out->has_version = 1;
                out->version = (unsigned int)v;
            }
        } else {
            rc = pb_skip(&r, wire);
            if (rc != BACCUS_DRM_OK) return rc;
            out->unknown_field_count++;
        }
    }
    return BACCUS_DRM_OK;
}

static int wv_policy_parse(const unsigned char *data, size_t data_len, BaccusWvLicense *out) {
    PbReader r;
    r.data = data;
    r.len = data_len;
    r.pos = 0;
    while (r.pos < r.len) {
        unsigned int field, wire;
        unsigned long long v;
        int rc = pb_tag(&r, &field, &wire);
        if (rc != BACCUS_DRM_OK) return rc;
        if (field >= 1 && field <= 7 && wire == 0) {
            rc = pb_varint(&r, &v);
            if (rc != BACCUS_DRM_OK) return rc;
            switch (field) {
            case 1: out->has_can_play = 1; out->can_play = v != 0; break;
            case 2: out->has_can_persist = 1; out->can_persist = v != 0; break;
            case 3: out->has_can_renew = 1; out->can_renew = v != 0; break;
            case 4:
                out->has_license_duration = 1;
                out->license_duration_seconds = (long long)v;
                break;
            case 5:
                out->has_playback_duration = 1;
                out->playback_duration_seconds = (long long)v;
                break;
            case 6:
                out->has_renewal_delay = 1;
                out->renewal_delay_seconds = (long long)v;
                break;
            default: break;
            }
        } else {
            rc = pb_skip(&r, wire);
            if (rc != BACCUS_DRM_OK) return rc;
            out->unknown_field_count++;
        }
    }
    return BACCUS_DRM_OK;
}

static int wv_key_container_parse(const unsigned char *base, const unsigned char *data,
                                  size_t data_len, BaccusWvKeyContainer *out) {
    PbReader r;
    memset(out, 0, sizeof(*out));
    r.data = data;
    r.len = data_len;
    r.pos = 0;
    while (r.pos < r.len) {
        unsigned int field, wire;
        unsigned long long v;
        size_t offset, len;
        int rc = pb_tag(&r, &field, &wire);
        if (rc != BACCUS_DRM_OK) return rc;
        if ((field == 1 || field == 2 || field == 3) && wire == 2) {
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 1) {
                if (len > sizeof(out->id)) return BACCUS_DRM_ERR_BUFFER;
                memcpy(out->id, data + offset, len);
                out->id_len = len;
            } else if (field == 2) {
                if (len > sizeof(out->iv)) return BACCUS_DRM_ERR_BUFFER;
                memcpy(out->iv, data + offset, len);
                out->iv_len = len;
            } else {
                out->key_offset = (size_t)(data + offset - base);
                out->key_len = len;
            }
        } else if ((field == 4 || field == 5) && wire == 0) {
            rc = pb_varint(&r, &v);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 4) {
                out->has_type = 1;
                out->type = (unsigned int)v;
            } else {
                out->has_level = 1;
                out->level = (unsigned int)v;
            }
        } else if (field == 6 && wire == 2) {
            PbReader inner;
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            inner.data = data + offset;
            inner.len = len;
            inner.pos = 0;
            while (inner.pos < inner.len) {
                unsigned int f2, w2;
                rc = pb_tag(&inner, &f2, &w2);
                if (rc != BACCUS_DRM_OK) return rc;
                if (f2 == 1 && w2 == 0) {
                    rc = pb_varint(&inner, &v);
                    if (rc != BACCUS_DRM_OK) return rc;
                    out->has_required_hdcp = 1;
                    out->required_hdcp = (unsigned int)v;
                } else {
                    rc = pb_skip(&inner, w2);
                    if (rc != BACCUS_DRM_OK) return rc;
                }
            }
        } else {
            rc = pb_skip(&r, wire);
            if (rc != BACCUS_DRM_OK) return rc;
        }
    }
    return BACCUS_DRM_OK;
}

int baccus_wv_license_parse(const unsigned char *data, size_t data_len, BaccusWvLicense *out) {
    PbReader r;
    if (!data || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    r.data = data;
    r.len = data_len;
    r.pos = 0;
    while (r.pos < r.len) {
        unsigned int field, wire;
        unsigned long long v;
        size_t offset, len;
        int rc = pb_tag(&r, &field, &wire);
        if (rc != BACCUS_DRM_OK) return rc;
        if (field >= 1 && field <= 3 && wire == 2) {
            rc = pb_bytes(&r, &offset, &len);
            if (rc != BACCUS_DRM_OK) return rc;
            if (field == 1) rc = wv_license_id_parse(data + offset, len, out);
            else if (field == 2) rc = wv_policy_parse(data + offset, len, out);
            else {
                if (out->key_count >= BACCUS_PROTOCOL_MAX_KEYS) return BACCUS_DRM_ERR_BUFFER;
                rc = wv_key_container_parse(data, data + offset, len,
                                            &out->keys[out->key_count]);
                if (rc == BACCUS_DRM_OK) out->key_count++;
            }
            if (rc != BACCUS_DRM_OK) return rc;
        } else if (field == 4 && wire == 0) {
            rc = pb_varint(&r, &v);
            if (rc != BACCUS_DRM_OK) return rc;
            out->has_license_start_time = 1;
            out->license_start_time = (long long)v;
        } else {
            rc = pb_skip(&r, wire);
            if (rc != BACCUS_DRM_OK) return rc;
            out->unknown_field_count++;
        }
    }
    return BACCUS_DRM_OK;
}

static const char *xml_find(const char *xml, size_t xml_len, const char *needle) {
    size_t needle_len = strlen(needle);
    size_t i;
    if (needle_len > xml_len) return NULL;
    for (i = 0; i + needle_len <= xml_len; i++) {
        if (memcmp(xml + i, needle, needle_len) == 0) return xml + i;
    }
    return NULL;
}

static int xml_tag_text(const char *xml, size_t xml_len, const char *tag,
                        const char **text, size_t *text_len) {
    char open[64];
    size_t tag_len = strlen(tag);
    const char *p;
    const char *end;
    const char *close;
    size_t remaining;
    if (tag_len + 2 >= sizeof(open)) return 0;
    open[0] = '<';
    memcpy(open + 1, tag, tag_len);
    open[tag_len + 1] = '\0';
    p = xml_find(xml, xml_len, open);
    if (!p) return 0;
    remaining = xml_len - (size_t)(p - xml);
    end = xml_find(p, remaining, ">");
    if (!end) return -1;
    if (end > p && end[-1] == '/') {
        *text = end + 1;
        *text_len = 0;
        return 1;
    }
    close = xml_find(end + 1, xml_len - (size_t)(end + 1 - xml), "<");
    if (!close) return -1;
    *text = end + 1;
    *text_len = (size_t)(close - *text);
    return 1;
}

static int xml_attr_value(const char *xml, size_t xml_len, const char *attr,
                          const char **value, size_t *value_len) {
    char needle[64];
    size_t attr_len = strlen(attr);
    const char *p;
    const char *end;
    if (attr_len + 2 >= sizeof(needle)) return 0;
    memcpy(needle, attr, attr_len);
    needle[attr_len] = '=';
    needle[attr_len + 1] = '"';
    needle[attr_len + 2] = '\0';
    p = xml_find(xml, xml_len, needle);
    if (!p) return 0;
    p += attr_len + 2;
    end = xml_find(p, xml_len - (size_t)(p - xml), "\"");
    if (!end) return -1;
    *value = p;
    *value_len = (size_t)(end - p);
    return 1;
}

static int xml_copy_tag(char *dst, size_t cap, const char *xml, size_t xml_len, const char *tag) {
    const char *text;
    size_t text_len;
    int found = xml_tag_text(xml, xml_len, tag, &text, &text_len);
    if (found <= 0) return found;
    if (copy_str(dst, cap, text, text_len) != BACCUS_DRM_OK) return -1;
    return 1;
}

static unsigned long long parse_uint_text(const char *text, size_t len, int *ok) {
    unsigned long long v = 0;
    size_t i;
    *ok = len > 0;
    for (i = 0; i < len; i++) {
        if (text[i] < '0' || text[i] > '9') {
            *ok = 0;
            return 0;
        }
        v = v * 10 + (unsigned long long)(text[i] - '0');
    }
    return v;
}

void baccus_pr_kid_to_uuid(const unsigned char kid_raw[16], unsigned char uuid[16]) {
    uuid[0] = kid_raw[3]; uuid[1] = kid_raw[2]; uuid[2] = kid_raw[1]; uuid[3] = kid_raw[0];
    uuid[4] = kid_raw[5]; uuid[5] = kid_raw[4];
    uuid[6] = kid_raw[7]; uuid[7] = kid_raw[6];
    memcpy(uuid + 8, kid_raw + 8, 8);
}

void baccus_pr_uuid_to_kid(const unsigned char uuid[16], unsigned char kid_raw[16]) {
    baccus_pr_kid_to_uuid(uuid, kid_raw);
}

static int pr_add_kid(BaccusPrHeader *out, const char *b64, size_t b64_len) {
    unsigned char raw[16];
    size_t raw_len = 0;
    int rc = baccus_protocol_base64_decode(b64, b64_len, raw, sizeof(raw), &raw_len);
    if (rc != BACCUS_DRM_OK || raw_len != 16) return BACCUS_DRM_ERR_FORMAT;
    if (out->kid_count >= BACCUS_PROTOCOL_MAX_KIDS) return BACCUS_DRM_ERR_BUFFER;
    baccus_pr_kid_to_uuid(raw, out->kids[out->kid_count]);
    out->kid_count++;
    return BACCUS_DRM_OK;
}

int baccus_pr_wrmheader_parse(const char *xml, size_t xml_len, BaccusPrHeader *out) {
    const char *p;
    const char *text;
    size_t text_len;
    int found;
    if (!xml || !out) return BACCUS_DRM_ERR_ARG;
    if (!xml_find(xml, xml_len, "<WRMHEADER")) return BACCUS_DRM_ERR_FORMAT;
    found = xml_attr_value(xml, xml_len, "version", &text, &text_len);
    if (found > 0) copy_str(out->version, sizeof(out->version), text, text_len);
    p = xml;
    for (;;) {
        size_t remaining = xml_len - (size_t)(p - xml);
        const char *kid_tag = xml_find(p, remaining, "<KID");
        const char *tag_end;
        const char *value;
        size_t value_len;
        int rc;
        if (!kid_tag) break;
        if (kid_tag + 4 < xml + xml_len && kid_tag[4] == 'S') {
            p = kid_tag + 5;
            continue;
        }
        tag_end = xml_find(kid_tag, xml_len - (size_t)(kid_tag - xml), ">");
        if (!tag_end) return BACCUS_DRM_ERR_FORMAT;
        found = xml_attr_value(kid_tag, (size_t)(tag_end - kid_tag), "VALUE", &value, &value_len);
        if (found > 0) {
            const char *algid;
            size_t algid_len;
            if (xml_attr_value(kid_tag, (size_t)(tag_end - kid_tag), "ALGID",
                               &algid, &algid_len) > 0 && !out->algid[0]) {
                copy_str(out->algid, sizeof(out->algid), algid, algid_len);
            }
            rc = pr_add_kid(out, value, value_len);
        } else {
            const char *close = xml_find(tag_end + 1, xml_len - (size_t)(tag_end + 1 - xml), "<");
            if (!close) return BACCUS_DRM_ERR_FORMAT;
            rc = pr_add_kid(out, tag_end + 1, (size_t)(close - (tag_end + 1)));
        }
        if (rc != BACCUS_DRM_OK) return rc;
        p = tag_end + 1;
    }
    xml_copy_tag(out->la_url, sizeof(out->la_url), xml, xml_len, "LA_URL");
    xml_copy_tag(out->lui_url, sizeof(out->lui_url), xml, xml_len, "LUI_URL");
    if (!out->algid[0]) xml_copy_tag(out->algid, sizeof(out->algid), xml, xml_len, "ALGID");
    xml_copy_tag(out->decryptor_setup, sizeof(out->decryptor_setup), xml, xml_len,
                 "DECRYPTORSETUP");
    found = xml_tag_text(xml, xml_len, "KEYLEN", &text, &text_len);
    if (found > 0) {
        int ok;
        unsigned long long v = parse_uint_text(text, text_len, &ok);
        if (ok) {
            out->has_keylen = 1;
            out->keylen = (unsigned int)v;
        }
    }
    found = xml_tag_text(xml, xml_len, "DS_ID", &text, &text_len);
    if (found > 0 && text_len > 0) {
        size_t decoded = 0;
        if (baccus_protocol_base64_decode(text, text_len, out->ds_id,
                                          sizeof(out->ds_id), &decoded) == BACCUS_DRM_OK) {
            out->ds_id_len = decoded;
        }
    }
    found = xml_tag_text(xml, xml_len, "CHECKSUM", &text, &text_len);
    if (found > 0 && text_len > 0) {
        size_t decoded = 0;
        if (baccus_protocol_base64_decode(text, text_len, out->checksum,
                                          sizeof(out->checksum), &decoded) == BACCUS_DRM_OK) {
            out->checksum_len = decoded;
        }
    }
    out->has_custom_attributes = xml_find(xml, xml_len, "<CUSTOMATTRIBUTES") != NULL;
    return BACCUS_DRM_OK;
}

static unsigned int get_le16(const unsigned char *p) {
    return (unsigned int)p[0] | ((unsigned int)p[1] << 8);
}

static unsigned int get_le32(const unsigned char *p) {
    return (unsigned int)p[0] | ((unsigned int)p[1] << 8) |
           ((unsigned int)p[2] << 16) | ((unsigned int)p[3] << 24);
}

static unsigned int get_be32(const unsigned char *p) {
    return ((unsigned int)p[0] << 24) | ((unsigned int)p[1] << 16) |
           ((unsigned int)p[2] << 8) | (unsigned int)p[3];
}

int baccus_pr_object_parse(const unsigned char *data, size_t data_len, BaccusPrHeader *out) {
    unsigned int total;
    unsigned int count;
    size_t pos;
    unsigned int i;
    if (!data || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    if (data_len < 6) return BACCUS_DRM_ERR_FORMAT;
    total = get_le32(data);
    count = get_le16(data + 4);
    if (total < 6 || total > data_len || count == 0 || count > 64) return BACCUS_DRM_ERR_FORMAT;
    out->record_count = count;
    pos = 6;
    for (i = 0; i < count; i++) {
        unsigned int type, len;
        if (pos + 4 > total) return BACCUS_DRM_ERR_FORMAT;
        type = get_le16(data + pos);
        len = get_le16(data + pos + 2);
        pos += 4;
        if (pos + len > total) return BACCUS_DRM_ERR_FORMAT;
        if (type == 1) {
            char xml[8192];
            size_t chars = len / 2;
            size_t j;
            int rc;
            if (len % 2 != 0 || chars >= sizeof(xml)) return BACCUS_DRM_ERR_FORMAT;
            for (j = 0; j < chars; j++) {
                unsigned int unit = get_le16(data + pos + j * 2);
                xml[j] = unit < 128 ? (char)unit : '?';
            }
            xml[chars] = '\0';
            rc = baccus_pr_wrmheader_parse(xml, chars, out);
            if (rc != BACCUS_DRM_OK) return rc;
            out->header_record_count++;
        } else if (type == 3) {
            out->has_embedded_license_store = 1;
        }
        pos += len;
    }
    if (out->header_record_count == 0) return BACCUS_DRM_ERR_FORMAT;
    return BACCUS_DRM_OK;
}

static int append_str(char *out, size_t cap, size_t *len, const char *s) {
    size_t n = strlen(s);
    if (*len + n >= cap) return BACCUS_DRM_ERR_BUFFER;
    memcpy(out + *len, s, n);
    *len += n;
    out[*len] = '\0';
    return BACCUS_DRM_OK;
}

int baccus_pr_object_build(const unsigned char (*kids)[16], size_t kid_count,
                           const char *algid, const char *la_url, const char *version,
                           unsigned char *out, size_t out_cap, size_t *out_len) {
    char xml[8192];
    size_t xml_len = 0;
    size_t i;
    size_t total;
    int rc;
    if (!kids || kid_count == 0 || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    if (!algid) algid = "AESCTR";
    if (!version) version = "4.3.0.0";
    xml[0] = '\0';
    rc = append_str(xml, sizeof(xml), &xml_len,
                    "<WRMHEADER xmlns=\"http://schemas.microsoft.com/DRM/2007/03/PlayReadyHeader\" version=\"");
    if (rc != BACCUS_DRM_OK) return rc;
    rc = append_str(xml, sizeof(xml), &xml_len, version);
    if (rc != BACCUS_DRM_OK) return rc;
    rc = append_str(xml, sizeof(xml), &xml_len, "\"><DATA><PROTECTINFO><KIDS>");
    if (rc != BACCUS_DRM_OK) return rc;
    for (i = 0; i < kid_count; i++) {
        unsigned char raw[16];
        char b64[32];
        size_t b64_len = 0;
        baccus_pr_uuid_to_kid(kids[i], raw);
        rc = baccus_protocol_base64_encode(raw, 16, b64, sizeof(b64), &b64_len);
        if (rc != BACCUS_DRM_OK) return rc;
        rc = append_str(xml, sizeof(xml), &xml_len, "<KID ALGID=\"");
        if (rc != BACCUS_DRM_OK) return rc;
        rc = append_str(xml, sizeof(xml), &xml_len, algid);
        if (rc != BACCUS_DRM_OK) return rc;
        rc = append_str(xml, sizeof(xml), &xml_len, "\" VALUE=\"");
        if (rc != BACCUS_DRM_OK) return rc;
        rc = append_str(xml, sizeof(xml), &xml_len, b64);
        if (rc != BACCUS_DRM_OK) return rc;
        rc = append_str(xml, sizeof(xml), &xml_len, "\"></KID>");
        if (rc != BACCUS_DRM_OK) return rc;
    }
    rc = append_str(xml, sizeof(xml), &xml_len, "</KIDS></PROTECTINFO>");
    if (rc != BACCUS_DRM_OK) return rc;
    if (la_url) {
        rc = append_str(xml, sizeof(xml), &xml_len, "<LA_URL>");
        if (rc != BACCUS_DRM_OK) return rc;
        rc = append_str(xml, sizeof(xml), &xml_len, la_url);
        if (rc != BACCUS_DRM_OK) return rc;
        rc = append_str(xml, sizeof(xml), &xml_len, "</LA_URL>");
        if (rc != BACCUS_DRM_OK) return rc;
    }
    rc = append_str(xml, sizeof(xml), &xml_len, "</DATA></WRMHEADER>");
    if (rc != BACCUS_DRM_OK) return rc;
    total = 6 + 4 + xml_len * 2;
    if (total > out_cap || xml_len * 2 > 0xffff) return BACCUS_DRM_ERR_BUFFER;
    out[0] = (unsigned char)total;
    out[1] = (unsigned char)(total >> 8);
    out[2] = (unsigned char)(total >> 16);
    out[3] = (unsigned char)(total >> 24);
    out[4] = 1;
    out[5] = 0;
    out[6] = 1;
    out[7] = 0;
    out[8] = (unsigned char)(xml_len * 2);
    out[9] = (unsigned char)((xml_len * 2) >> 8);
    for (i = 0; i < xml_len; i++) {
        out[10 + i * 2] = (unsigned char)xml[i];
        out[11 + i * 2] = 0;
    }
    *out_len = total;
    return BACCUS_DRM_OK;
}

int baccus_pr_challenge_parse(const char *xml, size_t xml_len, BaccusPrChallenge *out) {
    const char *text;
    size_t text_len;
    int found;
    if (!xml || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    found = xml_tag_text(xml, xml_len, "KID", &text, &text_len);
    if (found > 0 && text_len > 0) {
        unsigned char raw[16];
        size_t raw_len = 0;
        if (baccus_protocol_base64_decode(text, text_len, raw, sizeof(raw), &raw_len) ==
                BACCUS_DRM_OK && raw_len == 16) {
            baccus_pr_kid_to_uuid(raw, out->kid);
            out->has_kid = 1;
        }
    }
    xml_copy_tag(out->la_url, sizeof(out->la_url), xml, xml_len, "LA_URL");
    xml_copy_tag(out->client_version, sizeof(out->client_version), xml, xml_len, "CLIENTVERSION");
    xml_copy_tag(out->license_nonce, sizeof(out->license_nonce), xml, xml_len, "LicenseNonce");
    found = xml_tag_text(xml, xml_len, "ClientTime", &text, &text_len);
    if (found > 0) {
        int ok;
        unsigned long long v = parse_uint_text(text, text_len, &ok);
        if (ok) {
            out->has_client_time = 1;
            out->client_time = v;
        }
    }
    out->has_content_header = xml_find(xml, xml_len, "ContentHeader") != NULL ||
                              xml_find(xml, xml_len, "<WRMHEADER") != NULL;
    if (!out->has_kid && !out->has_content_header) return BACCUS_DRM_ERR_FORMAT;
    return BACCUS_DRM_OK;
}

int baccus_pr_acquire_license_build(const char *challenge_xml, size_t challenge_len,
                                    char *out, size_t out_cap, size_t *out_len) {
    size_t len = 0;
    int rc;
    if (!challenge_xml || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    out[0] = '\0';
    rc = append_str(out, out_cap, &len,
                    "<soap:Envelope xmlns:soap=\"http://schemas.xmlsoap.org/soap/envelope/\">"
                    "<soap:Body>"
                    "<AcquireLicense xmlns=\"http://schemas.microsoft.com/DRM/2007/03/protocols\">"
                    "<challenge>");
    if (rc != BACCUS_DRM_OK) return rc;
    if (len + challenge_len >= out_cap) return BACCUS_DRM_ERR_BUFFER;
    memcpy(out + len, challenge_xml, challenge_len);
    len += challenge_len;
    out[len] = '\0';
    rc = append_str(out, out_cap, &len,
                    "</challenge></AcquireLicense></soap:Body></soap:Envelope>");
    if (rc != BACCUS_DRM_OK) return rc;
    *out_len = len;
    return BACCUS_DRM_OK;
}

int baccus_pr_license_response_parse(const char *xml, size_t xml_len,
                                     BaccusPrLicenseResponse *out) {
    const char *p;
    if (!xml || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    p = xml;
    for (;;) {
        const char *tag = xml_find(p, xml_len - (size_t)(p - xml), "<License>");
        const char *text;
        const char *close;
        if (!tag) break;
        text = tag + 9;
        close = xml_find(text, xml_len - (size_t)(text - xml), "</License>");
        if (!close) return BACCUS_DRM_ERR_FORMAT;
        if (out->license_count == 0) {
            unsigned char decoded[8192];
            size_t decoded_len = 0;
            out->first_license_offset = (size_t)(text - xml);
            out->first_license_len = (size_t)(close - text);
            if (baccus_protocol_base64_decode(text, out->first_license_len, decoded,
                                              sizeof(decoded), &decoded_len) == BACCUS_DRM_OK) {
                out->first_license_decoded_len = decoded_len;
            }
        }
        out->license_count++;
        p = close + 10;
    }
    if (out->license_count > 0) return BACCUS_DRM_OK;
    {
        const char *fault = xml_find(xml, xml_len, "faultstring>");
        const char *hex;
        if (!fault) return BACCUS_DRM_ERR_FORMAT;
        out->is_fault = 1;
        fault += 12;
        {
            const char *end = xml_find(fault, xml_len - (size_t)(fault - xml), "<");
            if (end) copy_str(out->fault_string, sizeof(out->fault_string), fault,
                              (size_t)(end - fault));
        }
        hex = xml_find(xml, xml_len, "0x");
        if (hex && (size_t)(hex - xml) + 10 <= xml_len) {
            unsigned int v = 0;
            int i;
            int ok = 1;
            for (i = 0; i < 8; i++) {
                char c = hex[2 + i];
                unsigned int digit;
                if (c >= '0' && c <= '9') digit = (unsigned int)(c - '0');
                else if (c >= 'a' && c <= 'f') digit = (unsigned int)(c - 'a' + 10);
                else if (c >= 'A' && c <= 'F') digit = (unsigned int)(c - 'A' + 10);
                else {
                    ok = 0;
                    break;
                }
                v = (v << 4) | digit;
            }
            if (ok) {
                out->has_error_code = 1;
                out->error_code = v;
            }
        }
    }
    return BACCUS_DRM_OK;
}

static int fp_box_walk(const unsigned char *data, size_t data_len, BaccusFpSinf *out, int depth) {
    size_t pos = 0;
    if (depth > 4) return BACCUS_DRM_ERR_FORMAT;
    while (pos + 8 <= data_len) {
        unsigned int size = get_be32(data + pos);
        const unsigned char *type = data + pos + 4;
        size_t header = 8;
        if (size == 1) {
            if (pos + 16 > data_len) return BACCUS_DRM_ERR_FORMAT;
            if (get_be32(data + pos + 8) != 0) return BACCUS_DRM_ERR_FORMAT;
            size = get_be32(data + pos + 12);
            header = 16;
        } else if (size == 0) {
            size = (unsigned int)(data_len - pos);
        }
        if (size < header || pos + size > data_len) return BACCUS_DRM_ERR_FORMAT;
        if (memcmp(type, "sinf", 4) == 0 || memcmp(type, "schi", 4) == 0) {
            int rc = fp_box_walk(data + pos + header, size - header, out, depth + 1);
            if (rc != BACCUS_DRM_OK) return rc;
        } else if (memcmp(type, "frma", 4) == 0) {
            if (size < header + 4) return BACCUS_DRM_ERR_FORMAT;
            memcpy(out->original_format, data + pos + header, 4);
            out->original_format[4] = '\0';
        } else if (memcmp(type, "schm", 4) == 0) {
            if (size < header + 8) return BACCUS_DRM_ERR_FORMAT;
            memcpy(out->scheme_type, data + pos + header + 4, 4);
            out->scheme_type[4] = '\0';
            out->has_scheme = 1;
            out->scheme = scheme_from_fourcc(get_be32(data + pos + header + 4));
            if (size >= header + 12) {
                out->scheme_version = get_be32(data + pos + header + 8);
            }
        } else if (memcmp(type, "tenc", 4) == 0) {
            const unsigned char *body = data + pos + header;
            size_t body_len = size - header;
            if (body_len < 24) return BACCUS_DRM_ERR_FORMAT;
            out->has_tenc = 1;
            out->tenc_version = body[0];
            if (out->tenc_version > 0) {
                out->crypt_byte_block = (unsigned int)(body[5] >> 4);
                out->skip_byte_block = (unsigned int)(body[5] & 0x0f);
            }
            out->default_is_protected = body[6];
            out->per_sample_iv_size = body[7];
            memcpy(out->default_kid, body + 8, 16);
            if (body_len >= 25) {
                size_t iv_len = body[24];
                if (iv_len > 16 || 25 + iv_len > body_len) return BACCUS_DRM_ERR_FORMAT;
                memcpy(out->constant_iv, body + 25, iv_len);
                out->constant_iv_len = iv_len;
            }
        }
        pos += size;
    }
    if (pos != data_len) return BACCUS_DRM_ERR_FORMAT;
    return BACCUS_DRM_OK;
}

int baccus_fp_sinf_parse(const unsigned char *data, size_t data_len, BaccusFpSinf *out) {
    int rc;
    if (!data || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    rc = fp_box_walk(data, data_len, out, 0);
    if (rc != BACCUS_DRM_OK) return rc;
    if (!out->has_scheme && !out->has_tenc) return BACCUS_DRM_ERR_FORMAT;
    return BACCUS_DRM_OK;
}

int baccus_fp_skd_uri_parse(const char *uri, size_t uri_len, BaccusFpKeyRef *out) {
    if (!uri || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    if (uri_len <= 6 || memcmp(uri, "skd://", 6) != 0) return BACCUS_DRM_ERR_FORMAT;
    if (copy_str(out->content_id, sizeof(out->content_id), uri + 6, uri_len - 6) !=
        BACCUS_DRM_OK) {
        return BACCUS_DRM_ERR_BUFFER;
    }
    return BACCUS_DRM_OK;
}

static int hls_attr(const char *line, size_t line_len, const char *name,
                    char *dst, size_t cap) {
    char needle[64];
    size_t name_len = strlen(name);
    const char *p;
    const char *start;
    size_t len = 0;
    if (name_len + 2 >= sizeof(needle)) return 0;
    memcpy(needle, name, name_len);
    needle[name_len] = '=';
    needle[name_len + 1] = '\0';
    p = xml_find(line, line_len, needle);
    if (!p) return 0;
    start = p + name_len + 1;
    if (start < line + line_len && *start == '"') {
        const char *end;
        start++;
        end = xml_find(start, line_len - (size_t)(start - line), "\"");
        if (!end) return -1;
        len = (size_t)(end - start);
    } else {
        while ((size_t)(start + len - line) < line_len && start[len] != ',' &&
               start[len] != '\n' && start[len] != '\r') {
            len++;
        }
    }
    if (copy_str(dst, cap, start, len) != BACCUS_DRM_OK) return -1;
    return 1;
}

int baccus_fp_hls_key_line_parse(const char *line, size_t line_len, BaccusFpKeyRef *out) {
    char uri[BACCUS_PROTOCOL_URL_LEN];
    char iv_text[40];
    if (!line || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    uri[0] = '\0';
    iv_text[0] = '\0';
    if (!xml_find(line, line_len, "#EXT-X-KEY") && !xml_find(line, line_len, "#EXT-X-SESSION-KEY")) {
        return BACCUS_DRM_ERR_FORMAT;
    }
    hls_attr(line, line_len, "METHOD", out->method, sizeof(out->method));
    hls_attr(line, line_len, "KEYFORMAT", out->key_format, sizeof(out->key_format));
    hls_attr(line, line_len, "KEYFORMATVERSIONS", out->key_format_versions,
             sizeof(out->key_format_versions));
    if (hls_attr(line, line_len, "URI", uri, sizeof(uri)) > 0) {
        BaccusFpKeyRef ref;
        if (baccus_fp_skd_uri_parse(uri, strlen(uri), &ref) == BACCUS_DRM_OK) {
            memcpy(out->content_id, ref.content_id, sizeof(out->content_id));
        } else {
            copy_str(out->content_id, sizeof(out->content_id), uri, strlen(uri));
        }
    }
    if (hls_attr(line, line_len, "IV", iv_text, sizeof(iv_text)) > 0) {
        const char *hex = iv_text;
        size_t hex_len = strlen(iv_text);
        size_t i;
        if (hex_len > 2 && hex[0] == '0' && (hex[1] == 'x' || hex[1] == 'X')) {
            hex += 2;
            hex_len -= 2;
        }
        if (hex_len == 32) {
            int ok = 1;
            for (i = 0; i < 16; i++) {
                unsigned int v = 0;
                int j;
                for (j = 0; j < 2; j++) {
                    char c = hex[i * 2 + j];
                    v <<= 4;
                    if (c >= '0' && c <= '9') v |= (unsigned int)(c - '0');
                    else if (c >= 'a' && c <= 'f') v |= (unsigned int)(c - 'a' + 10);
                    else if (c >= 'A' && c <= 'F') v |= (unsigned int)(c - 'A' + 10);
                    else ok = 0;
                }
                out->iv[i] = (unsigned char)v;
            }
            out->has_iv = ok;
        }
    }
    return BACCUS_DRM_OK;
}

static int fp_spc_build(const unsigned char *spc, size_t spc_len, int json,
                        char *out, size_t out_cap, size_t *out_len) {
    char b64[16384];
    size_t b64_len = 0;
    size_t len = 0;
    int rc;
    if (!spc || spc_len == 0 || !out || !out_len) return BACCUS_DRM_ERR_ARG;
    rc = baccus_protocol_base64_encode(spc, spc_len, b64, sizeof(b64), &b64_len);
    if (rc != BACCUS_DRM_OK) return rc;
    out[0] = '\0';
    rc = append_str(out, out_cap, &len, json ? "{\"spc\":\"" : "spc=");
    if (rc != BACCUS_DRM_OK) return rc;
    if (json) {
        rc = append_str(out, out_cap, &len, b64);
        if (rc != BACCUS_DRM_OK) return rc;
    } else {
        size_t i;
        for (i = 0; i < b64_len; i++) {
            char c = b64[i];
            if (c == '+' || c == '/' || c == '=') {
                char esc[4];
                static const char hexd[] = "0123456789ABCDEF";
                esc[0] = '%';
                esc[1] = hexd[(unsigned char)c >> 4];
                esc[2] = hexd[c & 15];
                esc[3] = '\0';
                rc = append_str(out, out_cap, &len, esc);
            } else {
                char one[2];
                one[0] = c;
                one[1] = '\0';
                rc = append_str(out, out_cap, &len, one);
            }
            if (rc != BACCUS_DRM_OK) return rc;
        }
    }
    if (json) {
        rc = append_str(out, out_cap, &len, "\"}");
        if (rc != BACCUS_DRM_OK) return rc;
    }
    *out_len = len;
    return BACCUS_DRM_OK;
}

int baccus_fp_spc_request_build_form(const unsigned char *spc, size_t spc_len,
                                     char *out, size_t out_cap, size_t *out_len) {
    return fp_spc_build(spc, spc_len, 0, out, out_cap, out_len);
}

int baccus_fp_spc_request_build_json(const unsigned char *spc, size_t spc_len,
                                     char *out, size_t out_cap, size_t *out_len) {
    return fp_spc_build(spc, spc_len, 1, out, out_cap, out_len);
}

int baccus_fp_ckc_response_parse_json(const char *json, size_t json_len,
                                      unsigned char *ckc, size_t ckc_cap, size_t *ckc_len) {
    const char *p;
    const char *start;
    const char *end;
    if (!json || !ckc || !ckc_len) return BACCUS_DRM_ERR_ARG;
    p = xml_find(json, json_len, "\"ckc\"");
    if (!p) return BACCUS_DRM_ERR_FORMAT;
    start = xml_find(p + 5, json_len - (size_t)(p + 5 - json), "\"");
    if (!start) return BACCUS_DRM_ERR_FORMAT;
    start++;
    end = xml_find(start, json_len - (size_t)(start - json), "\"");
    if (!end || end == start) return BACCUS_DRM_ERR_FORMAT;
    return baccus_protocol_base64_decode(start, (size_t)(end - start), ckc, ckc_cap, ckc_len);
}

int baccus_fp_certificate_check(const unsigned char *der, size_t der_len, size_t *cert_len) {
    size_t pos;
    size_t len;
    unsigned int first;
    if (!der || der_len < 4) return BACCUS_DRM_ERR_FORMAT;
    if (der[0] != 0x30) return BACCUS_DRM_ERR_FORMAT;
    first = der[1];
    if (first < 0x80) {
        len = first;
        pos = 2;
    } else {
        unsigned int count = first & 0x7f;
        unsigned int i;
        if (count == 0 || count > 4 || der_len < 2 + count) return BACCUS_DRM_ERR_FORMAT;
        len = 0;
        for (i = 0; i < count; i++) len = (len << 8) | der[2 + i];
        pos = 2 + count;
    }
    if (pos + len > der_len) return BACCUS_DRM_ERR_FORMAT;
    if (cert_len) *cert_len = pos + len;
    return BACCUS_DRM_OK;
}

int baccus_protocol_pssh_box_parse(const unsigned char *box, size_t box_len,
                                   BaccusProtocolInitData *out) {
    BaccusDrmPssh pssh;
    const unsigned char *data;
    int rc;
    if (!box || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    rc = baccus_drm_pssh_parse(box, box_len, &pssh);
    if (rc != BACCUS_DRM_OK) return rc;
    out->key_system = baccus_drm_key_system_find_by_system_id(pssh.system_id);
    out->data_offset = pssh.data_offset;
    out->data_len = pssh.data_len;
    data = box + pssh.data_offset;
    if (!out->key_system) {
        out->kind = BACCUS_PROTOCOL_KIND_UNKNOWN;
        return BACCUS_DRM_OK;
    }
    if (strcmp(out->key_system->key_system, "com.widevine.alpha") == 0) {
        out->kind = BACCUS_PROTOCOL_KIND_WIDEVINE;
        return baccus_wv_pssh_data_parse(data, pssh.data_len, &out->widevine);
    }
    if (strcmp(out->key_system->key_system, "com.microsoft.playready") == 0) {
        out->kind = BACCUS_PROTOCOL_KIND_PLAYREADY;
        return baccus_pr_object_parse(data, pssh.data_len, &out->playready);
    }
    if (strcmp(out->key_system->key_system, "com.apple.fps") == 0) {
        out->kind = BACCUS_PROTOCOL_KIND_FAIRPLAY;
        if (pssh.data_len >= 8 && memcmp(data + 4, "sinf", 4) == 0) {
            return baccus_fp_sinf_parse(data, pssh.data_len, &out->fairplay);
        }
        return BACCUS_DRM_OK;
    }
    if (strcmp(out->key_system->key_system, "org.w3.clearkey") == 0) {
        out->kind = BACCUS_PROTOCOL_KIND_CLEARKEY;
        return BACCUS_DRM_OK;
    }
    out->kind = BACCUS_PROTOCOL_KIND_OTHER;
    return BACCUS_DRM_OK;
}

static const BaccusProtocolRobustness robustness_table[] = {
    {"com.widevine.alpha", "", BACCUS_DRM_ROBUSTNESS_SW, 0, "L3", 0},
    {"com.widevine.alpha", "SW_SECURE_CRYPTO", BACCUS_DRM_ROBUSTNESS_SW, 1, "L3", 0},
    {"com.widevine.alpha", "SW_SECURE_DECODE", BACCUS_DRM_ROBUSTNESS_SW, 2, "L3", 0},
    {"com.widevine.alpha", "HW_SECURE_CRYPTO", BACCUS_DRM_ROBUSTNESS_HW_CRYPTO, 3, "L2", 1},
    {"com.widevine.alpha", "HW_SECURE_DECODE", BACCUS_DRM_ROBUSTNESS_HW_DECODE, 4, "L1", 1},
    {"com.widevine.alpha", "HW_SECURE_ALL", BACCUS_DRM_ROBUSTNESS_HW_ALL, 5, "L1", 1},
    {"com.microsoft.playready", "", BACCUS_DRM_ROBUSTNESS_SW, 0, "SL2000", 0},
    {"com.microsoft.playready", "150", BACCUS_DRM_ROBUSTNESS_SW, 1, "SL150", 0},
    {"com.microsoft.playready", "2000", BACCUS_DRM_ROBUSTNESS_SW, 2, "SL2000", 0},
    {"com.microsoft.playready", "3000", BACCUS_DRM_ROBUSTNESS_HW_ALL, 5, "SL3000", 1},
    {"com.apple.fps", "", BACCUS_DRM_ROBUSTNESS_HW_ALL, 5, "FairPlay", 1},
    {"org.w3.clearkey", "", BACCUS_DRM_ROBUSTNESS_SW, 0, "ClearKey", 0},
    {"com.huawei.wiseplay", "", BACCUS_DRM_ROBUSTNESS_SW, 0, "ChinaDRM", 0},
    {"app.kyrokageame.baccus.drm", "", BACCUS_DRM_ROBUSTNESS_SW, 0, "Baccus DRM", 0}
};

int baccus_protocol_robustness_count(void) {
    return (int)(sizeof(robustness_table) / sizeof(robustness_table[0]));
}

const BaccusProtocolRobustness *baccus_protocol_robustness_at(int index) {
    if (index < 0 || index >= baccus_protocol_robustness_count()) return NULL;
    return &robustness_table[index];
}

static const char *canonical_key_system(const char *key_system, const char **implied_robustness) {
    const BaccusDrmKeySystem *ks;
    if (implied_robustness) *implied_robustness = NULL;
    if (!key_system) return NULL;
    if (strcmp(key_system, "com.microsoft.playready.recommendation.3000") == 0) {
        if (implied_robustness) *implied_robustness = "3000";
        return "com.microsoft.playready";
    }
    if (strcmp(key_system, "com.microsoft.playready.hardware") == 0) {
        if (implied_robustness) *implied_robustness = "3000";
        return "com.microsoft.playready";
    }
    ks = baccus_drm_key_system_find(key_system);
    return ks ? ks->key_system : NULL;
}

const BaccusProtocolRobustness *baccus_protocol_robustness_find(const char *key_system,
                                                               const char *robustness) {
    const char *canonical = canonical_key_system(key_system, NULL);
    int i;
    if (!canonical) return NULL;
    if (!robustness) robustness = "";
    for (i = 0; i < baccus_protocol_robustness_count(); i++) {
        if (strcmp(robustness_table[i].key_system, canonical) == 0 &&
            strcmp(robustness_table[i].robustness, robustness) == 0) {
            return &robustness_table[i];
        }
    }
    return NULL;
}

static int init_data_type_allowed(const char *canonical, const char *type) {
    if (!type || !type[0]) return 1;
    if (strcmp(canonical, "com.apple.fps") == 0) {
        return strcmp(type, "sinf") == 0 || strcmp(type, "skd") == 0 ||
               strcmp(type, "cenc") == 0;
    }
    return strcmp(type, "cenc") == 0 || strcmp(type, "keyids") == 0 ||
           strcmp(type, "webm") == 0;
}

int baccus_protocol_negotiate(const BaccusProtocolPlatform *platform,
                              const BaccusProtocolRequest *request,
                              BaccusProtocolNegotiation *out) {
    const char *implied = NULL;
    const char *canonical;
    const BaccusDrmKeySystem *ks;
    const BaccusProtocolRobustness *video;
    const BaccusProtocolRobustness *audio;
    const BaccusProtocolRobustness *granted;
    if (!platform || !request || !out) return BACCUS_DRM_ERR_ARG;
    memset(out, 0, sizeof(*out));
    canonical = canonical_key_system(request->key_system, &implied);
    if (!canonical) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_UNKNOWN_KEY_SYSTEM;
        return BACCUS_DRM_OK;
    }
    ks = baccus_drm_key_system_find(canonical);
    if ((ks->caps & BACCUS_DRM_CAP_BRIDGE_ONLY) && !platform->bridge_present) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_NO_BRIDGE;
        return BACCUS_DRM_OK;
    }
    if (!init_data_type_allowed(canonical, request->init_data_type)) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_INIT_DATA_TYPE;
        return BACCUS_DRM_OK;
    }
    if (request->scheme && !(ks->schemes & request->scheme)) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_SCHEME;
        return BACCUS_DRM_OK;
    }
    if (request->session_type && !(ks->session_types & request->session_type)) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_SESSION_TYPE;
        return BACCUS_DRM_OK;
    }
    if (request->distinctive_identifier_required &&
        (!(ks->caps & BACCUS_DRM_CAP_DISTINCTIVE_ID) || !platform->distinctive_identifier)) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_DISTINCTIVE_ID;
        return BACCUS_DRM_OK;
    }
    if (request->persistent_state_required &&
        (!(ks->caps & BACCUS_DRM_CAP_PERSISTENT) || !platform->persistent_state)) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_PERSISTENT_STATE;
        return BACCUS_DRM_OK;
    }
    video = baccus_protocol_robustness_find(canonical,
                                            implied ? implied : request->video_robustness);
    audio = baccus_protocol_robustness_find(canonical, request->audio_robustness);
    if (!video || !audio) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_ROBUSTNESS;
        return BACCUS_DRM_OK;
    }
    granted = video->rank >= audio->rank ? video : audio;
    if (granted->level > platform->max_level || granted->level > ks->max_robustness) {
        out->reject_reason = BACCUS_PROTOCOL_REJECT_ROBUSTNESS;
        return BACCUS_DRM_OK;
    }
    out->accepted = 1;
    out->reject_reason = BACCUS_PROTOCOL_REJECT_NONE;
    out->granted_level = granted->level;
    out->granted_rank = granted->rank;
    out->granted_robustness = granted->robustness;
    out->granted_tier = granted->tier;
    return BACCUS_DRM_OK;
}
