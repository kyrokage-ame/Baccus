package app.kyrokageame.baccus;

import android.app.Activity;
import android.app.Dialog;
import android.graphics.drawable.ColorDrawable;
import android.view.Window;
import android.widget.ScrollView;
import android.content.ComponentName;
import android.content.Context;
import android.content.SharedPreferences;
import android.content.pm.PackageManager;
import android.content.res.ColorStateList;
import android.content.res.Configuration;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Canvas;
import android.graphics.ColorMatrix;
import android.graphics.ColorMatrixColorFilter;
import android.graphics.Rect;
import android.graphics.Color;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.graphics.drawable.Drawable;
import android.graphics.drawable.GradientDrawable;
import android.graphics.drawable.LayerDrawable;
import android.graphics.drawable.RippleDrawable;
import android.view.Gravity;
import android.view.View;
import android.view.ViewGroup;
import android.widget.LinearLayout;
import android.widget.Switch;
import android.widget.TextView;
import java.io.File;
import java.io.FileOutputStream;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONObject;

public final class Ui {
    private Ui() {
    }

    public static final class Palette {
        public int bg;
        public int surface;
        public int surface2;
        public int bar;
        public int text;
        public int muted;
        public int line;
        public int accent;
        public int scrim;
        public boolean dark;
        public boolean blue;
        public boolean photo;
    }

    public static final String[] THEME_IDS = {"system", "white", "dark", "black", "blue"};
    public static final String[] THEME_NAMES = {
        "システム追従", "ホワイト", "ダーク", "ブラック", "青"
    };
    public static final String[] PRESET_IDS = {
        "floating", "flat", "compact", "bottombar", "topbar",
        "orion", "firefox", "cake"
    };
    public static final String[] PRESET_NAMES = {
        "フローティング", "フラット", "コンパクト", "下部バー", "上部バー",
        "Orion風", "Firefox風", "Cake風"
    };
    public static final String[] TAB_LAYOUT_IDS = {"list"};
    public static final String[] TAB_LAYOUT_NAMES = {"リスト"};
    public static final String[] SIDEBAR_IDS = {
        "tabs", "bookmarks", "history", "extensions", "downloads",
        "clock", "pdf", "store", "settings"
    };
    public static final String[] SIDEBAR_NAMES = {
        "タブ一覧", "ブックマーク", "履歴", "拡張機能", "ダウンロード",
        "時計", "PDFを開く", "拡張機能ストア", "設定"
    };
    public static final String DEFAULT_RSS_TITLE = "NHKニュース";
    public static final String DEFAULT_RSS_URL =
            "https://www3.nhk.or.jp/rss/news/cat0.xml";
    public static final String[] ICON_IDS = {
        "white", "default", "dark", "blue", "mono", "black"
    };
    public static final String[] ICON_NAMES = {
        "ホワイト", "標準", "ダーク", "ブルー", "モノクロ", "ブラック"
    };
    public static final String[] ICON_ALIASES = {
        ".IconWhite", ".IconDefault", ".IconDark", ".IconBlue", ".IconMono", ".IconBlack"
    };

    private static SharedPreferences prefs(Context ctx) {
        return FeatureStore.prefs(ctx);
    }

    public static int dp(Context ctx, float v) {
        return Math.round(v * ctx.getResources().getDisplayMetrics().density);
    }

    public static String themeId(Context ctx) {
        return prefs(ctx).getString("theme.id", "white");
    }

    public static boolean systemDark(Context ctx) {
        int mode = ctx.getResources().getConfiguration().uiMode
                & Configuration.UI_MODE_NIGHT_MASK;
        return mode == Configuration.UI_MODE_NIGHT_YES;
    }

    public static Palette palette(Context ctx) {
        Palette p = new Palette();
        String theme = themeId(ctx);
        if ("system".equals(theme)) theme = systemDark(ctx) ? "dark" : "white";
        if ("dark".equals(theme)) {
            p.bg = Color.rgb(28, 28, 30);
            p.surface = Color.rgb(44, 44, 46);
            p.surface2 = Color.rgb(58, 58, 60);
            p.bar = Color.rgb(44, 44, 46);
            p.text = Color.WHITE;
            p.muted = Color.rgb(152, 152, 159);
            p.line = Color.argb(38, 255, 255, 255);
            p.accent = Color.rgb(10, 132, 255);
            p.dark = true;
        } else if ("black".equals(theme)) {
            p.bg = Color.BLACK;
            p.surface = Color.rgb(18, 18, 20);
            p.surface2 = Color.rgb(28, 28, 30);
            p.bar = Color.rgb(18, 18, 20);
            p.text = Color.WHITE;
            p.muted = Color.rgb(142, 142, 147);
            p.line = Color.argb(44, 255, 255, 255);
            p.accent = Color.rgb(10, 132, 255);
            p.dark = true;
        } else if ("blue".equals(theme)) {
            p.bg = Color.rgb(4, 8, 22);
            p.surface = Color.rgb(10, 22, 48);
            p.surface2 = Color.rgb(16, 34, 68);
            p.bar = Color.rgb(10, 22, 48);
            p.text = Color.rgb(232, 242, 255);
            p.muted = Color.rgb(148, 176, 214);
            p.line = Color.argb(110, 64, 140, 220);
            p.accent = Color.rgb(0, 176, 255);
            p.dark = true;
            p.blue = true;
        } else {
            p.bg = Color.rgb(242, 242, 247);
            p.surface = Color.WHITE;
            p.surface2 = Color.rgb(233, 233, 238);
            p.bar = Color.WHITE;
            p.text = Color.rgb(17, 17, 20);
            p.muted = Color.rgb(110, 110, 115);
            p.line = Color.argb(24, 0, 0, 0);
            p.accent = Color.rgb(0, 122, 255);
            p.dark = false;
        }
        if (prefs(ctx).getBoolean("theme.custom", false)) {
            p.bg = prefs(ctx).getInt("theme.customBg", p.bg);
            p.surface = prefs(ctx).getInt("theme.customSurface", p.surface);
            p.surface2 = prefs(ctx).getInt("theme.customSurface2", p.surface2);
            p.bar = prefs(ctx).getInt("theme.customBar", p.bar);
            p.text = prefs(ctx).getInt("theme.customText", p.text);
            p.muted = prefs(ctx).getInt("theme.customMuted", p.muted);
            p.dark = prefs(ctx).getBoolean("theme.customDark", p.dark);
            p.blue = false;
        }
        int accent = prefs(ctx).getInt("style.accent", 0);
        if (accent != 0) p.accent = accent;
        if (photoEnabled(ctx)) {
            p.photo = true;
            p.blue = false;
            p.dark = photoDark(ctx);
            p.bg = Color.TRANSPARENT;
            if (p.dark) {
                p.surface = Color.argb(205, 28, 28, 30);
                p.surface2 = Color.argb(175, 58, 58, 60);
                p.bar = Color.argb(205, 28, 28, 30);
                p.text = Color.WHITE;
                p.muted = Color.argb(205, 235, 235, 245);
                p.line = Color.argb(56, 255, 255, 255);
            } else {
                p.surface = Color.argb(205, 255, 255, 255);
                p.surface2 = Color.argb(175, 242, 242, 247);
                p.bar = Color.argb(205, 255, 255, 255);
                p.text = Color.rgb(17, 17, 20);
                p.muted = Color.argb(195, 60, 60, 67);
                p.line = Color.argb(36, 0, 0, 0);
            }
        }
        if (FeatureStore.hasStored(ctx, "accentColor")) {
            String name = FeatureStore.strByKey(ctx, "accentColor", "");
            if ("オレンジ".equals(name)) p.accent = Color.rgb(255, 149, 0);
            else if ("ブルー".equals(name)) p.accent = Color.rgb(0, 122, 255);
            else if ("パープル".equals(name)) p.accent = Color.rgb(175, 82, 222);
            else if ("グリーン".equals(name)) p.accent = Color.rgb(52, 199, 89);
            else if ("ピンク".equals(name)) p.accent = Color.rgb(255, 45, 85);
        }
        if (FeatureStore.boolByKey(ctx, "highContrast", false)) {
            p.bg = Color.BLACK;
            p.surface = Color.BLACK;
            p.surface2 = Color.rgb(30, 30, 30);
            p.bar = Color.BLACK;
            p.text = Color.WHITE;
            p.muted = Color.rgb(230, 230, 230);
            p.line = Color.WHITE;
            p.accent = Color.rgb(255, 235, 0);
            p.dark = true;
            p.photo = false;
        }
        p.scrim = Color.argb(p.dark ? 150 : 90, 0, 0, 0);
        return p;
    }

    public static void setTheme(Context ctx, String id) {
        prefs(ctx).edit().putString("theme.id", id)
                .putBoolean("theme.custom", false)
                .putBoolean("theme.photo", false).apply();
    }

    public static File photoFile(Context ctx) {
        return new File(ctx.getFilesDir(), "theme-photo.jpg");
    }

    public static boolean hasPhoto(Context ctx) {
        File file = photoFile(ctx);
        return file.isFile() && file.length() > 0;
    }

    public static boolean photoEnabled(Context ctx) {
        return prefs(ctx).getBoolean("theme.photo", false)
                && prefs(ctx).getLong("theme.photoStamp", 0) != 0;
    }

    public static void setPhotoEnabled(Context ctx, boolean on) {
        prefs(ctx).edit().putBoolean("theme.photo", on).apply();
    }

    public static int photoOverlay(Context ctx) {
        return Math.max(0, Math.min(80,
                prefs(ctx).getInt("theme.photoOverlay", 40)));
    }

    public static int photoBlur(Context ctx) {
        return Math.max(0, Math.min(24,
                prefs(ctx).getInt("theme.photoBlur", 6)));
    }

    public static int photoBrightness(Context ctx) {
        return Math.max(-50, Math.min(50,
                prefs(ctx).getInt("theme.photoBrightness", 0)));
    }

    public static boolean photoDark(Context ctx) {
        float lum = prefs(ctx).getFloat("theme.photoLum", 0.35f);
        float eff = lum * (1f + photoBrightness(ctx) / 100f)
                * (1f - photoOverlay(ctx) / 100f);
        return eff < 0.55f;
    }

    public static String photoStamp(Context ctx) {
        return prefs(ctx).getLong("theme.photoStamp", 0) + "/"
                + photoEnabled(ctx) + "/" + photoOverlay(ctx) + "/"
                + photoBlur(ctx) + "/" + photoBrightness(ctx);
    }

    public static String photoJson(Context ctx) {
        if (!photoEnabled(ctx) || !hasPhoto(ctx)) return "null";
        return "{\"photo\":\"theme-photo.jpg?v="
                + prefs(ctx).getLong("theme.photoStamp", 0)
                + "\",\"overlay\":"
                + photoOverlay(ctx) + ",\"blur\":" + photoBlur(ctx)
                + ",\"brightness\":" + photoBrightness(ctx)
                + ",\"dark\":" + photoDark(ctx) + "}";
    }

    public static boolean savePhoto(Context ctx, Bitmap bitmap) {
        try {
            Bitmap small = Bitmap.createScaledBitmap(bitmap, 32, 32, true);
            long r = 0;
            long g = 0;
            long b = 0;
            for (int y = 0; y < 32; y++) {
                for (int x = 0; x < 32; x++) {
                    int c = small.getPixel(x, y);
                    r += Color.red(c);
                    g += Color.green(c);
                    b += Color.blue(c);
                }
            }
            int count = 32 * 32;
            int avg = Color.rgb((int) (r / count), (int) (g / count),
                    (int) (b / count));
            float lum = (0.299f * Color.red(avg)
                    + 0.587f * Color.green(avg)
                    + 0.114f * Color.blue(avg)) / 255f;
            File tmp = new File(ctx.getFilesDir(), "theme-photo.tmp");
            FileOutputStream out = new FileOutputStream(tmp);
            boolean ok = bitmap.compress(Bitmap.CompressFormat.JPEG, 80, out);
            out.close();
            if (!ok || !tmp.renameTo(photoFile(ctx))) return false;
            prefs(ctx).edit()
                    .putBoolean("theme.photo", true)
                    .putLong("theme.photoStamp", System.currentTimeMillis())
                    .putFloat("theme.photoLum", lum)
                    .putInt("theme.photoAvg", avg)
                    .apply();
            cachedPhoto = null;
            cachedPhotoStamp = 0;
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    public static void clearPhoto(Context ctx) {
        photoFile(ctx).delete();
        prefs(ctx).edit().putBoolean("theme.photo", false)
                .putLong("theme.photoStamp", 0).apply();
        cachedPhoto = null;
        cachedPhotoStamp = 0;
    }

    private static Bitmap cachedPhoto;
    private static long cachedPhotoStamp;
    private static int cachedPhotoBlur = -1;

    private static Bitmap photoBitmap(Context ctx) {
        long stamp = prefs(ctx).getLong("theme.photoStamp", 0);
        int blur = photoBlur(ctx);
        if (cachedPhoto != null && cachedPhotoStamp == stamp
                && cachedPhotoBlur == blur) {
            return cachedPhoto;
        }
        try {
            BitmapFactory.Options opts = new BitmapFactory.Options();
            opts.inSampleSize = 2;
            Bitmap decoded = BitmapFactory.decodeFile(
                    photoFile(ctx).getAbsolutePath(), opts);
            if (decoded == null) return null;
            int target = Math.max(28, Math.min(720,
                    Math.round(720f / (1f + blur * 0.55f))));
            int longest = Math.max(decoded.getWidth(), decoded.getHeight());
            if (longest > target) {
                float scale = (float) target / longest;
                decoded = Bitmap.createScaledBitmap(decoded,
                        Math.max(1, Math.round(decoded.getWidth() * scale)),
                        Math.max(1, Math.round(decoded.getHeight() * scale)),
                        true);
            }
            cachedPhoto = decoded;
            cachedPhotoStamp = stamp;
            cachedPhotoBlur = blur;
            return decoded;
        } catch (Exception e) {
            return null;
        }
    }

    public static Drawable photoBackground(Context ctx, float radiusDp) {
        if (!photoEnabled(ctx)) return null;
        Bitmap bitmap = photoBitmap(ctx);
        if (bitmap == null) return null;
        return new PhotoDrawable(ctx, bitmap, dp(ctx, radiusDp));
    }

    public static Drawable photoBarBackground(Context ctx, float radiusDp,
                                              boolean border) {
        Drawable photo = photoBackground(ctx, radiusDp);
        if (photo == null) return null;
        if (!border) return photo;
        GradientDrawable stroke = roundedStroke(ctx, Color.TRANSPARENT,
                radiusDp, palette(ctx).line);
        return new LayerDrawable(new Drawable[]{photo, stroke});
    }

    private static final class PhotoDrawable extends Drawable {
        private final Bitmap bitmap;
        private final float radius;
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG
                | Paint.FILTER_BITMAP_FLAG);
        private final Paint overlayPaint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private int alpha = 255;
        private final int overlayAlpha;

        PhotoDrawable(Context ctx, Bitmap bitmap, float radius) {
            this.bitmap = bitmap;
            this.radius = radius;
            float scale = 1f + photoBrightness(ctx) / 100f;
            ColorMatrix matrix = new ColorMatrix(new float[]{
                    scale, 0, 0, 0, 0,
                    0, scale, 0, 0, 0,
                    0, 0, scale, 0, 0,
                    0, 0, 0, 1, 0});
            paint.setColorFilter(new ColorMatrixColorFilter(matrix));
            overlayAlpha = photoOverlay(ctx) * 255 / 100;
            overlayPaint.setColor(photoDark(ctx)
                    ? Color.BLACK : Color.WHITE);
        }

        @Override
        public void draw(Canvas canvas) {
            Rect bounds = getBounds();
            if (bounds.width() <= 0 || bounds.height() <= 0) return;
            Path clip = new Path();
            clip.addRoundRect(new RectF(bounds), radius, radius,
                    Path.Direction.CW);
            int save = canvas.save();
            canvas.clipPath(clip);
            float scale = Math.max((float) bounds.width() / bitmap.getWidth(),
                    (float) bounds.height() / bitmap.getHeight());
            float width = bitmap.getWidth() * scale;
            float height = bitmap.getHeight() * scale;
            float left = bounds.left + (bounds.width() - width) / 2f;
            float top = bounds.top + (bounds.height() - height) / 2f;
            paint.setAlpha(alpha);
            canvas.drawBitmap(bitmap, null,
                    new RectF(left, top, left + width, top + height), paint);
            overlayPaint.setAlpha(overlayAlpha * alpha / 255);
            canvas.drawRect(bounds, overlayPaint);
            canvas.restoreToCount(save);
        }

        @Override
        public void setAlpha(int alpha) {
            this.alpha = alpha;
            invalidateSelf();
        }

        @Override
        public void setColorFilter(android.graphics.ColorFilter filter) {
            paint.setColorFilter(filter);
            invalidateSelf();
        }

        @Override
        public int getOpacity() {
            return android.graphics.PixelFormat.TRANSLUCENT;
        }
    }

    public static void setCustomTheme(Context ctx, int bg, int surface, int bar,
                                      int text, int accent, boolean dark) {
        prefs(ctx).edit()
                .putBoolean("theme.custom", true)
                .putBoolean("theme.photo", false)
                .putInt("theme.customBg", bg)
                .putInt("theme.customSurface", surface)
                .putInt("theme.customSurface2", surface)
                .putInt("theme.customBar", bar)
                .putInt("theme.customText", text)
                .putInt("theme.customMuted", dark
                        ? Color.rgb(160, 160, 168) : Color.rgb(110, 110, 115))
                .putBoolean("theme.customDark", dark)
                .putInt("style.accent", accent)
                .apply();
    }

    public static String themeName(Context ctx) {
        if (photoEnabled(ctx)) return "写真";
        if (prefs(ctx).getBoolean("theme.custom", false)) return "カスタム";
        String id = themeId(ctx);
        for (int i = 0; i < THEME_IDS.length; i++) {
            if (THEME_IDS[i].equals(id)) return THEME_NAMES[i];
        }
        return THEME_NAMES[1];
    }

    public static void applyWindow(Activity activity) {
        Palette p = palette(activity);
        int windowColor = p.bg;
        if (p.photo) {
            int avg = prefs(activity).getInt("theme.photoAvg",
                    Color.rgb(90, 90, 96));
            float scale = 1f + photoBrightness(activity) / 100f;
            float overlay = photoOverlay(activity) / 100f;
            int base = p.dark ? 0 : 255;
            windowColor = Color.rgb(
                    Math.round(Math.min(255, Color.red(avg) * scale)
                            * (1f - overlay) + base * overlay),
                    Math.round(Math.min(255, Color.green(avg) * scale)
                            * (1f - overlay) + base * overlay),
                    Math.round(Math.min(255, Color.blue(avg) * scale)
                            * (1f - overlay) + base * overlay));
        }
        activity.getWindow().setStatusBarColor(windowColor);
        activity.getWindow().setNavigationBarColor(windowColor);
        int flags = activity.getWindow().getDecorView().getSystemUiVisibility();
        if (p.dark) {
            flags &= ~View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
            flags &= ~View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
        } else {
            flags |= View.SYSTEM_UI_FLAG_LIGHT_STATUS_BAR;
            flags |= View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR;
        }
        activity.getWindow().getDecorView().setSystemUiVisibility(flags);
    }

    public static GradientDrawable rounded(Context ctx, int color, float radiusDp) {
        GradientDrawable d = new GradientDrawable();
        d.setColor(color);
        d.setCornerRadius(dp(ctx, radiusDp));
        return d;
    }

    public static GradientDrawable roundedStroke(Context ctx, int color, float radiusDp,
                                                 int strokeColor) {
        return roundedStroke(ctx, color, radiusDp, strokeColor, 0.5f);
    }

    public static GradientDrawable roundedStroke(Context ctx, int color, float radiusDp,
                                                 int strokeColor, float strokeDp) {
        GradientDrawable d = rounded(ctx, color, radiusDp);
        d.setStroke(Math.max(1, dp(ctx, strokeDp)), strokeColor);
        return d;
    }

    public static Drawable pageBackground(Context ctx) {
        Drawable photo = photoBackground(ctx, 0);
        if (photo != null) return photo;
        Palette p = palette(ctx);
        if (p.blue) {
            return new GradientDrawable(GradientDrawable.Orientation.TL_BR,
                    new int[]{Color.rgb(3, 6, 18), Color.rgb(6, 18, 44),
                            Color.rgb(4, 10, 28)});
        }
        return rounded(ctx, p.bg, 0);
    }

    public static TextView text(Context ctx, String s, float sp, int color, boolean bold) {
        TextView t = new TextView(ctx);
        t.setText(s);
        t.setTextSize(sp * fontScale(ctx));
        t.setTextColor(color);
        t.setIncludeFontPadding(false);
        if (bold) t.setTypeface(Typeface.DEFAULT_BOLD);
        return t;
    }

    public static float fontScale(Context ctx) {
        if (FeatureStore.hasStored(ctx, "uiFontSize")) {
            return (float) Math.max(0.75, Math.min(1.5,
                    FeatureStore.numByKey(ctx, "uiFontSize", 17) / 17.0));
        }
        int density = prefs(ctx).getInt("style.density", 1);
        if (density == 0) return 0.94f;
        if (density == 2) return 1.08f;
        return 1f;
    }

    public static int rowHeight(Context ctx) {
        if (FeatureStore.boolByKey(ctx, "largeTouchTarget", false)) return 56;
        int density = prefs(ctx).getInt("style.density", 1);
        if (density == 0) return 40;
        if (density == 2) return 50;
        return 44;
    }

    public static Switch toggle(Context ctx, boolean checked) {
        Switch s = new Switch(ctx);
        s.setChecked(checked);
        s.setShowText(false);
        s.setThumbTintList(new ColorStateList(
                new int[][]{{android.R.attr.state_checked}, {}},
                new int[]{Color.WHITE, Color.WHITE}));
        Palette p = palette(ctx);
        s.setTrackTintList(new ColorStateList(
                new int[][]{{android.R.attr.state_checked}, {}},
                new int[]{Color.rgb(52, 199, 89),
                        p.dark ? Color.rgb(72, 72, 74) : Color.rgb(205, 205, 212)}));
        return s;
    }

    public static LinearLayout card(Context ctx) {
        Palette p = palette(ctx);
        LinearLayout card = new LinearLayout(ctx);
        card.setOrientation(LinearLayout.VERTICAL);
        int radius = FeatureStore.hasStored(ctx, "cornerRadius")
                ? barCorner(ctx) : 12;
        if (FeatureStore.hasStored(ctx, "borderWidth")
                && FeatureStore.numByKey(ctx, "borderWidth", 2) > 0) {
            card.setBackground(roundedStroke(ctx, p.surface, radius, p.line));
        } else {
            card.setBackground(rounded(ctx, p.surface, radius));
        }
        if (FeatureStore.hasStored(ctx, "shadowStrength")) {
            card.setElevation(dp(ctx, (float) Math.max(0,
                    FeatureStore.numByKey(ctx, "shadowStrength", 5))));
        }
        card.setClipToOutline(true);
        return card;
    }

    public static View divider(Context ctx, int leftDp) {
        Palette p = palette(ctx);
        View v = new View(ctx);
        v.setBackgroundColor(p.line);
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, Math.max(1, dp(ctx, 0.5f)));
        params.leftMargin = dp(ctx, leftDp);
        v.setLayoutParams(params);
        return v;
    }

    public static TextView sectionHeader(Context ctx, String title) {
        Palette p = palette(ctx);
        TextView t = text(ctx, title, 13, p.muted, false);
        t.setPadding(dp(ctx, 20), dp(ctx, 22), dp(ctx, 20), dp(ctx, 7));
        return t;
    }

    public static LinearLayout row(Context ctx, String icon, String title, String sub,
                                   String value, boolean chevron,
                                   View.OnClickListener click) {
        Palette p = palette(ctx);
        LinearLayout row = new LinearLayout(ctx);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(ctx, 16), dp(ctx, 6), dp(ctx, 12), dp(ctx, 6));
        row.setMinimumHeight(dp(ctx, rowHeight(ctx)));
        if (icon != null) {
            IconView iv = new IconView(ctx, icon, p.accent);
            LinearLayout.LayoutParams ip = new LinearLayout.LayoutParams(
                    dp(ctx, 26), dp(ctx, 26));
            ip.rightMargin = dp(ctx, 12);
            row.addView(iv, ip);
        }
        LinearLayout texts = new LinearLayout(ctx);
        texts.setOrientation(LinearLayout.VERTICAL);
        TextView t = text(ctx, title, 15, p.text, false);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        texts.addView(t);
        if (sub != null && !sub.isEmpty()) {
            TextView s = text(ctx, sub, 12, p.muted, false);
            s.setSingleLine(true);
            s.setEllipsize(android.text.TextUtils.TruncateAt.END);
            s.setPadding(0, dp(ctx, 2), 0, 0);
            texts.addView(s);
        }
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        if (value != null && !value.isEmpty()) {
            TextView v = text(ctx, value, 14, p.muted, false);
            v.setSingleLine(true);
            v.setPadding(dp(ctx, 8), 0, dp(ctx, 2), 0);
            row.addView(v);
        }
        if (chevron) {
            IconView iv = new IconView(ctx, "chevron", p.muted);
            row.addView(iv, new LinearLayout.LayoutParams(dp(ctx, 18), dp(ctx, 18)));
        }
        if (click != null) {
            row.setOnClickListener(click);
            row.setBackground(new RippleDrawable(
                    ColorStateList.valueOf(Color.argb(28, 120, 120, 128)),
                    null, rounded(ctx, Color.WHITE, 12)));
        }
        return row;
    }


    public interface DialogChoice {
        void onChoice(int which);
    }

    public static void dialog(Context ctx, String title, String message,
                              String positive, String negative,
                              Runnable onPositive, Runnable onNegative) {
        Palette p = palette(ctx);
        Dialog dialog = new Dialog(ctx);
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE);
        LinearLayout box = new LinearLayout(ctx);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setBackground(rounded(ctx, p.surface, 16));
        box.setPadding(dp(ctx, 20), dp(ctx, 18), dp(ctx, 20), dp(ctx, 12));
        TextView head = text(ctx, title, 17, p.text, true);
        box.addView(head);
        if (message != null && !message.isEmpty()) {
            ScrollView scroll = new ScrollView(ctx);
            TextView body = text(ctx, message, 14, p.muted, false);
            body.setPadding(0, dp(ctx, 10), 0, dp(ctx, 6));
            scroll.addView(body);
            box.addView(scroll, new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT));
        }
        LinearLayout buttons = new LinearLayout(ctx);
        buttons.setOrientation(LinearLayout.HORIZONTAL);
        buttons.setGravity(Gravity.END);
        if (negative != null) {
            TextView cancel = text(ctx, negative, 15, p.muted, false);
            cancel.setPadding(dp(ctx, 14), dp(ctx, 10), dp(ctx, 14), dp(ctx, 10));
            cancel.setOnClickListener(v -> {
                dialog.dismiss();
                if (onNegative != null) onNegative.run();
            });
            buttons.addView(cancel);
        }
        if (positive != null) {
            TextView ok = text(ctx, positive, 15, p.accent, true);
            ok.setPadding(dp(ctx, 14), dp(ctx, 10), dp(ctx, 6), dp(ctx, 10));
            ok.setOnClickListener(v -> {
                dialog.dismiss();
                if (onPositive != null) onPositive.run();
            });
            buttons.addView(ok);
        }
        box.addView(buttons);
        dialog.setContentView(box);
        dialog.setOnCancelListener(d -> {
            if (onNegative != null) onNegative.run();
        });
        Window window = dialog.getWindow();
        if (window != null) {
            window.setBackgroundDrawable(new ColorDrawable(Color.TRANSPARENT));
            int width = (int) (ctx.getResources().getDisplayMetrics().widthPixels * 0.88f);
            window.setLayout(Math.min(width, dp(ctx, 420)),
                    ViewGroup.LayoutParams.WRAP_CONTENT);
        }
        dialog.show();
    }

    public static void dialogItems(Context ctx, String title, String[] items,
                                   DialogChoice choice) {
        Palette p = palette(ctx);
        Dialog dialog = new Dialog(ctx);
        dialog.requestWindowFeature(Window.FEATURE_NO_TITLE);
        LinearLayout box = new LinearLayout(ctx);
        box.setOrientation(LinearLayout.VERTICAL);
        box.setBackground(rounded(ctx, p.surface, 16));
        box.setPadding(dp(ctx, 8), dp(ctx, 14), dp(ctx, 8), dp(ctx, 8));
        TextView head = text(ctx, title, 17, p.text, true);
        head.setPadding(dp(ctx, 12), 0, dp(ctx, 12), dp(ctx, 6));
        box.addView(head);
        for (int i = 0; i < items.length; i++) {
            final int which = i;
            TextView item = text(ctx, items[i], 15, p.text, false);
            item.setPadding(dp(ctx, 12), dp(ctx, 12), dp(ctx, 12), dp(ctx, 12));
            item.setOnClickListener(v -> {
                dialog.dismiss();
                if (choice != null) choice.onChoice(which);
            });
            box.addView(item);
        }
        dialog.setContentView(box);
        Window window = dialog.getWindow();
        if (window != null) {
            window.setBackgroundDrawable(new ColorDrawable(Color.TRANSPARENT));
            int width = (int) (ctx.getResources().getDisplayMetrics().widthPixels * 0.88f);
            window.setLayout(Math.min(width, dp(ctx, 420)),
                    ViewGroup.LayoutParams.WRAP_CONTENT);
        }
        dialog.show();
    }

    public static IconView iconButton(Context ctx, String icon, String desc,
                                      View.OnClickListener click) {
        Palette p = palette(ctx);
        IconView iv = new IconView(ctx, icon, p.text);
        iv.setContentDescription(desc);
        iv.setClickable(true);
        iv.setFocusable(true);
        iv.setBackground(new RippleDrawable(
                ColorStateList.valueOf(Color.argb(32, 120, 120, 128)),
                null, rounded(ctx, Color.WHITE, 24)));
        if (click != null) iv.setOnClickListener(click);
        return iv;
    }

    public static String presetId(Context ctx) {
        return prefs(ctx).getString("style.preset", "floating");
    }

    public static String presetName(Context ctx) {
        String id = presetId(ctx);
        for (int i = 0; i < PRESET_IDS.length; i++) {
            if (PRESET_IDS[i].equals(id)) return PRESET_NAMES[i];
        }
        return PRESET_NAMES[0];
    }

    public static void applyPreset(Context ctx, String id) {
        SharedPreferences.Editor e = prefs(ctx).edit();
        e.putString("style.preset", id);
        if ("flat".equals(id)) {
            e.putString("style.barPosition", "bottom");
            e.putInt("style.barCorner", 0);
            e.putInt("style.barMargin", 0);
            e.putInt("style.barHeight", 44);
            e.putInt("style.barOpacity", 100);
            e.putBoolean("style.barBorder", true);
        } else if ("compact".equals(id)) {
            e.putString("style.barPosition", "bottom");
            e.putInt("style.barCorner", 18);
            e.putInt("style.barMargin", 8);
            e.putInt("style.barHeight", 40);
            e.putInt("style.barOpacity", 97);
            e.putBoolean("style.barBorder", true);
            e.putInt("style.density", 0);
            e.putInt("style.iconSize", 20);
        } else if ("bottombar".equals(id)) {
            e.putString("style.barPosition", "bottom");
            e.putInt("style.barCorner", 0);
            e.putInt("style.barMargin", 0);
            e.putInt("style.barHeight", 48);
            e.putInt("style.barOpacity", 100);
            e.putBoolean("style.barBorder", true);
        } else if ("topbar".equals(id)) {
            e.putString("style.barPosition", "top");
            e.putInt("style.barCorner", 0);
            e.putInt("style.barMargin", 0);
            e.putInt("style.barHeight", 46);
            e.putInt("style.barOpacity", 100);
            e.putBoolean("style.barBorder", true);
        } else if ("orion".equals(id)) {
            e.putString("style.barPosition", "bottom");
            e.putInt("style.barCorner", 14);
            e.putInt("style.barMargin", 8);
            e.putInt("style.barHeight", 42);
            e.putInt("style.barOpacity", 94);
            e.putBoolean("style.barBorder", true);
            e.putInt("style.density", 0);
            e.putInt("style.iconSize", 20);
        } else if ("firefox".equals(id)) {
            e.putString("style.barPosition", "bottom");
            e.putInt("style.barCorner", 8);
            e.putInt("style.barMargin", 6);
            e.putInt("style.barHeight", 46);
            e.putInt("style.barOpacity", 100);
            e.putBoolean("style.barBorder", true);
            e.putInt("style.density", 1);
            e.putInt("style.iconSize", 22);
        } else if ("cake".equals(id)) {
            e.putString("style.barPosition", "bottom");
            e.putInt("style.barCorner", 26);
            e.putInt("style.barMargin", 12);
            e.putInt("style.barHeight", 48);
            e.putInt("style.barOpacity", 96);
            e.putBoolean("style.barBorder", false);
            e.putInt("style.density", 1);
            e.putInt("style.iconSize", 22);
        } else {
            e.putString("style.barPosition", "bottom");
            e.putInt("style.barCorner", 24);
            e.putInt("style.barMargin", 10);
            e.putInt("style.barHeight", 44);
            e.putInt("style.barOpacity", 96);
            e.putBoolean("style.barBorder", true);
        }
        e.apply();
        syncAddressBarFeature(ctx);
    }

    public static void syncAddressBarFeature(Context ctx) {
        FeatureStore.Feature f = FeatureStore.byKey(ctx, "addressBarPosition");
        if (f == null) return;
        String preset = presetId(ctx);
        String choice;
        if ("top".equals(barPosition(ctx))) choice = "上";
        else if ("floating".equals(preset) || "compact".equals(preset)
                || "orion".equals(preset) || "cake".equals(preset)) {
            choice = "フローティング";
        } else choice = "下";
        FeatureStore.setStr(ctx, f, choice);
        prefs(ctx).edit().putString("style.barPositionSeen", choice).apply();
    }

    public static void setBarPositionChoice(Context ctx, String choice) {
        SharedPreferences.Editor e = prefs(ctx).edit();
        if ("上".equals(choice)) {
            e.putString("style.barPosition", "top");
        } else if ("フローティング".equals(choice)) {
            e.putString("style.barPosition", "bottom");
            if (barMargin(ctx) == 0) e.putInt("style.barMargin", 10);
            if (barCorner(ctx) < 18) e.putInt("style.barCorner", 24);
            e.putString("style.preset", "floating");
        } else {
            e.putString("style.barPosition", "bottom");
        }
        e.putString("style.barPositionSeen", choice);
        e.apply();
        FeatureStore.Feature f = FeatureStore.byKey(ctx, "addressBarPosition");
        if (f != null) FeatureStore.setStr(ctx, f, choice);
    }

    public static String barPositionChoice(Context ctx) {
        FeatureStore.Feature f = FeatureStore.byKey(ctx, "addressBarPosition");
        if (f != null) return FeatureStore.getStr(ctx, f);
        return "top".equals(barPosition(ctx)) ? "上" : "下";
    }

    public static void syncBarPositionFromFeature(Context ctx) {
        FeatureStore.Feature f = FeatureStore.byKey(ctx, "addressBarPosition");
        if (f == null) return;
        String choice = FeatureStore.getStr(ctx, f);
        String seen = prefs(ctx).getString("style.barPositionSeen", null);
        if (seen == null) {
            prefs(ctx).edit().putString("style.barPositionSeen", choice).apply();
            if (prefs(ctx).getString("style.barPosition", null) == null) {
                setBarPositionChoice(ctx, choice);
            }
            return;
        }
        if (!choice.equals(seen)) setBarPositionChoice(ctx, choice);
    }

    public static String barPosition(Context ctx) {
        String pos = prefs(ctx).getString("style.barPosition", null);
        if (pos == null) {
            return "上".equals(barPositionChoice(ctx)) ? "top" : "bottom";
        }
        return pos;
    }

    public static int barHeight(Context ctx) {
        if (FeatureStore.hasStored(ctx, "toolbarHeight")) {
            double value = FeatureStore.numByKey(ctx, "toolbarHeight", 64);
            return (int) Math.max(38, Math.min(68,
                    40 + (value - 52) * 24 / 36));
        }
        return prefs(ctx).getInt("style.barHeight", 44);
    }

    public static int barCorner(Context ctx) {
        if (FeatureStore.hasStored(ctx, "cornerRadius")) {
            return (int) Math.max(0, Math.min(36,
                    FeatureStore.numByKey(ctx, "cornerRadius", 16)));
        }
        return prefs(ctx).getInt("style.barCorner", 24);
    }

    public static int barMargin(Context ctx) {
        return prefs(ctx).getInt("style.barMargin", 10);
    }

    public static int barOpacity(Context ctx) {
        return prefs(ctx).getInt("style.barOpacity", 96);
    }

    public static boolean barBorder(Context ctx) {
        return prefs(ctx).getBoolean("style.barBorder", true);
    }

    public static int iconSize(Context ctx) {
        if (FeatureStore.hasStored(ctx, "buttonSize")) {
            double value = FeatureStore.numByKey(ctx, "buttonSize", 56);
            return (int) Math.max(16, Math.min(34, value * 0.42));
        }
        return prefs(ctx).getInt("style.iconSize", 22);
    }

    public static float iconStroke(Context ctx) {
        return prefs(ctx).getFloat("style.iconStroke", 1.5f);
    }

    public static boolean barAtTop(Context ctx) {
        return "top".equals(barPosition(ctx));
    }

    public static boolean toolbarTabsButton(Context ctx) {
        return prefs(ctx).getBoolean("toolbar.tabsButton", false);
    }

    public static void setToolbarTabsButton(Context ctx, boolean on) {
        prefs(ctx).edit().putBoolean("toolbar.tabsButton", on).apply();
    }

    public static String tabsLayout(Context ctx) {
        return "list";
    }

    public static void setTabsLayout(Context ctx, String id) {
        prefs(ctx).edit().putString("tabs.layout", "list").apply();
    }

    public static void syncTabsLayoutFromFeature(Context ctx) {
        prefs(ctx).edit().putString("tabs.layout", "list").apply();
    }

    public static String tabsLayoutName(Context ctx) {
        String id = tabsLayout(ctx);
        for (int i = 0; i < TAB_LAYOUT_IDS.length; i++) {
            if (TAB_LAYOUT_IDS[i].equals(id)) return TAB_LAYOUT_NAMES[i];
        }
        return TAB_LAYOUT_NAMES[0];
    }

    public static List<String> sidebarOrder(Context ctx) {
        String saved = prefs(ctx).getString("sidebar.order", "");
        List<String> out = new ArrayList<>();
        if (saved != null && !saved.isEmpty()) {
            for (String id : saved.split(",")) {
                if ((Arrays.asList(SIDEBAR_IDS).contains(id)
                        || id.startsWith("act:")) && !out.contains(id)) {
                    out.add(id);
                }
            }
        }
        for (String id : SIDEBAR_IDS) if (!out.contains(id)) out.add(id);
        return out;
    }

    public static boolean sidebarEnabled(Context ctx, String id) {
        if ("my".equals(id) || "widgets".equals(id)) return true;
        if (id.startsWith("act:")) return sidebarOrder(ctx).contains(id);
        boolean fallback = !"pdf".equals(id) && !"store".equals(id)
                && !"clock".equals(id);
        return prefs(ctx).getBoolean("sidebar.on." + id, fallback);
    }

    public static void migrateSidebar(Context ctx) {
        String saved = prefs(ctx).getString("sidebar.order", "");
        if (saved != null && (saved.contains("widgets")
                || saved.contains("my"))) {
            List<String> kept = new ArrayList<>();
            for (String id : saved.split(",")) {
                if (!"widgets".equals(id) && !"my".equals(id)
                        && !id.isEmpty() && !kept.contains(id)) {
                    kept.add(id);
                }
            }
            StringBuilder sb = new StringBuilder();
            for (String id : kept) {
                if (sb.length() > 0) sb.append(",");
                sb.append(id);
            }
            prefs(ctx).edit().putString("sidebar.order", sb.toString())
                    .remove("sidebar.on.widgets").apply();
        }
    }

    public static void setSidebarEnabled(Context ctx, String id, boolean on) {
        if (id.startsWith("act:")) {
            List<String> order = sidebarOrder(ctx);
            if (on && !order.contains(id)) order.add(id);
            if (!on) order.remove(id);
            StringBuilder sb = new StringBuilder();
            for (String item : order) {
                if (sb.length() > 0) sb.append(",");
                sb.append(item);
            }
            prefs(ctx).edit().putString("sidebar.order", sb.toString()).apply();
            return;
        }
        prefs(ctx).edit().putBoolean("sidebar.on." + id, on).apply();
    }

    public static String sidebarName(Context ctx, String id) {
        if (id.startsWith("act:")) {
            String key = id.substring(4);
            String extra = FeatureActions.titleFor(key);
            if (extra != null) return extra;
            FeatureStore.Feature f = FeatureStore.byKey(ctx, key);
            return f == null ? key : f.title;
        }
        return sidebarName(id);
    }

    public static void moveSidebarItem(Context ctx, String id, int delta) {
        List<String> order = sidebarOrder(ctx);
        int index = order.indexOf(id);
        int next = index + delta;
        if (index < 0 || next < 0 || next >= order.size()) return;
        order.remove(index);
        order.add(next, id);
        StringBuilder sb = new StringBuilder();
        for (String item : order) {
            if (sb.length() > 0) sb.append(",");
            sb.append(item);
        }
        prefs(ctx).edit().putString("sidebar.order", sb.toString()).apply();
    }

    public static String sidebarName(String id) {
        if ("my".equals(id) || "widgets".equals(id)) return "My";
        for (int i = 0; i < SIDEBAR_IDS.length; i++) {
            if (SIDEBAR_IDS[i].equals(id)) return SIDEBAR_NAMES[i];
        }
        return id;
    }

    public static String sidebarIcon(String id) {
        if (id.startsWith("act:")) return FeatureActions.iconFor(id.substring(4));
        if ("tabs".equals(id)) return "tabs";
        if ("bookmarks".equals(id)) return "bookmark";
        if ("history".equals(id)) return "history";
        if ("extensions".equals(id)) return "puzzle";
        if ("downloads".equals(id)) return "download";
        if ("userscripts".equals(id)) return "script";
        if ("my".equals(id) || "widgets".equals(id)) return "my";
        if ("clock".equals(id)) return "history";
        if ("pdf".equals(id)) return "file";
        if ("store".equals(id)) return "store";
        return "settings";
    }


    public static JSONObject item(String kind, String value) {
        JSONObject out = new JSONObject();
        try {
            out.put("k", kind);
            out.put("v", value);
        } catch (Exception ignored) {
        }
        return out;
    }

    public static JSONObject linkItem(String kind, String title, String url) {
        JSONObject out = new JSONObject();
        try {
            out.put("k", kind);
            out.put("t", title == null ? "" : title);
            out.put("u", url == null ? "" : url);
        } catch (Exception ignored) {
        }
        return out;
    }

    public static JSONArray defaultMyItems() {
        JSONArray out = new JSONArray();
        out.put(item("act", "net17"));
        for (String[] entry : FeatureActions.WEB_MENU) {
            out.put(item("act", entry[1]));
        }
        return out;
    }

    public static JSONArray defaultPinnedItems() {
        return new JSONArray();
    }

    private static JSONArray storedItems(Context ctx, String key,
                                         JSONArray fallback) {
        String saved = prefs(ctx).getString(key, null);
        if (saved == null) {
            prefs(ctx).edit().putString(key, fallback.toString()).apply();
            return fallback;
        }
        try {
            return new JSONArray(saved);
        } catch (Exception e) {
            return fallback;
        }
    }

    public static JSONArray myItems(Context ctx) {
        return storedItems(ctx, "my.items", defaultMyItems());
    }

    public static void saveMyItems(Context ctx, JSONArray items) {
        prefs(ctx).edit().putString("my.items", items.toString()).apply();
    }

    public static JSONArray pinnedItems(Context ctx) {
        JSONArray items = storedItems(ctx, "toolbar.pinned",
                defaultPinnedItems());
        if (!prefs(ctx).getBoolean("toolbar.pinnedRssRemoved", false)) {
            prefs(ctx).edit().putBoolean("toolbar.pinnedRssRemoved", true)
                    .apply();
            JSONArray kept = new JSONArray();
            for (int i = 0; i < items.length(); i++) {
                JSONObject item = items.optJSONObject(i);
                if (item == null || !"rss".equals(itemKind(item)))
                    kept.put(item);
            }
            savePinnedItems(ctx, kept);
            return kept;
        }
        return items;
    }

    public static void savePinnedItems(Context ctx, JSONArray items) {
        prefs(ctx).edit().putString("toolbar.pinned", items.toString())
                .apply();
    }

    public static boolean pinnedVisible(Context ctx) {
        return prefs(ctx).getBoolean("toolbar.pinnedVisible", true);
    }

    public static void setPinnedVisible(Context ctx, boolean on) {
        prefs(ctx).edit().putBoolean("toolbar.pinnedVisible", on).apply();
    }

    public static String itemKind(JSONObject item) {
        return item == null ? "" : item.optString("k", "");
    }

    public static String itemValue(JSONObject item) {
        return item == null ? "" : item.optString("v", "");
    }

    public static String itemUrl(JSONObject item) {
        return item == null ? "" : item.optString("u", "");
    }

    public static String itemTitle(Context ctx, JSONObject item) {
        String kind = itemKind(item);
        if ("act".equals(kind)) {
            String key = itemValue(item);
            if ("net17".equals(key)) return "Tor";
            String title = FeatureActions.titleFor(key);
            if (title != null) return title;
            FeatureStore.Feature f = FeatureStore.byKey(ctx, key);
            return f == null ? key : f.title;
        }
        if ("sec".equals(kind)) return sidebarName(itemValue(item));
        String title = item == null ? "" : item.optString("t", "");
        if (!title.isEmpty()) return title;
        String url = itemUrl(item);
        return url.isEmpty() ? ("rss".equals(kind) ? "RSS" : "サイト") : url;
    }

    public static String itemCategory(Context ctx, JSONObject item) {
        String kind = itemKind(item);
        if ("act".equals(kind)) {
            String key = itemValue(item);
            if ("net17".equals(key)) return "Tor";
            for (String[] entry : FeatureActions.WEB_MENU) {
                if (entry[1].equals(key)) return entry[0];
            }
            FeatureStore.Feature f = FeatureStore.byKey(ctx, key);
            return f == null ? "My" : f.category;
        }
        if ("sec".equals(kind)) return "サイドバー";
        if ("rss".equals(kind)) return "RSS";
        return "サイト";
    }

    public static String itemIcon(JSONObject item) {
        String kind = itemKind(item);
        if ("act".equals(kind)) {
            if ("net17".equals(itemValue(item))) return "onion";
            return FeatureActions.iconFor(itemValue(item));
        }
        if ("sec".equals(kind)) return sidebarIcon(itemValue(item));
        if ("rss".equals(kind)) return "rss";
        String title = item == null ? "" : item.optString("t", "");
        String url = itemUrl(item);
        String source = !title.isEmpty() ? title : url;
        source = source.replaceFirst("^https?://", "");
        String letter = source.isEmpty() ? "S"
                : source.substring(0, 1).toUpperCase();
        return "letter:" + letter;
    }

    public static boolean sameItem(JSONObject a, JSONObject b) {
        if (a == null || b == null) return false;
        if (!itemKind(a).equals(itemKind(b))) return false;
        if ("site".equals(itemKind(a)) || "rss".equals(itemKind(a))) {
            return itemUrl(a).equals(itemUrl(b));
        }
        return itemValue(a).equals(itemValue(b));
    }

    public static String appIconId(Context ctx) {
        return prefs(ctx).getString("icon.choice", "white");
    }

    public static String appIconName(Context ctx) {
        String id = appIconId(ctx);
        for (int i = 0; i < ICON_IDS.length; i++) {
            if (ICON_IDS[i].equals(id)) return ICON_NAMES[i];
        }
        return ICON_NAMES[0];
    }

    public static boolean applyAppIcon(Context ctx, String id) {
        int target = -1;
        for (int i = 0; i < ICON_IDS.length; i++) {
            if (ICON_IDS[i].equals(id)) target = i;
        }
        if (target < 0) return false;
        PackageManager pm = ctx.getPackageManager();
        String pkg = ctx.getPackageName();
        try {
            pm.setComponentEnabledSetting(
                    new ComponentName(pkg, pkg + ICON_ALIASES[target]),
                    PackageManager.COMPONENT_ENABLED_STATE_ENABLED,
                    PackageManager.DONT_KILL_APP);
            for (int i = 0; i < ICON_ALIASES.length; i++) {
                if (i == target) continue;
                pm.setComponentEnabledSetting(
                        new ComponentName(pkg, pkg + ICON_ALIASES[i]),
                        PackageManager.COMPONENT_ENABLED_STATE_DISABLED,
                        PackageManager.DONT_KILL_APP);
            }
            prefs(ctx).edit().putString("icon.choice", id).apply();
            return true;
        } catch (Exception e) {
            return false;
        }
    }

    public static final class IconView extends View {
        private String icon;
        private int color;
        private String badge;
        private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint fill = new Paint(Paint.ANTI_ALIAS_FLAG);
        private final Paint textPaint = new Paint(Paint.ANTI_ALIAS_FLAG);

        public IconView(Context ctx, String icon, int color) {
            super(ctx);
            this.icon = icon;
            this.color = color;
        }

        public void setIcon(String icon) {
            this.icon = icon;
            invalidate();
        }

        public void setIconColor(int color) {
            this.color = color;
            invalidate();
        }

        public void setBadge(String badge) {
            this.badge = badge;
            invalidate();
        }

        private float x(float v, float scale, float ox) {
            return ox + v * scale;
        }

        private void line(Canvas c, float scale, float ox, float oy,
                          float x1, float y1, float x2, float y2) {
            c.drawLine(x(x1, scale, ox), x(y1, scale, oy),
                    x(x2, scale, ox), x(y2, scale, oy), paint);
        }

        private void poly(Canvas c, float scale, float ox, float oy, float... pts) {
            Path path = new Path();
            path.moveTo(x(pts[0], scale, ox), x(pts[1], scale, oy));
            for (int i = 2; i + 1 < pts.length; i += 2) {
                path.lineTo(x(pts[i], scale, ox), x(pts[i + 1], scale, oy));
            }
            c.drawPath(path, paint);
        }

        private void rect(Canvas c, float scale, float ox, float oy,
                          float l, float t, float r, float b, float radius) {
            c.drawRoundRect(new RectF(x(l, scale, ox), x(t, scale, oy),
                    x(r, scale, ox), x(b, scale, oy)),
                    radius * scale, radius * scale, paint);
        }

        private void circle(Canvas c, float scale, float ox, float oy,
                            float cx, float cy, float r, boolean filled) {
            c.drawCircle(x(cx, scale, ox), x(cy, scale, oy), r * scale,
                    filled ? fill : paint);
        }

        private void arc(Canvas c, float scale, float ox, float oy,
                         float l, float t, float r, float b,
                         float start, float sweep) {
            c.drawArc(new RectF(x(l, scale, ox), x(t, scale, oy),
                    x(r, scale, ox), x(b, scale, oy)), start, sweep, false, paint);
        }

        @Override
        protected void onDraw(Canvas canvas) {
            super.onDraw(canvas);
            float size = Math.min(getWidth(), getHeight());
            if (size <= 0) return;
            float scale = size / 24f;
            float ox = (getWidth() - size) / 2f;
            float oy = (getHeight() - size) / 2f;
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(Math.max(1f, dp(getContext(), iconStroke(getContext()))));
            paint.setStrokeCap(Paint.Cap.ROUND);
            paint.setStrokeJoin(Paint.Join.ROUND);
            paint.setColor(color);
            fill.setStyle(Paint.Style.FILL);
            fill.setColor(color);
            String name = icon == null ? "" : icon;
            if ("back".equals(name)) {
                poly(canvas, scale, ox, oy, 14.5f, 4.5f, 7.5f, 12f, 14.5f, 19.5f);
            } else if ("forward".equals(name)) {
                poly(canvas, scale, ox, oy, 9.5f, 4.5f, 16.5f, 12f, 9.5f, 19.5f);
            } else if ("chevron".equals(name)) {
                poly(canvas, scale, ox, oy, 10f, 6f, 15f, 12f, 10f, 18f);
            } else if ("chevronDown".equals(name)) {
                poly(canvas, scale, ox, oy, 6f, 10f, 12f, 15f, 18f, 10f);
            } else if ("chevronUp".equals(name)) {
                poly(canvas, scale, ox, oy, 6f, 14f, 12f, 9f, 18f, 14f);
            } else if ("reload".equals(name)) {
                arc(canvas, scale, ox, oy, 5f, 5f, 19f, 19f, -60f, 290f);
                poly(canvas, scale, ox, oy, 18.5f, 3.5f, 18.5f, 8.5f, 13.5f, 8.5f);
            } else if ("sidebar".equals(name)) {
                rect(canvas, scale, ox, oy, 3.5f, 5f, 20.5f, 19f, 2.5f);
                line(canvas, scale, ox, oy, 9.5f, 5f, 9.5f, 19f);
            } else if ("tabs".equals(name)) {
                rect(canvas, scale, ox, oy, 7f, 7f, 20f, 20f, 2.5f);
                poly(canvas, scale, ox, oy, 16f, 7f, 16f, 5.5f, 6.5f, 5.5f,
                        4f, 5.5f, 4f, 15f, 4f, 17.5f, 7f, 17.5f);
                if (badge != null && !badge.isEmpty()) {
                    textPaint.setColor(color);
                    textPaint.setTextAlign(Paint.Align.CENTER);
                    textPaint.setTypeface(Typeface.DEFAULT_BOLD);
                    textPaint.setTextSize(8.5f * scale);
                    Paint.FontMetrics fm = textPaint.getFontMetrics();
                    float ty = x(13.5f, scale, oy) - (fm.ascent + fm.descent) / 2f;
                    canvas.drawText(badge, x(13.5f, scale, ox), ty, textPaint);
                }
            } else if ("my".equals(name)) {
                circle(canvas, scale, ox, oy, 12f, 12f, 8.5f, false);
                poly(canvas, scale, ox, oy, 8f, 16f, 8f, 8f, 12f, 13f,
                        16f, 8f, 16f, 16f);
            } else if ("rss".equals(name)) {
                circle(canvas, scale, ox, oy, 5.5f, 18.5f, 1.4f, true);
                arc(canvas, scale, ox, oy, 0f, 13f, 11f, 24f, -90f, 90f);
                arc(canvas, scale, ox, oy, -5f, 8f, 16f, 29f, -90f, 90f);
            } else if (name.startsWith("letter:")) {
                circle(canvas, scale, ox, oy, 12f, 12f, 8.5f, false);
                textPaint.setColor(color);
                textPaint.setTextAlign(Paint.Align.CENTER);
                textPaint.setTypeface(Typeface.DEFAULT_BOLD);
                textPaint.setTextSize(10f * scale);
                Paint.FontMetrics fm = textPaint.getFontMetrics();
                float ty = x(12f, scale, oy) - (fm.ascent + fm.descent) / 2f;
                canvas.drawText(name.substring(7), x(12f, scale, ox), ty,
                        textPaint);
            } else if ("plus".equals(name)) {
                line(canvas, scale, ox, oy, 12f, 5f, 12f, 19f);
                line(canvas, scale, ox, oy, 5f, 12f, 19f, 12f);
            } else if ("x".equals(name)) {
                line(canvas, scale, ox, oy, 6f, 6f, 18f, 18f);
                line(canvas, scale, ox, oy, 18f, 6f, 6f, 18f);
            } else if ("check".equals(name)) {
                poly(canvas, scale, ox, oy, 4.5f, 12.5f, 9.5f, 17.5f, 19.5f, 6.5f);
            } else if ("share".equals(name)) {
                poly(canvas, scale, ox, oy, 8f, 6f, 12f, 2.5f, 16f, 6f);
                line(canvas, scale, ox, oy, 12f, 3f, 12f, 15f);
                poly(canvas, scale, ox, oy, 7f, 10f, 4.5f, 10f, 4.5f, 20f,
                        19.5f, 20f, 19.5f, 10f, 17f, 10f);
            } else if ("bookmark".equals(name) || "bookmarkFill".equals(name)) {
                Path path = new Path();
                path.moveTo(x(6.5f, scale, ox), x(3.5f, scale, oy));
                path.lineTo(x(17.5f, scale, ox), x(3.5f, scale, oy));
                path.lineTo(x(17.5f, scale, ox), x(20.5f, scale, oy));
                path.lineTo(x(12f, scale, ox), x(16f, scale, oy));
                path.lineTo(x(6.5f, scale, ox), x(20.5f, scale, oy));
                path.close();
                canvas.drawPath(path, "bookmarkFill".equals(name) ? fill : paint);
            } else if ("search".equals(name)) {
                circle(canvas, scale, ox, oy, 10.5f, 10.5f, 6.5f, false);
                line(canvas, scale, ox, oy, 15.5f, 15.5f, 20.5f, 20.5f);
            } else if ("desktop".equals(name)) {
                rect(canvas, scale, ox, oy, 3f, 5f, 21f, 16.5f, 2f);
                line(canvas, scale, ox, oy, 9f, 20.5f, 15f, 20.5f);
                line(canvas, scale, ox, oy, 12f, 16.5f, 12f, 20.5f);
            } else if ("home".equals(name)) {
                poly(canvas, scale, ox, oy, 4f, 11f, 12f, 4f, 20f, 11f);
                poly(canvas, scale, ox, oy, 6f, 9.5f, 6f, 20f, 18f, 20f, 18f, 9.5f);
            } else if ("copy".equals(name)) {
                rect(canvas, scale, ox, oy, 9f, 9f, 20f, 20f, 2f);
                poly(canvas, scale, ox, oy, 15f, 9f, 15f, 6.5f, 6.5f, 6.5f,
                        4f, 6.5f, 4f, 15f, 4f, 17.5f, 9f, 17.5f);
            } else if ("download".equals(name)) {
                line(canvas, scale, ox, oy, 12f, 4f, 12f, 15f);
                poly(canvas, scale, ox, oy, 6.5f, 10.5f, 12f, 16f, 17.5f, 10.5f);
                line(canvas, scale, ox, oy, 4.5f, 20f, 19.5f, 20f);
            } else if ("history".equals(name)) {
                arc(canvas, scale, ox, oy, 4.5f, 5f, 19.5f, 20f, 40f, 300f);
                poly(canvas, scale, ox, oy, 4f, 4.5f, 4.5f, 9.5f, 9.5f, 9f);
                poly(canvas, scale, ox, oy, 12f, 8.5f, 12f, 12.5f, 15.5f, 14.5f);
            } else if ("puzzle".equals(name)) {
                Path path = new Path();
                path.moveTo(x(5f, scale, ox), x(8f, scale, oy));
                path.lineTo(x(9.2f, scale, ox), x(8f, scale, oy));
                path.cubicTo(x(9.2f, scale, ox), x(6.2f, scale, oy),
                        x(10.4f, scale, ox), x(5f, scale, oy),
                        x(12f, scale, ox), x(5f, scale, oy));
                path.cubicTo(x(13.6f, scale, ox), x(5f, scale, oy),
                        x(14.8f, scale, ox), x(6.2f, scale, oy),
                        x(14.8f, scale, ox), x(8f, scale, oy));
                path.lineTo(x(19f, scale, ox), x(8f, scale, oy));
                path.lineTo(x(19f, scale, ox), x(10.2f, scale, oy));
                path.cubicTo(x(17.2f, scale, ox), x(10.2f, scale, oy),
                        x(16f, scale, ox), x(11.4f, scale, oy),
                        x(16f, scale, ox), x(13f, scale, oy));
                path.cubicTo(x(16f, scale, ox), x(14.6f, scale, oy),
                        x(17.2f, scale, ox), x(15.8f, scale, oy),
                        x(19f, scale, ox), x(15.8f, scale, oy));
                path.lineTo(x(19f, scale, ox), x(20f, scale, oy));
                path.lineTo(x(5f, scale, ox), x(20f, scale, oy));
                path.close();
                canvas.drawPath(path, paint);
            } else if ("script".equals(name)) {
                poly(canvas, scale, ox, oy, 8.5f, 7f, 4f, 12f, 8.5f, 17f);
                poly(canvas, scale, ox, oy, 15.5f, 7f, 20f, 12f, 15.5f, 17f);
                line(canvas, scale, ox, oy, 13.5f, 5f, 10.5f, 19f);
            } else if ("widget".equals(name)) {
                rect(canvas, scale, ox, oy, 4f, 4f, 10.5f, 10.5f, 2f);
                rect(canvas, scale, ox, oy, 13.5f, 4f, 20f, 10.5f, 2f);
                rect(canvas, scale, ox, oy, 4f, 13.5f, 10.5f, 20f, 2f);
                rect(canvas, scale, ox, oy, 13.5f, 13.5f, 20f, 20f, 2f);
            } else if ("settings".equals(name)) {
                Path path = new Path();
                for (int i = 0; i < 8; i++) {
                    double a = Math.PI * i / 4.0;
                    double[] angles = {a - 0.30, a - 0.13, a + 0.13, a + 0.30};
                    double[] radii = {6.4, 8.8, 8.8, 6.4};
                    for (int j = 0; j < 4; j++) {
                        float px = 12f + (float) Math.cos(angles[j]) * (float) radii[j];
                        float py = 12f + (float) Math.sin(angles[j]) * (float) radii[j];
                        if (i == 0 && j == 0) {
                            path.moveTo(x(px, scale, ox), x(py, scale, oy));
                        } else {
                            path.lineTo(x(px, scale, ox), x(py, scale, oy));
                        }
                    }
                }
                path.close();
                canvas.drawPath(path, paint);
                circle(canvas, scale, ox, oy, 12f, 12f, 3.1f, false);
            } else if ("trash".equals(name)) {
                line(canvas, scale, ox, oy, 4.5f, 6.5f, 19.5f, 6.5f);
                poly(canvas, scale, ox, oy, 9.5f, 6.5f, 9.5f, 4f, 14.5f, 4f, 14.5f, 6.5f);
                poly(canvas, scale, ox, oy, 6.5f, 6.5f, 7.5f, 20f, 16.5f, 20f, 17.5f, 6.5f);
                line(canvas, scale, ox, oy, 10f, 10.5f, 10.3f, 16.5f);
                line(canvas, scale, ox, oy, 14f, 10.5f, 13.7f, 16.5f);
            } else if ("edit".equals(name)) {
                poly(canvas, scale, ox, oy, 5f, 19f, 6.2f, 14.8f, 16.5f, 4.5f,
                        19.5f, 7.5f, 9.2f, 17.8f, 5f, 19f);
                line(canvas, scale, ox, oy, 14.5f, 6.5f, 17.5f, 9.5f);
            } else if ("file".equals(name)) {
                poly(canvas, scale, ox, oy, 6f, 3.5f, 14f, 3.5f, 18.5f, 8f,
                        18.5f, 20.5f, 6f, 20.5f, 6f, 3.5f);
                poly(canvas, scale, ox, oy, 14f, 3.5f, 14f, 8f, 18.5f, 8f);
            } else if ("store".equals(name)) {
                poly(canvas, scale, ox, oy, 5f, 8f, 19f, 8f, 18f, 20.5f, 6f, 20.5f, 5f, 8f);
                arc(canvas, scale, ox, oy, 8.5f, 3.5f, 15.5f, 11.5f, 180f, 180f);
            } else if ("lock".equals(name)) {
                rect(canvas, scale, ox, oy, 5.5f, 10.5f, 18.5f, 20.5f, 2f);
                arc(canvas, scale, ox, oy, 8f, 3.5f, 16f, 13.5f, 180f, 180f);
                circle(canvas, scale, ox, oy, 12f, 15.5f, 1.2f, true);
            } else if ("globe".equals(name)) {
                circle(canvas, scale, ox, oy, 12f, 12f, 8.5f, false);
                line(canvas, scale, ox, oy, 3.5f, 12f, 20.5f, 12f);
                arc(canvas, scale, ox, oy, 8f, 3.5f, 16f, 20.5f, 90f, 180f);
                arc(canvas, scale, ox, oy, 8f, 3.5f, 16f, 20.5f, 270f, 180f);
            } else if ("shield".equals(name)) {
                Path path = new Path();
                path.moveTo(x(12f, scale, ox), x(3.5f, scale, oy));
                path.lineTo(x(19f, scale, ox), x(6f, scale, oy));
                path.lineTo(x(19f, scale, ox), x(12f, scale, oy));
                path.quadTo(x(19f, scale, ox), x(18f, scale, oy),
                        x(12f, scale, ox), x(20.5f, scale, oy));
                path.quadTo(x(5f, scale, ox), x(18f, scale, oy),
                        x(5f, scale, ox), x(12f, scale, oy));
                path.lineTo(x(5f, scale, ox), x(6f, scale, oy));
                path.close();
                canvas.drawPath(path, paint);
            } else if ("onion".equals(name)) {
                circle(canvas, scale, ox, oy, 12f, 13.5f, 7f, false);
                circle(canvas, scale, ox, oy, 12f, 13.5f, 3.8f, false);
                poly(canvas, scale, ox, oy, 12f, 6.5f, 12f, 3.5f, 15f, 4.5f);
            } else if ("brush".equals(name)) {
                Path path = new Path();
                path.moveTo(x(15.5f, scale, ox), x(4f, scale, oy));
                path.lineTo(x(20f, scale, ox), x(8.5f, scale, oy));
                path.lineTo(x(11f, scale, ox), x(14.5f, scale, oy));
                path.lineTo(x(9.5f, scale, ox), x(13f, scale, oy));
                path.close();
                canvas.drawPath(path, paint);
                Path tip = new Path();
                tip.moveTo(x(9.5f, scale, ox), x(13f, scale, oy));
                tip.lineTo(x(11f, scale, ox), x(14.5f, scale, oy));
                tip.cubicTo(x(10f, scale, ox), x(17f, scale, oy),
                        x(7.5f, scale, ox), x(19f, scale, oy),
                        x(4f, scale, ox), x(20f, scale, oy));
                tip.cubicTo(x(5f, scale, ox), x(16.5f, scale, oy),
                        x(7f, scale, ox), x(14.5f, scale, oy),
                        x(9.5f, scale, ox), x(13f, scale, oy));
                canvas.drawPath(tip, paint);
            } else if ("palette".equals(name)) {
                circle(canvas, scale, ox, oy, 12f, 12f, 8.5f, false);
                circle(canvas, scale, ox, oy, 8.5f, 9f, 1.1f, true);
                circle(canvas, scale, ox, oy, 15.5f, 9f, 1.1f, true);
                circle(canvas, scale, ox, oy, 9f, 15.5f, 1.1f, true);
            } else if ("grip".equals(name)) {
                for (float gy : new float[]{7f, 12f, 17f}) {
                    circle(canvas, scale, ox, oy, 9f, gy, 1f, true);
                    circle(canvas, scale, ox, oy, 15f, gy, 1f, true);
                }
            } else if ("link".equals(name)) {
                arc(canvas, scale, ox, oy, 4f, 9f, 13f, 18f, 90f, 180f);
                arc(canvas, scale, ox, oy, 11f, 6f, 20f, 15f, 270f, 180f);
                line(canvas, scale, ox, oy, 9f, 15f, 15f, 9f);
            } else if ("text".equals(name)) {
                line(canvas, scale, ox, oy, 5f, 6f, 19f, 6f);
                line(canvas, scale, ox, oy, 12f, 6f, 12f, 19f);
            } else if ("eye".equals(name)) {
                Path path = new Path();
                path.moveTo(x(3f, scale, ox), x(12f, scale, oy));
                path.quadTo(x(8f, scale, ox), x(5f, scale, oy),
                        x(12f, scale, ox), x(5f, scale, oy));
                path.quadTo(x(16f, scale, ox), x(5f, scale, oy),
                        x(21f, scale, ox), x(12f, scale, oy));
                path.quadTo(x(16f, scale, ox), x(19f, scale, oy),
                        x(12f, scale, ox), x(19f, scale, oy));
                path.quadTo(x(8f, scale, ox), x(19f, scale, oy),
                        x(3f, scale, ox), x(12f, scale, oy));
                canvas.drawPath(path, paint);
                circle(canvas, scale, ox, oy, 12f, 12f, 3f, false);
            } else if ("sun".equals(name)) {
                circle(canvas, scale, ox, oy, 12f, 12f, 4f, false);
                for (int i = 0; i < 8; i++) {
                    double a = Math.PI * i / 4.0;
                    line(canvas, scale, ox, oy,
                            12f + (float) Math.cos(a) * 6.5f,
                            12f + (float) Math.sin(a) * 6.5f,
                            12f + (float) Math.cos(a) * 8.8f,
                            12f + (float) Math.sin(a) * 8.8f);
                }
            } else if ("moon".equals(name)) {
                Path path = new Path();
                path.arcTo(new RectF(x(4.5f, scale, ox), x(3.5f, scale, oy),
                        x(20f, scale, ox), x(20.5f, scale, oy)), 70f, 220f);
                path.quadTo(x(9f, scale, ox), x(12f, scale, oy),
                        x(17f, scale, ox), x(4.5f, scale, oy));
                canvas.drawPath(path, paint);
            } else {
                circle(canvas, scale, ox, oy, 12f, 12f, 7f, false);
            }
        }
    }
}
