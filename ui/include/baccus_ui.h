#ifndef BACCUS_UI_H
#define BACCUS_UI_H
#include "baccus_core.h"
#ifdef __cplusplus
extern "C" {
#endif
typedef struct { double x, y, w, h; } BaccusRect;
typedef struct {
    double viewport_w;
    double viewport_h;
    double safe_top;
    double safe_bottom;
    double safe_left;
    double safe_right;
    double toolbar_h;
    double button_size;
    double tabbar_h;
    double address_h;
    double safe_pad;
    double sidebar_w;
    double corner_radius;
    double border_width;
    int bottom_tab_bar;
    int address_bottom;
    int floating_pill;
    int fullscreen;
    int auto_hide_bars;
    int bars_hidden;
    int one_hand;
    int sidebar;
    int sidebar_right;
    int bookmark_bar;
    int status_bar;
} BaccusLayoutInput;
typedef struct {
    BaccusRect content;
    BaccusRect address_bar;
    BaccusRect tab_bar;
    BaccusRect toolbar;
    BaccusRect sidebar;
    BaccusRect bookmark_bar;
    BaccusRect status_bar;
    double button_size;
    double corner_radius;
    double border_width;
} BaccusLayout;
void baccus_layout_input_from_settings(BaccusSettings *s, double w, double h,
                                       double safe_top, double safe_bottom,
                                       BaccusLayoutInput *out);
void baccus_layout_compute(const BaccusLayoutInput *in, BaccusLayout *out);
typedef enum {
    BACCUS_DRAW_BLUR_RECT = 1,
    BACCUS_DRAW_ROUNDED_RECT,
    BACCUS_DRAW_BORDER,
    BACCUS_DRAW_GLOW,
    BACCUS_DRAW_TEXT,
    BACCUS_DRAW_ICON
} BaccusDrawKind;
typedef struct {
    BaccusDrawKind kind;
    BaccusRect rect;
    double radius;
    double line_width;
    BaccusColor color;
    const char *text;
} BaccusDrawCommand;
int baccus_build_draw_commands(const BaccusLayout *layout, BaccusColor accent,
                               const char *address_text, BaccusDrawCommand *out, int cap);
int baccus_settings_filter(const char *query, const char *genre, int *out_ids, int cap);
int baccus_rect_contains(BaccusRect r, double x, double y);
double baccus_clamp(double v, double lo, double hi);
#ifdef __cplusplus
}
#endif
#endif
