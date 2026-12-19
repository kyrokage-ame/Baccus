#include "baccus_cdm_abi.h"
#include "../baccus_gmp_cdm.h"
#include <cstdlib>
#include <cstring>
#include <limits>

namespace {

using namespace baccus_cdm;

struct QueuedEvent {
    int kind;
    char session_id[BACCUS_GMP_SESSION_ID_LEN];
    int code;
    unsigned char *data;
    size_t data_len;
    unsigned long long expires;
};

enum {
    kEventMessage = 1,
    kEventKeysChange = 2,
    kEventExpiration = 3
};

bool ParseHex(const char *text, unsigned char *out, size_t out_len) {
    size_t i;
    if (!text || std::strlen(text) != out_len * 2) return false;
    for (i = 0; i < out_len; i++) {
        int hi, lo;
        char a = text[i * 2], b = text[i * 2 + 1];
        hi = (a >= '0' && a <= '9') ? a - '0' : (a >= 'a' && a <= 'f') ? a - 'a' + 10
             : (a >= 'A' && a <= 'F') ? a - 'A' + 10 : -1;
        lo = (b >= '0' && b <= '9') ? b - '0' : (b >= 'a' && b <= 'f') ? b - 'a' + 10
             : (b >= 'A' && b <= 'F') ? b - 'A' + 10 : -1;
        if (hi < 0 || lo < 0) return false;
        out[i] = (unsigned char)(hi * 16 + lo);
    }
    return true;
}

class BaccusCdm : public ContentDecryptionModule_10 {
public:
    BaccusCdm(Host_10 *host) : host_(host), defer_(false), queue_(nullptr),
                               queue_count_(0), queue_cap_(0), has_device_(false) {
        std::memset(&cdm_, 0, sizeof(cdm_));
        std::memset(&device_, 0, sizeof(device_));
        std::memset(&software_device_, 0, sizeof(software_device_));
    }

    ~BaccusCdm() override {
        ClearQueue();
        baccus_gmp_cdm_destroy(&cdm_);
        baccus_drm_wipe(&software_device_, sizeof(software_device_));
        baccus_drm_wipe(&device_, sizeof(device_));
    }

    bool Init(const char *key_system) {
        const char *kek_hex = std::getenv("BACCUS_DRM_KEK_HEX");
        const char *issuer_hex = std::getenv("BACCUS_DRM_ISSUER_KEY_HEX");
        const char *device_hex = std::getenv("BACCUS_DRM_DEVICE_ID_HEX");
        BaccusGmpHost host;
        if (kek_hex || issuer_hex || device_hex) {
            unsigned char kek[16], issuer_key[32], device_id[16];
            std::memset(device_id, 0, sizeof(device_id));
            if (!ParseHex(kek_hex, kek, sizeof(kek)) ||
                !ParseHex(issuer_hex, issuer_key, sizeof(issuer_key)) ||
                (device_hex && !ParseHex(device_hex, device_id, sizeof(device_id)))) {
                baccus_drm_wipe(kek, sizeof(kek));
                baccus_drm_wipe(issuer_key, sizeof(issuer_key));
                return false;
            }
            baccus_drm_software_device_init(&software_device_, kek, issuer_key, device_id,
                                            &device_);
            baccus_drm_wipe(kek, sizeof(kek));
            baccus_drm_wipe(issuer_key, sizeof(issuer_key));
            has_device_ = true;
        }
        std::memset(&host, 0, sizeof(host));
        host.ctx = this;
        host.on_session_message = &BaccusCdm::OnLayerMessage;
        host.on_keys_change = &BaccusCdm::OnLayerKeysChange;
        host.on_expiration_change = &BaccusCdm::OnLayerExpiration;
        return baccus_gmp_cdm_create(key_system, &host, has_device_ ? &device_ : nullptr,
                                     &cdm_) == BACCUS_DRM_OK;
    }

    void Initialize(bool allow_distinctive_identifier, bool allow_persistent_state,
                    bool use_hw_secure_codecs) override {
        SyncTime();
        baccus_gmp_cdm_initialize(&cdm_, allow_distinctive_identifier ? 1 : 0,
                                  allow_persistent_state ? 1 : 0,
                                  use_hw_secure_codecs ? 1 : 0);
        host_->OnInitialized(true);
    }

    void GetStatusForPolicy(uint32_t promise_id, const Policy &policy) override {
        host_->OnResolveKeyStatusPromise(
            promise_id,
            policy.min_hdcp_version == kHdcpVersionNone ? kUsable : kOutputRestricted);
    }

    void SetServerCertificate(uint32_t promise_id, const uint8_t *, uint32_t) override {
        Reject(promise_id, kExceptionNotSupportedError, "server certificate not supported");
    }

    void CreateSessionAndGenerateRequest(uint32_t promise_id, SessionType session_type,
                                         InitDataType init_data_type, const uint8_t *init_data,
                                         uint32_t init_data_size) override {
        char session_id[BACCUS_GMP_SESSION_ID_LEN];
        int rc;
        SyncTime();
        defer_ = true;
        rc = baccus_gmp_cdm_create_session_and_generate_request(
            &cdm_, (int)session_type, (int)init_data_type, init_data, init_data_size,
            session_id, sizeof(session_id));
        defer_ = false;
        if (rc != BACCUS_DRM_OK) {
            ClearQueue();
            RejectRc(promise_id, rc);
            return;
        }
        host_->OnResolveNewSessionPromise(promise_id, session_id,
                                          (uint32_t)std::strlen(session_id));
        FlushQueue();
    }

    void LoadSession(uint32_t promise_id, SessionType, const char *, uint32_t) override {
        Reject(promise_id, kExceptionNotSupportedError, "persistent session load not supported");
    }

    void UpdateSession(uint32_t promise_id, const char *session_id, uint32_t session_id_size,
                       const uint8_t *response, uint32_t response_size) override {
        char id[BACCUS_GMP_SESSION_ID_LEN];
        int rc;
        if (!CopySessionId(session_id, session_id_size, id)) {
            Reject(promise_id, kExceptionTypeError, "invalid session id");
            return;
        }
        SyncTime();
        defer_ = true;
        rc = baccus_gmp_cdm_update_session(&cdm_, id, response, response_size);
        defer_ = false;
        if (rc != BACCUS_DRM_OK) {
            ClearQueue();
            RejectRc(promise_id, rc);
            return;
        }
        FlushQueue();
        host_->OnResolvePromise(promise_id);
    }

    void CloseSession(uint32_t promise_id, const char *session_id,
                      uint32_t session_id_size) override {
        char id[BACCUS_GMP_SESSION_ID_LEN];
        int rc;
        if (!CopySessionId(session_id, session_id_size, id)) {
            Reject(promise_id, kExceptionTypeError, "invalid session id");
            return;
        }
        rc = baccus_gmp_cdm_close_session(&cdm_, id);
        if (rc != BACCUS_DRM_OK) {
            RejectRc(promise_id, rc);
            return;
        }
        host_->OnSessionClosed(id, (uint32_t)std::strlen(id));
        host_->OnResolvePromise(promise_id);
    }

    void RemoveSession(uint32_t promise_id, const char *session_id,
                       uint32_t session_id_size) override {
        char id[BACCUS_GMP_SESSION_ID_LEN];
        int rc;
        if (!CopySessionId(session_id, session_id_size, id)) {
            Reject(promise_id, kExceptionTypeError, "invalid session id");
            return;
        }
        defer_ = true;
        rc = baccus_gmp_cdm_remove_session(&cdm_, id);
        defer_ = false;
        if (rc != BACCUS_DRM_OK) {
            ClearQueue();
            RejectRc(promise_id, rc);
            return;
        }
        FlushQueue();
        host_->OnResolvePromise(promise_id);
    }

    void TimerExpired(void *) override {}

    Status Decrypt(const InputBuffer_2 &input, DecryptedBlock *block) override {
        Buffer *buffer;
        BaccusGmpEncryptedBuffer encrypted;
        BaccusDrmSubsample stack_subsamples[64];
        BaccusDrmSubsample *subsamples = nullptr;
        uint32_t i;
        int rc;
        if (!block || (!input.data && input.data_size > 0)) return kDecryptError;
        buffer = host_->Allocate(input.data_size > 0 ? input.data_size : 1);
        if (!buffer || buffer->Capacity() < input.data_size) {
            if (buffer) buffer->Destroy();
            return kDecryptError;
        }
        if (input.encryption_scheme == kUnencrypted) {
            if (input.data_size > 0) std::memcpy(buffer->Data(), input.data, input.data_size);
            buffer->SetSize(input.data_size);
            block->SetDecryptedBuffer(buffer);
            block->SetTimestamp(input.timestamp);
            return kSuccess;
        }
        if (input.encryption_scheme != kCenc && input.encryption_scheme != kCbcs) {
            buffer->Destroy();
            return kDecryptError;
        }
        if (input.num_subsamples > 0) {
            if (!input.subsamples) {
                buffer->Destroy();
                return kDecryptError;
            }
            subsamples = input.num_subsamples <= 64
                             ? stack_subsamples
                             : new BaccusDrmSubsample[input.num_subsamples];
            for (i = 0; i < input.num_subsamples; i++) {
                subsamples[i].clear_bytes = input.subsamples[i].clear_bytes;
                subsamples[i].protected_bytes = input.subsamples[i].cipher_bytes;
            }
        }
        SyncTime();
        std::memset(&encrypted, 0, sizeof(encrypted));
        encrypted.data = input.data;
        encrypted.data_len = input.data_size;
        encrypted.key_id = input.key_id;
        encrypted.key_id_len = input.key_id_size;
        encrypted.iv = input.iv;
        encrypted.iv_len = input.iv_size;
        encrypted.subsamples = subsamples;
        encrypted.subsample_count = input.num_subsamples;
        encrypted.scheme = input.encryption_scheme == kCenc ? BACCUS_DRM_SCHEME_CENC
                                                             : BACCUS_DRM_SCHEME_CBCS;
        encrypted.crypt_byte_block = input.pattern.crypt_byte_block;
        encrypted.skip_byte_block = input.pattern.skip_byte_block;
        rc = baccus_gmp_cdm_decrypt(&cdm_, &encrypted, buffer->Data());
        if (subsamples && subsamples != stack_subsamples) delete[] subsamples;
        if (rc != BACCUS_GMP_DECRYPT_SUCCESS) {
            buffer->Destroy();
            return rc == BACCUS_GMP_DECRYPT_NO_KEY ? kNoKey : kDecryptError;
        }
        buffer->SetSize(input.data_size);
        block->SetDecryptedBuffer(buffer);
        block->SetTimestamp(input.timestamp);
        return kSuccess;
    }

    Status InitializeAudioDecoder(const AudioDecoderConfig_2 &) override {
        return kInitializationError;
    }

    Status InitializeVideoDecoder(const VideoDecoderConfig_2 &) override {
        return kInitializationError;
    }

    void DeinitializeDecoder(StreamType) override {}
    void ResetDecoder(StreamType) override {}

    Status DecryptAndDecodeFrame(const InputBuffer_2 &, VideoFrame *) override {
        return kDecodeError;
    }

    Status DecryptAndDecodeSamples(const InputBuffer_2 &, AudioFrames *) override {
        return kDecodeError;
    }

    void OnPlatformChallengeResponse(const PlatformChallengeResponse &) override {}
    void OnQueryOutputProtectionStatus(QueryResult, uint32_t, uint32_t) override {}
    void OnStorageId(uint32_t, const uint8_t *, uint32_t) override {}

    void Destroy() override { delete this; }

private:
    static bool CopySessionId(const char *session_id, uint32_t size,
                              char out[BACCUS_GMP_SESSION_ID_LEN]) {
        if (!session_id || size == 0 || size >= BACCUS_GMP_SESSION_ID_LEN) return false;
        std::memcpy(out, session_id, size);
        out[size] = '\0';
        return true;
    }

    void SyncTime() {
        Time now = host_->GetCurrentWallTime();
        if (now > 0) baccus_gmp_cdm_set_time(&cdm_, (unsigned long long)now);
    }

    void Reject(uint32_t promise_id, Exception exception, const char *message) {
        host_->OnRejectPromise(promise_id, exception, 0, message,
                               (uint32_t)std::strlen(message));
    }

    void RejectRc(uint32_t promise_id, int rc) {
        if (rc == BACCUS_DRM_ERR_UNSUPPORTED) {
            Reject(promise_id, kExceptionNotSupportedError, "not supported");
        } else if (rc == BACCUS_DRM_ERR_ARG || rc == BACCUS_DRM_ERR_FORMAT) {
            Reject(promise_id, kExceptionTypeError, "invalid argument or format");
        } else {
            Reject(promise_id, kExceptionInvalidStateError, "session operation failed");
        }
    }

    void Emit(const QueuedEvent &event) {
        uint32_t id_len = (uint32_t)std::strlen(event.session_id);
        if (event.kind == kEventMessage) {
            host_->OnSessionMessage(event.session_id, id_len, (MessageType)event.code,
                                    (const char *)event.data, (uint32_t)event.data_len);
        } else if (event.kind == kEventKeysChange) {
            KeyInformation info;
            info.key_id = event.data;
            info.key_id_size = (uint32_t)event.data_len;
            info.status = (KeyStatus)event.code;
            info.system_code = 0;
            host_->OnSessionKeysChange(event.session_id, id_len,
                                       event.code == BACCUS_GMP_KEY_USABLE, &info, 1);
        } else if (event.kind == kEventExpiration) {
            Time expiry = event.expires > 0
                              ? (Time)event.expires
                              : std::numeric_limits<double>::quiet_NaN();
            host_->OnExpirationChange(event.session_id, id_len, expiry);
        }
    }

    void QueueOrEmit(int kind, const char *session_id, int code, const unsigned char *data,
                     size_t data_len, unsigned long long expires) {
        QueuedEvent event;
        std::memset(&event, 0, sizeof(event));
        event.kind = kind;
        std::strncpy(event.session_id, session_id, sizeof(event.session_id) - 1);
        event.code = code;
        event.expires = expires;
        if (data && data_len > 0) {
            event.data = new unsigned char[data_len];
            std::memcpy(event.data, data, data_len);
            event.data_len = data_len;
        }
        if (!defer_) {
            Emit(event);
            delete[] event.data;
            return;
        }
        if (queue_count_ == queue_cap_) {
            size_t new_cap = queue_cap_ ? queue_cap_ * 2 : 8;
            QueuedEvent *grown = new QueuedEvent[new_cap];
            if (queue_count_ > 0) {
                std::memcpy(grown, queue_, queue_count_ * sizeof(QueuedEvent));
            }
            delete[] queue_;
            queue_ = grown;
            queue_cap_ = new_cap;
        }
        queue_[queue_count_++] = event;
    }

    void FlushQueue() {
        size_t i;
        for (i = 0; i < queue_count_; i++) {
            Emit(queue_[i]);
            delete[] queue_[i].data;
            queue_[i].data = nullptr;
        }
        queue_count_ = 0;
    }

    void ClearQueue() {
        size_t i;
        for (i = 0; i < queue_count_; i++) delete[] queue_[i].data;
        queue_count_ = 0;
        delete[] queue_;
        queue_ = nullptr;
        queue_cap_ = 0;
    }

    static void OnLayerMessage(void *ctx, const char *session_id, int message_type,
                               const unsigned char *message, size_t message_len) {
        static_cast<BaccusCdm *>(ctx)->QueueOrEmit(kEventMessage, session_id, message_type,
                                                   message, message_len, 0);
    }

    static void OnLayerKeysChange(void *ctx, const char *session_id, const unsigned char *kid,
                                  size_t kid_len, int key_status) {
        static_cast<BaccusCdm *>(ctx)->QueueOrEmit(kEventKeysChange, session_id, key_status,
                                                   kid, kid_len, 0);
    }

    static void OnLayerExpiration(void *ctx, const char *session_id,
                                  unsigned long long expires) {
        static_cast<BaccusCdm *>(ctx)->QueueOrEmit(kEventExpiration, session_id, 0, nullptr, 0,
                                                   expires);
    }

    Host_10 *host_;
    BaccusGmpCdm cdm_;
    BaccusDrmDevice device_;
    BaccusDrmSoftwareDevice software_device_;
    bool defer_;
    QueuedEvent *queue_;
    size_t queue_count_;
    size_t queue_cap_;
    bool has_device_;
};

} // namespace

extern "C" {

__attribute__((visibility("default"))) void InitializeCdmModule_4() {}

__attribute__((visibility("default"))) void DeinitializeCdmModule() {}

__attribute__((visibility("default"))) const char *GetCdmVersion() { return "1.0"; }

__attribute__((visibility("default"))) void *CreateCdmInstance(
    int cdm_interface_version, const char *key_system, uint32_t key_system_size,
    BaccusGetCdmHostFunc get_cdm_host_func, void *user_data) {
    char name[128];
    baccus_cdm::Host_10 *host;
    BaccusCdm *cdm;
    if (cdm_interface_version != baccus_cdm::ContentDecryptionModule_10::kVersion ||
        !key_system || key_system_size == 0 || key_system_size >= sizeof(name) ||
        !get_cdm_host_func) {
        return nullptr;
    }
    std::memcpy(name, key_system, key_system_size);
    name[key_system_size] = '\0';
    host = static_cast<baccus_cdm::Host_10 *>(
        get_cdm_host_func(baccus_cdm::Host_10::kVersion, user_data));
    if (!host) return nullptr;
    cdm = new BaccusCdm(host);
    if (!cdm->Init(name)) {
        delete cdm;
        return nullptr;
    }
    return cdm;
}

} // extern "C"
