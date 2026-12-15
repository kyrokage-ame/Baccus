#include "baccus_ext.h"
#include <string.h>
#include <stdlib.h>
#include <stdio.h>
static int json_string(const char *json, const char *key, char *out, size_t cap) {
    char pattern[128];
    const char *p;
    size_t n = 0;
    snprintf(pattern, sizeof(pattern), "\"%s\"", key);
    p = strstr(json, pattern);
    if (!p) return 0;
    p = strchr(p + strlen(pattern), ':');
    if (!p) return 0;
    p++;
    while (*p == ' ' || *p == '\t' || *p == '\n' || *p == '\r') p++;
    if (*p != '"') return 0;
    p++;
    while (*p && *p != '"' && n + 1 < cap) {
        if (*p == '\\' && p[1]) p++;
        out[n++] = *p++;
    }
    out[n] = 0;
    return 1;
}
static int json_int(const char *json, const char *key, int fallback) {
    char pattern[128];
    const char *p;
    snprintf(pattern, sizeof(pattern), "\"%s\"", key);
    p = strstr(json, pattern);
    if (!p) return fallback;
    p = strchr(p + strlen(pattern), ':');
    if (!p) return fallback;
    return atoi(p + 1);
}
static double json_double(const char *json, const char *key, double fallback) {
    char pattern[128];
    const char *p;
    snprintf(pattern, sizeof(pattern), "\"%s\"", key);
    p = strstr(json, pattern);
    if (!p) return fallback;
    p = strchr(p + strlen(pattern), ':');
    if (!p) return fallback;
    return atof(p + 1);
}
static void json_string_array_join(const char *json, const char *key, char *out, size_t cap) {
    char pattern[128];
    const char *p;
    size_t used = 0;
    out[0] = 0;
    snprintf(pattern, sizeof(pattern), "\"%s\"", key);
    p = strstr(json, pattern);
    if (!p) return;
    p = strchr(p + strlen(pattern), '[');
    if (!p) return;
    p++;
    while (*p && *p != ']') {
        if (*p == '"') {
            p++;
            if (used > 0 && used + 1 < cap) out[used++] = ',';
            while (*p && *p != '"' && used + 1 < cap) out[used++] = *p++;
            if (*p == '"') p++;
        } else {
            p++;
        }
    }
    out[used] = 0;
}
void baccus_ext_registry_init(BaccusExtRegistry *r) { memset(r, 0, sizeof(*r)); }
int baccus_ext_parse_manifest(const char *json, BaccusExtension *out) {
    if (!json || !out) return 0;
    memset(out, 0, sizeof(*out));
    json_string(json, "id", out->id, sizeof(out->id));
    if (!out->id[0]) {
        char name[96];
        if (json_string(json, "name", name, sizeof(name)))
            snprintf(out->id, sizeof(out->id), "%s", name);
    }
    json_string(json, "name", out->name, sizeof(out->name));
    json_string(json, "version", out->version, sizeof(out->version));
    json_string(json, "kind", out->kind, sizeof(out->kind));
    if (!out->kind[0]) snprintf(out->kind, sizeof(out->kind), "%s", "webextension");
    json_string(json, "entry", out->entry, sizeof(out->entry));
    if (!out->entry[0]) json_string(json, "default_popup", out->entry, sizeof(out->entry));
    if (!out->entry[0]) json_string(json, "service_worker", out->entry, sizeof(out->entry));
    json_string_array_join(json, "permissions", out->permissions, sizeof(out->permissions));
    out->manifest_version = json_int(json, "manifest_version", 2);
    out->enabled = 1;
    out->loaded = 0;
    return out->id[0] != 0 && out->name[0] != 0;
}
int baccus_ext_register(BaccusExtRegistry *r, const BaccusExtension *ext) {
    int i;
    for (i = 0; i < r->count; i++) {
        if (strcmp(r->items[i].id, ext->id) == 0) {
            r->items[i] = *ext;
            return 1;
        }
    }
    if (r->count >= BACCUS_MAX_EXTENSIONS) return 0;
    r->items[r->count++] = *ext;
    return 1;
}
BaccusExtension *baccus_ext_find(BaccusExtRegistry *r, const char *id) {
    int i;
    for (i = 0; i < r->count; i++)
        if (strcmp(r->items[i].id, id) == 0) return &r->items[i];
    return NULL;
}
int baccus_ext_set_enabled(BaccusExtRegistry *r, const char *id, int enabled) {
    BaccusExtension *e = baccus_ext_find(r, id);
    if (!e) return 0;
    e->enabled = enabled;
    if (!enabled) e->loaded = 0;
    return 1;
}
int baccus_ext_mark_loaded(BaccusExtRegistry *r, const char *id) {
    BaccusExtension *e = baccus_ext_find(r, id);
    if (!e || !e->enabled) return 0;
    e->loaded = 1;
    return 1;
}
int baccus_ext_has_permission(const BaccusExtension *ext, const char *permission) {
    char buf[560];
    snprintf(buf, sizeof(buf), ",%s,", ext->permissions);
    char needle[128];
    snprintf(needle, sizeof(needle), ",%s,", permission);
    return strstr(buf, needle) != NULL || strstr(ext->permissions, "<all_urls>") != NULL;
}
int baccus_theme_parse_tokens(const char *json, BaccusThemeTokens *out) {
    if (!json || !out) return 0;
    memset(out, 0, sizeof(*out));
    json_string(json, "accent", out->accent, sizeof(out->accent));
    json_string(json, "background", out->background, sizeof(out->background));
    json_string(json, "foreground", out->foreground, sizeof(out->foreground));
    json_string(json, "toolbar", out->toolbar, sizeof(out->toolbar));
    out->corner_radius = json_double(json, "cornerRadius", 18);
    out->spacing = json_double(json, "spacing", 8);
    out->shadow = json_double(json, "shadow", 0.25);
    out->font_scale = json_double(json, "fontScale", 1.0);
    out->dark = json_int(json, "dark", 0);
    return out->accent[0] != 0;
}
void baccus_tor_init(BaccusTor *tor) {
    memset(tor, 0, sizeof(*tor));
    tor->state = BACCUS_TOR_OFF;
    snprintf(tor->socks_host, sizeof(tor->socks_host), "%s", "127.0.0.1");
    tor->socks_port = 9050;
    snprintf(tor->control_host, sizeof(tor->control_host), "%s", "127.0.0.1");
    tor->control_port = 9051;
}
const char *baccus_tor_state_name(BaccusTorState state) {
    switch (state) {
        case BACCUS_TOR_CONNECTING: return "connecting";
        case BACCUS_TOR_CONNECTED: return "connected";
        case BACCUS_TOR_FAILED: return "failed";
        default: return "off";
    }
}
int baccus_tor_build_socks5_greeting(unsigned char *out, size_t cap) {
    if (cap < 3) return 0;
    out[0] = 5;
    out[1] = 1;
    out[2] = 0;
    return 3;
}
int baccus_tor_build_socks5_connect(const char *host, int port, unsigned char *out, size_t cap) {
    size_t host_len = strlen(host);
    size_t need = 7 + host_len;
    if (cap < need || host_len > 255) return 0;
    out[0] = 5;
    out[1] = 1;
    out[2] = 0;
    out[3] = 3;
    out[4] = (unsigned char)host_len;
    memcpy(out + 5, host, host_len);
    out[5 + host_len] = (unsigned char)((port >> 8) & 0xff);
    out[6 + host_len] = (unsigned char)(port & 0xff);
    return (int)need;
}
int baccus_tor_parse_bootstrap(const char *line, BaccusTor *tor) {
    const char *p = strstr(line, "BOOTSTRAP PROGRESS=");
    if (!p) p = strstr(line, "progress=");
    if (!p) return 0;
    p = strchr(p, '=');
    if (!p) return 0;
    tor->bootstrap_percent = atoi(p + 1);
    if (tor->bootstrap_percent >= 100) tor->state = BACCUS_TOR_CONNECTED;
    else if (tor->bootstrap_percent > 0) tor->state = BACCUS_TOR_CONNECTING;
    return 1;
}
int baccus_tor_build_control_command(const char *command, char *out, size_t cap) {
    int w = snprintf(out, cap, "%s\r\n", command);
    return w > 0 && (size_t)w < cap;
}
void baccus_webext_host_init(BaccusWebExtHost *host) { memset(host, 0, sizeof(*host)); }
int baccus_webext_add_rule(BaccusWebExtHost *host, const char *id, const char *url_filter,
                           const char *action, const char *redirect, int priority) {
    BaccusNetRule *r;
    if (host->count >= BACCUS_MAX_NET_RULES) return 0;
    r = &host->rules[host->count++];
    memset(r, 0, sizeof(*r));
    snprintf(r->id, sizeof(r->id), "%s", id);
    snprintf(r->url_filter, sizeof(r->url_filter), "%s", url_filter);
    snprintf(r->action, sizeof(r->action), "%s", action);
    snprintf(r->redirect, sizeof(r->redirect), "%s", redirect ? redirect : "");
    r->priority = priority;
    return 1;
}
static int url_filter_match(const char *filter, const char *url) {
    char buf[256];
    char *p;
    snprintf(buf, sizeof(buf), "%s", filter);
    if (strncmp(buf, "||", 2) == 0) memmove(buf, buf + 2, strlen(buf) - 1);
    if (buf[0] == '|') memmove(buf, buf + 1, strlen(buf));
    p = strchr(buf, '^');
    if (p) *p = 0;
    p = strchr(buf, '*');
    if (p) *p = 0;
    p = strchr(buf, '$');
    if (p) *p = 0;
    if (!buf[0]) return 0;
    return strstr(url, buf) != NULL;
}
BaccusWebExtDecision baccus_webext_decide(BaccusWebExtHost *host, const char *url,
                                          char *redirect_out, size_t cap) {
    int i, best_priority = -1;
    BaccusWebExtDecision decision = BACCUS_WEBEXT_ALLOW;
    for (i = 0; i < host->count; i++) {
        BaccusNetRule *r = &host->rules[i];
        if (!url_filter_match(r->url_filter, url)) continue;
        if (r->priority < best_priority) continue;
        best_priority = r->priority;
        if (strcmp(r->action, "block") == 0) decision = BACCUS_WEBEXT_BLOCK;
        else if (strcmp(r->action, "redirect") == 0) {
            decision = BACCUS_WEBEXT_REDIRECT;
            if (redirect_out && cap) snprintf(redirect_out, cap, "%s", r->redirect);
        } else if (strcmp(r->action, "allow") == 0) decision = BACCUS_WEBEXT_ALLOW;
    }
    return decision;
}
static int append_csv(char *out, size_t cap, const char *value) {
    size_t used = strlen(out);
    size_t need = strlen(value) + (used ? 1 : 0);
    if (used + need + 1 > cap) return 0;
    if (used) out[used++] = ',';
    memcpy(out + used, value, strlen(value) + 1);
    return 1;
}
int baccus_webext_add_cosmetic(BaccusWebExtHost *host, const char *selector) {
    return append_csv(host->cosmetic_selectors, sizeof(host->cosmetic_selectors), selector);
}
int baccus_webext_add_scriptlet(BaccusWebExtHost *host, const char *name) {
    return append_csv(host->scriptlets, sizeof(host->scriptlets), name);
}
int baccus_webext_build_cosmetic_css(BaccusWebExtHost *host, char *out, size_t cap) {
    int w;
    if (!host->cosmetic_selectors[0]) {
        if (cap) out[0] = 0;
        return 1;
    }
    w = snprintf(out, cap, "%s{display:none!important}", host->cosmetic_selectors);
    return w > 0 && (size_t)w < cap;
}
int baccus_webext_normalize_manifest(const char *json, char *out, size_t cap) {
    BaccusExtension ext;
    const char *source = "firefox";
    int w;
    if (!baccus_ext_parse_manifest(json, &ext)) return 0;
    if (strstr(json, "\"service_worker\"")) source = "chrome";
    if (strstr(json, "safari")) source = "safari";
    if (strstr(json, "opr.") || strstr(json, "\"sidebar_action\"")) source = "opera";
    w = snprintf(out, cap,
        "{\"id\":\"%s\",\"name\":\"%s\",\"version\":\"%s\",\"manifest_version\":%d,"
        "\"source\":\"%s\",\"permissions\":\"%s\",\"entry\":\"%s\"}",
        ext.id, ext.name, ext.version, ext.manifest_version, source,
        ext.permissions, ext.entry);
    return w > 0 && (size_t)w < cap;
}
BaccusStore baccus_store_detect(const char *url) {
    if (!url) return BACCUS_STORE_NONE;
    if (strstr(url, "addons.mozilla.org")) return BACCUS_STORE_FIREFOX;
    if (strstr(url, "chromewebstore.google.com") || strstr(url, "chrome.google.com/webstore"))
        return BACCUS_STORE_CHROME;
    if (strstr(url, "addons.opera.com")) return BACCUS_STORE_OPERA;
    if (strstr(url, "apps.apple.com") || strstr(url, "safari-extensions"))
        return BACCUS_STORE_SAFARI;
    return BACCUS_STORE_NONE;
}
const char *baccus_store_name(BaccusStore store) {
    switch (store) {
        case BACCUS_STORE_FIREFOX: return "firefox";
        case BACCUS_STORE_CHROME: return "chrome";
        case BACCUS_STORE_OPERA: return "opera";
        case BACCUS_STORE_SAFARI: return "safari";
        default: return "none";
    }
}
static int copy_segment(const char *start, char *out, size_t cap) {
    size_t n = 0;
    while (start[n] && start[n] != '/' && start[n] != '?' && start[n] != '#' && n + 1 < cap) {
        out[n] = start[n];
        n++;
    }
    out[n] = 0;
    return n > 0;
}
int baccus_store_extract_id(BaccusStore store, const char *url, char *out, size_t cap) {
    const char *p;
    if (store == BACCUS_STORE_CHROME) {
        p = strstr(url, "/detail/");
        if (p) {
            p += 8;
            p = strchr(p, '/');
            if (p) return copy_segment(p + 1, out, cap);
        }
        p = strrchr(url, '/');
        if (p) return copy_segment(p + 1, out, cap);
        return 0;
    }
    if (store == BACCUS_STORE_FIREFOX) {
        p = strstr(url, "/addon/");
        if (p) return copy_segment(p + 7, out, cap);
        return 0;
    }
    if (store == BACCUS_STORE_OPERA) {
        p = strstr(url, "/details/");
        if (p) return copy_segment(p + 9, out, cap);
        return 0;
    }
    if (store == BACCUS_STORE_SAFARI) {
        p = strstr(url, "/id");
        if (p) return copy_segment(p + 1, out, cap);
        return 0;
    }
    return 0;
}
int baccus_store_download_url(BaccusStore store, const char *id_or_url, char *out, size_t cap) {
    char id[256];
    int w = 0;
    if (store == BACCUS_STORE_FIREFOX) {
        if (strstr(id_or_url, ".xpi")) {
            w = snprintf(out, cap, "%s", id_or_url);
        } else {
            if (!baccus_store_extract_id(store, id_or_url, id, sizeof(id)))
                snprintf(id, sizeof(id), "%s", id_or_url);
            w = snprintf(out, cap,
                "https://addons.mozilla.org/firefox/downloads/latest/%s/addon-%s-latest.xpi", id, id);
        }
    } else if (store == BACCUS_STORE_CHROME) {
        if (!baccus_store_extract_id(store, id_or_url, id, sizeof(id)))
            snprintf(id, sizeof(id), "%s", id_or_url);
        w = snprintf(out, cap,
            "https://clients2.google.com/service/update2/crx?response=redirect&prodversion=120.0&acceptformat=crx2,crx3&x=id%%3D%s%%26uc", id);
    } else if (store == BACCUS_STORE_OPERA) {
        if (strstr(id_or_url, "addons.opera.com")) {
            if (!baccus_store_extract_id(store, id_or_url, id, sizeof(id)))
                snprintf(id, sizeof(id), "%s", id_or_url);
        } else {
            snprintf(id, sizeof(id), "%s", id_or_url);
        }
        w = snprintf(out, cap, "https://addons.opera.com/extensions/download/%s/", id);
    } else if (store == BACCUS_STORE_SAFARI) {
        return 0;
    }
    return w > 0 && (size_t)w < cap;
}
int baccus_ext_package_kind(const char *filename, char *out, size_t cap) {
    const char *ext = strrchr(filename, '.');
    const char *kind = "unknown";
    if (!ext) return 0;
    if (strcmp(ext, ".xpi") == 0) kind = "xpi";
    else if (strcmp(ext, ".crx") == 0) kind = "crx";
    else if (strcmp(ext, ".zip") == 0) kind = "zip";
    else if (strcmp(ext, ".baccus-ext") == 0) kind = "baccus-ext";
    else return 0;
    snprintf(out, cap, "%s", kind);
    return 1;
}
