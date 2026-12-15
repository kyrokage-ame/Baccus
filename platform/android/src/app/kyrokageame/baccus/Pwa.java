package app.kyrokageame.baccus;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Context;
import android.content.Intent;
import android.content.pm.ShortcutInfo;
import android.content.pm.ShortcutManager;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Color;
import android.graphics.drawable.Icon;
import android.net.Uri;
import android.widget.EditText;
import android.widget.Toast;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.ByteArrayOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

public final class Pwa {
    private Pwa() {
    }

    public static JSONArray list(Context ctx) {
        try {
            return new JSONArray(FeatureStore.prefs(ctx)
                    .getString("pwa.installed", "[]"));
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    private static void save(Context ctx, JSONArray list) {
        FeatureStore.prefs(ctx).edit()
                .putString("pwa.installed", list.toString()).apply();
    }

    public static JSONObject find(Context ctx, String id) {
        JSONArray list = list(ctx);
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            if (item != null && id != null && id.equals(item.optString("id"))) {
                return item;
            }
        }
        return null;
    }

    public static JSONObject findByOrigin(Context ctx, String origin) {
        JSONArray list = list(ctx);
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            if (item != null && origin != null
                    && origin.equals(item.optString("origin"))) {
                return item;
            }
        }
        return null;
    }

    public static JSONObject currentInfo(Context ctx) {
        try {
            String raw = FeatureStore.prefs(ctx)
                    .getString("pwa.currentInfo", "");
            return raw.isEmpty() ? null : new JSONObject(raw);
        } catch (Exception e) {
            return null;
        }
    }

    public static void rememberInfo(Context ctx, JSONObject info) {
        if (info == null) return;
        FeatureStore.prefs(ctx).edit()
                .putString("pwa.currentInfo", info.toString()).apply();
        JSONObject manifest = info.optJSONObject("manifest");
        if (manifest == null) return;
        JSONObject installed = findByOrigin(ctx, info.optString("origin"));
        if (installed != null) {
            try {
                installed.put("manifest", manifest);
                installed.put("manifestUrl", info.optString("manifestUrl"));
                installed.put("hasServiceWorker",
                        info.optBoolean("hasServiceWorker"));
                installed.put("serviceWorkerState",
                        info.optString("serviceWorkerState"));
                installed.put("updated", System.currentTimeMillis());
                JSONArray list = list(ctx);
                for (int i = 0; i < list.length(); i++) {
                    JSONObject item = list.optJSONObject(i);
                    if (item != null && installed.optString("id")
                            .equals(item.optString("id"))) {
                        list.put(i, installed);
                    }
                }
                save(ctx, list);
            } catch (Exception ignored) {
            }
        }
    }

    private static String resolve(String base, String value) {
        if (value == null || value.isEmpty()) return "";
        try {
            return new URL(new URL(base), value).toString();
        } catch (Exception e) {
            return value;
        }
    }

    private static String bestIcon(JSONObject info, JSONObject manifest) {
        String manifestUrl = info.optString("manifestUrl");
        JSONArray icons = manifest == null ? null : manifest.optJSONArray("icons");
        String best = "";
        int bestSize = 0;
        if (icons != null) {
            for (int i = 0; i < icons.length(); i++) {
                JSONObject icon = icons.optJSONObject(i);
                if (icon == null) continue;
                String sizes = icon.optString("sizes");
                int size = 0;
                for (String part : sizes.split("\\s+")) {
                    String[] xy = part.split("x");
                    if (xy.length == 2) {
                        try {
                            size = Math.max(size, Integer.parseInt(xy[0]));
                        } catch (Exception ignored) {
                        }
                    }
                }
                if (sizes.contains("any")) size = 512;
                String purpose = icon.optString("purpose");
                if (purpose.contains("maskable")) size += 16;
                if (size >= bestSize) {
                    bestSize = size;
                    best = resolve(manifestUrl, icon.optString("src"));
                }
            }
        }
        if (best.isEmpty()) best = info.optString("icon");
        return best;
    }

    public static JSONObject buildEntry(Context ctx, JSONObject info) {
        JSONObject manifest = info.optJSONObject("manifest");
        JSONObject entry = new JSONObject();
        try {
            String manifestUrl = info.optString("manifestUrl");
            String startUrl = manifest == null ? info.optString("url")
                    : resolve(manifestUrl,
                            manifest.optString("start_url",
                                    info.optString("url")));
            if (startUrl.isEmpty()) startUrl = info.optString("url");
            String scope = manifest == null ? ""
                    : resolve(manifestUrl, manifest.optString("scope"));
            if (scope.isEmpty()) {
                Uri uri = Uri.parse(startUrl);
                scope = uri.getScheme() + "://" + uri.getAuthority() + "/";
            }
            String name = manifest == null ? info.optString("title")
                    : manifest.optString("name", info.optString("title"));
            String shortName = manifest == null ? name
                    : manifest.optString("short_name", name);
            if (name.isEmpty()) name = Uri.parse(startUrl).getHost();
            if (shortName.isEmpty()) shortName = name;
            entry.put("id", "pwa-" + Math.abs(scope.hashCode()));
            entry.put("name", name);
            entry.put("shortName", shortName);
            entry.put("origin", info.optString("origin"));
            entry.put("startUrl", startUrl);
            entry.put("scope", scope);
            entry.put("manifestUrl", manifestUrl);
            entry.put("manifest", manifest == null
                    ? new JSONObject() : manifest);
            entry.put("display", manifest == null ? "browser"
                    : manifest.optString("display", "browser"));
            entry.put("themeColor", manifest == null
                    ? info.optString("themeColor")
                    : manifest.optString("theme_color",
                            info.optString("themeColor")));
            entry.put("backgroundColor", manifest == null ? "#ffffff"
                    : manifest.optString("background_color", "#ffffff"));
            entry.put("orientation", manifest == null ? ""
                    : manifest.optString("orientation"));
            entry.put("icon", bestIcon(info, manifest));
            entry.put("hasServiceWorker",
                    info.optBoolean("hasServiceWorker"));
            entry.put("serviceWorkerScope",
                    info.optString("serviceWorkerScope"));
            entry.put("serviceWorkerState",
                    info.optString("serviceWorkerState"));
            entry.put("installed", System.currentTimeMillis());
            entry.put("updated", System.currentTimeMillis());
            entry.put("badge", 0);
        } catch (Exception ignored) {
        }
        return entry;
    }

    public static void install(MainActivity activity, JSONObject info) {
        if (info == null || info.optJSONObject("manifest") == null) {
            activity.toastMessage("PWA manifestが見つかりません。"
                    + "ホーム画面へのショートカットとして追加します");
            activity.addHomeShortcut();
            return;
        }
        JSONObject entry = buildEntry(activity, info);
        new Thread(() -> {
            Bitmap icon = downloadBitmap(entry.optString("icon"));
            activity.runOnUiThread(() -> {
                JSONArray list = list(activity);
                JSONArray next = new JSONArray();
                next.put(entry);
                for (int i = 0; i < list.length(); i++) {
                    JSONObject item = list.optJSONObject(i);
                    if (item != null && !entry.optString("id")
                            .equals(item.optString("id"))) {
                        next.put(item);
                    }
                }
                save(activity, next);
                boolean pinned = pinShortcut(activity, entry, icon);
                recordHistory(activity, entry, "install");
                activity.toastMessage(pinned
                        ? "PWAをインストールしました: "
                                + entry.optString("shortName")
                        : "PWAを登録しました。ホーム画面への追加は"
                                + "ランチャーで許可してください");
            });
        }, "baccus-pwa-install").start();
    }

    public static Bitmap downloadBitmap(String url) {
        if (url == null || url.isEmpty()) return null;
        try {
            HttpURLConnection connection =
                    (HttpURLConnection) new URL(url).openConnection();
            connection.setConnectTimeout(10000);
            connection.setReadTimeout(15000);
            connection.setRequestProperty("User-Agent", "Baccus/1.0");
            InputStream in = connection.getInputStream();
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buffer = new byte[32768];
            int read;
            while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
            in.close();
            return BitmapFactory.decodeByteArray(out.toByteArray(), 0,
                    out.size());
        } catch (Exception e) {
            return null;
        }
    }

    public static Intent launchIntent(Context ctx, JSONObject entry,
                                      String url) {
        String mode = FeatureStore.strByKey(ctx, "pwa15", "自動");
        boolean window = "ウィンドウ".equals(mode)
                || ("自動".equals(mode)
                        && !"browser".equals(entry.optString("display")));
        Intent intent = new Intent(ctx,
                window ? PwaActivity.class : MainActivity.class);
        intent.setAction(Intent.ACTION_VIEW);
        intent.putExtra("url", url == null || url.isEmpty()
                ? entry.optString("startUrl") : url);
        intent.putExtra("pwaId", entry.optString("id"));
        intent.putExtra("pwaDisplay", entry.optString("display"));
        intent.putExtra("pwaTheme", entry.optString("themeColor"));
        intent.putExtra("pwaBackground",
                entry.optString("backgroundColor"));
        intent.putExtra("pwaScope", entry.optString("scope"));
        intent.putExtra("pwaOrientation",
                entry.optString("orientation"));
        intent.putExtra("pwaName", entry.optString("shortName"));
        intent.putExtra("pwaIcon", entry.optString("icon"));
        if (window) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                    | Intent.FLAG_ACTIVITY_MULTIPLE_TASK);
        } else {
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP
                    | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        }
        return intent;
    }

    private static boolean pinShortcut(Activity activity, JSONObject entry,
                                       Bitmap bitmap) {
        try {
            ShortcutManager manager =
                    activity.getSystemService(ShortcutManager.class);
            if (manager == null || !manager.isRequestPinShortcutSupported()) {
                return false;
            }
            Icon icon;
            if (bitmap != null
                    && FeatureStore.boolByKey(activity, "pwa12", true)) {
                icon = Icon.createWithBitmap(bitmap);
            } else {
                int res = activity.getResources().getIdentifier(
                        "ic_launcher_white", "mipmap",
                        activity.getPackageName());
                icon = Icon.createWithResource(activity, res);
            }
            String label = entry.optString("shortName");
            if (label.length() > 24) label = label.substring(0, 24);
            ShortcutInfo info = new ShortcutInfo.Builder(activity,
                    entry.optString("id"))
                    .setShortLabel(label)
                    .setLongLabel(entry.optString("name"))
                    .setIcon(icon)
                    .setIntent(launchIntent(activity, entry, null))
                    .build();
            updateDynamicShortcuts(activity, entry);
            return manager.requestPinShortcut(info, null);
        } catch (Exception e) {
            return false;
        }
    }

    public static void updateDynamicShortcuts(Context ctx, JSONObject entry) {
        if (!FeatureStore.boolByKey(ctx, "pwa08", true)) return;
        try {
            ShortcutManager manager =
                    ctx.getSystemService(ShortcutManager.class);
            if (manager == null) return;
            JSONObject manifest = entry.optJSONObject("manifest");
            JSONArray shortcuts = manifest == null ? null
                    : manifest.optJSONArray("shortcuts");
            List<ShortcutInfo> list = new ArrayList<>();
            if (shortcuts != null) {
                for (int i = 0; i < shortcuts.length() && i < 4; i++) {
                    JSONObject shortcut = shortcuts.optJSONObject(i);
                    if (shortcut == null) continue;
                    String url = resolve(entry.optString("manifestUrl"),
                            shortcut.optString("url"));
                    String name = shortcut.optString("short_name",
                            shortcut.optString("name"));
                    list.add(new ShortcutInfo.Builder(ctx,
                            entry.optString("id") + "-" + i)
                            .setShortLabel(name.isEmpty() ? "ショートカット" : name)
                            .setIntent(launchIntent(ctx, entry, url))
                            .build());
                }
            }
            manager.setDynamicShortcuts(list);
        } catch (Exception ignored) {
        }
    }

    public static void recordHistory(Context ctx, JSONObject entry,
                                     String action) {
        try {
            JSONArray history = new JSONArray(FeatureStore.prefs(ctx)
                    .getString("pwa.history", "[]"));
            JSONObject item = new JSONObject();
            item.put("id", entry.optString("id"));
            item.put("name", entry.optString("name"));
            item.put("action", action);
            item.put("time", System.currentTimeMillis());
            JSONArray next = new JSONArray();
            next.put(item);
            for (int i = 0; i < history.length() && i < 99; i++) {
                next.put(history.opt(i));
            }
            FeatureStore.prefs(ctx).edit()
                    .putString("pwa.history", next.toString()).apply();
        } catch (Exception ignored) {
        }
    }

    public static void setBadge(Context ctx, String origin, int count) {
        JSONArray list = list(ctx);
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            if (item != null && origin.equals(item.optString("origin"))) {
                try {
                    item.put("badge", count);
                    list.put(i, item);
                } catch (Exception ignored) {
                }
            }
        }
        save(ctx, list);
    }

    public static void manage(MainActivity activity) {
        JSONArray list = list(activity);
        if (list.length() == 0) {
            new AlertDialog.Builder(activity)
                    .setTitle("PWA管理")
                    .setMessage("インストール済みPWAはありません。"
                            + "対応サイトでMyからインストールできます。")
                    .setPositiveButton("OK", null)
                    .show();
            return;
        }
        String[] names = new String[list.length() + 2];
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            names[i] = item.optString("shortName")
                    + "（" + item.optString("display") + "）"
                    + (item.optInt("badge") > 0
                            ? " [" + item.optInt("badge") + "]" : "");
        }
        names[list.length()] = "検索";
        names[list.length() + 1] = "履歴";
        new AlertDialog.Builder(activity)
                .setTitle("PWA管理")
                .setItems(names, (dialog, which) -> {
                    if (which == list.length()) {
                        search(activity);
                    } else if (which == list.length() + 1) {
                        history(activity);
                    } else {
                        detail(activity, list.optJSONObject(which));
                    }
                })
                .show();
    }

    private static void detail(MainActivity activity, JSONObject entry) {
        if (entry == null) return;
        String message = entry.optString("startUrl")
                + "\n表示モード: " + entry.optString("display")
                + "\nテーマ: " + entry.optString("themeColor")
                + "\nService Worker: "
                + (entry.optBoolean("hasServiceWorker")
                        ? entry.optString("serviceWorkerState") : "なし")
                + "\nオフライン: "
                + (FeatureStore.boolByKey(activity, "pwa09", true)
                        ? "Service Workerキャッシュを使用" : "オフ")
                + "\nストレージ: "
                + (FeatureStore.boolByKey(activity, "pwa10", true)
                        ? "永続化を要求" : "通常");
        String[] actions = {"開く", "更新", "共有", "ショートカット追加",
                "ストレージ・キャッシュ", "削除"};
        new AlertDialog.Builder(activity)
                .setTitle(entry.optString("name"))
                .setMessage(message)
                .setItems(actions, (dialog, which) -> {
                    if (which == 0) {
                        activity.startActivity(
                                launchIntent(activity, entry, null));
                        recordHistory(activity, entry, "open");
                    } else if (which == 1) {
                        update(activity, entry);
                    } else if (which == 2) {
                        Intent send = new Intent(Intent.ACTION_SEND);
                        send.setType("text/plain");
                        send.putExtra(Intent.EXTRA_TEXT,
                                entry.optString("startUrl"));
                        activity.startActivity(
                                Intent.createChooser(send, "PWAを共有"));
                    } else if (which == 3) {
                        new Thread(() -> {
                            Bitmap icon = downloadBitmap(
                                    entry.optString("icon"));
                            activity.runOnUiThread(() ->
                                    pinShortcut(activity, entry, icon));
                        }).start();
                    } else if (which == 4) {
                        activity.openUrlInCurrentTab(
                                entry.optString("startUrl"));
                        activity.runPageActionDelayed("data201", 1200);
                    } else if (which == 5) {
                        delete(activity, entry);
                    }
                })
                .show();
    }

    private static void update(MainActivity activity, JSONObject entry) {
        new Thread(() -> {
            try {
                HttpURLConnection connection = (HttpURLConnection)
                        new URL(entry.optString("manifestUrl"))
                                .openConnection();
                connection.setConnectTimeout(10000);
                connection.setReadTimeout(15000);
                InputStream in = connection.getInputStream();
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buffer = new byte[32768];
                int read;
                while ((read = in.read(buffer)) > 0) {
                    out.write(buffer, 0, read);
                }
                in.close();
                JSONObject manifest = new JSONObject(
                        new String(out.toByteArray(), StandardCharsets.UTF_8));
                JSONObject info = new JSONObject();
                info.put("manifest", manifest);
                info.put("manifestUrl", entry.optString("manifestUrl"));
                info.put("origin", entry.optString("origin"));
                info.put("url", entry.optString("startUrl"));
                info.put("title", entry.optString("name"));
                info.put("icon", entry.optString("icon"));
                info.put("hasServiceWorker",
                        entry.optBoolean("hasServiceWorker"));
                JSONObject updated = buildEntry(activity, info);
                updated.put("id", entry.optString("id"));
                updated.put("installed", entry.optLong("installed"));
                JSONArray list = list(activity);
                for (int i = 0; i < list.length(); i++) {
                    JSONObject item = list.optJSONObject(i);
                    if (item != null && entry.optString("id")
                            .equals(item.optString("id"))) {
                        list.put(i, updated);
                    }
                }
                save(activity, list);
                recordHistory(activity, updated, "update");
                activity.runOnUiThread(() -> Toast.makeText(activity,
                        "PWAを更新しました", Toast.LENGTH_SHORT).show());
            } catch (Exception e) {
                activity.runOnUiThread(() -> Toast.makeText(activity,
                        "PWAを更新できませんでした", Toast.LENGTH_SHORT).show());
            }
        }, "baccus-pwa-update").start();
    }

    private static void delete(MainActivity activity, JSONObject entry) {
        new AlertDialog.Builder(activity)
                .setTitle("PWAを削除")
                .setMessage(entry.optString("name") + " を削除しますか？")
                .setPositiveButton("削除", (dialog, which) -> {
                    JSONArray list = list(activity);
                    JSONArray next = new JSONArray();
                    for (int i = 0; i < list.length(); i++) {
                        JSONObject item = list.optJSONObject(i);
                        if (item != null && !entry.optString("id")
                                .equals(item.optString("id"))) {
                            next.put(item);
                        }
                    }
                    save(activity, next);
                    try {
                        ShortcutManager manager = activity
                                .getSystemService(ShortcutManager.class);
                        if (manager != null) {
                            List<String> ids = new ArrayList<>();
                            ids.add(entry.optString("id"));
                            manager.disableShortcuts(ids);
                        }
                    } catch (Exception ignored) {
                    }
                    recordHistory(activity, entry, "delete");
                    Toast.makeText(activity, "削除しました",
                            Toast.LENGTH_SHORT).show();
                })
                .setNegativeButton("キャンセル", null)
                .show();
    }

    private static void search(MainActivity activity) {
        EditText input = new EditText(activity);
        input.setHint("PWA名・URL");
        new AlertDialog.Builder(activity)
                .setTitle("PWA検索")
                .setView(input)
                .setPositiveButton("検索", (dialog, which) -> {
                    String query = input.getText().toString().toLowerCase();
                    JSONArray list = list(activity);
                    List<JSONObject> found = new ArrayList<>();
                    for (int i = 0; i < list.length(); i++) {
                        JSONObject item = list.optJSONObject(i);
                        if (item != null && (item.optString("name")
                                .toLowerCase().contains(query)
                                || item.optString("startUrl")
                                        .toLowerCase().contains(query))) {
                            found.add(item);
                        }
                    }
                    if (found.isEmpty()) {
                        Toast.makeText(activity, "見つかりませんでした",
                                Toast.LENGTH_SHORT).show();
                        return;
                    }
                    String[] names = new String[found.size()];
                    for (int i = 0; i < found.size(); i++) {
                        names[i] = found.get(i).optString("name");
                    }
                    new AlertDialog.Builder(activity)
                            .setTitle("検索結果")
                            .setItems(names, (d, w) ->
                                    detail(activity, found.get(w)))
                            .show();
                })
                .setNegativeButton("キャンセル", null)
                .show();
    }

    private static void history(MainActivity activity) {
        try {
            JSONArray history = new JSONArray(FeatureStore.prefs(activity)
                    .getString("pwa.history", "[]"));
            StringBuilder text = new StringBuilder();
            for (int i = 0; i < history.length(); i++) {
                JSONObject item = history.optJSONObject(i);
                if (item != null) {
                    text.append(new java.util.Date(item.optLong("time")))
                            .append(" ").append(item.optString("action"))
                            .append(" ").append(item.optString("name"))
                            .append("\n");
                }
            }
            new AlertDialog.Builder(activity)
                    .setTitle("PWA履歴")
                    .setMessage(text.length() == 0
                            ? "履歴がありません" : text.toString())
                    .setPositiveButton("OK", null)
                    .show();
        } catch (Exception ignored) {
        }
    }

    public static int parseColor(String value, int fallback) {
        try {
            return Color.parseColor(value);
        } catch (Exception e) {
            return fallback;
        }
    }
}
