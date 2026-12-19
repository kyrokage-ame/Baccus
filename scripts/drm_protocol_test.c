#include <stdio.h>
#include <string.h>
#include "../core/drm/baccus_protocol.h"

static int checks;
static int failures;

static void check(int condition, const char *name) {
    checks++;
    if (!condition) {
        failures++;
        printf("FAIL %s\n", name);
    }
}

static size_t hex_decode(const char *hex, unsigned char *out) {
    size_t n = strlen(hex) / 2;
    size_t i;
    for (i = 0; i < n; i++) {
        unsigned int v;
        sscanf(hex + i * 2, "%2x", &v);
        out[i] = (unsigned char)v;
    }
    return n;
}

static int bytes_equal_hex(const unsigned char *data, const char *hex) {
    unsigned char expected[64];
    size_t n = hex_decode(hex, expected);
    return memcmp(data, expected, n) == 0;
}

typedef struct {
    unsigned char buf[4096];
    size_t len;
} Pb;

static void pb_varint(Pb *p, unsigned long long v) {
    do {
        unsigned char b = (unsigned char)(v & 0x7f);
        v >>= 7;
        if (v) b |= 0x80;
        p->buf[p->len++] = b;
    } while (v);
}

static void pb_uint(Pb *p, unsigned int field, unsigned long long v) {
    pb_varint(p, ((unsigned long long)field << 3) | 0);
    pb_varint(p, v);
}

static void pb_bytes(Pb *p, unsigned int field, const unsigned char *data, size_t len) {
    pb_varint(p, ((unsigned long long)field << 3) | 2);
    pb_varint(p, len);
    memcpy(p->buf + p->len, data, len);
    p->len += len;
}

static void test_widevine_pssh(void) {
    unsigned char box[128];
    size_t box_len = hex_decode(
        "000000537073736800000000edef8ba979d64acea3c827dcd51d21ed00000033"
        "080112104004dc1e5a4e0087f555d75ae1c957201a0773706f74696679"
        "22144004dc1e5a4e0087f555d75ae1c957203b76d1e6", box);
    BaccusProtocolInitData init;
    int rc = baccus_protocol_pssh_box_parse(box, box_len, &init);
    check(rc == BACCUS_DRM_OK, "wv pssh box parse");
    check(init.kind == BACCUS_PROTOCOL_KIND_WIDEVINE, "wv pssh kind");
    check(init.key_system && strcmp(init.key_system->key_system, "com.widevine.alpha") == 0,
          "wv pssh registry");
    check(init.widevine.has_algorithm && init.widevine.algorithm == 1, "wv pssh algorithm");
    check(init.widevine.kid_count == 1, "wv pssh kid count");
    check(bytes_equal_hex(init.widevine.kids[0], "4004dc1e5a4e0087f555d75ae1c95720"),
          "wv pssh kid");
    check(strcmp(init.widevine.provider, "spotify") == 0, "wv pssh provider");
    check(init.widevine.has_content_id && init.widevine.content_id_len == 20,
          "wv pssh content id");
    check(bytes_equal_hex(init.widevine.content_id, "4004dc1e5a4e0087f555d75ae1c957203b76d1e6"),
          "wv pssh content id bytes");
}

static void test_widevine_pssh_build(void) {
    BaccusWvPsshData in;
    BaccusWvPsshData out;
    unsigned char buf[512];
    size_t len = 0;
    memset(&in, 0, sizeof(in));
    in.has_algorithm = 1;
    in.algorithm = BACCUS_WV_ALGORITHM_AESCTR;
    hex_decode("00112233445566778899aabbccddeeff", in.kids[0]);
    in.kid_lens[0] = 16;
    hex_decode("ffeeddccbbaa99887766554433221100", in.kids[1]);
    in.kid_lens[1] = 16;
    in.kid_count = 2;
    strcpy(in.provider, "test-provider");
    memcpy(in.content_id, "asset-42", 8);
    in.content_id_len = 8;
    in.has_content_id = 1;
    strcpy(in.policy, "default");
    in.has_crypto_period_index = 1;
    in.crypto_period_index = 7;
    in.has_protection_scheme = 1;
    in.protection_scheme = 0x63626373U;
    in.has_crypto_period_seconds = 1;
    in.crypto_period_seconds = 300;
    check(baccus_wv_pssh_data_build(&in, buf, sizeof(buf), &len) == BACCUS_DRM_OK,
          "wv pssh build");
    check(baccus_wv_pssh_data_parse(buf, len, &out) == BACCUS_DRM_OK, "wv pssh reparse");
    check(out.kid_count == 2, "wv pssh roundtrip kids");
    check(memcmp(out.kids[1], in.kids[1], 16) == 0, "wv pssh roundtrip kid bytes");
    check(strcmp(out.provider, "test-provider") == 0, "wv pssh roundtrip provider");
    check(out.has_crypto_period_index && out.crypto_period_index == 7,
          "wv pssh roundtrip crypto period");
    check(out.has_protection_scheme && out.scheme == BACCUS_DRM_SCHEME_CBCS,
          "wv pssh roundtrip cbcs");
    check(out.has_crypto_period_seconds && out.crypto_period_seconds == 300,
          "wv pssh roundtrip period seconds");
    check(baccus_wv_pssh_data_parse(buf, len - 1, &out) != BACCUS_DRM_OK,
          "wv pssh truncated rejected");
    {
        unsigned char bad[4] = {0x12, 0x10, 0x01, 0x02};
        check(baccus_wv_pssh_data_parse(bad, sizeof(bad), &out) != BACCUS_DRM_OK,
              "wv pssh short kid field rejected");
    }
    {
        unsigned char unknown[8] = {0x58, 0x2a, 0x08, 0x01, 0x00, 0x00, 0x00, 0x00};
        check(baccus_wv_pssh_data_parse(unknown, 4, &out) == BACCUS_DRM_OK &&
              out.unknown_field_count == 1, "wv pssh unknown field skipped");
    }
}

static void test_widevine_license_request(void) {
    BaccusWvPsshData header;
    unsigned char pssh_data[256];
    size_t pssh_len = 0;
    unsigned char request_id[16];
    unsigned char client_id[32];
    unsigned char signature[256];
    unsigned char msg[4096];
    size_t msg_len = 0;
    BaccusWvSignedMessage envelope;
    BaccusWvLicenseRequest parsed;
    BaccusWvLicenseRequestParams params;
    size_t i;
    memset(&header, 0, sizeof(header));
    header.has_algorithm = 1;
    header.algorithm = 1;
    hex_decode("4004dc1e5a4e0087f555d75ae1c95720", header.kids[0]);
    header.kid_lens[0] = 16;
    header.kid_count = 1;
    check(baccus_wv_pssh_data_build(&header, pssh_data, sizeof(pssh_data), &pssh_len) ==
          BACCUS_DRM_OK, "wv request pssh build");
    hex_decode("49c5220e00112233445566778899aabb", request_id);
    for (i = 0; i < sizeof(client_id); i++) client_id[i] = (unsigned char)i;
    for (i = 0; i < sizeof(signature); i++) signature[i] = (unsigned char)(255 - i);
    memset(&params, 0, sizeof(params));
    params.pssh_data = pssh_data;
    params.pssh_data_len = pssh_len;
    params.has_license_type = 1;
    params.license_type = 1;
    params.request_id = request_id;
    params.request_id_len = 16;
    params.type = BACCUS_WV_REQUEST_NEW;
    params.has_request_time = 1;
    params.request_time = 1585928174ULL;
    params.has_protocol_version = 1;
    params.protocol_version = 21;
    params.client_id = client_id;
    params.client_id_len = sizeof(client_id);
    check(baccus_wv_license_request_build_signed(&params, signature, sizeof(signature),
                                                 msg, sizeof(msg), &msg_len) == BACCUS_DRM_OK,
          "wv signed request build");
    check(baccus_wv_signed_message_parse(msg, msg_len, &envelope) == BACCUS_DRM_OK,
          "wv signed request envelope parse");
    check(envelope.type == BACCUS_WV_MSG_LICENSE_REQUEST, "wv signed request type");
    check(envelope.has_signature && envelope.signature_len == 256, "wv signed request signature");
    check(!envelope.has_session_key, "wv signed request no session key");
    check(baccus_wv_license_request_parse(msg + envelope.msg_offset, envelope.msg_len,
                                          &parsed) == BACCUS_DRM_OK,
          "wv license request parse");
    check(parsed.has_client_id && parsed.client_id_len == 32, "wv request client id");
    check(!parsed.has_encrypted_client_id, "wv request no encrypted client id");
    check(parsed.pssh_data_count == 1 && parsed.has_pssh, "wv request pssh present");
    check(parsed.pssh.kid_count == 1 &&
          bytes_equal_hex(parsed.pssh.kids[0], "4004dc1e5a4e0087f555d75ae1c95720"),
          "wv request pssh kid");
    check(parsed.has_license_type && parsed.license_type == 1, "wv request license type");
    check(parsed.request_id_len == 16 && memcmp(parsed.request_id, request_id, 16) == 0,
          "wv request id");
    check(parsed.has_type && parsed.type == BACCUS_WV_REQUEST_NEW, "wv request type field");
    check(parsed.has_request_time && parsed.request_time == 1585928174ULL, "wv request time");
    check(parsed.has_protocol_version && parsed.protocol_version == 21,
          "wv request protocol version");
    params.encrypted_client_id = client_id;
    params.encrypted_client_id_len = sizeof(client_id);
    check(baccus_wv_license_request_build(&params, msg, sizeof(msg), &msg_len) != BACCUS_DRM_OK,
          "wv request both client ids rejected");
    check(baccus_wv_signed_message_parse(msg, 3, &envelope) != BACCUS_DRM_OK,
          "wv envelope truncated rejected");
}

static void test_widevine_license(void) {
    Pb id = {{0}, 0};
    Pb policy = {{0}, 0};
    Pb key1 = {{0}, 0};
    Pb key2 = {{0}, 0};
    Pb protection = {{0}, 0};
    Pb license = {{0}, 0};
    unsigned char request_id[16];
    unsigned char session_id[8];
    unsigned char kid[16];
    unsigned char iv[16];
    unsigned char encrypted_key[32];
    unsigned char session_key[256];
    unsigned char signature[32];
    unsigned char msg[4096];
    size_t msg_len = 0;
    BaccusWvSignedMessage envelope;
    BaccusWvLicense parsed;
    size_t i;
    hex_decode("49c5220e00112233445566778899aabb", request_id);
    hex_decode("1954001122334455", session_id);
    hex_decode("9aa8f84300112233445566778899aabb", kid);
    for (i = 0; i < 16; i++) iv[i] = (unsigned char)(0xb0 + i);
    for (i = 0; i < 32; i++) encrypted_key[i] = (unsigned char)(0x80 + i);
    for (i = 0; i < 256; i++) session_key[i] = (unsigned char)i;
    for (i = 0; i < 32; i++) signature[i] = (unsigned char)(0x40 + i);
    pb_bytes(&id, 1, request_id, 16);
    pb_bytes(&id, 2, session_id, 8);
    pb_uint(&id, 4, 1);
    pb_uint(&id, 5, 0);
    pb_uint(&policy, 1, 1);
    pb_uint(&policy, 2, 0);
    pb_uint(&policy, 3, 1);
    pb_uint(&policy, 4, 86400);
    pb_uint(&policy, 5, 7200);
    pb_uint(&policy, 6, 300);
    pb_uint(&protection, 1, 2);
    pb_bytes(&key1, 1, kid, 16);
    pb_bytes(&key1, 2, iv, 16);
    pb_bytes(&key1, 3, encrypted_key, 32);
    pb_uint(&key1, 4, BACCUS_WV_KEY_CONTENT);
    pb_uint(&key1, 5, 5);
    pb_bytes(&key1, 6, protection.buf, protection.len);
    pb_bytes(&key2, 1, kid, 16);
    pb_bytes(&key2, 2, iv, 16);
    pb_bytes(&key2, 3, encrypted_key, 32);
    pb_uint(&key2, 4, BACCUS_WV_KEY_SIGNING);
    pb_bytes(&license, 1, id.buf, id.len);
    pb_bytes(&license, 2, policy.buf, policy.len);
    pb_bytes(&license, 3, key1.buf, key1.len);
    pb_bytes(&license, 3, key2.buf, key2.len);
    pb_uint(&license, 4, 1585928174ULL);
    check(baccus_wv_signed_message_build(BACCUS_WV_MSG_LICENSE, license.buf, license.len,
                                         signature, 32, session_key, 256,
                                         msg, sizeof(msg), &msg_len) == BACCUS_DRM_OK,
          "wv license envelope build");
    check(baccus_wv_signed_message_parse(msg, msg_len, &envelope) == BACCUS_DRM_OK,
          "wv license envelope parse");
    check(envelope.type == BACCUS_WV_MSG_LICENSE, "wv license envelope type");
    check(envelope.has_session_key && envelope.session_key_len == 256,
          "wv license session key present");
    check(envelope.has_signature && envelope.signature_len == 32, "wv license signature");
    check(baccus_wv_license_parse(msg + envelope.msg_offset, envelope.msg_len, &parsed) ==
          BACCUS_DRM_OK, "wv license parse");
    check(parsed.request_id_len == 16 && memcmp(parsed.request_id, request_id, 16) == 0,
          "wv license request id");
    check(parsed.session_id_len == 8, "wv license session id");
    check(parsed.has_can_play && parsed.can_play, "wv license can play");
    check(parsed.has_can_persist && !parsed.can_persist, "wv license cannot persist");
    check(parsed.has_license_duration && parsed.license_duration_seconds == 86400,
          "wv license duration");
    check(parsed.has_playback_duration && parsed.playback_duration_seconds == 7200,
          "wv license playback duration");
    check(parsed.key_count == 2, "wv license key count");
    check(parsed.keys[0].has_type && parsed.keys[0].type == BACCUS_WV_KEY_CONTENT,
          "wv license content key type");
    check(parsed.keys[1].type == BACCUS_WV_KEY_SIGNING, "wv license signing key type");
    check(memcmp(parsed.keys[0].id, kid, 16) == 0, "wv license key id");
    check(parsed.keys[0].key_len == 32, "wv license encrypted key opaque len");
    check(parsed.keys[0].has_level && parsed.keys[0].level == 5, "wv license key level");
    check(parsed.keys[0].has_required_hdcp && parsed.keys[0].required_hdcp == 2,
          "wv license required hdcp");
    check(parsed.has_license_start_time && parsed.license_start_time == 1585928174LL,
          "wv license start time");
}

static void test_playready_object(void) {
    const char *xml =
        "<WRMHEADER xmlns=\"http://schemas.microsoft.com/DRM/2007/03/PlayReadyHeader\" "
        "version=\"4.0.0.0\"><DATA><PROTECTINFO><KEYLEN>16</KEYLEN><ALGID>AESCTR</ALGID>"
        "</PROTECTINFO><KID>+rbqVgPoa0iAkLlEKCQUcA==</KID>"
        "<LA_URL>http://sldrm.licensekeyserver.com/core/rightsmanager.asmx</LA_URL>"
        "<DS_ID>VlR7IdsIJEuRd06Laqs2jw==</DS_ID>"
        "<CUSTOMATTRIBUTES xmlns=\"\"><CID>E363j+wos0O4KG5BXDt95A==</CID>"
        "<DRMTYPE>smooth</DRMTYPE></CUSTOMATTRIBUTES>"
        "<CHECKSUM>RV1yHHiLPak=</CHECKSUM></DATA></WRMHEADER>";
    unsigned char pro[4096];
    size_t xml_len = strlen(xml);
    size_t total = 6 + 4 + xml_len * 2;
    size_t i;
    BaccusPrHeader header;
    pro[0] = (unsigned char)total;
    pro[1] = (unsigned char)(total >> 8);
    pro[2] = (unsigned char)(total >> 16);
    pro[3] = (unsigned char)(total >> 24);
    pro[4] = 1;
    pro[5] = 0;
    pro[6] = 1;
    pro[7] = 0;
    pro[8] = (unsigned char)(xml_len * 2);
    pro[9] = (unsigned char)((xml_len * 2) >> 8);
    for (i = 0; i < xml_len; i++) {
        pro[10 + i * 2] = (unsigned char)xml[i];
        pro[11 + i * 2] = 0;
    }
    check(baccus_pr_object_parse(pro, total, &header) == BACCUS_DRM_OK, "pr object parse");
    check(header.record_count == 1 && header.header_record_count == 1, "pr object records");
    check(strcmp(header.version, "4.0.0.0") == 0, "pr header version");
    check(header.kid_count == 1, "pr kid count");
    check(bytes_equal_hex(header.kids[0], "56eab6fae803486b8090b94428241470"),
          "pr kid uuid byte order");
    check(strcmp(header.algid, "AESCTR") == 0, "pr algid");
    check(header.has_keylen && header.keylen == 16, "pr keylen");
    check(strcmp(header.la_url,
                 "http://sldrm.licensekeyserver.com/core/rightsmanager.asmx") == 0,
          "pr la url");
    check(header.ds_id_len == 16, "pr ds id");
    check(header.checksum_len == 8, "pr checksum");
    check(header.has_custom_attributes, "pr custom attributes");
    check(baccus_pr_object_parse(pro, total - 2, &header) != BACCUS_DRM_OK,
          "pr object truncated rejected");
    {
        unsigned char raw[16];
        unsigned char uuid[16];
        unsigned char back[16];
        hex_decode("fab6ea5603e86b488090b94428241470", raw);
        baccus_pr_kid_to_uuid(raw, uuid);
        baccus_pr_uuid_to_kid(uuid, back);
        check(memcmp(raw, back, 16) == 0, "pr kid guid roundtrip");
        check(bytes_equal_hex(uuid, "56eab6fae803486b8090b94428241470"), "pr kid guid value");
    }
}

static void test_playready_build_and_pssh(void) {
    unsigned char kids[2][16];
    unsigned char pro[4096];
    size_t pro_len = 0;
    BaccusPrHeader header;
    unsigned char box[8192];
    size_t box_len;
    BaccusProtocolInitData init;
    static const unsigned char system_id[16] = {
        0x9a,0x04,0xf0,0x79,0x98,0x40,0x42,0x86,0xab,0x92,0xe6,0x5b,0xe0,0x88,0x5f,0x95
    };
    hex_decode("00112233445566778899aabbccddeeff", kids[0]);
    hex_decode("ffeeddccbbaa99887766554433221100", kids[1]);
    check(baccus_pr_object_build((const unsigned char (*)[16])kids, 2, "AESCTR",
                                 "https://test.playready.microsoft.com/service/rightsmanager.asmx",
                                 "4.3.0.0", pro, sizeof(pro), &pro_len) == BACCUS_DRM_OK,
          "pr object build");
    check(baccus_pr_object_parse(pro, pro_len, &header) == BACCUS_DRM_OK, "pr object reparse");
    check(header.kid_count == 2, "pr build multi kid");
    check(memcmp(header.kids[0], kids[0], 16) == 0, "pr build kid 0");
    check(memcmp(header.kids[1], kids[1], 16) == 0, "pr build kid 1");
    check(strcmp(header.version, "4.3.0.0") == 0, "pr build version");
    check(strcmp(header.algid, "AESCTR") == 0, "pr build algid");
    box_len = 8 + 4 + 16 + 4 + pro_len;
    box[0] = (unsigned char)(box_len >> 24);
    box[1] = (unsigned char)(box_len >> 16);
    box[2] = (unsigned char)(box_len >> 8);
    box[3] = (unsigned char)box_len;
    memcpy(box + 4, "pssh", 4);
    memset(box + 8, 0, 4);
    memcpy(box + 12, system_id, 16);
    box[28] = (unsigned char)(pro_len >> 24);
    box[29] = (unsigned char)(pro_len >> 16);
    box[30] = (unsigned char)(pro_len >> 8);
    box[31] = (unsigned char)pro_len;
    memcpy(box + 32, pro, pro_len);
    check(baccus_protocol_pssh_box_parse(box, box_len, &init) == BACCUS_DRM_OK,
          "pr pssh box parse");
    check(init.kind == BACCUS_PROTOCOL_KIND_PLAYREADY, "pr pssh kind");
    check(init.playready.kid_count == 2, "pr pssh kids");
}

static void test_playready_soap(void) {
    const char *challenge =
        "<Challenge><Version>1</Version><ContentHeader>"
        "<WRMHEADER xmlns=\"http://schemas.microsoft.com/DRM/2007/03/PlayReadyHeader\" "
        "version=\"4.0.0.0\"><DATA><PROTECTINFO><KEYLEN>16</KEYLEN><ALGID>AESCTR</ALGID>"
        "</PROTECTINFO><KID>JpbjtvscoUq8vU7xq6eEOg==</KID>"
        "<LA_URL>https://test.playready.microsoft.com/service/rightsmanager.asmx</LA_URL>"
        "</DATA></WRMHEADER></ContentHeader>"
        "<CLIENTINFO><CLIENTVERSION>10.0.16384.10011</CLIENTVERSION></CLIENTINFO>"
        "<LicenseNonce>YCBas7tAUmkjOcabdD4DuQ==</LicenseNonce>"
        "<ClientTime>1488568844</ClientTime></Challenge>";
    char soap[8192];
    size_t soap_len = 0;
    BaccusPrChallenge parsed;
    BaccusPrLicenseResponse response;
    const char *ok_response =
        "<soap:Envelope xmlns:soap=\"http://schemas.xmlsoap.org/soap/envelope/\">"
        "<soap:Body><AcquireLicenseResponse "
        "xmlns=\"http://schemas.microsoft.com/DRM/2007/03/protocols\">"
        "<AcquireLicenseResult><Response><Version>1</Version><Licenses>"
        "<License>AAECAwQFBgcICQoLDA0ODw==</License>"
        "<License>AAECAwQFBgcICQoLDA0ODw==</License>"
        "</Licenses></Response></AcquireLicenseResult></AcquireLicenseResponse>"
        "</soap:Body></soap:Envelope>";
    const char *fault_response =
        "<soap:Envelope xmlns:soap=\"http://schemas.xmlsoap.org/soap/envelope/\">"
        "<soap:Body><soap:Fault><faultcode>soap:Server</faultcode>"
        "<faultstring>Server Specific Error</faultstring>"
        "<detail><ErrorCode>0x8004C604</ErrorCode></detail>"
        "</soap:Fault></soap:Body></soap:Envelope>";
    check(baccus_pr_challenge_parse(challenge, strlen(challenge), &parsed) == BACCUS_DRM_OK,
          "pr challenge parse");
    check(parsed.has_kid, "pr challenge kid present");
    check(bytes_equal_hex(parsed.kid, "b6e396261cfb4aa1bcbd4ef1aba7843a"), "pr challenge kid");
    check(strcmp(parsed.la_url,
                 "https://test.playready.microsoft.com/service/rightsmanager.asmx") == 0,
          "pr challenge la url");
    check(strcmp(parsed.client_version, "10.0.16384.10011") == 0, "pr challenge client version");
    check(strcmp(parsed.license_nonce, "YCBas7tAUmkjOcabdD4DuQ==") == 0, "pr challenge nonce");
    check(parsed.has_client_time && parsed.client_time == 1488568844ULL, "pr challenge time");
    check(baccus_pr_acquire_license_build(challenge, strlen(challenge),
                                          soap, sizeof(soap), &soap_len) == BACCUS_DRM_OK,
          "pr soap build");
    check(strstr(soap, "<AcquireLicense ") != NULL, "pr soap acquire license tag");
    check(strstr(soap, "http://schemas.microsoft.com/DRM/2007/03/protocols") != NULL,
          "pr soap namespace");
    check(strstr(soap, "<challenge>") != NULL, "pr soap challenge tag");
    check(baccus_pr_license_response_parse(ok_response, strlen(ok_response), &response) ==
          BACCUS_DRM_OK, "pr response parse");
    check(!response.is_fault && response.license_count == 2, "pr response license count");
    check(response.first_license_decoded_len == 16, "pr response license decoded len");
    check(baccus_pr_license_response_parse(fault_response, strlen(fault_response), &response) ==
          BACCUS_DRM_OK, "pr fault parse");
    check(response.is_fault, "pr fault flag");
    check(response.has_error_code && response.error_code == 0x8004C604U, "pr fault error code");
    check(strcmp(response.fault_string, "Server Specific Error") == 0, "pr fault string");
    check(baccus_pr_license_response_parse("<x/>", 4, &response) != BACCUS_DRM_OK,
          "pr response garbage rejected");
}

static size_t put_box(unsigned char *out, const char *type, const unsigned char *body,
                      size_t body_len) {
    size_t total = 8 + body_len;
    out[0] = (unsigned char)(total >> 24);
    out[1] = (unsigned char)(total >> 16);
    out[2] = (unsigned char)(total >> 8);
    out[3] = (unsigned char)total;
    memcpy(out + 4, type, 4);
    memcpy(out + 8, body, body_len);
    return total;
}

static void test_fairplay(void) {
    unsigned char frma[16];
    unsigned char schm_body[12];
    unsigned char schm[32];
    unsigned char tenc_body[41];
    unsigned char tenc[64];
    unsigned char schi_body[128];
    unsigned char schi[160];
    unsigned char sinf_body[256];
    unsigned char sinf[288];
    size_t frma_len, schm_len, tenc_len, schi_len, sinf_len, pos;
    BaccusFpSinf parsed;
    BaccusFpKeyRef ref;
    unsigned char spc[64];
    unsigned char ckc[64];
    size_t ckc_len = 0;
    char text[4096];
    size_t text_len = 0;
    size_t i;
    frma_len = put_box(frma, "frma", (const unsigned char *)"avc1", 4);
    memset(schm_body, 0, sizeof(schm_body));
    memcpy(schm_body + 4, "cbcs", 4);
    schm_body[11] = 1;
    schm_len = put_box(schm, "schm", schm_body, sizeof(schm_body));
    memset(tenc_body, 0, sizeof(tenc_body));
    tenc_body[0] = 1;
    tenc_body[5] = 0x19;
    tenc_body[6] = 1;
    tenc_body[7] = 0;
    hex_decode("00112233445566778899aabbccddeeff", tenc_body + 8);
    tenc_body[24] = 16;
    for (i = 0; i < 16; i++) tenc_body[25 + i] = (unsigned char)(0xa0 + i);
    tenc_len = put_box(tenc, "tenc", tenc_body, sizeof(tenc_body));
    schi_len = put_box(schi, "schi", tenc, tenc_len);
    pos = 0;
    memcpy(sinf_body + pos, frma, frma_len);
    pos += frma_len;
    memcpy(sinf_body + pos, schm, schm_len);
    pos += schm_len;
    memcpy(sinf_body + pos, schi, schi_len);
    pos += schi_len;
    sinf_len = put_box(sinf, "sinf", sinf_body, pos);
    (void)schi_body;
    check(baccus_fp_sinf_parse(sinf, sinf_len, &parsed) == BACCUS_DRM_OK, "fp sinf parse");
    check(strcmp(parsed.original_format, "avc1") == 0, "fp sinf frma");
    check(strcmp(parsed.scheme_type, "cbcs") == 0, "fp sinf scheme type");
    check(parsed.scheme == BACCUS_DRM_SCHEME_CBCS, "fp sinf scheme");
    check(parsed.scheme_version == 1, "fp sinf scheme version");
    check(parsed.has_tenc && parsed.tenc_version == 1, "fp tenc version");
    check(parsed.crypt_byte_block == 1 && parsed.skip_byte_block == 9, "fp tenc pattern 1-9");
    check(parsed.default_is_protected == 1, "fp tenc protected");
    check(parsed.per_sample_iv_size == 0, "fp tenc iv size");
    check(bytes_equal_hex(parsed.default_kid, "00112233445566778899aabbccddeeff"),
          "fp tenc kid");
    check(parsed.constant_iv_len == 16 && parsed.constant_iv[0] == 0xa0, "fp tenc constant iv");
    check(baccus_fp_sinf_parse(sinf, sinf_len - 3, &parsed) != BACCUS_DRM_OK,
          "fp sinf truncated rejected");
    check(baccus_fp_skd_uri_parse("skd://asset-1234", 16, &ref) == BACCUS_DRM_OK,
          "fp skd parse");
    check(strcmp(ref.content_id, "asset-1234") == 0, "fp skd content id");
    check(baccus_fp_skd_uri_parse("https://example.com", 19, &ref) != BACCUS_DRM_OK,
          "fp skd wrong scheme rejected");
    {
        const char *line =
            "#EXT-X-KEY:METHOD=SAMPLE-AES,URI=\"skd://asset-1234\","
            "KEYFORMAT=\"com.apple.streamingkeydelivery\",KEYFORMATVERSIONS=\"1\","
            "IV=0x000102030405060708090a0b0c0d0e0f";
        check(baccus_fp_hls_key_line_parse(line, strlen(line), &ref) == BACCUS_DRM_OK,
              "fp hls key line parse");
        check(strcmp(ref.method, "SAMPLE-AES") == 0, "fp hls method");
        check(strcmp(ref.content_id, "asset-1234") == 0, "fp hls content id");
        check(strcmp(ref.key_format, "com.apple.streamingkeydelivery") == 0, "fp hls key format");
        check(strcmp(ref.key_format_versions, "1") == 0, "fp hls key format versions");
        check(ref.has_iv && ref.iv[15] == 0x0f, "fp hls iv");
    }
    for (i = 0; i < sizeof(spc); i++) spc[i] = (unsigned char)(i * 7 + 1);
    check(baccus_fp_spc_request_build_json(spc, sizeof(spc), text, sizeof(text), &text_len) ==
          BACCUS_DRM_OK, "fp spc json build");
    check(strncmp(text, "{\"spc\":\"", 8) == 0, "fp spc json prefix");
    check(baccus_fp_spc_request_build_form(spc, sizeof(spc), text, sizeof(text), &text_len) ==
          BACCUS_DRM_OK, "fp spc form build");
    check(strncmp(text, "spc=", 4) == 0, "fp spc form prefix");
    check(strchr(text, '+') == NULL && strchr(text, '/') == NULL, "fp spc form urlencoded");
    {
        char ckc_json[512];
        char b64[128];
        size_t b64_len = 0;
        check(baccus_protocol_base64_encode(spc, 32, b64, sizeof(b64), &b64_len) ==
              BACCUS_DRM_OK, "fp ckc fixture encode");
        snprintf(ckc_json, sizeof(ckc_json), "{\"ckc\":\"%s\"}", b64);
        check(baccus_fp_ckc_response_parse_json(ckc_json, strlen(ckc_json),
                                                ckc, sizeof(ckc), &ckc_len) == BACCUS_DRM_OK,
              "fp ckc json parse");
        check(ckc_len == 32 && memcmp(ckc, spc, 32) == 0, "fp ckc bytes");
        check(baccus_fp_ckc_response_parse_json("{\"error\":1}", 11,
                                                ckc, sizeof(ckc), &ckc_len) != BACCUS_DRM_OK,
              "fp ckc missing rejected");
    }
    {
        unsigned char der[8] = {0x30, 0x06, 0x02, 0x01, 0x01, 0x02, 0x01, 0x02};
        unsigned char der_long[6] = {0x30, 0x82, 0x01, 0x00, 0x00, 0x00};
        size_t cert_len = 0;
        check(baccus_fp_certificate_check(der, sizeof(der), &cert_len) == BACCUS_DRM_OK &&
              cert_len == 8, "fp certificate der check");
        check(baccus_fp_certificate_check(der_long, sizeof(der_long), &cert_len) !=
              BACCUS_DRM_OK, "fp certificate truncated rejected");
        der[0] = 0x31;
        check(baccus_fp_certificate_check(der, sizeof(der), &cert_len) != BACCUS_DRM_OK,
              "fp certificate non-sequence rejected");
    }
}

static void test_clearkey_pssh_dispatch(void) {
    unsigned char box[64];
    size_t box_len = hex_decode(
        "0000003470737368010000001077efecc0b24d02ace33c1e52e2fb4b"
        "00000001feedf00deedeadbeeff0baadf00dd00d00000000", box);
    BaccusProtocolInitData init;
    check(baccus_protocol_pssh_box_parse(box, box_len, &init) == BACCUS_DRM_OK,
          "clearkey pssh dispatch");
    check(init.kind == BACCUS_PROTOCOL_KIND_CLEARKEY, "clearkey pssh kind");
    check(init.data_len == 0, "clearkey pssh empty data");
}

static BaccusProtocolNegotiation negotiate(const BaccusProtocolPlatform *platform,
                                           const char *key_system,
                                           const char *init_data_type,
                                           unsigned int session_type,
                                           unsigned int scheme,
                                           const char *video_robustness,
                                           const char *audio_robustness,
                                           int distinctive, int persistent) {
    BaccusProtocolRequest request;
    BaccusProtocolNegotiation result;
    memset(&request, 0, sizeof(request));
    request.key_system = key_system;
    request.init_data_type = init_data_type;
    request.session_type = session_type;
    request.scheme = scheme;
    request.video_robustness = video_robustness;
    request.audio_robustness = audio_robustness;
    request.distinctive_identifier_required = distinctive;
    request.persistent_state_required = persistent;
    baccus_protocol_negotiate(platform, &request, &result);
    return result;
}

static void test_negotiation(void) {
    BaccusProtocolPlatform no_bridge = {0, BACCUS_DRM_ROBUSTNESS_SW, 0, 0};
    BaccusProtocolPlatform sw_bridge = {1, BACCUS_DRM_ROBUSTNESS_SW, 1, 1};
    BaccusProtocolPlatform hw_bridge = {1, BACCUS_DRM_ROBUSTNESS_HW_ALL, 1, 1};
    BaccusProtocolNegotiation result;
    const BaccusProtocolRobustness *entry;
    check(baccus_protocol_robustness_count() == 14, "robustness table count");
    entry = baccus_protocol_robustness_find("com.widevine.alpha", "HW_SECURE_ALL");
    check(entry && entry->level == BACCUS_DRM_ROBUSTNESS_HW_ALL && entry->requires_hardware,
          "robustness widevine hw all");
    check(entry && strcmp(entry->tier, "L1") == 0, "robustness widevine L1 tier");
    entry = baccus_protocol_robustness_find("com.microsoft.playready.recommendation", "3000");
    check(entry && strcmp(entry->tier, "SL3000") == 0, "robustness playready SL3000");
    entry = baccus_protocol_robustness_find("com.apple.fps.1_0", "");
    check(entry && entry->requires_hardware, "robustness fairplay empty");
    check(baccus_protocol_robustness_find("com.apple.fps", "HW_SECURE_ALL") == NULL,
          "robustness fairplay rejects widevine string");
    check(baccus_protocol_robustness_find("com.widevine.alpha", "3000") == NULL,
          "robustness widevine rejects playready string");
    result = negotiate(&no_bridge, "com.widevine.alpha", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "SW_SECURE_CRYPTO", "SW_SECURE_CRYPTO", 0, 0);
    check(!result.accepted && result.reject_reason == BACCUS_PROTOCOL_REJECT_NO_BRIDGE,
          "negotiate widevine without bridge rejected");
    result = negotiate(&sw_bridge, "com.widevine.alpha", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "SW_SECURE_DECODE", "SW_SECURE_CRYPTO", 0, 0);
    check(result.accepted && strcmp(result.granted_tier, "L3") == 0,
          "negotiate widevine L3 accepted");
    result = negotiate(&sw_bridge, "com.widevine.alpha", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "HW_SECURE_ALL", "SW_SECURE_CRYPTO", 0, 0);
    check(!result.accepted && result.reject_reason == BACCUS_PROTOCOL_REJECT_ROBUSTNESS,
          "negotiate widevine HW on SW platform rejected");
    result = negotiate(&hw_bridge, "com.widevine.alpha", "cenc",
                       BACCUS_DRM_SESSION_PERSISTENT_LICENSE, BACCUS_DRM_SCHEME_CBCS,
                       "HW_SECURE_ALL", "HW_SECURE_CRYPTO", 1, 1);
    check(result.accepted && strcmp(result.granted_tier, "L1") == 0,
          "negotiate widevine L1 accepted");
    result = negotiate(&hw_bridge, "com.microsoft.playready.recommendation.3000", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "", "", 0, 0);
    check(result.accepted && strcmp(result.granted_tier, "SL3000") == 0,
          "negotiate playready recommendation.3000 implied");
    result = negotiate(&sw_bridge, "com.microsoft.playready.recommendation.3000", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "", "", 0, 0);
    check(!result.accepted && result.reject_reason == BACCUS_PROTOCOL_REJECT_ROBUSTNESS,
          "negotiate playready SL3000 on SW rejected");
    result = negotiate(&sw_bridge, "com.microsoft.playready", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "2000", "2000", 0, 0);
    check(result.accepted && strcmp(result.granted_tier, "SL2000") == 0,
          "negotiate playready SL2000 accepted");
    result = negotiate(&hw_bridge, "com.apple.fps", "sinf",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CBCS,
                       "", "", 0, 0);
    check(result.accepted, "negotiate fairplay sinf cbcs accepted");
    result = negotiate(&hw_bridge, "com.apple.fps", "sinf",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "", "", 0, 0);
    check(!result.accepted && result.reject_reason == BACCUS_PROTOCOL_REJECT_SCHEME,
          "negotiate fairplay cenc rejected");
    result = negotiate(&hw_bridge, "com.apple.fps", "keyids",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CBCS,
                       "", "", 0, 0);
    check(!result.accepted && result.reject_reason == BACCUS_PROTOCOL_REJECT_INIT_DATA_TYPE,
          "negotiate fairplay keyids rejected");
    result = negotiate(&no_bridge, "org.w3.clearkey", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "", "", 0, 0);
    check(result.accepted, "negotiate clearkey without bridge accepted");
    result = negotiate(&no_bridge, "org.w3.clearkey", "cenc",
                       BACCUS_DRM_SESSION_PERSISTENT_LICENSE, BACCUS_DRM_SCHEME_CENC,
                       "", "", 0, 1);
    check(!result.accepted, "negotiate clearkey persistent rejected");
    result = negotiate(&no_bridge, "app.kyrokageame.baccus.drm", "cenc",
                       BACCUS_DRM_SESSION_PERSISTENT_LICENSE, BACCUS_DRM_SCHEME_CBCS,
                       "", "", 0, 1);
    check(!result.accepted &&
          result.reject_reason == BACCUS_PROTOCOL_REJECT_PERSISTENT_STATE,
          "negotiate baccus persistent without platform state rejected");
    {
        BaccusProtocolPlatform full = {0, BACCUS_DRM_ROBUSTNESS_SW, 1, 1};
        result = negotiate(&full, "app.kyrokageame.baccus.drm", "cenc",
                           BACCUS_DRM_SESSION_PERSISTENT_LICENSE, BACCUS_DRM_SCHEME_CBCS,
                           "", "", 1, 1);
        check(result.accepted, "negotiate baccus persistent accepted");
    }
    result = negotiate(&hw_bridge, "com.example.unknown", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "", "", 0, 0);
    check(!result.accepted &&
          result.reject_reason == BACCUS_PROTOCOL_REJECT_UNKNOWN_KEY_SYSTEM,
          "negotiate unknown key system rejected");
    result = negotiate(&sw_bridge, "com.widevine.alpha", "cenc",
                       BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                       "SW_SECURE_CRYPTO", "SW_SECURE_CRYPTO", 1, 0);
    check(result.accepted, "negotiate distinctive id accepted");
    {
        BaccusProtocolPlatform no_distinctive = {1, BACCUS_DRM_ROBUSTNESS_SW, 0, 1};
        result = negotiate(&no_distinctive, "com.widevine.alpha", "cenc",
                           BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_SCHEME_CENC,
                           "SW_SECURE_CRYPTO", "SW_SECURE_CRYPTO", 1, 0);
        check(!result.accepted &&
              result.reject_reason == BACCUS_PROTOCOL_REJECT_DISTINCTIVE_ID,
              "negotiate distinctive id rejected");
    }
}

int main(void) {
    test_widevine_pssh();
    test_widevine_pssh_build();
    test_widevine_license_request();
    test_widevine_license();
    test_playready_object();
    test_playready_build_and_pssh();
    test_playready_soap();
    test_fairplay();
    test_clearkey_pssh_dispatch();
    test_negotiation();
    printf("drm_protocol_test: %d/%d passed\n", checks - failures, checks);
    return failures ? 1 : 0;
}
