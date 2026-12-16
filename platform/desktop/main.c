#include "baccus_core.h"
#include "baccus_ui.h"
#include "baccus_ext.h"
#include "baccus_light.h"
#include "baccus_log.h"
#include <stdio.h>
#include <string.h>
#include <stdlib.h>
static int selftest(void) {
    BaccusSettings s;
    BaccusTabs t;
    BaccusHistory h;
    BaccusLayoutInput in;
    BaccusLayout layout;
    BaccusDrawCommand cmds[32];
    char url[1024];
    char host[256];
    char injection[65536];
    double xs[] = {0, 50, 100, 100, 50, 0, 0};
    double ys[] = {50, 0, 50, 100, 150, 100, 50};
    int fails = 0;
    int ids[1200];
    baccus_settings_init(&s);
    if (baccus_feature_count != 444) fails++;
    if (baccus_genre_count() != 44) fails++;
    if (!baccus_feature_by_key("bottomTabBar")) fails++;
    if (!baccus_settings_set_bool(&s, "bottomTabBar", 1)) fails++;
    if (!baccus_settings_get_bool(&s, "bottomTabBar")) fails++;
    if (!baccus_normalize_input("example.com/path", NULL, url, sizeof(url))) fails++;
    if (strcmp(url, "https://example.com/path") != 0) fails++;
    if (!baccus_normalize_input("hello world", NULL, url, sizeof(url))) fails++;
    if (!strstr(url, "hello+world")) fails++;
    if (!baccus_host_of("https://example.com:8080/a", host, sizeof(host))) fails++;
    if (strcmp(host, "example.com") != 0) fails++;
    baccus_tabs_init(&t);
    if (baccus_tabs_add(&t, "https://example.com", 0) != 0) fails++;
    if (baccus_tabs_add(&t, "https://example.org", 1) != 1) fails++;
    if (!baccus_tabs_close(&t, 1)) fails++;
    if (baccus_tabs_restore_closed(&t) < 0) fails++;
    if (baccus_gesture_classify(xs, ys, 7) != BACCUS_GESTURE_CIRCLE) fails++;
    baccus_history_init(&h);
    baccus_history_add(&h, "Example", "https://example.com", 100);
    baccus_history_add(&h, "Example", "https://example.com", 200);
    if (h.count != 1 || h.items[0].visits != 2) fails++;
    if (baccus_history_search(&h, "exam", ids, 10) != 1) fails++;
    baccus_layout_input_from_settings(&s, 375, 667, 20, 0, &in);
    baccus_layout_compute(&in, &layout);
    if (layout.content.w <= 0 || layout.content.h <= 0) fails++;
    if (layout.address_bar.w <= 0) fails++;
    if (baccus_build_draw_commands(&layout, baccus_accent_color(0), "example.com", cmds, 32) < 3) fails++;
    if (baccus_settings_filter("", NULL, ids, 1200) != 444) fails++;
    if (!baccus_build_page_injection(&s, injection, sizeof(injection))) fails++;
    if (!strstr(injection, "baccus-style")) fails++;

    {
        BaccusExtRegistry reg;
        BaccusExtension ext;
        BaccusThemeTokens theme;
        BaccusTor tor;
        BaccusWebExtHost host;
        unsigned char packet[512];
        char redirect[256];
        char css[1024];
        char dl[1024];
        char idbuf[256];
        baccus_ext_registry_init(&reg);
        if (!baccus_ext_parse_manifest(
            "{\"id\":\"example.toolbar-button\",\"name\":\"Toolbar\",\"version\":\"1.0\","
            "\"kind\":\"toolbar\",\"manifest_version\":2,\"permissions\":[\"tabs\",\"storage\"],\"entry\":\"button.json\"}",
            &ext)) fails++;
        if (!baccus_ext_register(&reg, &ext)) fails++;
        if (reg.count != 1) fails++;
        if (!baccus_ext_has_permission(&ext, "tabs")) fails++;
        if (!baccus_ext_mark_loaded(&reg, "example.toolbar-button")) fails++;
        if (!baccus_theme_parse_tokens(
            "{\"accent\":\"#0060df\",\"background\":\"#f9f9fb\",\"foreground\":\"#15141a\","
            "\"toolbar\":\"#ffffff\",\"cornerRadius\":8,\"spacing\":8,\"shadow\":0.18,\"fontScale\":1.0,\"dark\":0}",
            &theme)) fails++;
        if (strcmp(theme.accent, "#0060df") != 0) fails++;
        baccus_tor_init(&tor);
        if (tor.socks_port != 9050) fails++;
        if (baccus_tor_build_socks5_greeting(packet, sizeof(packet)) != 3) fails++;
        if (packet[0] != 5) fails++;
        if (baccus_tor_build_socks5_connect("example.com", 443, packet, sizeof(packet)) <= 0) fails++;
        if (!baccus_tor_parse_bootstrap("650 STATUS_CLIENT NOTICE BOOTSTRAP PROGRESS=100", &tor)) fails++;
        if (tor.state != BACCUS_TOR_CONNECTED) fails++;
        baccus_webext_host_init(&host);
        baccus_webext_add_rule(&host, "1", "||ads.example^", "block", NULL, 1);
        baccus_webext_add_rule(&host, "2", "||doubleclick.net^", "block", NULL, 1);
        if (baccus_webext_decide(&host, "https://ads.example/banner.js", redirect, sizeof(redirect)) != BACCUS_WEBEXT_BLOCK) fails++;
        if (baccus_webext_decide(&host, "https://example.com/", redirect, sizeof(redirect)) != BACCUS_WEBEXT_ALLOW) fails++;
        baccus_webext_add_cosmetic(&host, ".ad");
        baccus_webext_add_cosmetic(&host, "ins.adsbygoogle");
        if (!baccus_webext_build_cosmetic_css(&host, css, sizeof(css))) fails++;
        if (!strstr(css, "display:none")) fails++;
        if (baccus_store_detect("https://addons.mozilla.org/en-US/firefox/addon/ublock-origin/") != BACCUS_STORE_FIREFOX) fails++;
        if (baccus_store_detect("https://chromewebstore.google.com/detail/adblock/cjpalhdlnbpafiamejdnhcphjbkeiagm") != BACCUS_STORE_CHROME) fails++;
        if (baccus_store_detect("https://addons.opera.com/en/extensions/details/ublock/") != BACCUS_STORE_OPERA) fails++;
        if (!baccus_store_extract_id(BACCUS_STORE_FIREFOX,
            "https://addons.mozilla.org/en-US/firefox/addon/ublock-origin/", idbuf, sizeof(idbuf))) fails++;
        if (strcmp(idbuf, "ublock-origin") != 0) fails++;
        if (!baccus_store_download_url(BACCUS_STORE_FIREFOX, "ublock-origin", dl, sizeof(dl))) fails++;
        if (!strstr(dl, ".xpi")) fails++;
        if (!baccus_store_download_url(BACCUS_STORE_CHROME, "cjpalhdlnbpafiamejdnhcphjbkeiagm", dl, sizeof(dl))) fails++;
        if (!strstr(dl, "crx")) fails++;
        if (baccus_store_download_url(BACCUS_STORE_SAFARI, "id123", dl, sizeof(dl))) fails++;
        if (!baccus_ext_package_kind("addon.xpi", idbuf, sizeof(idbuf))) fails++;
        if (!baccus_ext_package_kind("addon.baccus-ext", idbuf, sizeof(idbuf))) fails++;
    }
    if (!baccus_light_selftest()) fails++;
    printf("selftest: %s\n", fails == 0 ? "ok" : "fail");
    printf("features: %d\n", baccus_feature_count);
    printf("genres: %d\n", baccus_genre_count());
    return fails == 0 ? 0 : 1;
}
static void print_features(const char *genre) {
    int i;
    for (i = 0; i < baccus_feature_count; i++) {
        const BaccusFeature *f = &baccus_features[i];
        if (genre && strcmp(f->genre, genre) != 0) continue;
        printf("%s\t%s\t%s\n", f->genre, f->key, f->title);
    }
}
static void print_genres(void) {
    int i;
    for (i = 0; i < baccus_genre_count(); i++) {
        const char *g = baccus_genre_at(i);
        printf("%s\t%d\n", g, baccus_genre_feature_count(g));
    }
}
static void print_layout(double w, double h) {
    BaccusSettings s;
    BaccusLayoutInput in;
    BaccusLayout l;
    baccus_settings_init(&s);
    baccus_layout_input_from_settings(&s, w, h, 20, 0, &in);
    baccus_layout_compute(&in, &l);
    printf("content %.0f %.0f %.0f %.0f\n", l.content.x, l.content.y, l.content.w, l.content.h);
    printf("address %.0f %.0f %.0f %.0f\n", l.address_bar.x, l.address_bar.y, l.address_bar.w, l.address_bar.h);
    printf("tabbar %.0f %.0f %.0f %.0f\n", l.tab_bar.x, l.tab_bar.y, l.tab_bar.w, l.tab_bar.h);
    printf("toolbar %.0f %.0f %.0f %.0f\n", l.toolbar.x, l.toolbar.y, l.toolbar.w, l.toolbar.h);
}
int main(int argc, char **argv) {
    const char *log_dir = getenv("BACCUS_LOG_DIR");
    int crash_pending = baccus_log_install(log_dir ? log_dir : ".");
    atexit(baccus_log_mark_ready);
    if (argc >= 2 && strcmp(argv[1], "--log-report") == 0) {
        static char report[262144];
        int n = baccus_log_report(report, sizeof(report));
        if (n > 0) fwrite(report, 1, (size_t)n, stdout);
        baccus_log_mark_ready();
        return 0;
    }
    if (crash_pending) {
        printf("Baccus: previous run crashed.\n");
        printf("Log: baccus-log.txt (run with --log-report to copy)\n");
        printf("Press Enter (OK) to continue.\n");
        fflush(stdout);
        if (getchar() == EOF) return 0;
        baccus_log_write("crash screen OK, proceed to UI");
    }
    if (argc >= 2 && strcmp(argv[1], "--version") == 0) {
        printf("Baccus %s\n", baccus_version());
        return 0;
    }
    if (argc >= 2 && strcmp(argv[1], "--selftest") == 0) return selftest();
    if (argc >= 2 && strcmp(argv[1], "--features") == 0) {
        print_features(argc >= 3 ? argv[2] : NULL);
        return 0;
    }
    if (argc >= 2 && strcmp(argv[1], "--genres") == 0) {
        print_genres();
        return 0;
    }
    if (argc >= 4 && strcmp(argv[1], "--layout") == 0) {
        print_layout(atof(argv[2]), atof(argv[3]));
        return 0;
    }
    if (argc >= 3 && strcmp(argv[1], "--normalize") == 0) {
        char url[1024];
        baccus_normalize_input(argv[2], NULL, url, sizeof(url));
        printf("%s\n", url);
        return 0;
    }
    printf("Baccus %s\n", baccus_version());
    printf("features: %d\n", baccus_feature_count);
    printf("genres: %d\n", baccus_genre_count());
    printf("usage: baccus [--version|--selftest|--features [genre]|--genres|--layout W H|--normalize INPUT|--log-report]\n");
    baccus_log_mark_ready();
    return 0;
}
