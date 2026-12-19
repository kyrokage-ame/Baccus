#include "../core/drm/baccus_drm.h"
#include "../core/drm/baccus_gmp_cdm.h"
#include "../core/drm/baccus_aes128.h"
#include "../core/drm/baccus_sha256.h"
#include <stdio.h>
#include <string.h>

static int checks = 0;
static int failures = 0;

static void check(int condition, const char *name) {
    checks++;
    if (!condition) {
        failures++;
        printf("FAIL %s\n", name);
    }
}

static int hex_value(char c) {
    if (c >= '0' && c <= '9') return c - '0';
    if (c >= 'a' && c <= 'f') return c - 'a' + 10;
    if (c >= 'A' && c <= 'F') return c - 'A' + 10;
    return -1;
}

static void unhex(const char *hex, unsigned char *out) {
    size_t i;
    for (i = 0; hex[i * 2]; i++) out[i] = (unsigned char)(hex_value(hex[i * 2]) * 16 + hex_value(hex[i * 2 + 1]));
}

typedef struct {
    unsigned char message[1024];
    size_t message_len;
    int message_type;
    int keys_change_count;
    int last_key_status;
    unsigned long long last_expiration;
} HostCapture;

static void capture_message(void *ctx, const char *session_id, int message_type,
                            const unsigned char *message, size_t message_len) {
    HostCapture *capture = (HostCapture *)ctx;
    (void)session_id;
    memcpy(capture->message, message, message_len);
    capture->message_len = message_len;
    capture->message_type = message_type;
}

static void capture_keys(void *ctx, const char *session_id,
                         const unsigned char *kid, size_t kid_len, int key_status) {
    HostCapture *capture = (HostCapture *)ctx;
    (void)session_id;
    (void)kid;
    (void)kid_len;
    capture->keys_change_count++;
    capture->last_key_status = key_status;
}

static void capture_expiration(void *ctx, const char *session_id,
                               unsigned long long expires_unix_seconds) {
    HostCapture *capture = (HostCapture *)ctx;
    (void)session_id;
    capture->last_expiration = expires_unix_seconds;
}

static int equals_hex(const unsigned char *data, const char *hex) {
    unsigned char expected[256];
    size_t len = strlen(hex) / 2;
    unhex(hex, expected);
    return memcmp(data, expected, len) == 0;
}

int main(void) {
    unsigned char key[16], iv[16], plain[64], cipher[64], back[64], digest[32];
    int i;

    unhex("000102030405060708090a0b0c0d0e0f", key);
    unhex("00112233445566778899aabbccddeeff", plain);
    {
        BaccusAes128 aes;
        baccus_aes128_init(&aes, key);
        baccus_aes128_encrypt_block(&aes, plain, cipher);
        check(equals_hex(cipher, "69c4e0d86a7b0430d8cdb78070b4c55a"), "aes128 encrypt FIPS-197");
        baccus_aes128_decrypt_block(&aes, cipher, back);
        check(memcmp(back, plain, 16) == 0, "aes128 decrypt FIPS-197");
        baccus_aes128_wipe(&aes);
    }

    baccus_sha256((const unsigned char *)"abc", 3, digest);
    check(equals_hex(digest, "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"), "sha256 abc");
    baccus_sha256((const unsigned char *)"", 0, digest);
    check(equals_hex(digest, "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"), "sha256 empty");
    baccus_sha256((const unsigned char *)"abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq", 56, digest);
    check(equals_hex(digest, "248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1"), "sha256 56-byte");
    {
        unsigned char hmac_key[20];
        memset(hmac_key, 0x0b, 20);
        baccus_hmac_sha256(hmac_key, 20, (const unsigned char *)"Hi There", 8, digest);
        check(equals_hex(digest, "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"), "hmac-sha256 RFC4231 case1");
    }

    unhex("2b7e151628aed2a6abf7158809cf4f3c", key);
    unhex("f0f1f2f3f4f5f6f7f8f9fafbfcfdfeff", iv);
    unhex("6bc1bee22e409f96e93d7e117393172a"
          "ae2d8a571e03ac9c9eb76fac45af8e51"
          "30c81c46a35ce411e5fbc1191a0a52ef"
          "f69f2445df4f9b17ad2b417be66c3710", plain);
    check(baccus_drm_cenc_crypt(key, iv, 16, plain, cipher, 64, NULL, 0) == BACCUS_DRM_OK, "cenc encrypt rc");
    check(equals_hex(cipher,
          "874d6191b620e3261bef6864990db6ce"
          "9806f66b7970fdff8617187bb9fffdff"
          "5ae4df3edbd5d35e5b4f09020db03eab"
          "1e031dda2fbe03d1792170a0f3009cee"), "cenc CTR NIST SP800-38A F.5");
    check(baccus_drm_cenc_crypt(key, iv, 16, cipher, back, 64, NULL, 0) == BACCUS_DRM_OK &&
          memcmp(back, plain, 64) == 0, "cenc decrypt roundtrip");
    {
        unsigned char wrong[16];
        memcpy(wrong, key, 16);
        wrong[0] ^= 1;
        baccus_drm_cenc_crypt(wrong, iv, 16, cipher, back, 64, NULL, 0);
        check(memcmp(back, plain, 64) != 0, "cenc wrong key does not recover plaintext");
    }
    check(baccus_drm_cenc_crypt(key, iv, 12, plain, cipher, 64, NULL, 0) == BACCUS_DRM_ERR_ARG, "cenc rejects 12-byte IV");

    unhex("000102030405060708090a0b0c0d0e0f", iv);
    check(baccus_drm_cbcs_encrypt(key, iv, 16, 1, 0, plain, cipher, 64, NULL, 0) == BACCUS_DRM_OK, "cbcs encrypt rc");
    check(equals_hex(cipher,
          "7649abac8119b246cee98e9b12e9197d"
          "5086cb9b507219ee95db113a917678b2"
          "73bed6b8e3c1743b7116e69e22229516"
          "3ff1caa1681fac09120eca307586e1a7"), "cbcs 1/0 CBC NIST SP800-38A F.2");
    check(baccus_drm_cbcs_decrypt(key, iv, 16, 1, 0, cipher, back, 64, NULL, 0) == BACCUS_DRM_OK &&
          memcmp(back, plain, 64) == 0, "cbcs decrypt roundtrip");
    check(baccus_drm_cbcs_decrypt(key, iv, 16, 0, 0, cipher, back, 64, NULL, 0) == BACCUS_DRM_OK &&
          memcmp(back, plain, 64) == 0, "cbcs 0/0 treated as full CBC");

    {
        unsigned char sample[176], encrypted[176], decrypted[176];
        BaccusAes128 aes;
        unsigned char manual[16];
        for (i = 0; i < 176; i++) sample[i] = (unsigned char)(i * 7 + 3);
        check(baccus_drm_cbcs_encrypt(key, iv, 16, 1, 9, sample, encrypted, 176, NULL, 0) == BACCUS_DRM_OK, "cbcs 1/9 encrypt rc");
        check(memcmp(encrypted + 16, sample + 16, 144) == 0, "cbcs 1/9 skipped blocks unchanged");
        check(memcmp(encrypted, sample, 16) != 0, "cbcs 1/9 first block encrypted");
        check(memcmp(encrypted + 160, sample + 160, 16) != 0, "cbcs 1/9 eleventh block encrypted");
        baccus_aes128_init(&aes, key);
        baccus_aes128_decrypt_block(&aes, encrypted + 160, manual);
        for (i = 0; i < 16; i++) manual[i] ^= encrypted[i];
        check(memcmp(manual, sample + 160, 16) == 0, "cbcs chain carries over skipped blocks");
        baccus_aes128_wipe(&aes);
        check(baccus_drm_cbcs_decrypt(key, iv, 16, 1, 9, encrypted, decrypted, 176, NULL, 0) == BACCUS_DRM_OK &&
              memcmp(decrypted, sample, 176) == 0, "cbcs 1/9 decrypt roundtrip");
        check(baccus_drm_cbcs_encrypt(key, iv, 16, 1, 9, sample, encrypted, 170, NULL, 0) == BACCUS_DRM_OK &&
              memcmp(encrypted + 160, sample + 160, 10) == 0, "cbcs partial tail block left clear");
    }

    {
        unsigned char sample[44], encrypted[44], decrypted[44];
        BaccusDrmSubsample subs[3];
        for (i = 0; i < 44; i++) sample[i] = (unsigned char)(255 - i);
        subs[0].clear_bytes = 4; subs[0].protected_bytes = 20;
        subs[1].clear_bytes = 4; subs[1].protected_bytes = 12;
        subs[2].clear_bytes = 4; subs[2].protected_bytes = 0;
        check(baccus_drm_cenc_crypt(key, iv, 8, sample, encrypted, 44, subs, 3) == BACCUS_DRM_OK, "cenc subsample encrypt rc");
        check(memcmp(encrypted, sample, 4) == 0 && memcmp(encrypted + 24, sample + 24, 4) == 0 &&
              memcmp(encrypted + 40, sample + 40, 4) == 0, "cenc subsample clear ranges unchanged");
        check(memcmp(encrypted + 4, sample + 4, 20) != 0, "cenc subsample protected range encrypted");
        check(baccus_drm_cenc_crypt(key, iv, 8, encrypted, decrypted, 44, subs, 3) == BACCUS_DRM_OK &&
              memcmp(decrypted, sample, 44) == 0, "cenc subsample decrypt roundtrip");
        subs[0].protected_bytes = 99;
        check(baccus_drm_cenc_crypt(key, iv, 8, sample, encrypted, 44, subs, 3) == BACCUS_DRM_ERR_ARG, "cenc rejects oversized subsamples");
    }

    {
        unsigned char kek[16], wrapped[24], unwrapped[16];
        unhex("000102030405060708090a0b0c0d0e0f", kek);
        unhex("00112233445566778899aabbccddeeff", plain);
        check(baccus_drm_key_wrap(kek, plain, wrapped) == BACCUS_DRM_OK, "key wrap rc");
        check(equals_hex(wrapped, "1fa68b0a8112b447aef34bd8fb5a7b829d3e862371d2cfe5"), "key wrap matches OpenSSL id-aes128-wrap");
        check(baccus_drm_key_unwrap(kek, wrapped, unwrapped) == BACCUS_DRM_OK &&
              memcmp(unwrapped, plain, 16) == 0, "key unwrap roundtrip");
        kek[0] ^= 1;
        check(baccus_drm_key_unwrap(kek, wrapped, unwrapped) == BACCUS_DRM_ERR_UNWRAP, "key unwrap wrong KEK rejected");
    }

    {
        unsigned char kek[16], issuer_key[32], device_id[16], content_key[16];
        unsigned char license[BACCUS_DRM_LICENSE_LEN], recovered[16];
        BaccusDrmSoftwareDevice dev_storage, other_storage;
        BaccusDrmDevice device, other;
        BaccusDrmLicenseInfo info, info_out;
        BaccusDrmVerifyOptions options;
        unsigned char revoked[1][16];
        for (i = 0; i < 16; i++) { kek[i] = (unsigned char)(0x40 + i); device_id[i] = (unsigned char)(0x60 + i); content_key[i] = (unsigned char)(0x80 + i); }
        for (i = 0; i < 32; i++) issuer_key[i] = (unsigned char)(0xa0 + i);
        baccus_drm_software_device_init(&dev_storage, kek, issuer_key, device_id, &device);
        memset(&info, 0, sizeof(info));
        for (i = 0; i < 16; i++) { info.kid[i] = (unsigned char)i; info.license_id[i] = (unsigned char)(0x20 + i); info.issuer_id[i] = (unsigned char)(0x30 + i); }
        memcpy(info.device_id, device_id, 16);
        info.not_before = 1000;
        info.expires = 2000;
        info.policy_flags = BACCUS_DRM_POLICY_PERSISTENT | BACCUS_DRM_POLICY_HDCP_REQUIRED;
        info.max_width = 1920;
        info.max_height = 1080;
        info.scheme = BACCUS_DRM_SCHEME_CBCS;
        check(baccus_drm_license_issue(&device, &info, content_key, license) == BACCUS_DRM_OK, "license issue rc");
        memset(&options, 0, sizeof(options));
        options.now = 1500;
        options.require_policy_flags = BACCUS_DRM_POLICY_PERSISTENT;
        options.width = 1280;
        options.height = 720;
        options.hdcp_active = 1;
        options.output_protected = 1;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, &info_out, recovered) == BACCUS_DRM_OK, "license verify rc");
        check(memcmp(recovered, content_key, 16) == 0, "license content key recovered");
        check(info_out.scheme == BACCUS_DRM_SCHEME_CBCS && info_out.expires == 2000 && memcmp(info_out.kid, info.kid, 16) == 0, "license info fields");
        options.now = 2000;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_EXPIRED, "license expired rejected");
        options.now = 999;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_NOT_YET_VALID, "license not-yet-valid rejected");
        options.now = 1500;
        license[90] ^= 1;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_SIGNATURE, "license tampered policy rejected");
        license[90] ^= 1;
        license[110] ^= 1;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_SIGNATURE, "license tampered wrapped key rejected");
        license[110] ^= 1;
        memcpy(revoked[0], info.license_id, 16);
        options.revoked_license_ids = (const unsigned char (*)[16])revoked;
        options.revoked_license_count = 1;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_REVOKED, "license revoked id rejected");
        options.revoked_license_ids = NULL;
        options.revoked_license_count = 0;
        memcpy(revoked[0], info.kid, 16);
        options.revoked_kids = (const unsigned char (*)[16])revoked;
        options.revoked_kid_count = 1;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_REVOKED, "license revoked kid rejected");
        options.revoked_kids = NULL;
        options.revoked_kid_count = 0;
        options.require_policy_flags = BACCUS_DRM_POLICY_OFFLINE;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_POLICY, "license missing required policy rejected");
        options.require_policy_flags = 0;
        options.hdcp_active = 0;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_POLICY, "license HDCP policy enforced");
        options.hdcp_active = 1;
        options.width = 3840;
        check(baccus_drm_license_verify(&device, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_POLICY, "license max resolution enforced");
        options.width = 1280;
        kek[0] ^= 1;
        baccus_drm_software_device_init(&other_storage, kek, issuer_key, device_id, &other);
        check(baccus_drm_license_verify(&other, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_UNWRAP, "license wrong device KEK rejected at unwrap");
        kek[0] ^= 1;
        issuer_key[0] ^= 1;
        baccus_drm_software_device_init(&other_storage, kek, issuer_key, device_id, &other);
        check(baccus_drm_license_verify(&other, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_SIGNATURE, "license wrong issuer key rejected");
        issuer_key[0] ^= 1;
        device_id[0] ^= 1;
        baccus_drm_software_device_init(&other_storage, kek, issuer_key, device_id, &other);
        check(baccus_drm_license_verify(&other, license, sizeof(license), &options, NULL, recovered) == BACCUS_DRM_ERR_POLICY, "license device binding enforced");
        check(baccus_drm_license_verify(&device, license, 100, &options, NULL, recovered) == BACCUS_DRM_ERR_FORMAT, "license truncated rejected");
    }

    {
        const char *json = "{\"keys\":[{\"kty\":\"oct\",\"kid\":\"AAECAwQFBgcICQoLDA0ODw\",\"k\":\"EBESExQVFhcYGRobHB0eHw\"}],\"type\":\"temporary\"}";
        BaccusDrmClearKey keys[4];
        size_t count = 0;
        check(baccus_drm_clearkey_parse(json, strlen(json), keys, 4, &count) == BACCUS_DRM_OK && count == 1, "clearkey JWK parse rc");
        check(keys[0].kid_len == 16 && keys[0].kid[0] == 0 && keys[0].kid[15] == 15, "clearkey kid decoded");
        check(keys[0].key[0] == 16 && keys[0].key[15] == 31, "clearkey key decoded");
        check(baccus_drm_clearkey_parse("{\"keys\":[]}", 11, keys, 4, &count) == BACCUS_DRM_ERR_FORMAT, "clearkey empty rejected");
        check(baccus_drm_clearkey_parse("{\"kid\":\"!!\",\"k\":\"EBESExQVFhcYGRobHB0eHw\"}", 42, keys, 4, &count) == BACCUS_DRM_ERR_FORMAT, "clearkey invalid base64url rejected");
    }

    {
        unsigned char box[64];
        BaccusDrmPssh pssh;
        const BaccusDrmKeySystem *ks;
        memset(box, 0, sizeof(box));
        box[3] = 52;
        memcpy(box + 4, "pssh", 4);
        box[8] = 1;
        ks = baccus_drm_key_system_find("com.widevine.alpha");
        memcpy(box + 12, ks->system_id, 16);
        box[31] = 1;
        for (i = 0; i < 16; i++) box[32 + i] = (unsigned char)(0xf0 + i);
        check(baccus_drm_pssh_parse(box, 52, &pssh) == BACCUS_DRM_OK, "pssh v1 parse rc");
        check(pssh.kid_count == 1 && pssh.kids[0][0] == 0xf0 && pssh.data_len == 0, "pssh v1 kid extracted");
        check(baccus_drm_key_system_find_by_system_id(pssh.system_id) == ks, "pssh system id resolves to Widevine");
        box[7] = 'x';
        check(baccus_drm_pssh_parse(box, 52, &pssh) == BACCUS_DRM_ERR_FORMAT, "pssh bad type rejected");
    }

    check(baccus_drm_key_system_count() == 6, "registry count");
    check(baccus_drm_key_system_find("org.w3.clearkey") != NULL, "registry clearkey");
    check(baccus_drm_key_system_find("com.wiseplay.drm") == baccus_drm_key_system_find("com.huawei.wiseplay"), "registry ChinaDRM alias");
    check(baccus_drm_key_system_find("app.kyrokageame.baccus.drm") != NULL, "registry baccus drm");
    check(baccus_drm_key_system_find("com.example.unknown") == NULL, "registry unknown rejected");
    check(baccus_drm_key_system_supports("org.w3.clearkey", BACCUS_DRM_SCHEME_CENC, BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_ROBUSTNESS_SW) == 1, "supports clearkey cenc temporary");
    check(baccus_drm_key_system_supports("org.w3.clearkey", BACCUS_DRM_SCHEME_CENC, BACCUS_DRM_SESSION_PERSISTENT_LICENSE, BACCUS_DRM_ROBUSTNESS_SW) == 0, "supports clearkey persistent denied");
    check(baccus_drm_key_system_supports("com.apple.fps", BACCUS_DRM_SCHEME_CENC, BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_ROBUSTNESS_SW) == 0, "supports fairplay cenc denied");
    check(baccus_drm_key_system_supports("com.apple.fps", BACCUS_DRM_SCHEME_CBCS, BACCUS_DRM_SESSION_TEMPORARY, BACCUS_DRM_ROBUSTNESS_HW_ALL) == 1, "supports fairplay cbcs bridge");
    check(baccus_drm_key_system_supports("app.kyrokageame.baccus.drm", BACCUS_DRM_SCHEME_CBCS, BACCUS_DRM_SESSION_PERSISTENT_LICENSE, BACCUS_DRM_ROBUSTNESS_HW_CRYPTO) == 0, "supports baccus HW robustness denied");
    check((baccus_drm_key_system_find("com.widevine.alpha")->caps & BACCUS_DRM_CAP_BRIDGE_ONLY) != 0, "widevine marked bridge only");
    check((baccus_drm_key_system_find("org.w3.clearkey")->caps & BACCUS_DRM_CAP_DECRYPT_IN_CORE) != 0, "clearkey marked decrypt in core");

    {
        HostCapture capture;
        BaccusGmpHost host;
        BaccusGmpCdm cdm;
        unsigned char box[64];
        char session_id[16];
        const BaccusDrmKeySystem *ks = baccus_drm_key_system_find("org.w3.clearkey");
        const char *jwk = "{\"keys\":[{\"kty\":\"oct\",\"kid\":\"AAECAwQFBgcICQoLDA0ODw\",\"k\":\"EBESExQVFhcYGRobHB0eHw\"}],\"type\":\"temporary\"}";
        unsigned char sample[32], encrypted[32], decrypted[32], kid[16], content_key[16];
        BaccusGmpEncryptedBuffer buffer;
        memset(&capture, 0, sizeof(capture));
        memset(&host, 0, sizeof(host));
        host.ctx = &capture;
        host.on_session_message = capture_message;
        host.on_keys_change = capture_keys;
        host.on_expiration_change = capture_expiration;
        check(baccus_gmp_cdm_create("com.widevine.alpha", &host, NULL, &cdm) == BACCUS_DRM_ERR_UNSUPPORTED, "gmp bridge-only key system refused");
        check(baccus_gmp_cdm_create("org.w3.clearkey", &host, NULL, &cdm) == BACCUS_DRM_OK, "gmp clearkey create rc");
        check(baccus_gmp_cdm_initialize(&cdm, 0, 0, 0) == BACCUS_DRM_OK, "gmp initialize rc");
        memset(box, 0, sizeof(box));
        box[3] = 52;
        memcpy(box + 4, "pssh", 4);
        box[8] = 1;
        memcpy(box + 12, ks->system_id, 16);
        box[31] = 1;
        for (i = 0; i < 16; i++) box[32 + i] = (unsigned char)i;
        check(baccus_gmp_cdm_create_session_and_generate_request(
                  &cdm, BACCUS_GMP_SESSION_TEMPORARY, BACCUS_GMP_INIT_DATA_CENC,
                  box, 52, session_id, sizeof(session_id)) == BACCUS_DRM_OK, "gmp clearkey session rc");
        check(capture.message_type == BACCUS_GMP_MESSAGE_LICENSE_REQUEST &&
              capture.message_len > 0 &&
              strstr((const char *)capture.message, "AAECAwQFBgcICQoLDA0ODw") != NULL, "gmp clearkey license request carries kid");
        check(baccus_gmp_cdm_update_session(&cdm, session_id,
                                            (const unsigned char *)jwk, strlen(jwk)) == BACCUS_DRM_OK, "gmp clearkey update rc");
        check(capture.keys_change_count == 1 && capture.last_key_status == BACCUS_GMP_KEY_USABLE, "gmp clearkey key usable");
        for (i = 0; i < 16; i++) { kid[i] = (unsigned char)i; content_key[i] = (unsigned char)(16 + i); }
        for (i = 0; i < 32; i++) sample[i] = (unsigned char)(i * 3 + 1);
        unhex("000102030405060708090a0b0c0d0e0f", iv);
        baccus_drm_cenc_crypt(content_key, iv, 16, sample, encrypted, 32, NULL, 0);
        memset(&buffer, 0, sizeof(buffer));
        buffer.data = encrypted;
        buffer.data_len = 32;
        buffer.key_id = kid;
        buffer.key_id_len = 16;
        buffer.iv = iv;
        buffer.iv_len = 16;
        buffer.scheme = BACCUS_DRM_SCHEME_CENC;
        check(baccus_gmp_cdm_decrypt(&cdm, &buffer, decrypted) == BACCUS_GMP_DECRYPT_SUCCESS &&
              memcmp(decrypted, sample, 32) == 0, "gmp clearkey decrypt sample");
        kid[0] ^= 1;
        check(baccus_gmp_cdm_decrypt(&cdm, &buffer, decrypted) == BACCUS_GMP_DECRYPT_NO_KEY, "gmp unknown kid has no key");
        kid[0] ^= 1;
        check(baccus_gmp_cdm_remove_session(&cdm, session_id) == BACCUS_DRM_OK &&
              capture.last_key_status == BACCUS_GMP_KEY_RELEASED, "gmp remove session releases key");
        check(baccus_gmp_cdm_decrypt(&cdm, &buffer, decrypted) == BACCUS_GMP_DECRYPT_NO_KEY, "gmp decrypt after remove has no key");
        baccus_gmp_cdm_destroy(&cdm);
    }

    {
        HostCapture capture;
        BaccusGmpHost host;
        BaccusGmpCdm cdm;
        unsigned char kek[16], issuer_key[32], device_id[16], content_key[16];
        unsigned char license[BACCUS_DRM_LICENSE_LEN];
        unsigned char box[64];
        char session_id[16];
        const BaccusDrmKeySystem *ks = baccus_drm_key_system_find("app.kyrokageame.baccus.drm");
        BaccusDrmSoftwareDevice dev_storage;
        BaccusDrmDevice device;
        BaccusDrmLicenseInfo info;
        unsigned char sample[32], encrypted[32], decrypted[32];
        BaccusGmpEncryptedBuffer buffer;
        for (i = 0; i < 16; i++) { kek[i] = (unsigned char)(0x40 + i); device_id[i] = (unsigned char)(0x60 + i); content_key[i] = (unsigned char)(0x80 + i); }
        for (i = 0; i < 32; i++) issuer_key[i] = (unsigned char)(0xa0 + i);
        baccus_drm_software_device_init(&dev_storage, kek, issuer_key, device_id, &device);
        memset(&capture, 0, sizeof(capture));
        memset(&host, 0, sizeof(host));
        host.ctx = &capture;
        host.on_session_message = capture_message;
        host.on_keys_change = capture_keys;
        host.on_expiration_change = capture_expiration;
        check(baccus_gmp_cdm_create("app.kyrokageame.baccus.drm", &host, &device, &cdm) == BACCUS_DRM_OK, "gmp baccus create rc");
        baccus_gmp_cdm_initialize(&cdm, 1, 1, 0);
        baccus_gmp_cdm_set_time(&cdm, 1500);
        memset(box, 0, sizeof(box));
        box[3] = 52;
        memcpy(box + 4, "pssh", 4);
        box[8] = 1;
        memcpy(box + 12, ks->system_id, 16);
        box[31] = 1;
        for (i = 0; i < 16; i++) box[32 + i] = (unsigned char)i;
        check(baccus_gmp_cdm_create_session_and_generate_request(
                  &cdm, BACCUS_GMP_SESSION_PERSISTENT_LICENSE, BACCUS_GMP_INIT_DATA_CENC,
                  box, 52, session_id, sizeof(session_id)) == BACCUS_DRM_OK, "gmp baccus persistent session rc");
        check(capture.message_len == 21 && memcmp(capture.message, "BDR1", 4) == 0 &&
              capture.message[4] == 1 && capture.message[5] == 0, "gmp baccus license request format");
        memset(&info, 0, sizeof(info));
        for (i = 0; i < 16; i++) { info.kid[i] = (unsigned char)i; info.license_id[i] = (unsigned char)(0x20 + i); }
        memcpy(info.device_id, device_id, 16);
        info.not_before = 1000;
        info.expires = 2000;
        info.policy_flags = BACCUS_DRM_POLICY_PERSISTENT;
        info.scheme = BACCUS_DRM_SCHEME_CBCS;
        check(baccus_drm_license_issue(&device, &info, content_key, license) == BACCUS_DRM_OK, "gmp baccus license issue rc");
        check(baccus_gmp_cdm_update_session(&cdm, session_id, license, sizeof(license)) == BACCUS_DRM_OK, "gmp baccus update rc");
        check(capture.last_key_status == BACCUS_GMP_KEY_USABLE && capture.last_expiration == 2000, "gmp baccus key usable with expiration");
        for (i = 0; i < 32; i++) sample[i] = (unsigned char)(i * 5 + 2);
        unhex("000102030405060708090a0b0c0d0e0f", iv);
        baccus_drm_cbcs_encrypt(content_key, iv, 16, 1, 9, sample, encrypted, 32, NULL, 0);
        memset(&buffer, 0, sizeof(buffer));
        buffer.data = encrypted;
        buffer.data_len = 32;
        buffer.key_id = info.kid;
        buffer.key_id_len = 16;
        buffer.iv = iv;
        buffer.iv_len = 16;
        buffer.scheme = BACCUS_DRM_SCHEME_CBCS;
        buffer.crypt_byte_block = 1;
        buffer.skip_byte_block = 9;
        check(baccus_gmp_cdm_decrypt(&cdm, &buffer, decrypted) == BACCUS_GMP_DECRYPT_SUCCESS &&
              memcmp(decrypted, sample, 32) == 0, "gmp baccus cbcs decrypt sample");
        baccus_gmp_cdm_set_time(&cdm, 2000);
        check(baccus_gmp_cdm_decrypt(&cdm, &buffer, decrypted) == BACCUS_GMP_DECRYPT_NO_KEY &&
              capture.last_key_status == BACCUS_GMP_KEY_EXPIRED, "gmp expired key refused at decrypt");
        check(baccus_gmp_cdm_close_session(&cdm, session_id) == BACCUS_DRM_OK, "gmp close session rc");
        baccus_gmp_cdm_destroy(&cdm);
    }

    {
        char encoded[32];
        size_t encoded_len = 0;
        unsigned char raw[16];
        for (i = 0; i < 16; i++) raw[i] = (unsigned char)i;
        check(baccus_drm_base64url_encode(raw, 16, encoded, sizeof(encoded), &encoded_len) == BACCUS_DRM_OK &&
              strcmp(encoded, "AAECAwQFBgcICQoLDA0ODw") == 0, "base64url encode");
    }

    printf("key systems: %d\n", baccus_drm_key_system_count());
    for (i = 0; i < baccus_drm_key_system_count(); i++) {
        const BaccusDrmKeySystem *ks = baccus_drm_key_system_at(i);
        printf("%s | %s | schemes=%s%s | caps=0x%x | max_robustness=%d | %s\n",
               ks->key_system, ks->name,
               (ks->schemes & BACCUS_DRM_SCHEME_CENC) ? "cenc " : "",
               (ks->schemes & BACCUS_DRM_SCHEME_CBCS) ? "cbcs" : "",
               ks->caps, ks->max_robustness, ks->license_format);
    }
    printf("checks: %d, failures: %d\n", checks, failures);
    return failures == 0 ? 0 : 1;
}
