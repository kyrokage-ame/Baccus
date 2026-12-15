package app.kyrokageame.baccus;

import android.content.Context;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public final class UserScripts {
    private UserScripts() {
    }

    public static final class Script {
        public String id;
        public String name;
        public String match;
        public String code;
        public boolean enabled;
    }

    public static final class Template {
        public String name;
        public String file;
    }

    private static JSONArray read(Context ctx) {
        try {
            return new JSONArray(
                    FeatureStore.prefs(ctx).getString("userscripts.list", "[]"));
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    private static void write(Context ctx, JSONArray arr) {
        FeatureStore.prefs(ctx).edit()
                .putString("userscripts.list", arr.toString()).apply();
    }

    public static List<Script> list(Context ctx) {
        List<Script> out = new ArrayList<>();
        JSONArray arr = read(ctx);
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            Script s = new Script();
            s.id = o.optString("id");
            s.name = o.optString("name");
            s.match = o.optString("match");
            s.code = o.optString("code");
            s.enabled = o.optBoolean("enabled", true);
            out.add(s);
        }
        return out;
    }

    public static Script add(Context ctx, String name, String match, String code) {
        Script s = new Script();
        s.id = "us" + System.currentTimeMillis();
        s.name = name == null || name.trim().isEmpty()
                ? meta(code, "name", "ユーザースクリプト") : name.trim();
        s.match = match == null || match.trim().isEmpty()
                ? meta(code, "match", "*://*/*") : match.trim();
        s.code = code == null ? "" : code;
        s.enabled = true;
        JSONArray arr = read(ctx);
        JSONArray next = new JSONArray();
        next.put(toJson(s));
        for (int i = 0; i < arr.length(); i++) next.put(arr.opt(i));
        write(ctx, next);
        return s;
    }

    public static void update(Context ctx, Script script) {
        JSONArray arr = read(ctx);
        JSONArray next = new JSONArray();
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            if (script.id.equals(o.optString("id"))) next.put(toJson(script));
            else next.put(o);
        }
        write(ctx, next);
    }

    public static void remove(Context ctx, String id) {
        JSONArray arr = read(ctx);
        JSONArray next = new JSONArray();
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o != null && !id.equals(o.optString("id"))) next.put(o);
        }
        write(ctx, next);
    }

    private static JSONObject toJson(Script s) {
        JSONObject o = new JSONObject();
        try {
            o.put("id", s.id);
            o.put("name", s.name);
            o.put("match", s.match);
            o.put("code", s.code);
            o.put("enabled", s.enabled);
        } catch (Exception ignored) {
        }
        return o;
    }

    public static String meta(String code, String key, String fallback) {
        if (code == null) return fallback;
        Matcher m = Pattern.compile("(?m)^//\\s*@" + key + "\\s+(.+?)\\s*$")
                .matcher(code);
        return m.find() ? m.group(1).trim() : fallback;
    }

    public static boolean matches(String pattern, String url) {
        if (url == null) return false;
        if (pattern == null || pattern.trim().isEmpty()
                || "*://*/*".equals(pattern.trim())
                || "<all_urls>".equals(pattern.trim())) {
            return url.startsWith("http://") || url.startsWith("https://");
        }
        String p = pattern.trim();
        String regex = "^" + Pattern.quote(p)
                .replace("\\*", ".*") + "$";
        try {
            if (Pattern.matches(regex, url)) return true;
        } catch (Exception ignored) {
        }
        return url.contains(p.replace("*", ""));
    }

    public static List<String> injectionScripts(Context ctx, String url) {
        List<String> out = new ArrayList<>();
        for (Script s : list(ctx)) {
            if (!s.enabled || s.code == null || s.code.trim().isEmpty()) continue;
            if (!matches(s.match, url)) continue;
            String guard = s.id + "-" + Integer.toHexString(s.code.hashCode());
            out.add("(function(){var k='__baccusUs_" + guard + "';"
                    + "if(window[k])return;window[k]=1;try{\n" + s.code
                    + "\n}catch(e){}})();");
        }
        return out;
    }

    public static String assetText(Context ctx, String path) {
        try {
            InputStream in = ctx.getAssets().open(path);
            ByteArrayOutputStream buf = new ByteArrayOutputStream();
            byte[] chunk = new byte[16384];
            int read;
            while ((read = in.read(chunk)) > 0) buf.write(chunk, 0, read);
            in.close();
            return new String(buf.toByteArray(), StandardCharsets.UTF_8);
        } catch (Exception e) {
            return null;
        }
    }

    public static List<Template> templates(Context ctx, String kind) {
        List<Template> out = new ArrayList<>();
        String index = assetText(ctx, "templates/index.json");
        if (index != null) {
            try {
                JSONArray arr = new JSONObject(index).optJSONArray(kind);
                if (arr != null) {
                    for (int i = 0; i < arr.length(); i++) {
                        JSONObject o = arr.optJSONObject(i);
                        if (o == null) continue;
                        Template t = new Template();
                        t.name = o.optString("name");
                        t.file = o.optString("file");
                        if (!t.file.isEmpty()) out.add(t);
                    }
                }
            } catch (Exception ignored) {
            }
        }
        if (!out.isEmpty()) return out;
        try {
            String[] names = ctx.getAssets().list("templates/" + kind);
            if (names != null) {
                for (String name : names) {
                    Template t = new Template();
                    t.name = name;
                    t.file = kind + "/" + name;
                    out.add(t);
                }
            }
        } catch (Exception ignored) {
        }
        return out;
    }

    public static Script addTemplate(Context ctx, Template template) {
        String code = assetText(ctx, "templates/" + template.file);
        if (code == null) return null;
        return add(ctx, meta(code, "name", template.name),
                meta(code, "match", "*://*/*"), code);
    }
}
