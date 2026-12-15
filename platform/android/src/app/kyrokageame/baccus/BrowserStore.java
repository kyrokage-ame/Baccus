package app.kyrokageame.baccus;

import android.content.Context;
import org.json.JSONArray;
import org.json.JSONObject;
import java.util.ArrayList;
import java.util.List;

public final class BrowserStore {
    public static class Entry {
        public String title;
        public String url;
        public long time;
        public String folder = "";
        public String tags = "";
        Entry(String title, String url, long time) {
            this.title = title;
            this.url = url;
            this.time = time;
        }
    }

    private BrowserStore() {
    }

    private static JSONArray read(Context ctx, String key) {
        try {
            return new JSONArray(FeatureStore.prefs(ctx).getString(key, "[]"));
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    private static void write(Context ctx, String key, JSONArray arr) {
        FeatureStore.prefs(ctx).edit().putString(key, arr.toString()).apply();
    }

    public static List<Entry> list(Context ctx, String key) {
        List<Entry> out = new ArrayList<>();
        JSONArray arr = read(ctx, key);
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o != null) {
                Entry entry = new Entry(o.optString("t"), o.optString("u"),
                        o.optLong("w"));
                entry.folder = o.optString("folder");
                entry.tags = o.optString("tags");
                out.add(entry);
            }
        }
        return out;
    }

    public static boolean isBookmarked(Context ctx, String url) {
        for (Entry e : list(ctx, "bookmarks")) if (e.url.equals(url)) return true;
        return false;
    }

    public static boolean toggleBookmark(Context ctx, String title, String url) {
        JSONArray arr = read(ctx, "bookmarks");
        JSONArray next = new JSONArray();
        boolean found = false;
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            if (url.equals(o.optString("u"))) {
                found = true;
            } else {
                next.put(o);
            }
        }
        if (!found) {
            try {
                JSONObject o = new JSONObject();
                o.put("t", title == null || title.isEmpty() ? url : title);
                o.put("u", url);
                o.put("w", System.currentTimeMillis());
                JSONArray withNew = new JSONArray();
                withNew.put(o);
                for (int i = 0; i < next.length(); i++) withNew.put(next.opt(i));
                next = withNew;
            } catch (Exception ignored) {
            }
        }
        write(ctx, "bookmarks", next);
        return !found;
    }

    public static void addHistory(Context ctx, String title, String url) {
        if (url == null || !(url.startsWith("http://") || url.startsWith("https://"))) return;
        JSONArray arr = read(ctx, "history");
        JSONArray next = new JSONArray();
        try {
            JSONObject o = new JSONObject();
            o.put("t", title == null || title.isEmpty() ? url : title);
            o.put("u", url);
            o.put("w", System.currentTimeMillis());
            next.put(o);
        } catch (Exception ignored) {
        }
        for (int i = 0; i < arr.length() && next.length() < 300; i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o != null && !url.equals(o.optString("u"))) next.put(o);
        }
        write(ctx, "history", next);
    }

    public static void clearHistory(Context ctx) {
        write(ctx, "history", new JSONArray());
    }

    public static void addEntry(Context ctx, String key, String title,
                                String url, String folder, String tags) {
        JSONArray arr = read(ctx, key);
        JSONArray next = new JSONArray();
        try {
            JSONObject o = new JSONObject();
            o.put("t", title == null || title.isEmpty() ? url : title);
            o.put("u", url);
            o.put("w", System.currentTimeMillis());
            o.put("folder", folder == null ? "" : folder);
            o.put("tags", tags == null ? "" : tags);
            next.put(o);
        } catch (Exception ignored) {
        }
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o != null && !url.equals(o.optString("u"))) next.put(o);
        }
        write(ctx, key, next);
    }

    public static void removeEntry(Context ctx, String key, String url) {
        JSONArray arr = read(ctx, key);
        JSONArray next = new JSONArray();
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o != null && !url.equals(o.optString("u"))) next.put(o);
        }
        write(ctx, key, next);
    }

    public static List<Entry> search(Context ctx, String key, String query) {
        List<Entry> out = new ArrayList<>();
        String q = query == null ? "" : query.toLowerCase(java.util.Locale.US);
        for (Entry e : list(ctx, key)) {
            if (q.isEmpty() || e.title.toLowerCase(java.util.Locale.US).contains(q)
                    || e.url.toLowerCase(java.util.Locale.US).contains(q)
                    || e.folder.toLowerCase(java.util.Locale.US).contains(q)
                    || e.tags.toLowerCase(java.util.Locale.US).contains(q)) {
                out.add(e);
            }
        }
        return out;
    }

    public static String rawJson(Context ctx, String key) {
        return read(ctx, key).toString();
    }

    public static void writeRawJson(Context ctx, String key, String json) {
        try {
            write(ctx, key, new JSONArray(json));
        } catch (Exception ignored) {
        }
    }

    public static void pruneHistory(Context ctx, int days) {
        if (days <= 0) return;
        long limit = System.currentTimeMillis() - days * 86400000L;
        JSONArray arr = read(ctx, "history");
        JSONArray next = new JSONArray();
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o != null && o.optLong("w") >= limit) next.put(o);
        }
        write(ctx, "history", next);
    }
}
