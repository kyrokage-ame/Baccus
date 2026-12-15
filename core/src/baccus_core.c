#include "baccus_core.h"
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
#include <ctype.h>
#include <math.h>
const char *baccus_version(void) { return "1.0"; }
const BaccusFeature *baccus_feature_by_key(const char *key) {
    int i;
    if (!key) return NULL;
    for (i = 0; i < baccus_feature_count; i++)
        if (strcmp(baccus_features[i].key, key) == 0) return &baccus_features[i];
    return NULL;
}
const BaccusFeature *baccus_feature_by_id(int id) {
    if (id < 1 || id > baccus_feature_count) return NULL;
    return &baccus_features[id - 1];
}
int baccus_genre_count(void) {
    int i, j, n = 0;
    for (i = 0; i < baccus_feature_count; i++) {
        int seen = 0;
        for (j = 0; j < i; j++)
            if (strcmp(baccus_features[j].genre, baccus_features[i].genre) == 0) seen = 1;
        if (!seen) n++;
    }
    return n;
}
const char *baccus_genre_at(int index) {
    int i, j, n = 0;
    for (i = 0; i < baccus_feature_count; i++) {
        int seen = 0;
        for (j = 0; j < i; j++)
            if (strcmp(baccus_features[j].genre, baccus_features[i].genre) == 0) seen = 1;
        if (!seen) {
            if (n == index) return baccus_features[i].genre;
            n++;
        }
    }
    return NULL;
}
int baccus_genre_feature_count(const char *genre) {
    int i, n = 0;
    for (i = 0; i < baccus_feature_count; i++)
        if (strcmp(baccus_features[i].genre, genre) == 0) n++;
    return n;
}
static int settings_index(BaccusSettings *s, const char *key) {
    const BaccusFeature *f = baccus_feature_by_key(key);
    if (!f) return -1;
    if (f->id - 1 >= BACCUS_MAX_SETTINGS) return -1;
    (void)s;
    return f->id - 1;
}
void baccus_settings_init(BaccusSettings *s) {
    int i;
    memset(s, 0, sizeof(*s));
    s->count = baccus_feature_count;
    for (i = 0; i < baccus_feature_count && i < BACCUS_MAX_SETTINGS; i++)
        snprintf(s->values[i], sizeof(s->values[i]), "%s", baccus_features[i].def);
}
const char *baccus_settings_get_str(BaccusSettings *s, const char *key) {
    int i = settings_index(s, key);
    if (i < 0) return "";
    return s->values[i];
}
int baccus_settings_get_bool(BaccusSettings *s, const char *key) {
    const char *v = baccus_settings_get_str(s, key);
    return strcmp(v, "true") == 0 || strcmp(v, "1") == 0;
}
double baccus_settings_get_num(BaccusSettings *s, const char *key) {
    return atof(baccus_settings_get_str(s, key));
}
int baccus_settings_set(BaccusSettings *s, const char *key, const char *value) {
    int i = settings_index(s, key);
    if (i < 0 || !value) return 0;
    snprintf(s->values[i], sizeof(s->values[i]), "%s", value);
    return 1;
}
int baccus_settings_set_bool(BaccusSettings *s, const char *key, int value) {
    return baccus_settings_set(s, key, value ? "true" : "false");
}
int baccus_settings_set_num(BaccusSettings *s, const char *key, double value) {
    char buf[64];
    snprintf(buf, sizeof(buf), "%g", value);
    return baccus_settings_set(s, key, buf);
}
int baccus_settings_serialize(BaccusSettings *s, char *out, size_t cap) {
    size_t used = 0;
    int i;
    if (cap == 0) return 0;
    out[0] = 0;
    for (i = 0; i < baccus_feature_count; i++) {
        int w = snprintf(out + used, cap - used, "%s=%s\n", baccus_features[i].key, s->values[i]);
        if (w < 0 || (size_t)w >= cap - used) return 0;
        used += (size_t)w;
    }
    return 1;
}
int baccus_settings_parse(BaccusSettings *s, const char *text) {
    const char *p = text;
    int applied = 0;
    while (p && *p) {
        const char *eq = strchr(p, '=');
        const char *nl = strchr(p, '\n');
        char key[64], value[64];
        size_t klen, vlen;
        if (!eq) break;
        if (!nl) nl = p + strlen(p);
        klen = (size_t)(eq - p);
        vlen = (size_t)(nl - eq - 1);
        if (klen < sizeof(key) && vlen < sizeof(value)) {
            memcpy(key, p, klen); key[klen] = 0;
            memcpy(value, eq + 1, vlen); value[vlen] = 0;
            if (baccus_settings_set(s, key, value)) applied++;
        }
        p = *nl ? nl + 1 : nl;
    }
    return applied;
}
int baccus_input_is_url(const char *input) {
    const char *p;
    int has_dot = 0, has_space = 0;
    if (!input || !*input) return 0;
    if (strstr(input, "://")) return 1;
    {
        char scheme[64];
        if (baccus_scheme_of(input, scheme, sizeof(scheme))) return 1;
    }
    for (p = input; *p; p++) {
        if (*p == ' ') has_space = 1;
        if (*p == '.') has_dot = 1;
        if (*p == '/' && has_dot) return !has_space;
    }
    if (has_space) return 0;
    if (strcmp(input, "localhost") == 0) return 1;
    return has_dot;
}
static void url_encode(const char *in, char *out, size_t cap) {
    size_t used = 0;
    const unsigned char *p = (const unsigned char *)in;
    while (*p && used + 4 < cap) {
        if (isalnum(*p) || *p == '-' || *p == '_' || *p == '.' || *p == '~') {
            out[used++] = (char)*p;
        } else if (*p == ' ') {
            out[used++] = '+';
        } else {
            used += (size_t)snprintf(out + used, cap - used, "%%%02X", *p);
        }
        p++;
    }
    out[used] = 0;
}
int baccus_normalize_input(const char *input, const char *search_template, char *out, size_t cap) {
    char enc[1024];
    const char *mark;
    if (!input || cap == 0) return 0;
    while (*input == ' ') input++;
    if (baccus_input_is_url(input)) {
        char scheme[64];
        if (strstr(input, "://") || baccus_scheme_of(input, scheme, sizeof(scheme)))
            snprintf(out, cap, "%s", input);
        else
            snprintf(out, cap, "https://%s", input);
        return 1;
    }
    url_encode(input, enc, sizeof(enc));
    if (!search_template) search_template = "https://duckduckgo.com/?q=%s";
    mark = strstr(search_template, "%s");
    if (mark) {
        size_t pre = (size_t)(mark - search_template);
        snprintf(out, cap, "%.*s%s%s", (int)pre, search_template, enc, mark + 2);
    } else {
        snprintf(out, cap, "%s%s", search_template, enc);
    }
    return 1;
}
int baccus_host_of(const char *url, char *out, size_t cap) {
    const char *p = strstr(url, "://");
    size_t n = 0;
    p = p ? p + 3 : url;
    while (p[n] && p[n] != '/' && p[n] != ':' && p[n] != '?' && n + 1 < cap) {
        out[n] = p[n];
        n++;
    }
    out[n] = 0;
    return n > 0;
}
void baccus_tabs_init(BaccusTabs *t) { memset(t, 0, sizeof(*t)); t->current = -1; }
int baccus_tabs_add(BaccusTabs *t, const char *url, int is_private) {
    BaccusTab *tab;
    if (t->count >= BACCUS_MAX_TABS) return -1;
    tab = &t->tabs[t->count];
    memset(tab, 0, sizeof(*tab));
    snprintf(tab->url, sizeof(tab->url), "%s", url ? url : "about:blank");
    snprintf(tab->title, sizeof(tab->title), "%s", url ? url : "about:blank");
    tab->is_private = is_private;
    tab->workspace = t->workspace;
    t->current = t->count;
    return t->count++;
}
int baccus_tabs_close(BaccusTabs *t, int index) {
    int i;
    if (index < 0 || index >= t->count) return 0;
    if (t->tabs[index].pinned) return 0;
    snprintf(t->closed_url, sizeof(t->closed_url), "%s", t->tabs[index].url);
    snprintf(t->closed_title, sizeof(t->closed_title), "%s", t->tabs[index].title);
    for (i = index; i + 1 < t->count; i++) t->tabs[i] = t->tabs[i + 1];
    t->count--;
    if (t->current >= t->count) t->current = t->count - 1;
    return 1;
}
int baccus_tabs_restore_closed(BaccusTabs *t) {
    int idx;
    if (!t->closed_url[0]) return -1;
    idx = baccus_tabs_add(t, t->closed_url, 0);
    if (idx >= 0) snprintf(t->tabs[idx].title, sizeof(t->tabs[idx].title), "%s", t->closed_title);
    t->closed_url[0] = 0;
    return idx;
}
int baccus_tabs_duplicate(BaccusTabs *t, int index) {
    int idx;
    if (index < 0 || index >= t->count) return -1;
    idx = baccus_tabs_add(t, t->tabs[index].url, t->tabs[index].is_private);
    if (idx >= 0) {
        t->tabs[idx].group = t->tabs[index].group;
        t->tabs[idx].container = t->tabs[index].container;
        snprintf(t->tabs[idx].title, sizeof(t->tabs[idx].title), "%s", t->tabs[index].title);
    }
    return idx;
}
int baccus_tabs_switch(BaccusTabs *t, int index) {
    if (index < 0 || index >= t->count) return 0;
    t->current = index;
    t->tabs[index].frozen = 0;
    return 1;
}
int baccus_tabs_freeze_idle(BaccusTabs *t, long now, long idle_seconds) {
    int i, n = 0;
    if (idle_seconds <= 0) return 0;
    for (i = 0; i < t->count; i++) {
        if (i != t->current && !t->tabs[i].pinned && !t->tabs[i].frozen &&
            t->tabs[i].last_used > 0 && now - t->tabs[i].last_used >= idle_seconds) {
            t->tabs[i].frozen = 1;
            n++;
        }
    }
    return n;
}
BaccusGesture baccus_gesture_classify(const double *xs, const double *ys, int count) {
    double minx, maxx, miny, maxy, dx, dy, w, h, path = 0;
    int i, turns = 0;
    if (!xs || !ys || count < 4) return BACCUS_GESTURE_NONE;
    minx = maxx = xs[0]; miny = maxy = ys[0];
    for (i = 1; i < count; i++) {
        if (xs[i] < minx) minx = xs[i];
        if (xs[i] > maxx) maxx = xs[i];
        if (ys[i] < miny) miny = ys[i];
        if (ys[i] > maxy) maxy = ys[i];
        path += fabs(xs[i] - xs[i-1]) + fabs(ys[i] - ys[i-1]);
    }
    w = maxx - minx; h = maxy - miny;
    dx = xs[count-1] - xs[0]; dy = ys[count-1] - ys[0];
    for (i = 2; i < count; i++) {
        double ax = xs[i-1] - xs[i-2], ay = ys[i-1] - ys[i-2];
        double bx = xs[i] - xs[i-1], by = ys[i] - ys[i-1];
        if ((fabs(ax) > fabs(ay)) != (fabs(bx) > fabs(by))) turns++;
    }
    if (w > 60 && h > 60 && fabs(dx) < w * 0.45 && fabs(dy) < h * 0.45 && path > (w + h) * 1.4)
        return BACCUS_GESTURE_CIRCLE;
    if (turns >= 1 && w > 50 && h > 50 && dy > 40 && dx > 40) return BACCUS_GESTURE_L;
    if (fabs(dx) > fabs(dy) * 1.6 && fabs(dx) > 60) return dx > 0 ? BACCUS_GESTURE_RIGHT : BACCUS_GESTURE_LEFT;
    if (fabs(dy) > fabs(dx) * 1.6 && fabs(dy) > 60) return dy > 0 ? BACCUS_GESTURE_DOWN : BACCUS_GESTURE_UP;
    return BACCUS_GESTURE_NONE;
}
BaccusColor baccus_accent_color(int index) {
    static const double rgb[][3] = {
        {0.0,0.48,1.0},{1.0,0.23,0.19},{0.2,0.78,0.35},{1.0,0.58,0.0},
        {0.69,0.32,0.87},{1.0,0.18,0.57},{0.0,0.78,0.85},{1.0,0.8,0.0}
    };
    BaccusColor c;
    int n = (int)(sizeof(rgb) / sizeof(rgb[0]));
    index = ((index % n) + n) % n;
    c.r = rgb[index][0]; c.g = rgb[index][1]; c.b = rgb[index][2]; c.a = 1.0;
    return c;
}
double baccus_color_luminance(BaccusColor c) {
    return 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b;
}
int baccus_color_is_dark(BaccusColor c) { return baccus_color_luminance(c) < 0.5; }
void baccus_history_init(BaccusHistory *h) { memset(h, 0, sizeof(*h)); }
int baccus_history_add(BaccusHistory *h, const char *title, const char *url, long time) {
    int i;
    if (!url || !*url) return 0;
    for (i = 0; i < h->count; i++) {
        if (strcmp(h->items[i].url, url) == 0) {
            h->items[i].visits++;
            h->items[i].time = time;
            if (title && *title) snprintf(h->items[i].title, sizeof(h->items[i].title), "%s", title);
            return 1;
        }
    }
    if (h->count >= BACCUS_MAX_HISTORY) {
        memmove(&h->items[0], &h->items[1], sizeof(BaccusHistoryItem) * (BACCUS_MAX_HISTORY - 1));
        h->count = BACCUS_MAX_HISTORY - 1;
    }
    snprintf(h->items[h->count].title, sizeof(h->items[h->count].title), "%s", title ? title : url);
    snprintf(h->items[h->count].url, sizeof(h->items[h->count].url), "%s", url);
    h->items[h->count].time = time;
    h->items[h->count].visits = 1;
    h->count++;
    return 1;
}
static int contains_ci(const char *hay, const char *needle) {
    size_t n = strlen(needle), i, j;
    if (n == 0) return 1;
    for (i = 0; hay[i]; i++) {
        for (j = 0; j < n; j++)
            if (tolower((unsigned char)hay[i+j]) != tolower((unsigned char)needle[j])) break;
        if (j == n) return 1;
    }
    return 0;
}
int baccus_history_search(BaccusHistory *h, const char *query, int *out_indexes, int cap) {
    int i, n = 0;
    for (i = h->count - 1; i >= 0 && n < cap; i--)
        if (contains_ci(h->items[i].title, query) || contains_ci(h->items[i].url, query))
            out_indexes[n++] = i;
    return n;
}
int baccus_effect_is_page_effect(const char *effect) {
    return strcmp(effect, "css") == 0 || strcmp(effect, "js") == 0 ||
           strcmp(effect, "cssvar") == 0 || strcmp(effect, "block") == 0;
}
static int appendf(char *out, size_t cap, size_t *used, const char *fmt, const char *a, const char *b) {
    int w = snprintf(out + *used, cap - *used, fmt, a, b);
    if (w < 0 || (size_t)w >= cap - *used) return 0;
    *used += (size_t)w;
    return 1;
}
int baccus_build_page_injection(BaccusSettings *s, char *out, size_t cap) {
    size_t used = 0;
    int i;
    if (cap == 0) return 0;
    out[0] = 0;
    if (!appendf(out, cap, &used, "%s", "(function(){var css='';", "")) return 0;
    for (i = 0; i < baccus_feature_count; i++) {
        const BaccusFeature *f = &baccus_features[i];
        if (strcmp(f->effect, "css") == 0 && f->type == 'b' && baccus_settings_get_bool(s, f->key)) {
            char esc[1024];
            size_t ei = 0;
            const char *pp;
            for (pp = f->param; *pp && ei + 3 < sizeof(esc); pp++) {
                if (*pp == 39 || *pp == 92) esc[ei++] = 92;
                esc[ei++] = *pp;
            }
            esc[ei] = 0;
            if (!appendf(out, cap, &used, "css+='%s';", esc, "")) return 0;
        } else if (strcmp(f->effect, "cssvar") == 0 && f->type == 's') {
            char rule[256];
            snprintf(rule, sizeof(rule), "css+=':root{--baccus-%s:%g%s}';", f->key,
                     baccus_settings_get_num(s, f->key), f->param);
            if (!appendf(out, cap, &used, "%s", rule, "")) return 0;
        }
    }
    if (!appendf(out, cap, &used, "%s",
        "var st=document.getElementById('baccus-style');if(!st){st=document.createElement('style');st.id='baccus-style';document.documentElement.appendChild(st);}st.textContent=css;", ""))
        return 0;
    for (i = 0; i < baccus_feature_count; i++) {
        const BaccusFeature *f = &baccus_features[i];
        if (strcmp(f->effect, "js") == 0 && f->type == 'b' && baccus_settings_get_bool(s, f->key)) {
            if (!appendf(out, cap, &used, "try{%s}catch(e){}", f->param, "")) return 0;
        }
    }
    if (!appendf(out, cap, &used, "%s", "})();", "")) return 0;
    return 1;
}
static const BaccusSchemeInfo baccus_schemes[] = {
    {"http", BACCUS_SCHEME_ENGINE, "Web"},
    {"https", BACCUS_SCHEME_ENGINE, "Web"},
    {"file", BACCUS_SCHEME_ENGINE, "ローカルファイル"},
    {"data", BACCUS_SCHEME_ENGINE, "データURL"},
    {"blob", BACCUS_SCHEME_ENGINE, "Blob URL"},
    {"view-source", BACCUS_SCHEME_ENGINE, "ソース表示"},
    {"about", BACCUS_SCHEME_ENGINE, "内部ページ"},
    {"resource", BACCUS_SCHEME_ENGINE, "内部リソース"},
    {"chrome", BACCUS_SCHEME_ENGINE, "内部ページ"},
    {"moz-extension", BACCUS_SCHEME_ENGINE, "拡張機能"},
    {"jar", BACCUS_SCHEME_ENGINE, "内部リソース"},
    {"javascript", BACCUS_SCHEME_ENGINE, "スクリプト"},
    {"ftp", BACCUS_SCHEME_FTP, "FTP"},
    {"ftps", BACCUS_SCHEME_FTP, "FTPS"},
    {"gopher", BACCUS_SCHEME_GOPHER, "Gopher"},
    {"ipfs", BACCUS_SCHEME_GATEWAY, "IPFS"},
    {"ipns", BACCUS_SCHEME_GATEWAY, "IPNS"},
    {"dweb", BACCUS_SCHEME_GATEWAY, "dweb"},
    {"tel", BACCUS_SCHEME_EXTERNAL, "電話"},
    {"callto", BACCUS_SCHEME_EXTERNAL, "電話"},
    {"sms", BACCUS_SCHEME_EXTERNAL, "SMS"},
    {"smsto", BACCUS_SCHEME_EXTERNAL, "SMS"},
    {"mailto", BACCUS_SCHEME_EXTERNAL, "メール"},
    {"geo", BACCUS_SCHEME_EXTERNAL, "地図"},
    {"magnet", BACCUS_SCHEME_EXTERNAL, "Magnet"},
    {"bitcoin", BACCUS_SCHEME_EXTERNAL, "Bitcoin"},
    {"ethereum", BACCUS_SCHEME_EXTERNAL, "Ethereum"},
    {"ssh", BACCUS_SCHEME_EXTERNAL, "SSH"},
    {"sftp", BACCUS_SCHEME_EXTERNAL, "SFTP"},
    {"telnet", BACCUS_SCHEME_EXTERNAL, "Telnet"},
    {"irc", BACCUS_SCHEME_EXTERNAL, "IRC"},
    {"ircs", BACCUS_SCHEME_EXTERNAL, "IRC"},
    {"xmpp", BACCUS_SCHEME_EXTERNAL, "XMPP"},
    {"sip", BACCUS_SCHEME_EXTERNAL, "SIP"},
    {"sips", BACCUS_SCHEME_EXTERNAL, "SIP"},
    {"skype", BACCUS_SCHEME_EXTERNAL, "Skype"},
    {"spotify", BACCUS_SCHEME_EXTERNAL, "Spotify"},
    {"market", BACCUS_SCHEME_EXTERNAL, "ストア"},
    {"intent", BACCUS_SCHEME_EXTERNAL, "Android intent"},
    {"urn", BACCUS_SCHEME_NOTICE, "URN"},
    {"ws", BACCUS_SCHEME_NOTICE, "WebSocket"},
    {"wss", BACCUS_SCHEME_NOTICE, "WebSocket"},
    {"news", BACCUS_SCHEME_EXTERNAL, "ニュース"},
    {"nntp", BACCUS_SCHEME_EXTERNAL, "NNTP"},
    {"mid", BACCUS_SCHEME_NOTICE, "メッセージID"},
    {"cid", BACCUS_SCHEME_NOTICE, "コンテンツID"},
};
int baccus_scheme_count(void) {
    return (int)(sizeof(baccus_schemes) / sizeof(baccus_schemes[0]));
}
const BaccusSchemeInfo *baccus_scheme_at(int index) {
    if (index < 0 || index >= baccus_scheme_count()) return NULL;
    return &baccus_schemes[index];
}
int baccus_scheme_of(const char *url, char *out, size_t cap) {
    size_t i;
    if (!url || !out || cap == 0) return 0;
    if (!isalpha((unsigned char)url[0])) return 0;
    for (i = 0; url[i]; i++) {
        char c = url[i];
        if (c == ':') {
            if (i == 0 || i + 1 >= cap) return 0;
            memcpy(out, url, i);
            out[i] = 0;
            return 1;
        }
        if (!isalnum((unsigned char)c) && c != '+' && c != '-')
            return 0;
    }
    return 0;
}
const BaccusSchemeInfo *baccus_scheme_info(const char *url) {
    char scheme[64];
    int i;
    if (!baccus_scheme_of(url, scheme, sizeof(scheme))) return NULL;
    for (i = 0; scheme[i]; i++) scheme[i] = (char)tolower((unsigned char)scheme[i]);
    for (i = 0; i < baccus_scheme_count(); i++)
        if (strcmp(baccus_schemes[i].scheme, scheme) == 0) return &baccus_schemes[i];
    return NULL;
}
BaccusSchemeAction baccus_scheme_action(const char *url) {
    const BaccusSchemeInfo *info = baccus_scheme_info(url);
    char scheme[64];
    if (info) return info->action;
    if (baccus_scheme_of(url, scheme, sizeof(scheme))) {
        const char *rest = url + strlen(scheme) + 1;
        int digits = 0;
        while (isdigit((unsigned char)*rest)) { rest++; digits++; }
        if (digits && (*rest == 0 || *rest == '/'))
            return BACCUS_SCHEME_SEARCH;
        return BACCUS_SCHEME_EXTERNAL;
    }
    return BACCUS_SCHEME_SEARCH;
}
int baccus_url_is_pdf(const char *url) {
    const char *p, *end;
    if (!url) return 0;
    end = url + strlen(url);
    for (p = url; *p; p++)
        if (*p == '?' || *p == '#') { end = p; break; }
    if (end - url < 4) return 0;
    return tolower((unsigned char)end[-4]) == '.' &&
           tolower((unsigned char)end[-3]) == 'p' &&
           tolower((unsigned char)end[-2]) == 'd' &&
           tolower((unsigned char)end[-1]) == 'f';
}
int baccus_gateway_url(const char *url, char *out, size_t cap) {
    char scheme[64];
    const char *rest;
    if (!url || !out || cap == 0) return 0;
    if (!baccus_scheme_of(url, scheme, sizeof(scheme))) return 0;
    rest = url + strlen(scheme) + 1;
    while (*rest == '/') rest++;
    if (strcmp(scheme, "ipfs") == 0)
        snprintf(out, cap, "https://ipfs.io/ipfs/%s", rest);
    else if (strcmp(scheme, "ipns") == 0)
        snprintf(out, cap, "https://ipfs.io/ipns/%s", rest);
    else if (strcmp(scheme, "dweb") == 0)
        snprintf(out, cap, "https://dweb.link/%s", rest);
    else
        return 0;
    return 1;
}
static const BaccusDnsProvider baccus_dns_providers[] = {
    {"cloudflare", "Cloudflare", "https://cloudflare-dns.com/dns-query", "one.one.one.one"},
    {"google", "Google", "https://dns.google/dns-query", "dns.google"},
    {"quad9", "Quad9", "https://dns.quad9.net/dns-query", "dns.quad9.net"},
    {"adguard", "AdGuard", "https://dns.adguard-dns.com/dns-query", "dns.adguard-dns.com"},
    {"controld", "Control D", "https://freedns.controld.com/p0", "p0.freedns.controld.com"},
    {"mullvad", "Mullvad", "https://dns.mullvad.net/dns-query", "dns.mullvad.net"},
    {"nextdns", "NextDNS", "https://dns.nextdns.io", ""},
    {"custom", "カスタム", "", ""},
};
int baccus_dns_provider_count(void) {
    return (int)(sizeof(baccus_dns_providers) / sizeof(baccus_dns_providers[0]));
}
const BaccusDnsProvider *baccus_dns_provider_at(int index) {
    if (index < 0 || index >= baccus_dns_provider_count()) return NULL;
    return &baccus_dns_providers[index];
}
const BaccusDnsProvider *baccus_dns_provider_by_id(const char *id) {
    int i;
    if (!id) return NULL;
    for (i = 0; i < baccus_dns_provider_count(); i++)
        if (strcmp(baccus_dns_providers[i].id, id) == 0)
            return &baccus_dns_providers[i];
    return NULL;
}
int baccus_dns_trr_mode(const char *mode) {
    if (!mode) return 5;
    if (strcmp(mode, "doh-first") == 0) return 2;
    if (strcmp(mode, "doh-only") == 0) return 3;
    return 5;
}
static int dns_append(char *out, size_t cap, size_t *used, const char *text) {
    size_t n = strlen(text);
    if (*used + n + 1 > cap) return 0;
    memcpy(out + *used, text, n + 1);
    *used += n;
    return 1;
}
static int dns_pref(char *out, size_t cap, size_t *used, int yaml,
                    const char *key, const char *value, int is_string) {
    char line[1024];
    if (yaml) {
        if (is_string) snprintf(line, sizeof(line), "  %s: \"%s\"\n", key, value);
        else snprintf(line, sizeof(line), "  %s: %s\n", key, value);
    } else {
        if (is_string) snprintf(line, sizeof(line), "user_pref(\"%s\", \"%s\");\n", key, value);
        else snprintf(line, sizeof(line), "user_pref(\"%s\", %s);\n", key, value);
    }
    return dns_append(out, cap, used, line);
}
int baccus_dns_prefs(const char *mode, const char *provider_id,
                     const char *custom_url, int tor, int yaml,
                     char *out, size_t cap) {
    const BaccusDnsProvider *provider = baccus_dns_provider_by_id(provider_id);
    const char *url = "";
    char num[16];
    size_t used = 0;
    int trr = tor ? 5 : baccus_dns_trr_mode(mode);
    if (!out || cap == 0) return 0;
    out[0] = 0;
    if (provider && provider->doh_url[0]) url = provider->doh_url;
    if (provider_id && strcmp(provider_id, "custom") == 0 && custom_url)
        url = custom_url;
    if (trr != 5 && !url[0]) trr = 5;
    snprintf(num, sizeof(num), "%d", trr);
    if (!dns_pref(out, cap, &used, yaml, "network.trr.mode", num, 0)) return 0;
    if (!dns_pref(out, cap, &used, yaml, "network.trr.uri", url, 1)) return 0;
    if (!dns_pref(out, cap, &used, yaml, "network.trr.custom_uri",
                  provider_id && strcmp(provider_id, "custom") == 0 && custom_url
                      ? custom_url : "", 1)) return 0;
    if (!dns_pref(out, cap, &used, yaml, "network.trr.default_provider_uri",
                  url, 1)) return 0;
    if (!dns_pref(out, cap, &used, yaml, "baccus.dns.mode",
                  mode ? mode : "system", 1)) return 0;
    if (!dns_pref(out, cap, &used, yaml, "baccus.dns.provider",
                  provider_id ? provider_id : "cloudflare", 1)) return 0;
    return 1;
}
