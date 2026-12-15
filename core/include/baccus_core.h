#ifndef BACCUS_CORE_H
#define BACCUS_CORE_H
#include <stddef.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct {
    int id;
    const char *key;
    const char *genre;
    const char *title;
    const char *origin;
    char type;
    const char *def;
    const char *options;
    double min;
    double max;
    const char *effect;
    const char *param;
} BaccusFeature;
extern const BaccusFeature baccus_features[];
extern const int baccus_feature_count;
const BaccusFeature *baccus_feature_by_key(const char *key);
const BaccusFeature *baccus_feature_by_id(int id);
int baccus_genre_count(void);
const char *baccus_genre_at(int index);
int baccus_genre_feature_count(const char *genre);
#define BACCUS_MAX_SETTINGS 1024
typedef struct {
    char values[BACCUS_MAX_SETTINGS][64];
    int count;
} BaccusSettings;
void baccus_settings_init(BaccusSettings *s);
int baccus_settings_get_bool(BaccusSettings *s, const char *key);
double baccus_settings_get_num(BaccusSettings *s, const char *key);
const char *baccus_settings_get_str(BaccusSettings *s, const char *key);
int baccus_settings_set(BaccusSettings *s, const char *key, const char *value);
int baccus_settings_set_bool(BaccusSettings *s, const char *key, int value);
int baccus_settings_set_num(BaccusSettings *s, const char *key, double value);
int baccus_settings_serialize(BaccusSettings *s, char *out, size_t cap);
int baccus_settings_parse(BaccusSettings *s, const char *text);
int baccus_input_is_url(const char *input);
int baccus_normalize_input(const char *input, const char *search_template, char *out, size_t cap);
int baccus_host_of(const char *url, char *out, size_t cap);
#define BACCUS_MAX_TABS 128
typedef struct {
    char title[128];
    char url[512];
    int is_private;
    int pinned;
    int group;
    int container;
    int workspace;
    double scroll_y;
    long last_used;
    int frozen;
} BaccusTab;
typedef struct {
    BaccusTab tabs[BACCUS_MAX_TABS];
    int count;
    int current;
    int workspace;
    char closed_url[512];
    char closed_title[128];
} BaccusTabs;
void baccus_tabs_init(BaccusTabs *t);
int baccus_tabs_add(BaccusTabs *t, const char *url, int is_private);
int baccus_tabs_close(BaccusTabs *t, int index);
int baccus_tabs_restore_closed(BaccusTabs *t);
int baccus_tabs_duplicate(BaccusTabs *t, int index);
int baccus_tabs_switch(BaccusTabs *t, int index);
int baccus_tabs_freeze_idle(BaccusTabs *t, long now, long idle_seconds);
typedef enum {
    BACCUS_GESTURE_NONE = 0,
    BACCUS_GESTURE_CIRCLE,
    BACCUS_GESTURE_LEFT,
    BACCUS_GESTURE_RIGHT,
    BACCUS_GESTURE_DOWN,
    BACCUS_GESTURE_UP,
    BACCUS_GESTURE_L
} BaccusGesture;
BaccusGesture baccus_gesture_classify(const double *xs, const double *ys, int count);
typedef struct { double r, g, b, a; } BaccusColor;
BaccusColor baccus_accent_color(int index);
double baccus_color_luminance(BaccusColor c);
int baccus_color_is_dark(BaccusColor c);
#define BACCUS_MAX_HISTORY 1024
typedef struct {
    char title[128];
    char url[512];
    long time;
    int visits;
} BaccusHistoryItem;
typedef struct {
    BaccusHistoryItem items[BACCUS_MAX_HISTORY];
    int count;
} BaccusHistory;
void baccus_history_init(BaccusHistory *h);
int baccus_history_add(BaccusHistory *h, const char *title, const char *url, long time);
int baccus_history_search(BaccusHistory *h, const char *query, int *out_indexes, int cap);
int baccus_build_page_injection(BaccusSettings *s, char *out, size_t cap);
int baccus_effect_is_page_effect(const char *effect);
const char *baccus_version(void);
typedef enum {
    BACCUS_SCHEME_SEARCH = 0,
    BACCUS_SCHEME_ENGINE,
    BACCUS_SCHEME_FTP,
    BACCUS_SCHEME_GOPHER,
    BACCUS_SCHEME_GATEWAY,
    BACCUS_SCHEME_EXTERNAL,
    BACCUS_SCHEME_NOTICE
} BaccusSchemeAction;
typedef struct {
    const char *scheme;
    BaccusSchemeAction action;
    const char *label;
} BaccusSchemeInfo;
int baccus_scheme_count(void);
const BaccusSchemeInfo *baccus_scheme_at(int index);
int baccus_scheme_of(const char *url, char *out, size_t cap);
const BaccusSchemeInfo *baccus_scheme_info(const char *url);
BaccusSchemeAction baccus_scheme_action(const char *url);
int baccus_url_is_pdf(const char *url);
int baccus_gateway_url(const char *url, char *out, size_t cap);
typedef struct {
    const char *id;
    const char *name;
    const char *doh_url;
    const char *dot_host;
} BaccusDnsProvider;
int baccus_dns_provider_count(void);
const BaccusDnsProvider *baccus_dns_provider_at(int index);
const BaccusDnsProvider *baccus_dns_provider_by_id(const char *id);
int baccus_dns_trr_mode(const char *mode);
int baccus_dns_prefs(const char *mode, const char *provider_id,
                     const char *custom_url, int tor, int yaml,
                     char *out, size_t cap);
#ifdef __cplusplus
}
#endif
#endif
