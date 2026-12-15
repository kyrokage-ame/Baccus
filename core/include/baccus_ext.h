#ifndef BACCUS_EXT_H
#define BACCUS_EXT_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef enum {
    BACCUS_EXT_KIND_THEME = 1,
    BACCUS_EXT_KIND_TOOLBAR,
    BACCUS_EXT_KIND_SIDEBAR,
    BACCUS_EXT_KIND_GESTURE,
    BACCUS_EXT_KIND_FEATURE_PACK,
    BACCUS_EXT_KIND_WEBEXTENSION,
    BACCUS_EXT_KIND_CONTENT_BLOCKER
} BaccusExtKind;
typedef struct {
    char id[96];
    char name[96];
    char version[32];
    char kind[32];
    char entry[160];
    char permissions[512];
    int manifest_version;
    int enabled;
    int loaded;
} BaccusExtension;
#define BACCUS_MAX_EXTENSIONS 256
typedef struct {
    BaccusExtension items[BACCUS_MAX_EXTENSIONS];
    int count;
} BaccusExtRegistry;
void baccus_ext_registry_init(BaccusExtRegistry *r);
int baccus_ext_parse_manifest(const char *json, BaccusExtension *out);
int baccus_ext_register(BaccusExtRegistry *r, const BaccusExtension *ext);
BaccusExtension *baccus_ext_find(BaccusExtRegistry *r, const char *id);
int baccus_ext_set_enabled(BaccusExtRegistry *r, const char *id, int enabled);
int baccus_ext_mark_loaded(BaccusExtRegistry *r, const char *id);
int baccus_ext_has_permission(const BaccusExtension *ext, const char *permission);
typedef struct {
    char accent[16];
    char background[16];
    char foreground[16];
    char toolbar[16];
    double corner_radius;
    double spacing;
    double shadow;
    double font_scale;
    int dark;
} BaccusThemeTokens;
int baccus_theme_parse_tokens(const char *json, BaccusThemeTokens *out);
typedef enum {
    BACCUS_TOR_OFF = 0,
    BACCUS_TOR_CONNECTING,
    BACCUS_TOR_CONNECTED,
    BACCUS_TOR_FAILED
} BaccusTorState;
typedef struct {
    BaccusTorState state;
    char socks_host[64];
    int socks_port;
    char control_host[64];
    int control_port;
    int bootstrap_percent;
} BaccusTor;
void baccus_tor_init(BaccusTor *tor);
const char *baccus_tor_state_name(BaccusTorState state);
int baccus_tor_build_socks5_greeting(unsigned char *out, size_t cap);
int baccus_tor_build_socks5_connect(const char *host, int port, unsigned char *out, size_t cap);
int baccus_tor_parse_bootstrap(const char *line, BaccusTor *tor);
int baccus_tor_build_control_command(const char *command, char *out, size_t cap);
typedef enum {
    BACCUS_WEBEXT_ALLOW = 0,
    BACCUS_WEBEXT_BLOCK,
    BACCUS_WEBEXT_REDIRECT
} BaccusWebExtDecision;
typedef struct {
    char id[64];
    char url_filter[256];
    char action[32];
    char redirect[256];
    int priority;
} BaccusNetRule;
#define BACCUS_MAX_NET_RULES 1024
typedef struct {
    BaccusNetRule rules[BACCUS_MAX_NET_RULES];
    int count;
    char cosmetic_selectors[8192];
    char scriptlets[8192];
} BaccusWebExtHost;
void baccus_webext_host_init(BaccusWebExtHost *host);
int baccus_webext_add_rule(BaccusWebExtHost *host, const char *id, const char *url_filter,
                           const char *action, const char *redirect, int priority);
BaccusWebExtDecision baccus_webext_decide(BaccusWebExtHost *host, const char *url,
                                          char *redirect_out, size_t cap);
int baccus_webext_add_cosmetic(BaccusWebExtHost *host, const char *selector);
int baccus_webext_add_scriptlet(BaccusWebExtHost *host, const char *name);
int baccus_webext_build_cosmetic_css(BaccusWebExtHost *host, char *out, size_t cap);
int baccus_webext_normalize_manifest(const char *json, char *out, size_t cap);
typedef enum {
    BACCUS_STORE_NONE = 0,
    BACCUS_STORE_FIREFOX,
    BACCUS_STORE_CHROME,
    BACCUS_STORE_OPERA,
    BACCUS_STORE_SAFARI
} BaccusStore;
BaccusStore baccus_store_detect(const char *url);
const char *baccus_store_name(BaccusStore store);
int baccus_store_extract_id(BaccusStore store, const char *url, char *out, size_t cap);
int baccus_store_download_url(BaccusStore store, const char *id_or_url, char *out, size_t cap);
int baccus_ext_package_kind(const char *filename, char *out, size_t cap);
#ifdef __cplusplus
}
#endif
#endif
