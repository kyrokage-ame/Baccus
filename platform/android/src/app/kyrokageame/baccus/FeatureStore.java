package app.kyrokageame.baccus;

import android.content.Context;
import android.content.SharedPreferences;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.Iterator;
import java.util.List;
import java.util.Map;

public class FeatureStore {
    public static class Feature {
        public int id;
        public String key, title, origin, category, type, effect, param;
        public Object def;
        public List<String> options = new ArrayList<>();
        public double min, max;
    }

    private static List<Feature> cached;
    private static String cachedInjection;
    private static int injectionStamp = -1;
    private static boolean migrated = false;
    public static final String[] BASIC_KEYS = {
        "searchEngine", "desktopSite", "darkPage", "trackerBlock",
        "addressBarPosition", "clearOnExit", "clearCache"
    };
    public static final String[] PERF_KEYS = {
        "liteMode", "tabFreezeMinutes", "mediaAutoplayLimit"
    };

    private static String assetText(Context ctx, String name) {
        try {
            InputStream in = ctx.getAssets().open(name);
            ByteArrayOutputStream buf = new ByteArrayOutputStream();
            byte[] chunk = new byte[65536];
            int read;
            while ((read = in.read(chunk)) > 0) buf.write(chunk, 0, read);
            in.close();
            return new String(buf.toByteArray(), StandardCharsets.UTF_8);
        } catch (Exception e) {
            return null;
        }
    }

    public static List<Feature> load(Context ctx) {
        if (cached != null) return cached;
        List<Feature> out = new ArrayList<>();
        try {
            String text = assetText(ctx, "features.json");
            JSONArray arr = new JSONArray(text == null ? "[]" : text);
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.getJSONObject(i);
                Feature f = new Feature();
                f.id = o.optInt("id");
                f.key = o.optString("key");
                f.title = o.optString("title");
                f.origin = o.optString("origin");
                f.category = o.optString("category");
                f.type = o.optString("type");
                f.effect = o.optString("effect");
                f.param = o.optString("param");
                f.def = o.opt("default");
                f.min = o.optDouble("min", 0);
                f.max = o.optDouble("max", 0);
                JSONArray opts = o.optJSONArray("options");
                if (opts != null) {
                    for (int j = 0; j < opts.length(); j++) f.options.add(opts.optString(j));
                }
                out.add(f);
            }
        } catch (Exception ignored) {
        }
        cached = out;
        migrate(ctx);
        return out;
    }

    public static SharedPreferences prefs(Context ctx) {
        return ctx.getSharedPreferences("baccus", Context.MODE_PRIVATE);
    }

    private static Feature find(List<Feature> list, String key) {
        for (Feature f : list) if (f.key.equals(key)) return f;
        return null;
    }

    private static Object convert(String oldKey, Object value, Feature target) {
        if (value == null || target == null) return null;
        if ("addressBarBottom".equals(oldKey) && value instanceof Boolean) {
            return (Boolean) value ? "下" : "上";
        }
        if ("floatingAddressPill".equals(oldKey) && value instanceof Boolean) {
            return (Boolean) value ? "フローティング" : "下";
        }
        if ("sepiaPage".equals(oldKey) && value instanceof Boolean) {
            return (Boolean) value ? "セピア" : "オフ";
        }
        if ("invertPage".equals(oldKey) && value instanceof Boolean) {
            return (Boolean) value ? "色反転" : "オフ";
        }
        if ("darkPage".equals(target.key) && value instanceof Boolean) {
            return (Boolean) value ? "ダーク" : "オフ";
        }
        if ("tabStyleGrid".equals(oldKey) && value instanceof Boolean) {
            return (Boolean) value ? "グリッド" : null;
        }
        if ("tabStyleList".equals(oldKey) && value instanceof Boolean) {
            return (Boolean) value ? "リスト" : null;
        }
        if ("tabStyleCarousel".equals(oldKey) && value instanceof Boolean) {
            return (Boolean) value ? "カルーセル" : null;
        }
        if ("trackerBlock".equals(target.key) && value instanceof Boolean) {
            return (Boolean) value ? "標準" : "オフ";
        }
        if ("blockAutoplay".equals(oldKey) && value instanceof Boolean) {
            return (Boolean) value ? "全て" : "オフ";
        }
        if ("b".equals(target.type)) {
            if (value instanceof Boolean) return value;
            if (value instanceof Number) return ((Number) value).doubleValue() != 0;
            String s = String.valueOf(value);
            return !("オフ".equals(s) || "off".equalsIgnoreCase(s)
                    || "false".equalsIgnoreCase(s) || "0".equals(s) || s.isEmpty());
        }
        if ("s".equals(target.type)) {
            if (value instanceof Number) return ((Number) value).floatValue();
            if (value instanceof Boolean) return (Boolean) value ? 1f : 0f;
            try {
                return Float.parseFloat(String.valueOf(value));
            } catch (Exception e) {
                return null;
            }
        }
        if ("c".equals(target.type)) {
            if (value instanceof String) {
                String s = (String) value;
                return target.options.isEmpty() || target.options.contains(s) ? s : null;
            }
            if (value instanceof Boolean) {
                if (!(Boolean) value) {
                    return target.options.contains("オフ") ? "オフ" : null;
                }
                for (String opt : target.options) {
                    if ("オン".equals(opt) || "有効".equals(opt) || "標準".equals(opt)) {
                        return opt;
                    }
                }
                for (String opt : target.options) {
                    if (!"オフ".equals(opt)) return opt;
                }
                return null;
            }
            String s = String.valueOf(value);
            return target.options.contains(s) ? s : null;
        }
        return null;
    }

    private static void putConverted(SharedPreferences.Editor editor, Feature target,
                                     Object converted) {
        if (converted == null) return;
        if ("b".equals(target.type) && converted instanceof Boolean) {
            editor.putBoolean("f." + target.key, (Boolean) converted);
        } else if ("s".equals(target.type) && converted instanceof Number) {
            editor.putFloat("f." + target.key, ((Number) converted).floatValue());
        } else if ("c".equals(target.type) && converted instanceof String) {
            editor.putString("f." + target.key, (String) converted);
        }
    }

    private static void migrate(Context ctx) {
        if (migrated || cached == null) return;
        migrated = true;
        try {
            Map<String, ?> all = new HashMap<>(prefs(ctx).getAll());
            SharedPreferences.Editor editor = prefs(ctx).edit();
            boolean changed = false;
            for (Feature f : cached) {
                Object value = all.get("f." + f.key);
                if (value == null) continue;
                boolean typeOk = ("b".equals(f.type) && value instanceof Boolean)
                        || ("s".equals(f.type) && value instanceof Number)
                        || ("c".equals(f.type) && value instanceof String);
                if (!typeOk) {
                    Object converted = convert(f.key, value, f);
                    if (converted != null) {
                        putConverted(editor, f, converted);
                    } else {
                        editor.remove("f." + f.key);
                    }
                    changed = true;
                }
            }
            String text = assetText(ctx, "key_migration.json");
            if (text != null) {
                JSONObject map = new JSONObject(text);
                Iterator<String> keys = map.keys();
                while (keys.hasNext()) {
                    String oldKey = keys.next();
                    Object value = all.get("f." + oldKey);
                    if (value == null) continue;
                    Feature target = find(cached, map.optString(oldKey));
                    if (target != null && !all.containsKey("f." + target.key)) {
                        putConverted(editor, target, convert(oldKey, value, target));
                    }
                    editor.remove("f." + oldKey);
                    changed = true;
                }
            }
            if (changed) {
                editor.apply();
                cachedInjection = null;
            }
        } catch (Exception ignored) {
        }
    }

    private static Object stored(Context ctx, Feature f) {
        try {
            return prefs(ctx).getAll().get("f." + f.key);
        } catch (Exception e) {
            return null;
        }
    }

    public static boolean getBool(Context ctx, Feature f) {
        boolean d = f.def instanceof Boolean && (Boolean) f.def;
        Object value = stored(ctx, f);
        if (value == null) return d;
        Object converted = convert(f.key, value,
                boolTarget(f));
        return converted instanceof Boolean ? (Boolean) converted : d;
    }

    private static Feature boolTarget(Feature f) {
        Feature t = new Feature();
        t.key = f.key;
        t.type = "b";
        t.options = f.options;
        return t;
    }

    public static double getNum(Context ctx, Feature f) {
        double d = f.def instanceof Number ? ((Number) f.def).doubleValue() : 0;
        Object value = stored(ctx, f);
        if (value == null) return d;
        if (value instanceof Number) return ((Number) value).doubleValue();
        if (value instanceof Boolean) return (Boolean) value ? 1 : 0;
        try {
            return Double.parseDouble(String.valueOf(value));
        } catch (Exception e) {
            return d;
        }
    }

    public static String getStr(Context ctx, Feature f) {
        String d = f.def instanceof String ? (String) f.def : "";
        Object value = stored(ctx, f);
        if (value == null) return d;
        if (value instanceof String) {
            String s = (String) value;
            if ("c".equals(f.type) && !f.options.isEmpty()
                    && !f.options.contains(s)) return d;
            return s;
        }
        Object converted = convert(f.key, value, f);
        return converted instanceof String ? (String) converted : d;
    }

    public static boolean boolByKey(Context ctx, String key, boolean fallback) {
        Feature f = byKey(ctx, key);
        if (f == null) return fallback;
        if ("b".equals(f.type)) return getBool(ctx, f);
        if ("c".equals(f.type)) {
            String v = getStr(ctx, f);
            return !("オフ".equals(v) || "off".equalsIgnoreCase(v)
                    || "false".equalsIgnoreCase(v) || v.isEmpty());
        }
        if ("s".equals(f.type)) return getNum(ctx, f) != 0;
        return fallback;
    }

    public static String strByKey(Context ctx, String key, String fallback) {
        Feature f = byKey(ctx, key);
        return f == null ? fallback : getStr(ctx, f);
    }

    public static double numByKey(Context ctx, String key, double fallback) {
        Feature f = byKey(ctx, key);
        return f == null ? fallback : getNum(ctx, f);
    }

    public static boolean hasStored(Context ctx, String key) {
        return prefs(ctx).contains("f." + key);
    }

    public static String valuesJson(Context ctx) {
        StringBuilder out = new StringBuilder("{");
        boolean first = true;
        for (Feature f : load(ctx)) {
            if ("a".equals(f.type)) continue;
            if (!first) out.append(',');
            first = false;
            out.append('"').append(f.key).append('"').append(':');
            if ("b".equals(f.type)) out.append(getBool(ctx, f));
            else if ("s".equals(f.type)) out.append(getNum(ctx, f));
            else out.append('"').append(esc(getStr(ctx, f))).append('"');
        }
        out.append('}');
        return out.toString();
    }

    public static void setBool(Context ctx, Feature f, boolean v) {
        if ("c".equals(f.type)) {
            Object converted = convert(f.key, v, f);
            if (converted instanceof String) {
                prefs(ctx).edit().putString("f." + f.key, (String) converted).apply();
                cachedInjection = null;
                return;
            }
        }
        prefs(ctx).edit().putBoolean("f." + f.key, v).apply();
        cachedInjection = null;
    }

    public static void setNum(Context ctx, Feature f, double v) {
        prefs(ctx).edit().putFloat("f." + f.key, (float) v).apply();
        cachedInjection = null;
    }

    public static void setStr(Context ctx, Feature f, String v) {
        if ("b".equals(f.type)) {
            Object converted = convert(f.key, v, f);
            if (converted instanceof Boolean) {
                prefs(ctx).edit()
                        .putBoolean("f." + f.key, (Boolean) converted).apply();
                cachedInjection = null;
                return;
            }
        }
        prefs(ctx).edit().putString("f." + f.key, v).apply();
        cachedInjection = null;
    }

    public static Feature byKey(Context ctx, String key) {
        return find(load(ctx), key);
    }

    private static String esc(String s) {
        return s.replace("\\", "\\\\").replace("'", "\\'").replace("\n", "\\n");
    }

    private static boolean isDefault(Context ctx, Feature f) {
        if ("b".equals(f.type)) {
            boolean d = f.def instanceof Boolean && (Boolean) f.def;
            return getBool(ctx, f) == d;
        }
        if ("s".equals(f.type)) {
            double d = f.def instanceof Number ? ((Number) f.def).doubleValue() : 0;
            return Math.abs(getNum(ctx, f) - d) < 0.001;
        }
        if ("c".equals(f.type)) {
            String d = f.def instanceof String ? (String) f.def : "";
            return getStr(ctx, f).equals(d);
        }
        return true;
    }

    private static String darkPageCss(String value) {
        if ("セピア".equals(value)) {
            return "html{filter:sepia(0.65) contrast(0.95);background:#f4ecd8}";
        }
        if ("ダーク".equals(value)) {
            return "html{filter:invert(1) hue-rotate(180deg);background:#111}"
                    + "img,video,canvas{filter:invert(1) hue-rotate(180deg)}";
        }
        if ("色反転".equals(value)) {
            return "html{filter:invert(1);background:#000}"
                    + "img,video,canvas{filter:invert(1)}";
        }
        if ("モノクロ".equals(value)) {
            return "html{filter:grayscale(1)}";
        }
        return "";
    }

    private static String runtimeCode;

    public static String buildInjection(Context ctx) {
        int stamp = prefs(ctx).getAll().hashCode();
        if (cachedInjection != null && stamp == injectionStamp) {
            return cachedInjection;
        }
        if (runtimeCode == null) {
            String code = assetText(ctx, "features-runtime.js");
            runtimeCode = code == null ? "" : code;
        }
        String js = "window.__baccusFeatures=" + valuesJson(ctx) + ";"
                + runtimeCode;
        cachedInjection = js;
        injectionStamp = stamp;
        return cachedInjection;
    }
}
