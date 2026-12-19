#ifndef BACCUS_CDM_ABI_H
#define BACCUS_CDM_ABI_H
#include <cstddef>
#include <cstdint>

namespace baccus_cdm {

enum Status : uint32_t {
    kSuccess = 0,
    kNeedMoreData = 1,
    kNoKey = 2,
    kInitializationError = 3,
    kDecryptError = 4,
    kDecodeError = 5,
    kDeferredInitialization = 6
};

enum Exception : uint32_t {
    kExceptionTypeError = 0,
    kExceptionNotSupportedError = 1,
    kExceptionInvalidStateError = 2,
    kExceptionQuotaExceededError = 3
};

enum EncryptionScheme : uint32_t {
    kUnencrypted = 0,
    kCenc = 1,
    kCbcs = 2
};

struct Pattern {
    uint32_t crypt_byte_block;
    uint32_t skip_byte_block;
};

typedef double Time;

struct SubsampleEntry {
    uint32_t clear_bytes;
    uint32_t cipher_bytes;
};

struct InputBuffer_2 {
    const uint8_t *data;
    uint32_t data_size;
    EncryptionScheme encryption_scheme;
    const uint8_t *key_id;
    uint32_t key_id_size;
    uint32_t padding0;
    const uint8_t *iv;
    uint32_t iv_size;
    uint32_t padding1;
    const SubsampleEntry *subsamples;
    uint32_t num_subsamples;
    uint32_t padding2;
    Pattern pattern;
    int64_t timestamp;
};

enum AudioCodec : uint32_t {
    kUnknownAudioCodec = 0,
    kCodecVorbis = 1,
    kCodecAac = 2
};

struct AudioDecoderConfig_2 {
    AudioCodec codec;
    int32_t channel_count;
    int32_t bits_per_channel;
    int32_t samples_per_second;
    uint8_t *extra_data;
    uint32_t extra_data_size;
    EncryptionScheme encryption_scheme;
};

enum VideoFormat : uint32_t {
    kUnknownVideoFormat = 0,
    kYv12 = 1,
    kI420 = 2,
    kYUV420P9 = 16,
    kYUV420P10 = 17,
    kYUV422P9 = 18,
    kYUV422P10 = 19,
    kYUV444P9 = 20,
    kYUV444P10 = 21,
    kYUV420P12 = 22,
    kYUV422P12 = 23,
    kYUV444P12 = 24
};

struct Size {
    int32_t width;
    int32_t height;
};

enum VideoCodec : uint32_t {
    kUnknownVideoCodec = 0,
    kCodecVp8 = 1,
    kCodecH264 = 2,
    kCodecVp9 = 3,
    kCodecAv1 = 4
};

enum VideoCodecProfile : uint32_t {
    kUnknownVideoCodecProfile = 0,
    kProfileNotNeeded = 1,
    kH264ProfileBaseline = 2,
    kH264ProfileMain = 3,
    kH264ProfileExtended = 4,
    kH264ProfileHigh = 5,
    kH264ProfileHigh10 = 6,
    kH264ProfileHigh422 = 7,
    kH264ProfileHigh444Predictive = 8,
    kVP9Profile0 = 9,
    kVP9Profile1 = 10,
    kVP9Profile2 = 11,
    kVP9Profile3 = 12,
    kAv1ProfileMain = 13,
    kAv1ProfileHigh = 14,
    kAv1ProfilePro = 15
};

struct VideoDecoderConfig_2 {
    VideoCodec codec;
    VideoCodecProfile profile;
    VideoFormat format;
    uint32_t padding0;
    Size coded_size;
    uint8_t *extra_data;
    uint32_t extra_data_size;
    EncryptionScheme encryption_scheme;
};

enum StreamType : uint32_t {
    kStreamTypeAudio = 0,
    kStreamTypeVideo = 1
};

struct PlatformChallengeResponse {
    const uint8_t *signed_data;
    uint32_t signed_data_length;
    const uint8_t *signed_data_signature;
    uint32_t signed_data_signature_length;
    const uint8_t *platform_key_certificate;
    uint32_t platform_key_certificate_length;
};

enum KeyStatus : uint32_t {
    kUsable = 0,
    kInternalError = 1,
    kExpired = 2,
    kOutputRestricted = 3,
    kOutputDownscaled = 4,
    kStatusPending = 5,
    kReleased = 6
};

struct KeyInformation {
    const uint8_t *key_id;
    uint32_t key_id_size;
    KeyStatus status;
    uint32_t system_code;
};

enum QueryResult : uint32_t {
    kQuerySucceeded = 0,
    kQueryFailed = 1
};

enum InitDataType : uint32_t {
    kCencInitData = 0,
    kKeyIds = 1,
    kWebM = 2
};

enum SessionType : uint32_t {
    kTemporary = 0,
    kPersistentLicense = 1
};

enum MessageType : uint32_t {
    kLicenseRequest = 0,
    kLicenseRenewal = 1,
    kLicenseRelease = 2,
    kIndividualizationRequest = 3
};

enum HdcpVersion : uint32_t {
    kHdcpVersionNone = 0,
    kHdcpVersion1_0 = 1,
    kHdcpVersion1_1 = 2,
    kHdcpVersion1_2 = 3,
    kHdcpVersion1_3 = 4,
    kHdcpVersion1_4 = 5,
    kHdcpVersion2_0 = 6,
    kHdcpVersion2_1 = 7,
    kHdcpVersion2_2 = 8,
    kHdcpVersion2_3 = 9
};

struct Policy {
    HdcpVersion min_hdcp_version;
};

class Buffer {
public:
    virtual void Destroy() = 0;
    virtual uint32_t Capacity() const = 0;
    virtual uint8_t *Data() = 0;
    virtual void SetSize(uint32_t size) = 0;
    virtual uint32_t Size() const = 0;

protected:
    Buffer() {}
    virtual ~Buffer() {}

private:
    Buffer(const Buffer &);
    void operator=(const Buffer &);
};

class DecryptedBlock {
public:
    virtual void SetDecryptedBuffer(Buffer *buffer) = 0;
    virtual Buffer *DecryptedBuffer() = 0;
    virtual void SetTimestamp(int64_t timestamp) = 0;
    virtual int64_t Timestamp() const = 0;

protected:
    DecryptedBlock() {}
    virtual ~DecryptedBlock() {}

private:
    DecryptedBlock(const DecryptedBlock &);
    void operator=(const DecryptedBlock &);
};

class VideoFrame;
class AudioFrames;
class FileIO;
class FileIOClient;
class Host_10;

class ContentDecryptionModule_10 {
public:
    static const int kVersion = 10;
    typedef Host_10 Host;

    virtual void Initialize(bool allow_distinctive_identifier,
                            bool allow_persistent_state,
                            bool use_hw_secure_codecs) = 0;
    virtual void GetStatusForPolicy(uint32_t promise_id, const Policy &policy) = 0;
    virtual void SetServerCertificate(uint32_t promise_id,
                                      const uint8_t *server_certificate_data,
                                      uint32_t server_certificate_data_size) = 0;
    virtual void CreateSessionAndGenerateRequest(uint32_t promise_id,
                                                 SessionType session_type,
                                                 InitDataType init_data_type,
                                                 const uint8_t *init_data,
                                                 uint32_t init_data_size) = 0;
    virtual void LoadSession(uint32_t promise_id, SessionType session_type,
                             const char *session_id, uint32_t session_id_size) = 0;
    virtual void UpdateSession(uint32_t promise_id, const char *session_id,
                               uint32_t session_id_size, const uint8_t *response,
                               uint32_t response_size) = 0;
    virtual void CloseSession(uint32_t promise_id, const char *session_id,
                              uint32_t session_id_size) = 0;
    virtual void RemoveSession(uint32_t promise_id, const char *session_id,
                               uint32_t session_id_size) = 0;
    virtual void TimerExpired(void *context) = 0;
    virtual Status Decrypt(const InputBuffer_2 &encrypted_buffer,
                           DecryptedBlock *decrypted_buffer) = 0;
    virtual Status InitializeAudioDecoder(const AudioDecoderConfig_2 &config) = 0;
    virtual Status InitializeVideoDecoder(const VideoDecoderConfig_2 &config) = 0;
    virtual void DeinitializeDecoder(StreamType decoder_type) = 0;
    virtual void ResetDecoder(StreamType decoder_type) = 0;
    virtual Status DecryptAndDecodeFrame(const InputBuffer_2 &encrypted_buffer,
                                         VideoFrame *video_frame) = 0;
    virtual Status DecryptAndDecodeSamples(const InputBuffer_2 &encrypted_buffer,
                                           AudioFrames *audio_frames) = 0;
    virtual void OnPlatformChallengeResponse(const PlatformChallengeResponse &response) = 0;
    virtual void OnQueryOutputProtectionStatus(QueryResult result, uint32_t link_mask,
                                               uint32_t output_protection_mask) = 0;
    virtual void OnStorageId(uint32_t version, const uint8_t *storage_id,
                             uint32_t storage_id_size) = 0;
    virtual void Destroy() = 0;

protected:
    ContentDecryptionModule_10() {}
    virtual ~ContentDecryptionModule_10() {}

private:
    ContentDecryptionModule_10(const ContentDecryptionModule_10 &);
    void operator=(const ContentDecryptionModule_10 &);
};

class Host_10 {
public:
    static const int kVersion = 10;

    virtual Buffer *Allocate(uint32_t capacity) = 0;
    virtual void SetTimer(int64_t delay_ms, void *context) = 0;
    virtual Time GetCurrentWallTime() = 0;
    virtual void OnInitialized(bool success) = 0;
    virtual void OnResolveKeyStatusPromise(uint32_t promise_id, KeyStatus key_status) = 0;
    virtual void OnResolveNewSessionPromise(uint32_t promise_id, const char *session_id,
                                            uint32_t session_id_size) = 0;
    virtual void OnResolvePromise(uint32_t promise_id) = 0;
    virtual void OnRejectPromise(uint32_t promise_id, Exception exception,
                                 uint32_t system_code, const char *error_message,
                                 uint32_t error_message_size) = 0;
    virtual void OnSessionMessage(const char *session_id, uint32_t session_id_size,
                                  MessageType message_type, const char *message,
                                  uint32_t message_size) = 0;
    virtual void OnSessionKeysChange(const char *session_id, uint32_t session_id_size,
                                     bool has_additional_usable_key,
                                     const KeyInformation *keys_info,
                                     uint32_t keys_info_count) = 0;
    virtual void OnExpirationChange(const char *session_id, uint32_t session_id_size,
                                    Time new_expiry_time) = 0;
    virtual void OnSessionClosed(const char *session_id, uint32_t session_id_size) = 0;
    virtual void SendPlatformChallenge(const char *service_id, uint32_t service_id_size,
                                       const char *challenge, uint32_t challenge_size) = 0;
    virtual void EnableOutputProtection(uint32_t desired_protection_mask) = 0;
    virtual void QueryOutputProtectionStatus() = 0;
    virtual void OnDeferredInitializationDone(StreamType stream_type, Status decoder_status) = 0;
    virtual FileIO *CreateFileIO(FileIOClient *client) = 0;
    virtual void RequestStorageId(uint32_t version) = 0;

protected:
    Host_10() {}
    virtual ~Host_10() {}

private:
    Host_10(const Host_10 &);
    void operator=(const Host_10 &);
};

static_assert(sizeof(Pattern) == 8, "Pattern size");
static_assert(sizeof(SubsampleEntry) == 8, "SubsampleEntry size");
static_assert(sizeof(InputBuffer_2) == (sizeof(void *) == 8 ? 80 : 64), "InputBuffer_2 size");
static_assert(sizeof(AudioDecoderConfig_2) == (sizeof(void *) == 8 ? 32 : 28),
              "AudioDecoderConfig_2 size");
static_assert(sizeof(VideoDecoderConfig_2) == (sizeof(void *) == 8 ? 40 : 36),
              "VideoDecoderConfig_2 size");
static_assert(sizeof(PlatformChallengeResponse) == (sizeof(void *) == 8 ? 48 : 24),
              "PlatformChallengeResponse size");
static_assert(sizeof(KeyInformation) == (sizeof(void *) == 8 ? 24 : 16), "KeyInformation size");
static_assert(sizeof(Policy) == 4, "Policy size");

} // namespace baccus_cdm

extern "C" {
typedef void *(*BaccusGetCdmHostFunc)(int host_interface_version, void *user_data);
}

#endif
