#include "baccus_ui.h"
#include <string.h>
double baccus_clamp(double v, double lo, double hi) {
    if (v < lo) return lo;
    if (v > hi) return hi;
    return v;
}
int baccus_rect_contains(BaccusRect r, double x, double y) {
    return x >= r.x && y >= r.y && x < r.x + r.w && y < r.y + r.h;
}
void baccus_layout_input_from_settings(BaccusSettings *s, double w, double h,
                                       double safe_top, double safe_bottom,
                                       BaccusLayoutInput *out) {
    const char *pos;
    const char *hand;
    memset(out, 0, sizeof(*out));
    out->viewport_w = w;
    out->viewport_h = h;
    out->safe_top = safe_top;
    out->safe_bottom = safe_bottom;
    out->toolbar_h = baccus_clamp(baccus_settings_get_num(s, "toolbarHeight"), 44, 120);
    if (out->toolbar_h == 0) out->toolbar_h = 64;
    out->button_size = baccus_clamp(baccus_settings_get_num(s, "buttonSize"), 36, 96);
    if (out->button_size == 0) out->button_size = 56;
    out->tabbar_h = 52;
    out->address_h = 56;
    out->safe_pad = baccus_settings_get_num(s, "safeAreaPadding");
    out->sidebar_w = baccus_settings_get_num(s, "panel03");
    if (out->sidebar_w == 0) out->sidebar_w = 72;
    out->corner_radius = 18;
    out->border_width = 1;
    out->bottom_tab_bar = baccus_settings_get_bool(s, "bottomTabBar");
    pos = baccus_settings_get_str(s, "addressBarPosition");
    out->address_bottom = baccus_settings_get_bool(s, "addressBarBottom") ||
                          strcmp(pos, "下") == 0;
    out->floating_pill = baccus_settings_get_bool(s, "floatingAddressPill");
    out->fullscreen = baccus_settings_get_bool(s, "fullscreen");
    out->auto_hide_bars = baccus_settings_get_bool(s, "autoHideBars");
    hand = baccus_settings_get_str(s, "oneHandMode");
    out->one_hand = strcmp(hand, "左") == 0 ? -1 : (strcmp(hand, "右") == 0 ? 1 : 0);
    out->sidebar = baccus_settings_get_bool(s, "panel01");
    out->sidebar_right = strcmp(baccus_settings_get_str(s, "panel02"), "右") == 0;
    out->bookmark_bar = baccus_settings_get_bool(s, "bookmarkBar");
    out->status_bar = baccus_settings_get_bool(s, "panel19");
}
static BaccusRect rect(double x, double y, double w, double h) {
    BaccusRect r;
    r.x = x; r.y = y; r.w = w < 0 ? 0 : w; r.h = h < 0 ? 0 : h;
    return r;
}
void baccus_layout_compute(const BaccusLayoutInput *in, BaccusLayout *out) {
    double x = in->safe_left + in->safe_pad;
    double w = in->viewport_w - in->safe_left - in->safe_right - in->safe_pad * 2;
    double top = in->safe_top;
    double bottom = in->viewport_h - in->safe_bottom;
    double content_top, content_bottom;
    memset(out, 0, sizeof(*out));
    out->button_size = in->button_size;
    out->corner_radius = in->corner_radius;
    out->border_width = in->border_width;
    if (in->fullscreen || (in->auto_hide_bars && in->bars_hidden)) {
        out->content = rect(0, 0, in->viewport_w, in->viewport_h);
        out->address_bar = rect(x, -in->address_h, w, in->address_h);
        out->tab_bar = rect(x, in->viewport_h, w, in->tabbar_h);
        out->toolbar = rect(x, in->viewport_h, w, in->toolbar_h);
        return;
    }
    if (in->sidebar) {
        double sw = baccus_clamp(in->sidebar_w, 40, 220);
        if (in->sidebar_right) {
            out->sidebar = rect(x + w - sw, top, sw, bottom - top);
            w -= sw;
        } else {
            out->sidebar = rect(x, top, sw, bottom - top);
            x += sw;
            w -= sw;
        }
    }
    if (in->one_hand != 0 && w > 420) {
        if (in->one_hand < 0) w = 420;
        else { x += w - 420; w = 420; }
    }
    content_top = top;
    content_bottom = bottom;
    if (in->status_bar) {
        out->status_bar = rect(x, content_top, w, 24);
        content_top += 24;
    }
    if (!in->address_bottom) {
        double ah = in->floating_pill ? in->address_h : in->address_h;
        double ax = in->floating_pill ? x + 12 : x;
        double aw = in->floating_pill ? w - 24 : w;
        out->address_bar = rect(ax, content_top + (in->floating_pill ? 8 : 0), aw, ah);
        content_top += ah + (in->floating_pill ? 16 : 0);
    }
    if (in->bookmark_bar) {
        out->bookmark_bar = rect(x, content_top, w, 36);
        content_top += 36;
    }
    if (!in->bottom_tab_bar) {
        out->tab_bar = rect(x, content_top, w, in->tabbar_h);
        content_top += in->tabbar_h;
    }
    out->toolbar = rect(x, content_bottom - in->toolbar_h, w, in->toolbar_h);
    content_bottom -= in->toolbar_h;
    if (in->bottom_tab_bar) {
        out->tab_bar = rect(x, content_bottom - in->tabbar_h, w, in->tabbar_h);
        content_bottom -= in->tabbar_h;
    }
    if (in->address_bottom) {
        double ah = in->address_h;
        double ax = in->floating_pill ? x + 12 : x;
        double aw = in->floating_pill ? w - 24 : w;
        out->address_bar = rect(ax, content_bottom - ah - (in->floating_pill ? 8 : 0), aw, ah);
        content_bottom -= ah + (in->floating_pill ? 16 : 0);
    }
    out->content = rect(x, content_top, w, content_bottom - content_top);
}
static int push_cmd(BaccusDrawCommand *out, int cap, int *n, BaccusDrawKind kind,
                    BaccusRect r, double radius, double line, BaccusColor color, const char *text) {
    if (*n >= cap) return 0;
    out[*n].kind = kind;
    out[*n].rect = r;
    out[*n].radius = radius;
    out[*n].line_width = line;
    out[*n].color = color;
    out[*n].text = text;
    (*n)++;
    return 1;
}
int baccus_build_draw_commands(const BaccusLayout *layout, BaccusColor accent,
                               const char *address_text, BaccusDrawCommand *out, int cap) {
    int n = 0;
    BaccusColor glass = {0.92, 0.94, 0.98, 0.82};
    BaccusColor border = {0.55, 0.6, 0.7, 0.9};
    BaccusColor text = {0.05, 0.05, 0.08, 1.0};
    if (layout->sidebar.w > 0)
        push_cmd(out, cap, &n, BACCUS_DRAW_BLUR_RECT, layout->sidebar, 0, 0, glass, NULL);
    if (layout->address_bar.w > 0) {
        push_cmd(out, cap, &n, BACCUS_DRAW_GLOW, layout->address_bar, layout->corner_radius, 6, accent, NULL);
        push_cmd(out, cap, &n, BACCUS_DRAW_BLUR_RECT, layout->address_bar, layout->corner_radius, 0, glass, NULL);
        push_cmd(out, cap, &n, BACCUS_DRAW_BORDER, layout->address_bar, layout->corner_radius, layout->border_width, border, NULL);
        push_cmd(out, cap, &n, BACCUS_DRAW_TEXT, layout->address_bar, 0, 0, text, address_text);
    }
    if (layout->tab_bar.w > 0) {
        push_cmd(out, cap, &n, BACCUS_DRAW_BLUR_RECT, layout->tab_bar, 0, 0, glass, NULL);
        push_cmd(out, cap, &n, BACCUS_DRAW_BORDER, layout->tab_bar, 0, layout->border_width, border, NULL);
    }
    if (layout->toolbar.w > 0) {
        push_cmd(out, cap, &n, BACCUS_DRAW_BLUR_RECT, layout->toolbar, 0, 0, glass, NULL);
        push_cmd(out, cap, &n, BACCUS_DRAW_BORDER, layout->toolbar, 0, layout->border_width, border, NULL);
    }
    if (layout->bookmark_bar.w > 0)
        push_cmd(out, cap, &n, BACCUS_DRAW_BLUR_RECT, layout->bookmark_bar, 0, 0, glass, NULL);
    if (layout->status_bar.w > 0)
        push_cmd(out, cap, &n, BACCUS_DRAW_TEXT, layout->status_bar, 0, 0, text, "Baccus");
    return n;
}
static int contains_text(const char *hay, const char *needle) {
    size_t n, i, j;
    if (!needle || !*needle) return 1;
    n = strlen(needle);
    for (i = 0; hay[i]; i++) {
        for (j = 0; j < n; j++) {
            char a = hay[i + j], b = needle[j];
            if (a >= 'A' && a <= 'Z') a = (char)(a - 'A' + 'a');
            if (b >= 'A' && b <= 'Z') b = (char)(b - 'A' + 'a');
            if (a != b) break;
        }
        if (j == n) return 1;
    }
    return 0;
}
int baccus_settings_filter(const char *query, const char *genre, int *out_ids, int cap) {
    int i, n = 0;
    for (i = 0; i < baccus_feature_count && n < cap; i++) {
        const BaccusFeature *f = &baccus_features[i];
        if (genre && *genre && strcmp(f->genre, genre) != 0) continue;
        if (!contains_text(f->title, query) && !contains_text(f->key, query) &&
            !contains_text(f->origin, query) && !contains_text(f->genre, query)) continue;
        out_ids[n++] = f->id;
    }
    return n;
}
