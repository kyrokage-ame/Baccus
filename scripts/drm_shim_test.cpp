#include "../core/drm/baccus_drm.h"
#include "../core/drm/gmp_shim/baccus_cdm_abi.h"
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <dlfcn.h>
#include <string>
#include <vector>

using namespace baccus_cdm;

static int checks = 0;
static int failures = 0;

static void check(bool condition, const char *name) {
    checks++;
    if (!condition) {
        failures++;
        std::printf("FAIL %s\n", name);
    }
}

class MockBuffer : public Buffer {
public:
    explicit MockBuffer(uint32_t capacity) : data_(capacity), size_(0) {}
    void Destroy() override { delete this; }
    uint32_t Capacity() const override { return (uint32_t)data_.size(); }
    uint8_t *Data() override { return data_.data(); }
    void SetSize(uint32_t size) override { size_ = size; }
    uint32_t Size() const override { return size_; }

private:
    std::vector<uint8_t> data_;
    uint32_t size_;
};

class MockBlock : public DecryptedBlock {
public:
    MockBlock() : buffer_(nullptr), timestamp_(0) {}
    ~MockBlock() override {
        if (buffer_) buffer_->Destroy();
    }
    void SetDecryptedBuffer(Buffer *buffer) override { buffer_ = buffer; }
    Buffer *DecryptedBuffer() override { return buffer_; }
    void SetTimestamp(int64_t timestamp) override { timestamp_ = timestamp; }
    int64_t Timestamp() const override { return timestamp_; }

private:
    Buffer *buffer_;
    int64_t timestamp_;
};

struct MockHost : public Host_10 {
    bool initialized = false;
    double wall_time = 1700000000.0;
    std::vector<std::string> events;
    std::string new_session_id;
    std::string message;
    int message_type = -1;
    int keys_change_count = 0;
    int last_key_status = -1;
    bool last_has_usable = false;
    double last_expiration = -1;
    int resolved_count = 0;
    int rejected_count = 0;
    int last_exception = -1;
    int key_status_resolved = -1;
    int closed_count = 0;

    Buffer *Allocate(uint32_t capacity) override { return new MockBuffer(capacity); }
    void SetTimer(int64_t, void *) override {}
    Time GetCurrentWallTime() override { return wall_time; }
    void OnInitialized(bool success) override {
        initialized = success;
        events.push_back("initialized");
    }
    void OnResolveKeyStatusPromise(uint32_t, KeyStatus key_status) override {
        key_status_resolved = (int)key_status;
        events.push_back("key-status");
    }
    void OnResolveNewSessionPromise(uint32_t, const char *session_id,
                                    uint32_t session_id_size) override {
        new_session_id.assign(session_id, session_id_size);
        events.push_back("new-session");
    }
    void OnResolvePromise(uint32_t) override {
        resolved_count++;
        events.push_back("resolve");
    }
    void OnRejectPromise(uint32_t, Exception exception, uint32_t, const char *,
                         uint32_t) override {
        rejected_count++;
        last_exception = (int)exception;
        events.push_back("reject");
    }
    void OnSessionMessage(const char *, uint32_t, MessageType type, const char *msg,
                          uint32_t msg_size) override {
        message_type = (int)type;
        message.assign(msg, msg_size);
        events.push_back("message");
    }
    void OnSessionKeysChange(const char *, uint32_t, bool has_usable,
                             const KeyInformation *keys, uint32_t count) override {
        keys_change_count += (int)count;
        if (count > 0) last_key_status = (int)keys[0].status;
        last_has_usable = has_usable;
        events.push_back("keys-change");
    }
    void OnExpirationChange(const char *, uint32_t, Time expiry) override {
        last_expiration = expiry;
        events.push_back("expiration");
    }
    void OnSessionClosed(const char *, uint32_t) override {
        closed_count++;
        events.push_back("closed");
    }
    void SendPlatformChallenge(const char *, uint32_t, const char *, uint32_t) override {}
    void EnableOutputProtection(uint32_t) override {}
    void QueryOutputProtectionStatus() override {}
    void OnDeferredInitializationDone(StreamType, Status) override {}
    FileIO *CreateFileIO(FileIOClient *) override { return nullptr; }
    void RequestStorageId(uint32_t) override {}
};

static void *get_host(int version, void *user_data) {
    if (version != Host_10::kVersion) return nullptr;
    return user_data;
}

typedef void (*InitModuleFn)();
typedef void *(*CreateFn)(int, const char *, uint32_t, BaccusGetCdmHostFunc, void *);
typedef const char *(*VersionFn)();

static size_t build_pssh(const char *key_system, const unsigned char kid[16],
                         unsigned char box[64]) {
    const BaccusDrmKeySystem *ks = baccus_drm_key_system_find(key_system);
    std::memset(box, 0, 64);
    box[3] = 52;
    std::memcpy(box + 4, "pssh", 4);
    box[8] = 1;
    std::memcpy(box + 12, ks->system_id, 16);
    box[31] = 1;
    std::memcpy(box + 32, kid, 16);
    return 52;
}

static int event_index(const MockHost &host, const char *name) {
    for (size_t i = 0; i < host.events.size(); i++) {
        if (host.events[i] == name) return (int)i;
    }
    return -1;
}

int main(int argc, char **argv) {
    const char *so_path = argc > 1 ? argv[1] : "libbaccus-drm.so";
    void *lib = dlopen(so_path, RTLD_NOW);
    check(lib != nullptr, "dlopen shim");
    if (!lib) {
        std::printf("dlerror: %s\nchecks: %d, failures: %d\n", dlerror(), checks, failures);
        return 1;
    }
    InitModuleFn init_module = (InitModuleFn)dlsym(lib, "InitializeCdmModule_4");
    InitModuleFn deinit_module = (InitModuleFn)dlsym(lib, "DeinitializeCdmModule");
    CreateFn create = (CreateFn)dlsym(lib, "CreateCdmInstance");
    VersionFn version = (VersionFn)dlsym(lib, "GetCdmVersion");
    check(init_module != nullptr, "export InitializeCdmModule_4");
    check(deinit_module != nullptr, "export DeinitializeCdmModule");
    check(create != nullptr, "export CreateCdmInstance");
    check(version != nullptr && std::strcmp(version(), "1.0") == 0, "GetCdmVersion 1.0");
    if (!init_module || !create) return 1;
    init_module();

    unsigned char kid[16], content_key[16], iv[16];
    for (int i = 0; i < 16; i++) {
        kid[i] = (unsigned char)i;
        content_key[i] = (unsigned char)(16 + i);
        iv[i] = (unsigned char)i;
    }

    {
        MockHost host;
        void *instance = create(11, "org.w3.clearkey", 15, get_host, &host);
        check(instance == nullptr, "interface version 11 refused");
        instance = create(10, "com.widevine.alpha", 18, get_host, &host);
        check(instance == nullptr, "widevine bridge-only refused");
        instance = create(10, "com.microsoft.playready", 23, get_host, &host);
        check(instance == nullptr, "playready bridge-only refused");
        instance = create(10, "com.apple.fps", 13, get_host, &host);
        check(instance == nullptr, "fairplay bridge-only refused");
        instance = create(10, "com.example.unknown", 19, get_host, &host);
        check(instance == nullptr, "unknown key system refused");
    }

    {
        MockHost host;
        ContentDecryptionModule_10 *cdm = (ContentDecryptionModule_10 *)create(
            10, "org.w3.clearkey", 15, get_host, &host);
        check(cdm != nullptr, "clearkey instance created");
        cdm->Initialize(false, false, false);
        check(host.initialized, "clearkey OnInitialized");
        Policy policy;
        policy.min_hdcp_version = kHdcpVersionNone;
        cdm->GetStatusForPolicy(1, policy);
        check(host.key_status_resolved == kUsable, "policy without HDCP usable");
        policy.min_hdcp_version = kHdcpVersion2_2;
        cdm->GetStatusForPolicy(2, policy);
        check(host.key_status_resolved == kOutputRestricted, "policy with HDCP restricted");
        cdm->SetServerCertificate(3, kid, 16);
        check(host.rejected_count == 1 &&
                  host.last_exception == kExceptionNotSupportedError,
              "server certificate rejected not-supported");

        unsigned char box[64];
        size_t box_len = build_pssh("org.w3.clearkey", kid, box);
        cdm->CreateSessionAndGenerateRequest(4, kTemporary, kCencInitData, box,
                                             (uint32_t)box_len);
        check(!host.new_session_id.empty(), "clearkey session id resolved");
        check(event_index(host, "new-session") >= 0 &&
                  event_index(host, "new-session") < event_index(host, "message"),
              "new-session resolved before license request");
        check(host.message_type == kLicenseRequest &&
                  host.message.find("AAECAwQFBgcICQoLDA0ODw") != std::string::npos,
              "clearkey license request carries kid");
        std::string session_id = host.new_session_id;

        unsigned char sample[44], encrypted[44];
        for (int i = 0; i < 44; i++) sample[i] = (unsigned char)(i * 3 + 1);
        BaccusDrmSubsample subs[3] = {{4, 20}, {4, 12}, {4, 0}};
        baccus_drm_cenc_crypt(content_key, iv, 16, sample, encrypted, 44, subs, 3);
        SubsampleEntry cdm_subs[3] = {{4, 20}, {4, 12}, {4, 0}};
        InputBuffer_2 input;
        std::memset(&input, 0, sizeof(input));
        input.data = encrypted;
        input.data_size = 44;
        input.encryption_scheme = kCenc;
        input.key_id = kid;
        input.key_id_size = 16;
        input.iv = iv;
        input.iv_size = 16;
        input.subsamples = cdm_subs;
        input.num_subsamples = 3;
        input.timestamp = 123456;
        {
            MockBlock block;
            check(cdm->Decrypt(input, &block) == kNoKey, "decrypt before license has no key");
        }

        const char *jwk =
            "{\"keys\":[{\"kty\":\"oct\",\"kid\":\"AAECAwQFBgcICQoLDA0ODw\","
            "\"k\":\"EBESExQVFhcYGRobHB0eHw\"}],\"type\":\"temporary\"}";
        int events_before = (int)host.events.size();
        cdm->UpdateSession(5, session_id.data(), (uint32_t)session_id.size(),
                           (const uint8_t *)jwk, (uint32_t)std::strlen(jwk));
        check(host.keys_change_count == 1 && host.last_key_status == kUsable &&
                  host.last_has_usable,
              "clearkey key usable after JWK update");
        check(event_index(host, "keys-change") >= events_before &&
                  host.events.back() == "resolve",
              "keys-change delivered before update resolve");

        {
            MockBlock block;
            check(cdm->Decrypt(input, &block) == kSuccess, "cenc decrypt status");
            check(block.DecryptedBuffer() != nullptr &&
                      block.DecryptedBuffer()->Size() == 44 &&
                      std::memcmp(block.DecryptedBuffer()->Data(), sample, 44) == 0,
                  "cenc subsample decrypt roundtrip");
            check(block.Timestamp() == 123456, "decrypt timestamp passed through");
        }
        {
            unsigned char plain[16], cipher[16];
            for (int i = 0; i < 16; i++) plain[i] = (unsigned char)(0xa0 + i);
            baccus_drm_cbcs_encrypt(content_key, iv, 16, 1, 0, plain, cipher, 16, nullptr, 0);
            InputBuffer_2 cbcs_input;
            std::memset(&cbcs_input, 0, sizeof(cbcs_input));
            cbcs_input.data = cipher;
            cbcs_input.data_size = 16;
            cbcs_input.encryption_scheme = kCbcs;
            cbcs_input.key_id = kid;
            cbcs_input.key_id_size = 16;
            cbcs_input.iv = iv;
            cbcs_input.iv_size = 16;
            cbcs_input.pattern.crypt_byte_block = 1;
            cbcs_input.pattern.skip_byte_block = 0;
            MockBlock block;
            check(cdm->Decrypt(cbcs_input, &block) == kSuccess &&
                      std::memcmp(block.DecryptedBuffer()->Data(), plain, 16) == 0,
                  "cbcs decrypt roundtrip");
        }
        {
            InputBuffer_2 clear_input;
            std::memset(&clear_input, 0, sizeof(clear_input));
            clear_input.data = sample;
            clear_input.data_size = 44;
            clear_input.encryption_scheme = kUnencrypted;
            MockBlock block;
            check(cdm->Decrypt(clear_input, &block) == kSuccess &&
                      std::memcmp(block.DecryptedBuffer()->Data(), sample, 44) == 0,
                  "unencrypted buffer copied through");
        }

        AudioDecoderConfig_2 audio_config;
        std::memset(&audio_config, 0, sizeof(audio_config));
        check(cdm->InitializeAudioDecoder(audio_config) == kInitializationError,
              "audio decoder init refused decrypt-only");
        VideoDecoderConfig_2 video_config;
        std::memset(&video_config, 0, sizeof(video_config));
        check(cdm->InitializeVideoDecoder(video_config) == kInitializationError,
              "video decoder init refused decrypt-only");
        check(cdm->DecryptAndDecodeFrame(input, nullptr) == kDecodeError,
              "decrypt-and-decode frame refused");
        check(cdm->DecryptAndDecodeSamples(input, nullptr) == kDecodeError,
              "decrypt-and-decode samples refused");

        cdm->LoadSession(6, kPersistentLicense, session_id.data(),
                         (uint32_t)session_id.size());
        check(host.last_exception == kExceptionNotSupportedError,
              "load session rejected not-supported");

        cdm->RemoveSession(7, session_id.data(), (uint32_t)session_id.size());
        check(host.last_key_status == kReleased, "remove session releases key");
        {
            MockBlock block;
            check(cdm->Decrypt(input, &block) == kNoKey, "decrypt after remove has no key");
        }

        host.new_session_id.clear();
        cdm->CreateSessionAndGenerateRequest(8, kTemporary, kCencInitData, box,
                                             (uint32_t)box_len);
        std::string second_id = host.new_session_id;
        check(!second_id.empty() && second_id != session_id, "second session id distinct");
        cdm->CloseSession(9, second_id.data(), (uint32_t)second_id.size());
        check(host.closed_count == 1, "close session reports OnSessionClosed");
        cdm->Destroy();
    }

    unsigned char kek[16], issuer_key[32], device_id[16], wrapped_key[16];
    for (int i = 0; i < 16; i++) {
        kek[i] = (unsigned char)(0x40 + i);
        device_id[i] = (unsigned char)(0x60 + i);
        wrapped_key[i] = (unsigned char)(0x80 + i);
    }
    for (int i = 0; i < 32; i++) issuer_key[i] = (unsigned char)(0xa0 + i);
    BaccusDrmSoftwareDevice dev_storage;
    BaccusDrmDevice device;
    baccus_drm_software_device_init(&dev_storage, kek, issuer_key, device_id, &device);
    BaccusDrmLicenseInfo info;
    std::memset(&info, 0, sizeof(info));
    std::memcpy(info.kid, kid, 16);
    for (int i = 0; i < 16; i++) info.license_id[i] = (unsigned char)(0x20 + i);
    std::memcpy(info.device_id, device_id, 16);
    info.not_before = 1699990000ULL;
    info.expires = 1700003600ULL;
    info.policy_flags = BACCUS_DRM_POLICY_PERSISTENT;
    info.scheme = BACCUS_DRM_SCHEME_CBCS;
    unsigned char license[BACCUS_DRM_LICENSE_LEN];
    check(baccus_drm_license_issue(&device, &info, wrapped_key, license) == BACCUS_DRM_OK,
          "wrapped license issued for shim test");

    {
        MockHost host;
        ContentDecryptionModule_10 *cdm = (ContentDecryptionModule_10 *)create(
            10, "app.kyrokageame.baccus.drm", 27, get_host, &host);
        check(cdm != nullptr, "baccus drm instance created without provisioning");
        cdm->Initialize(true, true, false);
        unsigned char box[64];
        size_t box_len = build_pssh("app.kyrokageame.baccus.drm", kid, box);
        cdm->CreateSessionAndGenerateRequest(1, kPersistentLicense, kCencInitData, box,
                                             (uint32_t)box_len);
        check(host.message.size() == 21 && host.message.compare(0, 4, "BDR1") == 0,
              "baccus license request format");
        std::string session_id = host.new_session_id;
        cdm->UpdateSession(2, session_id.data(), (uint32_t)session_id.size(), license,
                           sizeof(license));
        check(host.rejected_count == 1, "wrapped license rejected without provisioning");
        cdm->Destroy();
    }

    setenv("BACCUS_DRM_KEK_HEX", "404142434445464748494a4b4c4d4e4f", 1);
    setenv("BACCUS_DRM_ISSUER_KEY_HEX",
           "a0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebf", 1);
    setenv("BACCUS_DRM_DEVICE_ID_HEX", "606162636465666768696a6b6c6d6e6f", 1);
    {
        MockHost host;
        ContentDecryptionModule_10 *cdm = (ContentDecryptionModule_10 *)create(
            10, "app.kyrokageame.baccus.drm", 27, get_host, &host);
        check(cdm != nullptr, "baccus drm instance created with provisioning");
        cdm->Initialize(true, true, false);
        unsigned char box[64];
        size_t box_len = build_pssh("app.kyrokageame.baccus.drm", kid, box);
        cdm->CreateSessionAndGenerateRequest(1, kPersistentLicense, kCencInitData, box,
                                             (uint32_t)box_len);
        std::string session_id = host.new_session_id;
        check(!session_id.empty(), "baccus persistent session resolved");
        cdm->UpdateSession(2, session_id.data(), (uint32_t)session_id.size(), license,
                           sizeof(license));
        check(host.keys_change_count == 1 && host.last_key_status == kUsable,
              "wrapped license key usable");
        check(host.last_expiration == 1700003600.0, "expiration change reported");

        unsigned char sample[176], encrypted[176];
        for (int i = 0; i < 176; i++) sample[i] = (unsigned char)(i * 7 + 3);
        BaccusDrmSubsample subs[2] = {{8, 80}, {8, 80}};
        baccus_drm_cbcs_encrypt(wrapped_key, iv, 16, 1, 9, sample, encrypted, 176, subs, 2);
        SubsampleEntry cdm_subs[2] = {{8, 80}, {8, 80}};
        InputBuffer_2 input;
        std::memset(&input, 0, sizeof(input));
        input.data = encrypted;
        input.data_size = 176;
        input.encryption_scheme = kCbcs;
        input.key_id = kid;
        input.key_id_size = 16;
        input.iv = iv;
        input.iv_size = 16;
        input.subsamples = cdm_subs;
        input.num_subsamples = 2;
        input.pattern.crypt_byte_block = 1;
        input.pattern.skip_byte_block = 9;
        {
            MockBlock block;
            check(cdm->Decrypt(input, &block) == kSuccess &&
                      std::memcmp(block.DecryptedBuffer()->Data(), sample, 176) == 0,
                  "cbcs pattern subsample decrypt roundtrip");
        }

        unsigned char tampered[BACCUS_DRM_LICENSE_LEN];
        std::memcpy(tampered, license, sizeof(tampered));
        tampered[110] ^= 1;
        host.new_session_id.clear();
        cdm->CreateSessionAndGenerateRequest(3, kTemporary, kCencInitData, box,
                                             (uint32_t)box_len);
        std::string tamper_id = host.new_session_id;
        int rejected_before = host.rejected_count;
        cdm->UpdateSession(4, tamper_id.data(), (uint32_t)tamper_id.size(), tampered,
                           sizeof(tampered));
        check(host.rejected_count == rejected_before + 1, "tampered wrapped license rejected");
        cdm->CloseSession(5, tamper_id.data(), (uint32_t)tamper_id.size());
        cdm->CloseSession(6, session_id.data(), (uint32_t)session_id.size());
        check(host.closed_count == 2, "baccus sessions closed");
        cdm->Destroy();
    }
    unsetenv("BACCUS_DRM_KEK_HEX");
    unsetenv("BACCUS_DRM_ISSUER_KEY_HEX");
    unsetenv("BACCUS_DRM_DEVICE_ID_HEX");

    if (deinit_module) deinit_module();
    dlclose(lib);
    std::printf("checks: %d, failures: %d\n", checks, failures);
    return failures == 0 ? 0 : 1;
}
