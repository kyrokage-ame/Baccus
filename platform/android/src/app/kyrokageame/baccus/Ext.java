package app.kyrokageame.baccus;

import android.app.Activity;
import android.content.Context;
import android.content.Intent;
import android.database.Cursor;
import android.graphics.Color;
import android.net.Uri;
import android.provider.OpenableColumns;
import android.widget.Toast;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.AllowOrDeny;
import org.mozilla.geckoview.GeckoResult;
import org.mozilla.geckoview.GeckoRuntime;
import org.mozilla.geckoview.GeckoSession;
import org.mozilla.geckoview.WebExtension;
import org.mozilla.geckoview.WebExtensionController;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.lang.ref.WeakReference;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;
import java.util.zip.ZipOutputStream;

public final class Ext {
    private Ext() {
    }

    private static final String DESKTOP_CHROME_UA =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
                    + "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
    private static final Set<String> KNOWN_PERMISSIONS = new HashSet<>(Arrays.asList(
            "activeTab", "alarms", "bookmarks", "browserSettings", "browsingData",
            "captivePortal", "clipboardRead", "clipboardWrite", "contentScripts",
            "contextMenus", "contextualIdentities", "cookies",
            "declarativeNetRequest", "declarativeNetRequestFeedback",
            "declarativeNetRequestWithHostAccess",
            "dns", "downloads", "downloads.open", "find", "geolocation",
            "history", "identity", "idle", "management", "menus",
            "menus.overrideContext", "nativeMessaging", "notifications",
            "pkcs11", "privacy", "proxy", "scripting", "search", "sessions",
            "storage", "tabGroups", "tabs", "theme", "topSites",
            "unlimitedStorage", "userScripts", "webNavigation", "webRequest",
            "webRequestAuthProvider", "webRequestBlocking",
            "webRequestFilterResponse",
            "webRequestFilterResponse.serviceWorkerScript"));

    private static WeakReference<Activity> foregroundRef;
    private static final Map<String, WebExtension.Action> actions =
            new LinkedHashMap<>();

    public static void noteForeground(Activity activity) {
        if (activity != null) foregroundRef = new WeakReference<>(activity);
    }

    public static WebExtensionController.PromptDelegate promptDelegate(
            final Activity activity) {
        return new WebExtensionController.PromptDelegate() {
            @Override
            public GeckoResult<WebExtension.PermissionPromptResponse>
                    onInstallPromptRequest(WebExtension extension,
                            String[] permissions, String[] origins,
                            String[] dataCollectionPermissions) {
                GeckoResult<WebExtension.PermissionPromptResponse> result =
                        new GeckoResult<>();
                String name = extension.metaData != null
                        && extension.metaData.name != null
                        ? extension.metaData.name : extension.id;
                StringBuilder msg = new StringBuilder();
                msg.append(name).append(" をBaccusに追加しますか？\n");
                if (permissions != null && permissions.length > 0) {
                    msg.append("\n権限:\n");
                    for (String p : permissions) msg.append("・").append(p).append("\n");
                }
                if (origins != null && origins.length > 0) {
                    msg.append("\nアクセス先:\n");
                    for (String o : origins) msg.append("・").append(o).append("\n");
                }
                if (dataCollectionPermissions != null
                        && dataCollectionPermissions.length > 0) {
                    msg.append("\nデータ収集:\n");
                    for (String d : dataCollectionPermissions) {
                        msg.append("・").append(d).append("\n");
                    }
                }
                Activity act = foreground(activity);
                act.runOnUiThread(() -> {
                    try {
                        Ui.dialog(act, "Baccusに追加", msg.toString(),
                                "追加", "キャンセル",
                                () -> result.complete(
                                        new WebExtension.PermissionPromptResponse(
                                                true, true, false)),
                                () -> result.complete(
                                        new WebExtension.PermissionPromptResponse(
                                                false, false, false)));
                    } catch (Exception e) {
                        result.complete(
                                new WebExtension.PermissionPromptResponse(
                                        false, false, false));
                        toast(activity, "追加の確認画面を開けませんでした");
                    }
                });
                return result;
            }

            @Override
            public GeckoResult<AllowOrDeny> onUpdatePrompt(
                    WebExtension extension, String[] newPermissions,
                    String[] newOrigins, String[] newDataCollectionPermissions) {
                return GeckoResult.fromValue(AllowOrDeny.ALLOW);
            }

            @Override
            public GeckoResult<AllowOrDeny> onOptionalPrompt(
                    WebExtension extension, String[] permissions,
                    String[] origins, String[] dataCollectionPermissions) {
                GeckoResult<AllowOrDeny> result = new GeckoResult<>();
                StringBuilder msg = new StringBuilder("追加の権限を求めています。\n");
                if (permissions != null) {
                    for (String p : permissions) msg.append("・").append(p).append("\n");
                }
                if (origins != null) {
                    for (String o : origins) msg.append("・").append(o).append("\n");
                }
                Activity act = foreground(activity);
                act.runOnUiThread(() -> {
                    try {
                        Ui.dialog(act, extension.id, msg.toString(),
                                "許可", "拒否",
                                () -> result.complete(AllowOrDeny.ALLOW),
                                () -> result.complete(AllowOrDeny.DENY));
                    } catch (Exception e) {
                        result.complete(AllowOrDeny.DENY);
                    }
                });
                return result;
            }
        };
    }

    private static Activity foreground(Activity fallback) {
        Activity act = foregroundRef == null ? null : foregroundRef.get();
        if (act != null && !act.isFinishing() && !act.isDestroyed()) {
            return act;
        }
        act = MainActivity.foregroundActivity();
        return act != null && !act.isFinishing() && !act.isDestroyed()
                ? act : fallback;
    }

    public static void notifyChanged(Activity activity) {
        Activity act = foreground(activity);
        if (act instanceof SettingsActivity) {
            ((SettingsActivity) act).refreshExtensionsUi();
        } else if (act instanceof MainActivity) {
            ((MainActivity) act).refreshExtensionsUi();
        }
        if (activity != null && activity != act) {
            if (activity instanceof SettingsActivity) {
                ((SettingsActivity) activity).refreshExtensionsUi();
            } else if (activity instanceof MainActivity) {
                ((MainActivity) activity).refreshExtensionsUi();
            }
        }
    }

    public static void installUri(final Activity activity, GeckoRuntime runtime,
                                  String uri, final String label) {
        if (runtime == null) {
            showError(activity, "追加できませんでした",
                    "ブラウザ画面を開いてからもう一度試してください");
            return;
        }
        toast(activity, "追加中… " + label);
        runtime.getWebExtensionController().install(uri).accept(
                extension -> enableAndReport(activity, runtime, extension),
                error -> reportInstallError(activity, label, error));
    }

    public static void installFile(final Activity activity, GeckoRuntime runtime,
                                   File file, final String label) {
        if (runtime == null || file == null || !file.exists()) {
            showError(activity, "追加できませんでした",
                    label + "\nパッケージファイルを用意できませんでした");
            return;
        }
        toast(activity, "追加中… " + label);
        String uri = Uri.fromFile(file).toString();
        runtime.getWebExtensionController().install(uri,
                WebExtensionController.INSTALLATION_METHOD_FROM_FILE).accept(
                extension -> enableAndReport(activity, runtime, extension),
                error -> reportInstallError(activity, label, error));
    }

    private static void enableAndReport(final Activity activity,
                                        GeckoRuntime runtime,
                                        WebExtension extension) {
        attachDelegates(activity, extension);
        runtime.getWebExtensionController().enable(extension,
                WebExtensionController.EnableSource.USER).accept(enabled -> {
            attachDelegates(activity, enabled);
            runtime.getWebExtensionController().list().accept(list -> {
                WebExtension verified = null;
                if (list != null) {
                    for (WebExtension e : list) {
                        if (!e.isBuiltIn) {
                            remember(activity, e);
                            attachDelegates(activity, e);
                        }
                        if (extension.id.equals(e.id)) verified = e;
                    }
                }
                notifyChanged(activity);
                if (verified != null && verified.metaData != null
                        && verified.metaData.enabled) {
                    toast(activity, "Baccusに追加しました: "
                            + displayName(verified) + "（有効）");
                } else {
                    showError(activity, "有効化できませんでした",
                            displayName(extension)
                                    + " は追加されましたが、有効になっていません。"
                                    + stateText(verified != null
                                            ? verified : enabled)
                                    + "\n拡張機能一覧から有効にしてください。");
                }
            }, error -> {
                remember(activity, enabled);
                notifyChanged(activity);
                if (enabled.metaData != null && enabled.metaData.enabled) {
                    toast(activity, "Baccusに追加しました: "
                            + displayName(enabled) + "（有効）");
                } else {
                    showError(activity, "有効化を確認できませんでした",
                            displayName(enabled) + stateText(enabled));
                }
            });
        }, error -> {
            remember(activity, extension);
            notifyChanged(activity);
            showError(activity, "有効化できませんでした",
                    displayName(extension) + " は追加されましたが、"
                            + "有効化に失敗しました。\n" + errorText(error)
                            + stateText(extension));
        });
    }

    public static String stateText(WebExtension extension) {
        if (extension == null || extension.metaData == null) return "";
        return "\n有効: " + extension.metaData.enabled
                + " / 署名状態: " + extension.metaData.signedState
                + " / 無効化フラグ: " + extension.metaData.disabledFlags
                + " / ブロック状態: " + extension.metaData.blocklistState;
    }

    public static boolean isExtensionPackage(String name, String url,
                                             String contentType) {
        String type = contentType == null ? ""
                : contentType.toLowerCase(Locale.US);
        if (type.contains("xpinstall") || type.contains("chrome-extension")) {
            return true;
        }
        String value = (name == null ? "" : name) + " "
                + (url == null ? "" : url);
        value = value.toLowerCase(Locale.US);
        int cut = value.length();
        for (String mark : new String[]{"?", "#"}) {
            int at = value.indexOf(mark);
            if (at >= 0) cut = Math.min(cut, at);
        }
        String path = value.substring(0, cut).trim();
        return path.endsWith(".xpi") || path.endsWith(".crx")
                || path.endsWith(".baccus-ext")
                || path.contains(".xpi ") || path.contains(".crx ")
                || path.contains(".baccus-ext ")
                || value.contains("addons.mozilla.org/firefox/downloads/")
                || value.contains("addons.mozilla.org/android/downloads/");
    }

    public static boolean isExtensionUrl(String url) {
        return url != null && (url.startsWith("http://")
                || url.startsWith("https://"))
                && isExtensionPackage(null, url, null);
    }

    public static void installFromUrl(final Activity activity,
                                      final GeckoRuntime runtime,
                                      final String url, final String name) {
        toast(activity, "追加中…");
        new Thread(() -> {
            try {
                byte[] data = download(activity, url, null);
                installPackageBytes(activity, runtime, data,
                        name == null || name.isEmpty()
                                ? displayName(activity, Uri.parse(url))
                                : name);
            } catch (Exception e) {
                showError(activity, "追加できませんでした",
                        url + "\n" + (e.getMessage() == null
                                ? "不明なエラー" : e.getMessage()));
            }
        }, "baccus-ext-url").start();
    }

    public static void installFromStream(final Activity activity,
                                         final GeckoRuntime runtime,
                                         final InputStream stream,
                                         final String name) {
        toast(activity, "追加中… " + name);
        new Thread(() -> {
            try {
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buf = new byte[65536];
                int read;
                while ((read = stream.read(buf)) > 0) {
                    out.write(buf, 0, read);
                    if (out.size() > 200 * 1024 * 1024) {
                        throw new Exception("ファイルが大きすぎます");
                    }
                }
                stream.close();
                if (out.size() == 0) throw new Exception("ファイルが空です");
                installPackageBytes(activity, runtime, out.toByteArray(), name);
            } catch (Exception e) {
                showError(activity, "追加できませんでした",
                        name + "\n" + (e.getMessage() == null
                                ? "不明なエラー" : e.getMessage()));
            }
        }, "baccus-ext-stream").start();
    }

    public static void installFromLocalFile(final Activity activity,
                                            final GeckoRuntime runtime,
                                            final File file,
                                            final boolean deleteAfter) {
        new Thread(() -> {
            try {
                byte[] data = readUri(activity, Uri.fromFile(file));
                if (deleteAfter) file.delete();
                installPackageBytes(activity, runtime, data, file.getName());
            } catch (Exception e) {
                showError(activity, "追加できませんでした",
                        file.getName() + "\n" + (e.getMessage() == null
                                ? "不明なエラー" : e.getMessage()));
            }
        }, "baccus-ext-local").start();
    }

    private static void reportInstallError(Activity activity, String label,
                                           Throwable error) {
        if (error instanceof WebExtension.InstallException
                && ((WebExtension.InstallException) error).code
                == WebExtension.InstallException.ErrorCodes.ERROR_USER_CANCELED) {
            toast(activity, "キャンセルしました");
            return;
        }
        showError(activity, "追加できませんでした",
                label + "\n" + errorText(error));
    }

    public static void showError(final Activity activity, final String title,
                                 final String message) {
        Activity act = foreground(activity);
        act.runOnUiThread(() -> {
            if (act.isFinishing()) {
                Toast.makeText(act, title + ": " + message,
                        Toast.LENGTH_LONG).show();
                return;
            }
            try {
                Ui.dialog(act, title, message, "閉じる", null, null, null);
            } catch (Exception e) {
                Toast.makeText(act, title + ": " + message,
                        Toast.LENGTH_LONG).show();
            }
        });
    }

    public static String displayName(WebExtension extension) {
        if (extension.metaData != null && extension.metaData.name != null
                && !extension.metaData.name.isEmpty()) return extension.metaData.name;
        return extension.id;
    }

    public static String displayName(Context ctx, Uri uri) {
        Cursor cursor = null;
        try {
            cursor = ctx.getContentResolver().query(uri,
                    new String[]{OpenableColumns.DISPLAY_NAME}, null, null, null);
            if (cursor != null && cursor.moveToFirst()) {
                String name = cursor.getString(0);
                if (name != null && !name.isEmpty()) return name;
            }
        } catch (Exception ignored) {
        } finally {
            if (cursor != null) cursor.close();
        }
        String segment = uri.getLastPathSegment();
        if (segment != null) {
            segment = Uri.decode(segment);
            int slash = segment.lastIndexOf('/');
            if (slash >= 0 && slash + 1 < segment.length()) {
                segment = segment.substring(slash + 1);
            }
            if (!segment.isEmpty()) return segment;
        }
        return "extension";
    }

    private static Activity activityContext(Context ctx) {
        return ctx instanceof Activity ? (Activity) ctx : null;
    }

    private static JSONObject pageInfo(Context ctx, String id) {
        try {
            JSONObject all = new JSONObject(FeatureStore.prefs(ctx)
                    .getString("extensions.pages", "{}"));
            JSONObject info = all.optJSONObject(id);
            return info == null ? new JSONObject() : info;
        } catch (Exception e) {
            return new JSONObject();
        }
    }

    private static void rememberPages(Context ctx, String id,
                                      String options, String popup) {
        if (id == null || id.isEmpty()) return;
        try {
            JSONObject all = new JSONObject(FeatureStore.prefs(ctx)
                    .getString("extensions.pages", "{}"));
            JSONObject info = new JSONObject();
            info.put("options", options == null ? "" : options);
            info.put("popup", popup == null ? "" : popup);
            all.put(id, info);
            FeatureStore.prefs(ctx).edit()
                    .putString("extensions.pages", all.toString()).apply();
        } catch (Exception ignored) {
        }
    }

    private static String joinUrl(String base, String path) {
        if (path == null || path.isEmpty()) return "";
        if (path.startsWith("moz-extension://")
                || path.startsWith("http://")
                || path.startsWith("https://")) return path;
        if (base == null || base.isEmpty()) return "";
        String clean = path.startsWith("/") ? path.substring(1) : path;
        return base.endsWith("/") ? base + clean : base + "/" + clean;
    }

    public static String optionsUrl(Activity activity,
                                    WebExtension extension) {
        if (extension.metaData != null
                && extension.metaData.optionsPageUrl != null
                && !extension.metaData.optionsPageUrl.isEmpty()) {
            return extension.metaData.optionsPageUrl;
        }
        if (activity == null || extension.metaData == null) return "";
        return joinUrl(extension.metaData.baseUrl,
                pageInfo(activity, extension.id).optString("options"));
    }

    public static String popupUrl(Activity activity,
                                  WebExtension extension) {
        if (activity == null || extension.metaData == null) return "";
        return joinUrl(extension.metaData.baseUrl,
                pageInfo(activity, extension.id).optString("popup"));
    }

    public static boolean openExtensionPage(Activity activity,
                                            WebExtension extension,
                                            boolean popup) {
        String url = popup ? popupUrl(activity, extension)
                : optionsUrl(activity, extension);
        if (url == null || url.isEmpty()) {
            if (popup) {
                WebExtension.Action action = actions.get(extension.id);
                if (action != null) {
                    action.click();
                    return true;
                }
            }
            return false;
        }
        openUrl(activity, url);
        return true;
    }

    public static void openUrl(Activity activity, String url) {
        Activity act = foreground(activity);
        act.runOnUiThread(() -> {
            if (act instanceof MainActivity) {
                ((MainActivity) act).openExtensionUrl(url);
            } else {
                Intent intent = new Intent(act, MainActivity.class);
                intent.putExtra("url", url);
                intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP
                        | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                act.startActivity(intent);
                if (act instanceof SettingsActivity) act.finish();
            }
        });
    }

    public static String permissionsText(WebExtension extension) {
        StringBuilder msg = new StringBuilder();
        if (extension.metaData == null) return "権限情報を取得できません";
        msg.append(displayName(extension)).append(" ")
                .append(extension.metaData.version == null ? ""
                        : extension.metaData.version);
        msg.append(stateText(extension));
        appendList(msg, "権限", extension.metaData.requiredPermissions);
        appendList(msg, "アクセス先", extension.metaData.requiredOrigins);
        appendList(msg, "許可済みの追加権限",
                extension.metaData.grantedOptionalPermissions);
        appendList(msg, "許可済みの追加アクセス先",
                extension.metaData.grantedOptionalOrigins);
        appendList(msg, "未許可の追加権限",
                extension.metaData.optionalPermissions);
        appendList(msg, "未許可の追加アクセス先",
                extension.metaData.optionalOrigins);
        return msg.toString();
    }

    private static void appendList(StringBuilder msg, String title,
                                   String[] values) {
        if (values == null || values.length == 0) return;
        msg.append("\n\n").append(title).append(":\n");
        for (String value : values) {
            msg.append("・").append(value).append("\n");
        }
    }

    public static void attachDelegates(final Activity activity,
                                       final WebExtension extension) {
        if (extension == null || extension.isBuiltIn) return;
        try {
            extension.setActionDelegate(
                    new WebExtension.ActionDelegate() {
                @Override
                public void onBrowserAction(WebExtension ext,
                                            GeckoSession session,
                                            WebExtension.Action action) {
                    actions.put(ext.id, action);
                }

                @Override
                public void onPageAction(WebExtension ext,
                                         GeckoSession session,
                                         WebExtension.Action action) {
                    actions.put(ext.id, action);
                }

                @Override
                public GeckoResult<GeckoSession> onTogglePopup(
                        WebExtension ext, WebExtension.Action action) {
                    actions.put(ext.id, action);
                    return popupSession(activity);
                }

                @Override
                public GeckoResult<GeckoSession> onOpenPopup(
                        WebExtension ext, WebExtension.Action action) {
                    actions.put(ext.id, action);
                    return popupSession(activity);
                }
            });
        } catch (Exception ignored) {
        }
        try {
            extension.setTabDelegate(new WebExtension.TabDelegate() {
                @Override
                public GeckoResult<GeckoSession> onNewTab(
                        WebExtension ext,
                        WebExtension.CreateTabDetails details) {
                    Activity act = foreground(activity);
                    if (!(act instanceof MainActivity)) {
                        openUrl(activity, details != null
                                && details.url != null
                                ? details.url : "about:blank");
                        return null;
                    }
                    return ((MainActivity) act).createExtensionTab(
                            details == null ? null : details.url,
                            details == null || details.active == null
                                    || details.active);
                }

                @Override
                public void onOpenOptionsPage(WebExtension ext) {
                    if (!openExtensionPage(activity, ext, false)) {
                        showError(activity, "設定ページを開けませんでした",
                                displayName(ext)
                                        + " には設定ページがありません");
                    }
                }
            });
        } catch (Exception ignored) {
        }
    }

    private static GeckoResult<GeckoSession> popupSession(Activity activity) {
        Activity act = foreground(activity);
        if (act instanceof MainActivity) {
            return ((MainActivity) act).createExtensionTab(null, true);
        }
        return null;
    }

    public static WebExtensionController.AddonManagerDelegate
            addonManagerDelegate(final Activity activity) {
        return new WebExtensionController.AddonManagerDelegate() {
            @Override
            public void onInstalled(WebExtension extension) {
                if (extension.isBuiltIn) return;
                remember(activity, extension);
                attachDelegates(activity, extension);
                notifyChanged(activity);
            }

            @Override
            public void onReady(WebExtension extension) {
                if (extension.isBuiltIn) return;
                remember(activity, extension);
                attachDelegates(activity, extension);
                notifyChanged(activity);
            }

            @Override
            public void onEnabled(WebExtension extension) {
                if (extension.isBuiltIn) return;
                remember(activity, extension);
                attachDelegates(activity, extension);
                notifyChanged(activity);
            }

            @Override
            public void onDisabled(WebExtension extension) {
                if (extension.isBuiltIn) return;
                remember(activity, extension);
                notifyChanged(activity);
            }

            @Override
            public void onUninstalled(WebExtension extension) {
                forget(activity, extension.id);
                actions.remove(extension.id);
                notifyChanged(activity);
            }

            @Override
            public void onInstallationFailed(WebExtension extension,
                    WebExtension.InstallException error) {
                showError(activity, "追加できませんでした",
                        displayName(extension) + "\n" + errorText(error)
                                + stateText(extension));
                notifyChanged(activity);
            }
        };
    }

    public static void remember(Context ctx, WebExtension extension) {
        try {
            JSONArray arr = new JSONArray(
                    FeatureStore.prefs(ctx).getString("extensions.installed", "[]"));
            JSONArray next = new JSONArray();
            JSONObject item = new JSONObject();
            item.put("id", extension.id);
            item.put("name", displayName(extension));
            item.put("version", extension.metaData != null
                    ? extension.metaData.version : "");
            item.put("enabled", extension.metaData != null
                    && extension.metaData.enabled);
            item.put("options", optionsUrl(activityContext(ctx), extension));
            item.put("popup", popupUrl(activityContext(ctx), extension));
            item.put("base", extension.metaData != null
                    && extension.metaData.baseUrl != null
                    ? extension.metaData.baseUrl : "");
            next.put(item);
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.optJSONObject(i);
                if (o != null && !extension.id.equals(o.optString("id"))) next.put(o);
            }
            FeatureStore.prefs(ctx).edit()
                    .putString("extensions.installed", next.toString()).apply();
        } catch (Exception ignored) {
        }
    }

    public static void forget(Context ctx, String id) {
        try {
            JSONObject all = new JSONObject(FeatureStore.prefs(ctx)
                    .getString("extensions.pages", "{}"));
            all.remove(id);
            FeatureStore.prefs(ctx).edit()
                    .putString("extensions.pages", all.toString()).apply();
        } catch (Exception ignored) {
        }
        try {
            JSONArray arr = new JSONArray(
                    FeatureStore.prefs(ctx).getString("extensions.installed", "[]"));
            JSONArray next = new JSONArray();
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.optJSONObject(i);
                if (o != null && !id.equals(o.optString("id"))) next.put(o);
            }
            FeatureStore.prefs(ctx).edit()
                    .putString("extensions.installed", next.toString()).apply();
        } catch (Exception ignored) {
        }
    }

    public static void installFromStore(final Activity activity,
                                        final GeckoRuntime runtime,
                                        String store, String pageUrl,
                                        String pageTitle) {
        if ("safari".equals(store)) {
            pickExtensionFiles(activity);
            return;
        }
        toast(activity, "追加中…");
        new Thread(() -> {
            try {
                if ("firefox".equals(store)) {
                    String slug = amoSlug(pageUrl);
                    if (slug == null) throw new Exception("アドオンが特定できません");
                    String api = "https://addons.mozilla.org/api/v5/addons/addon/"
                            + URLEncoder.encode(slug, "UTF-8") + "/";
                    JSONObject json = new JSONObject(new String(
                            download(activity, api, "application/json"),
                            StandardCharsets.UTF_8));
                    String xpi = json.getJSONObject("current_version")
                            .getJSONObject("file").getString("url");
                    byte[] data = download(activity, xpi, null);
                    installPackageBytes(activity, runtime, data, slug);
                } else if ("chrome".equals(store)) {
                    String id = chromeId(pageUrl);
                    if (id == null) throw new Exception("拡張機能IDが特定できません");
                    String crxUrl = "https://clients2.google.com/service/update2/crx"
                            + "?response=redirect&acceptformat=crx2,crx3"
                            + "&prodversion=131.0.0.0"
                            + "&x=id%3D" + id + "%26installsource%3Dondemand%26uc";
                    byte[] crx = download(activity, crxUrl, null);
                    File xpi = convertPackage(activity, crx, id);
                    activity.runOnUiThread(() ->
                            installFile(activity, runtime, xpi, id));
                } else if ("opera".equals(store)) {
                    String slug = operaSlug(pageUrl);
                    if (slug == null) throw new Exception("拡張機能が特定できません");
                    byte[] crx = download(activity,
                            "https://addons.opera.com/extensions/download/"
                                    + URLEncoder.encode(slug, "UTF-8") + "/", null);
                    File xpi = convertPackage(activity, crx, slug);
                    activity.runOnUiThread(() ->
                            installFile(activity, runtime, xpi, slug));
                } else {
                    throw new Exception("対応していないストアです");
                }
            } catch (Exception e) {
                String message = e.getMessage() == null
                        ? "不明なエラー" : e.getMessage();
                if ("chrome".equals(store) || "opera".equals(store)) {
                    installFirefoxFallback(activity, runtime, pageTitle,
                            message);
                } else {
                    showError(activity, "追加できませんでした", message);
                }
            }
        }, "baccus-ext").start();
    }

    private static void pickExtensionFiles(final Activity activity) {
        Activity act = foreground(activity);
        act.runOnUiThread(() -> {
            Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
            intent.addCategory(Intent.CATEGORY_OPENABLE);
            intent.setType("*/*");
            intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
            act.startActivityForResult(intent, 41);
        });
    }

    private static void installFirefoxFallback(final Activity activity,
                                               final GeckoRuntime runtime,
                                               String pageTitle,
                                               String reason) {
        String name = pageTitle == null ? "" : pageTitle
                .replaceAll("(?i)\\s*[-|].*$", "")
                .replaceAll("(?i)on the app store.*$", "").trim();
        if (name.isEmpty()) {
            showError(activity, "追加できませんでした", reason
                    + "\nファイルから追加してください");
            return;
        }
        try {
            String api = "https://addons.mozilla.org/api/v5/addons/search/"
                    + "?type=extension&q=" + URLEncoder.encode(name, "UTF-8");
            JSONObject json = new JSONObject(new String(
                    download(activity, api, "application/json"), StandardCharsets.UTF_8));
            JSONArray results = json.optJSONArray("results");
            if (results != null && results.length() > 0) {
                JSONObject first = results.getJSONObject(0);
                String xpi = first.getJSONObject("current_version")
                        .getJSONObject("file").getString("url");
                final byte[] data = download(activity, xpi, null);
                Activity act = foreground(activity);
                act.runOnUiThread(() -> Ui.dialog(act, "Baccusに追加",
                        reason + "\n同名のFirefox版「" + name
                                + "」を追加しますか？",
                        "追加", "キャンセル",
                        () -> new Thread(() -> {
                            try {
                                installPackageBytes(activity, runtime,
                                        data, name);
                            } catch (Exception e) {
                                showError(activity, "追加できませんでした",
                                        e.getMessage() == null
                                                ? "不明なエラー"
                                                : e.getMessage());
                            }
                        }, "baccus-ext-safari").start(), null));
                return;
            }
        } catch (Exception e) {
            showError(activity, "追加できませんでした", reason + "\n"
                    + (e.getMessage() == null ? "不明なエラー" : e.getMessage()));
            return;
        }
        showError(activity, "追加できませんでした", reason
                + "\n同名のFirefox版が見つかりませんでした。"
                + "ファイルから追加してください");
    }

    public static void installFromFile(final Activity activity,
                                       final GeckoRuntime runtime,
                                       final Uri uri, final String name) {
        takePermission(activity, uri);
        new Thread(() -> {
            try {
                byte[] data = readUri(activity, uri);
                installPackageBytes(activity, runtime, data,
                        name == null ? displayName(activity, uri) : name);
            } catch (Exception e) {
                showError(activity, "追加できませんでした",
                        (name == null ? "" : name + "\n")
                                + (e.getMessage() == null
                                ? "不明なエラー" : e.getMessage()));
            }
        }, "baccus-ext-file").start();
    }

    public static void installFromFiles(final Activity activity,
                                        final GeckoRuntime runtime,
                                        final List<Uri> uris) {
        for (Uri uri : uris) takePermission(activity, uri);
        new Thread(() -> {
            try {
                Map<String, byte[]> entries = new LinkedHashMap<>();
                for (Uri uri : uris) {
                    String name = displayName(activity, uri);
                    entries.put(name, readUri(activity, uri));
                }
                if (!entries.containsKey("manifest.json")) {
                    throw new Exception("manifest.jsonを含むファイル群を選んでください");
                }
                byte[] zip = zipEntries(entries, "");
                installPackageBytes(activity, runtime, zip, "ファイル群");
            } catch (Exception e) {
                showError(activity, "追加できませんでした",
                        e.getMessage() == null ? "不明なエラー" : e.getMessage());
            }
        }, "baccus-ext-files").start();
    }

    private static void takePermission(Activity activity, Uri uri) {
        try {
            activity.getContentResolver().takePersistableUriPermission(uri,
                    android.content.Intent.FLAG_GRANT_READ_URI_PERMISSION);
        } catch (Exception ignored) {
        }
    }

    private static void installPackageBytes(Activity activity,
                                            GeckoRuntime runtime,
                                            byte[] data, String name)
            throws Exception {
        String seed = seedFromName(name);
        if (isCrx(data)) {
            File xpi = convertPackage(activity, data, seed);
            activity.runOnUiThread(() -> installFile(activity, runtime, xpi, name));
            return;
        }
        if (!isZip(data)) {
            throw new Exception("対応していないパッケージ形式です。"
                    + ".xpi / .crx / .zip / .baccus-ext を選んでください");
        }
        Map<String, byte[]> entries = readZip(data, 0);
        String manifestPath = findManifest(entries);
        if (manifestPath == null) {
            throw new Exception("manifest.jsonがありません。"
                    + "拡張機能パッケージではない可能性があります");
        }
        JSONObject manifest = new JSONObject(new String(
                entries.get(manifestPath), StandardCharsets.UTF_8));
        String kind = manifest.optString("kind", "");
        if (!kind.isEmpty() && !"webextension".equals(kind)) {
            installNative(activity, data, entries, manifestPath, manifest, name);
            return;
        }
        boolean signed = entries.containsKey("META-INF/mozilla.rsa")
                || entries.containsKey("META-INF/mozilla.sf");
        if (signed && "manifest.json".equals(manifestPath)) {
            rememberManifestPages(activity, manifest, seed);
            File file = writePackage(activity, data, seed + ".xpi");
            activity.runOnUiThread(() -> installFile(activity, runtime, file, name));
            return;
        }
        File xpi = convertEntries(activity, entries, manifestPath, seed);
        activity.runOnUiThread(() -> installFile(activity, runtime, xpi, name));
    }

    private static String seedFromName(String name) {
        String seed = (name == null ? "extension" : name.toLowerCase(Locale.US))
                .replaceAll("\\.(xpi|crx|zip|baccus-ext)$", "")
                .replaceAll("[^a-z0-9]+", "-")
                .replaceAll("^-+|-+$", "");
        return seed.isEmpty() ? "extension" : seed;
    }

    private static boolean isZip(byte[] data) {
        return data.length > 4 && data[0] == 'P' && data[1] == 'K';
    }

    private static boolean isCrx(byte[] data) {
        return data.length > 16 && data[0] == 'C' && data[1] == 'r'
                && data[2] == '2' && data[3] == '4';
    }

    private static byte[] readUri(Activity activity, Uri uri) throws Exception {
        InputStream in;
        if ("file".equals(uri.getScheme())) {
            in = new FileInputStream(new File(uri.getPath()));
        } else if ("http".equals(uri.getScheme())
                || "https".equals(uri.getScheme())) {
            return download(activity, uri.toString(), null);
        } else {
            in = activity.getContentResolver().openInputStream(uri);
        }
        if (in == null) throw new Exception("ファイルを開けません");
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[65536];
        int read;
        while ((read = in.read(buf)) > 0) {
            out.write(buf, 0, read);
            if (out.size() > 200 * 1024 * 1024) {
                in.close();
                throw new Exception("ファイルが大きすぎます");
            }
        }
        in.close();
        if (out.size() == 0) throw new Exception("ファイルが空です");
        return out.toByteArray();
    }

    private static File packageDir(Activity activity) {
        File dir = new File(activity.getFilesDir(), "extensions");
        dir.mkdirs();
        return dir;
    }

    private static File writePackage(Activity activity, byte[] data, String name)
            throws Exception {
        File file = new File(packageDir(activity),
                System.currentTimeMillis() + "-" + name);
        FileOutputStream out = new FileOutputStream(file);
        out.write(data);
        out.close();
        file.setReadable(true, true);
        return file;
    }

    private static byte[] download(Activity activity, String url, String accept)
            throws Exception {
        HttpURLConnection conn;
        if (MainActivity.torEnabled(activity)) {
            if (!MainActivity.torReady()) {
                throw new Exception("Tor接続中です。"
                        + "接続済みになってからもう一度試してください");
            }
            java.net.Proxy proxy = new java.net.Proxy(java.net.Proxy.Type.SOCKS,
                    new java.net.InetSocketAddress("127.0.0.1", 9050));
            conn = (HttpURLConnection) new URL(url).openConnection(proxy);
        } else {
            conn = (HttpURLConnection) new URL(url).openConnection();
        }
        conn.setInstanceFollowRedirects(true);
        conn.setConnectTimeout(20000);
        conn.setReadTimeout(60000);
        conn.setRequestProperty("User-Agent", DESKTOP_CHROME_UA);
        if (accept != null) conn.setRequestProperty("Accept", accept);
        int code = conn.getResponseCode();
        if (code < 200 || code >= 400) throw new Exception("HTTP " + code);
        InputStream in = conn.getInputStream();
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        byte[] buf = new byte[65536];
        int read;
        while ((read = in.read(buf)) > 0) {
            out.write(buf, 0, read);
            if (out.size() > 200 * 1024 * 1024) {
                in.close();
                throw new Exception("ファイルが大きすぎます");
            }
        }
        in.close();
        return out.toByteArray();
    }

    private static String amoSlug(String url) {
        java.util.regex.Matcher m = java.util.regex.Pattern
                .compile("/addon/([^/?#]+)").matcher(url);
        return m.find() ? Uri.decode(m.group(1)) : null;
    }

    private static String chromeId(String url) {
        java.util.regex.Matcher m = java.util.regex.Pattern
                .compile("([a-p]{32})(?:[/?#]|$)").matcher(url);
        String found = null;
        while (m.find()) found = m.group(1);
        return found;
    }

    private static String operaSlug(String url) {
        java.util.regex.Matcher m = java.util.regex.Pattern
                .compile("/extensions/details/([^/?#]+)").matcher(url);
        return m.find() ? Uri.decode(m.group(1)) : null;
    }

    private static int zipOffset(byte[] data) throws Exception {
        int offset = 0;
        for (int layer = 0; layer < 4; layer++) {
            if (offset + 4 > data.length) break;
            if (data[offset] == 'P' && data[offset + 1] == 'K') {
                return offset;
            }
            if (!(data[offset] == 'C' && data[offset + 1] == 'r'
                    && data[offset + 2] == '2' && data[offset + 3] == '4')) {
                break;
            }
            int version = le32(data, offset + 4);
            if (version == 3) {
                offset += 12 + le32(data, offset + 8);
            } else if (version == 2) {
                offset += 16 + le32(data, offset + 8)
                        + le32(data, offset + 12);
            } else {
                break;
            }
            if (offset < 0 || offset + 4 > data.length) break;
        }
        throw new Exception("対応していないパッケージ形式です");
    }

    private static int le32(byte[] data, int offset) {
        return (data[offset] & 0xff) | ((data[offset + 1] & 0xff) << 8)
                | ((data[offset + 2] & 0xff) << 16)
                | ((data[offset + 3] & 0xff) << 24);
    }

    private static Map<String, byte[]> readZip(byte[] data, int offset)
            throws Exception {
        Map<String, byte[]> entries = new LinkedHashMap<>();
        ZipInputStream zip = new ZipInputStream(
                new java.io.ByteArrayInputStream(
                        data, offset, data.length - offset));
        ZipEntry entry;
        long total = 0;
        while ((entry = zip.getNextEntry()) != null) {
            String name = entry.getName().replace('\\', '/');
            if (entry.isDirectory() || name.startsWith("../")
                    || name.contains("/../") || name.startsWith("/")) continue;
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[65536];
            int read;
            while ((read = zip.read(buf)) > 0) {
                out.write(buf, 0, read);
                total += read;
                if (total > 300L * 1024 * 1024) {
                    zip.close();
                    throw new Exception("展開後のサイズが大きすぎます");
                }
            }
            entries.put(name, out.toByteArray());
            if (entries.size() > 20000) {
                zip.close();
                throw new Exception("ファイル数が多すぎます");
            }
        }
        zip.close();
        if (entries.isEmpty()) throw new Exception("パッケージを展開できません");
        return entries;
    }

    private static String findManifest(Map<String, byte[]> entries) {
        String manifestPath = null;
        int best = Integer.MAX_VALUE;
        for (String name : entries.keySet()) {
            if (!name.equals("manifest.json")
                    && !name.endsWith("/manifest.json")) continue;
            String lower = name.toLowerCase(Locale.US);
            int score = name.length();
            if (lower.startsWith("__macosx/")) score += 100000;
            if (lower.contains("/test") || lower.contains("example")
                    || lower.contains("/sample")) score += 10000;
            if (score < best) {
                best = score;
                manifestPath = name;
            }
        }
        return manifestPath;
    }

    private static byte[] zipEntries(Map<String, byte[]> entries, String prefix)
            throws Exception {
        ByteArrayOutputStream buf = new ByteArrayOutputStream();
        ZipOutputStream out = new ZipOutputStream(buf);
        for (Map.Entry<String, byte[]> e : entries.entrySet()) {
            String name = e.getKey();
            if (!prefix.isEmpty()) {
                if (!name.startsWith(prefix)) continue;
                name = name.substring(prefix.length());
            }
            if (name.isEmpty() || name.startsWith("META-INF/")
                    || name.startsWith("_metadata/")
                    || name.startsWith("__MACOSX/")
                    || name.endsWith(".DS_Store")) continue;
            out.putNextEntry(new ZipEntry(name));
            out.write(e.getValue());
            out.closeEntry();
        }
        out.close();
        return buf.toByteArray();
    }

    private static File convertPackage(Activity activity, byte[] data, String seed)
            throws Exception {
        Map<String, byte[]> entries = readZip(data, zipOffset(data));
        String manifestPath = findManifest(entries);
        if (manifestPath == null) throw new Exception("manifest.jsonがありません");
        return convertEntries(activity, entries, manifestPath, seed);
    }

    private static File convertEntries(Activity activity,
                                       Map<String, byte[]> entries,
                                       String manifestPath, String seed)
            throws Exception {
        String prefix = manifestPath.substring(
                0, manifestPath.length() - "manifest.json".length());
        String manifestText = new String(
                entries.get(manifestPath), StandardCharsets.UTF_8);
        if (manifestText.startsWith("\uFEFF")) {
            manifestText = manifestText.substring(1);
        }
        JSONObject manifest = new JSONObject(manifestText);
        if (manifest.has("app")) {
            throw new Exception("Chromeアプリ形式は追加できません");
        }
        transformManifest(manifest, seed, entries, prefix);
        JSONObject dnr = manifest.optJSONObject("declarative_net_request");
        if (dnr != null) {
            JSONArray rules = dnr.optJSONArray("rule_resources");
            if (rules != null) {
                for (int i = 0; i < rules.length(); i++) {
                    JSONObject rule = rules.optJSONObject(i);
                    if (rule == null) continue;
                    String path = cleanPath(rule.optString("path", ""));
                    String key = entries.containsKey(prefix + path)
                            ? prefix + path : path;
                    if (!entries.containsKey(key)) continue;
                    try {
                        JSONArray parsed = new JSONArray(new String(
                                entries.get(key), StandardCharsets.UTF_8));
                        entries.put(key, sanitizeDnrRules(parsed).toString()
                                .getBytes(StandardCharsets.UTF_8));
                    } catch (Exception ignored) {
                    }
                }
            }
        }
        rememberManifestPages(activity, manifest, seed);
        entries.put(manifestPath,
                manifest.toString().getBytes(StandardCharsets.UTF_8));
        byte[] zip = zipEntries(entries, prefix);
        return writePackage(activity, zip, seed + ".xpi");
    }

    private static void rememberManifestPages(Activity activity,
                                              JSONObject manifest,
                                              String seed) {
        try {
            String id = "";
            JSONObject specific = manifest
                    .optJSONObject("browser_specific_settings");
            if (specific != null) {
                JSONObject gecko = specific.optJSONObject("gecko");
                if (gecko != null) id = gecko.optString("id", "");
            }
            if (id.isEmpty()) {
                id = extensionId(seed, manifest.optString("name", seed));
            }
            String options = "";
            JSONObject optionsUi = manifest.optJSONObject("options_ui");
            if (optionsUi != null) options = optionsUi.optString("page", "");
            if (options.isEmpty()) {
                options = manifest.optString("options_page", "");
            }
            String popup = "";
            for (String key : new String[]{"browser_action", "action",
                    "page_action"}) {
                JSONObject action = manifest.optJSONObject(key);
                if (action != null
                        && !action.optString("default_popup", "").isEmpty()) {
                    popup = action.optString("default_popup");
                    break;
                }
            }
            rememberPages(activity, id, options, popup);
        } catch (Exception ignored) {
        }
    }

    private static boolean exists(Map<String, byte[]> entries, String prefix,
                                  String path) {
        if (path == null || path.isEmpty()) return false;
        String clean = path.startsWith("/") ? path.substring(1) : path;
        return entries.containsKey(prefix + clean) || entries.containsKey(clean);
    }

    private static JSONArray filterExisting(JSONArray arr,
                                            Map<String, byte[]> entries,
                                            String prefix) {
        JSONArray out = new JSONArray();
        if (arr == null) return out;
        for (int i = 0; i < arr.length(); i++) {
            String path = arr.optString(i);
            if (path.contains("*") || exists(entries, prefix, path)) out.put(path);
        }
        return out;
    }

    private static String cleanPath(String path) {
        if (path == null) return null;
        String value = path.replace('\\', '/');
        while (value.startsWith("./")) value = value.substring(2);
        while (value.startsWith("/")) value = value.substring(1);
        return value;
    }

    private static JSONArray dedupe(JSONArray arr) {
        JSONArray out = new JSONArray();
        Set<String> seen = new HashSet<>();
        if (arr == null) return out;
        for (int i = 0; i < arr.length(); i++) {
            Object value = arr.opt(i);
            String key = String.valueOf(value);
            if (seen.add(key)) out.put(value);
        }
        return out;
    }

    private static String fixMatchPattern(String pattern) {
        if (pattern == null) return null;
        String value = pattern.trim();
        if ("<all_urls>".equals(value)) return value;
        java.util.regex.Matcher matcher = java.util.regex.Pattern.compile(
                "^(\\*|https?|wss?|ftp|file)://([^/]*)(/.*)?$",
                java.util.regex.Pattern.CASE_INSENSITIVE).matcher(value);
        if (!matcher.matches()) return null;
        String scheme = matcher.group(1).toLowerCase(Locale.US);
        String host = matcher.group(2);
        String path = matcher.group(3) == null ? "/*" : matcher.group(3);
        if ("file".equals(scheme)) return "file://" + host + path;
        host = host.replaceAll(":\\*$", "").replaceAll(":\\d+$", "");
        if (host.isEmpty()) return null;
        if (!"*".equals(host) && !host.startsWith("*.")
                && host.contains("*")) {
            host = host.replace("*", "");
            if (host.isEmpty() || host.startsWith(".")) host = "*" + host;
        }
        return scheme + "://" + host + path;
    }

    private static JSONArray fixPatterns(JSONArray arr) {
        JSONArray out = new JSONArray();
        if (arr != null) {
            for (int i = 0; i < arr.length(); i++) {
                String fixed = fixMatchPattern(arr.optString(i));
                if (fixed != null) out.put(fixed);
            }
        }
        return dedupe(out);
    }

    private static JSONObject cleanAction(JSONObject action,
                                          Map<String, byte[]> entries,
                                          String prefix) throws Exception {
        if (action == null) return null;
        JSONObject out = new JSONObject(action.toString());
        out.remove("chrome_style");
        Object icon = out.opt("default_icon");
        if (icon instanceof String) {
            String path = cleanPath((String) icon);
            if (exists(entries, prefix, path)) out.put("default_icon", path);
            else out.remove("default_icon");
        } else if (icon instanceof JSONObject) {
            JSONObject icons = new JSONObject();
            java.util.Iterator<String> keys = ((JSONObject) icon).keys();
            while (keys.hasNext()) {
                String size = keys.next();
                String path = cleanPath(((JSONObject) icon).optString(size));
                if (exists(entries, prefix, path)) icons.put(size, path);
            }
            if (icons.length() > 0) out.put("default_icon", icons);
            else out.remove("default_icon");
        }
        if (out.has("default_popup")) {
            String popup = cleanPath(out.optString("default_popup"));
            if (exists(entries, prefix, popup)) {
                out.put("default_popup", popup);
            } else {
                out.remove("default_popup");
            }
        }
        if (out.optJSONArray("show_matches") != null) {
            out.put("show_matches",
                    fixPatterns(out.optJSONArray("show_matches")));
        }
        if (out.optJSONArray("hide_matches") != null) {
            out.put("hide_matches",
                    fixPatterns(out.optJSONArray("hide_matches")));
        }
        return out;
    }

    private static void transformManifest(JSONObject m, String seed,
                                          Map<String, byte[]> entries,
                                          String prefix) throws Exception {
        JSONObject sidePanel = m.optJSONObject("side_panel");
        if (sidePanel != null && !sidePanel.optString("default_path").isEmpty()
                && m.optJSONObject("sidebar_action") == null) {
            JSONObject sidebar = new JSONObject();
            sidebar.put("default_panel",
                    cleanPath(sidePanel.optString("default_path")));
            sidebar.put("default_title", m.optString("name", ""));
            m.put("sidebar_action", sidebar);
        }
        String[] remove = {
            "update_url", "key", "minimum_chrome_version",
            "minimum_opera_version", "minimum_edge_version",
            "offline_enabled", "sandbox", "oauth2", "tts_engine",
            "nacl_modules", "file_browser_handlers", "file_handlers",
            "side_panel", "chrome_settings_overrides", "system_indicator",
            "input_components", "differential_fingerprint", "bluetooth",
            "usb_printers", "platforms", "requirements", "kiosk",
            "kiosk_only", "container", "kind", "entry", "developer",
            "import", "export", "content_capabilities",
            "converted_from_user_script", "current_locale",
            "display_in_launcher", "display_in_new_tab_page", "event_rules",
            "gcm_sender_id", "natively_connectable", "replacement_web_app",
            "signature", "sockets", "spellcheck", "url_handlers",
            "webview", "file_system_provider_capabilities"
        };
        for (String key : remove) m.remove(key);
        int mv = m.optInt("manifest_version", 2) == 3 ? 3 : 2;
        m.put("manifest_version", mv);
        JSONObject author = m.optJSONObject("author");
        if (author != null) {
            String name = author.optString("name",
                    author.optString("email", ""));
            if (name.isEmpty()) m.remove("author");
            else m.put("author", name);
        }
        if (m.has("incognito")
                && !"spanning".equals(m.optString("incognito"))) {
            m.remove("incognito");
        }
        if (m.optJSONObject("applications") != null
                && m.optJSONObject("browser_specific_settings") == null) {
            m.put("browser_specific_settings",
                    m.optJSONObject("applications"));
        }
        m.remove("applications");
        JSONObject background = m.optJSONObject("background");
        if (background != null) {
            background.remove("preferred_environment");
            if (background.has("service_worker")) {
                String worker = cleanPath(
                        background.optString("service_worker"));
                background.remove("service_worker");
                if (exists(entries, prefix, worker)) {
                    JSONArray scripts = new JSONArray();
                    scripts.put(worker);
                    background.put("scripts", scripts);
                }
            }
            if (background.has("scripts")) {
                JSONArray scripts = filterExisting(
                        background.optJSONArray("scripts"), entries, prefix);
                if (scripts.length() == 0) background.remove("scripts");
                else background.put("scripts", scripts);
            }
            if (background.has("page")) {
                String page = cleanPath(background.optString("page"));
                if (exists(entries, prefix, page)) {
                    background.put("page", page);
                } else {
                    background.remove("page");
                }
            }
            if (background.has("page") && background.has("scripts")) {
                background.remove("scripts");
            }
            if (background.has("type")
                    && !"module".equals(background.optString("type"))) {
                background.remove("type");
            }
            if ("module".equals(background.optString("type"))
                    && !background.has("scripts")) {
                background.remove("type");
            }
            if (mv == 3) background.remove("persistent");
            if (!background.has("page") && !background.has("scripts")) {
                m.remove("background");
            }
        }
        if (mv == 3) {
            JSONObject action = cleanAction(
                    m.optJSONObject("action") != null
                            ? m.optJSONObject("action")
                            : m.optJSONObject("browser_action") != null
                                    ? m.optJSONObject("browser_action")
                                    : m.optJSONObject("page_action"),
                    entries, prefix);
            m.remove("browser_action");
            m.remove("page_action");
            if (action != null) m.put("action", action);
            else m.remove("action");
        } else {
            JSONObject browserAction = cleanAction(
                    m.optJSONObject("browser_action") != null
                            ? m.optJSONObject("browser_action")
                            : m.optJSONObject("action"), entries, prefix);
            m.remove("action");
            if (browserAction != null) {
                m.put("browser_action", browserAction);
            } else {
                m.remove("browser_action");
            }
            JSONObject pageAction = cleanAction(
                    m.optJSONObject("page_action"), entries, prefix);
            if (pageAction != null) m.put("page_action", pageAction);
            else m.remove("page_action");
        }
        JSONObject commands = m.optJSONObject("commands");
        if (commands != null) {
            String from = mv == 3 ? "_execute_browser_action"
                    : "_execute_action";
            String to = mv == 3 ? "_execute_action"
                    : "_execute_browser_action";
            if (commands.has(from) && !commands.has(to)) {
                commands.put(to, commands.opt(from));
            }
            commands.remove(from);
        }
        if (m.has("options_page")
                && m.optJSONObject("options_ui") == null) {
            JSONObject options = new JSONObject();
            options.put("page", cleanPath(m.optString("options_page")));
            options.put("open_in_tab", true);
            m.put("options_ui", options);
        }
        m.remove("options_page");
        JSONObject optionsUi = m.optJSONObject("options_ui");
        if (optionsUi != null) {
            optionsUi.remove("chrome_style");
            String page = cleanPath(optionsUi.optString("page", ""));
            if (!page.isEmpty() && exists(entries, prefix, page)) {
                optionsUi.put("page", page);
            } else {
                m.remove("options_ui");
            }
        }
        if (m.has("devtools_page")) {
            String page = cleanPath(m.optString("devtools_page"));
            if (exists(entries, prefix, page)) m.put("devtools_page", page);
            else m.remove("devtools_page");
        }
        JSONObject sidebar = m.optJSONObject("sidebar_action");
        if (sidebar != null) {
            sidebar.remove("chrome_style");
            String panel = cleanPath(sidebar.optString("default_panel", ""));
            if (!panel.isEmpty() && exists(entries, prefix, panel)) {
                sidebar.put("default_panel", panel);
            } else if (!panel.isEmpty()) {
                m.remove("sidebar_action");
                sidebar = null;
            }
            if (sidebar != null
                    && sidebar.opt("default_icon") instanceof String) {
                String icon = cleanPath(sidebar.optString("default_icon"));
                if (exists(entries, prefix, icon)) {
                    sidebar.put("default_icon", icon);
                } else {
                    sidebar.remove("default_icon");
                }
            }
        }
        JSONObject overrides = m.optJSONObject("chrome_url_overrides");
        if (overrides != null) {
            String newtab = cleanPath(overrides.optString("newtab", ""));
            if (!newtab.isEmpty() && exists(entries, prefix, newtab)) {
                JSONObject kept = new JSONObject();
                kept.put("newtab", newtab);
                m.put("chrome_url_overrides", kept);
            } else {
                m.remove("chrome_url_overrides");
            }
        }
        JSONObject connectable = m.optJSONObject("externally_connectable");
        if (connectable != null) {
            JSONObject kept = new JSONObject();
            if (connectable.optJSONArray("ids") != null) {
                kept.put("ids", connectable.optJSONArray("ids"));
            }
            JSONArray matches = fixPatterns(
                    connectable.optJSONArray("matches"));
            if (matches.length() > 0) kept.put("matches", matches);
            if (kept.length() > 0) m.put("externally_connectable", kept);
            else m.remove("externally_connectable");
        }
        JSONObject storage = m.optJSONObject("storage");
        if (storage != null && storage.has("managed_schema")
                && !exists(entries, prefix,
                        storage.optString("managed_schema"))) {
            m.remove("storage");
        }
        Object csp = m.opt("content_security_policy");
        if (csp instanceof String) {
            String value = (String) csp;
            if (mv == 3) {
                value = value.replace("'unsafe-eval'", "")
                        .replaceAll("\\s+", " ").trim();
                JSONObject kept = new JSONObject();
                kept.put("extension_pages", value);
                m.put("content_security_policy", kept);
            }
        } else if (csp instanceof JSONObject) {
            String pages = ((JSONObject) csp).optString("extension_pages", "");
            if (pages.isEmpty()) {
                m.remove("content_security_policy");
            } else if (mv == 3) {
                JSONObject kept = new JSONObject();
                kept.put("extension_pages", pages.replace("'unsafe-eval'", "")
                        .replaceAll("\\s+", " ").trim());
                m.put("content_security_policy", kept);
            } else {
                m.put("content_security_policy", pages);
            }
        } else if (csp != null) {
            m.remove("content_security_policy");
        }
        JSONArray war = m.optJSONArray("web_accessible_resources");
        if (war != null) {
            if (mv == 3) {
                JSONArray out = new JSONArray();
                for (int i = 0; i < war.length(); i++) {
                    Object item = war.opt(i);
                    if (item instanceof String) {
                        String resource = cleanPath((String) item);
                        if (!exists(entries, prefix, resource)) continue;
                        JSONObject entry = new JSONObject();
                        JSONArray resources = new JSONArray();
                        resources.put(resource);
                        entry.put("resources", resources);
                        JSONArray matches = new JSONArray();
                        matches.put("*://*/*");
                        entry.put("matches", matches);
                        out.put(entry);
                    } else if (item instanceof JSONObject) {
                        JSONObject source = (JSONObject) item;
                        JSONArray resources = filterExisting(
                                source.optJSONArray("resources"),
                                entries, prefix);
                        if (resources.length() == 0) continue;
                        JSONObject entry = new JSONObject();
                        entry.put("resources", resources);
                        JSONArray matches = fixPatterns(
                                source.optJSONArray("matches"));
                        if (matches.length() > 0) {
                            entry.put("matches", matches);
                        }
                        if (source.optJSONArray("extension_ids") != null
                                && source.optJSONArray("extension_ids")
                                        .length() > 0) {
                            entry.put("extension_ids",
                                    source.optJSONArray("extension_ids"));
                        }
                        if (!entry.has("matches")
                                && !entry.has("extension_ids")) {
                            JSONArray fallback = new JSONArray();
                            fallback.put("*://*/*");
                            entry.put("matches", fallback);
                        }
                        out.put(entry);
                    }
                }
                if (out.length() > 0) m.put("web_accessible_resources", out);
                else m.remove("web_accessible_resources");
            } else {
                JSONArray flat = new JSONArray();
                for (int i = 0; i < war.length(); i++) {
                    Object item = war.opt(i);
                    if (item instanceof String) {
                        flat.put(item);
                    } else if (item instanceof JSONObject) {
                        JSONArray resources = ((JSONObject) item)
                                .optJSONArray("resources");
                        if (resources != null) {
                            for (int j = 0; j < resources.length(); j++) {
                                flat.put(resources.opt(j));
                            }
                        }
                    }
                }
                flat = filterExisting(flat, entries, prefix);
                if (flat.length() > 0) {
                    m.put("web_accessible_resources", flat);
                } else {
                    m.remove("web_accessible_resources");
                }
            }
        }
        JSONArray contentScripts = m.optJSONArray("content_scripts");
        if (contentScripts != null) {
            JSONArray kept = new JSONArray();
            for (int i = 0; i < contentScripts.length(); i++) {
                JSONObject source = contentScripts.optJSONObject(i);
                if (source == null) continue;
                JSONObject cs = new JSONObject(source.toString());
                cs.remove("match_origin_as_fallback");
                cs.put("matches", fixPatterns(cs.optJSONArray("matches")));
                if (cs.optJSONArray("exclude_matches") != null) {
                    JSONArray excluded = fixPatterns(
                            cs.optJSONArray("exclude_matches"));
                    if (excluded.length() > 0) {
                        cs.put("exclude_matches", excluded);
                    } else {
                        cs.remove("exclude_matches");
                    }
                }
                if (cs.has("js")) {
                    cs.put("js", filterExisting(
                            cs.optJSONArray("js"), entries, prefix));
                }
                if (cs.has("css")) {
                    cs.put("css", filterExisting(
                            cs.optJSONArray("css"), entries, prefix));
                }
                String world = cs.optString("world", "");
                if (!world.isEmpty() && !"MAIN".equals(world)
                        && !"ISOLATED".equals(world)) {
                    cs.remove("world");
                }
                String runAt = cs.optString("run_at", "");
                if (!runAt.isEmpty() && !"document_start".equals(runAt)
                        && !"document_end".equals(runAt)
                        && !"document_idle".equals(runAt)) {
                    cs.remove("run_at");
                }
                boolean hasJs = cs.optJSONArray("js") != null
                        && cs.optJSONArray("js").length() > 0;
                boolean hasCss = cs.optJSONArray("css") != null
                        && cs.optJSONArray("css").length() > 0;
                if (!hasJs) cs.remove("js");
                if (!hasCss) cs.remove("css");
                if ((hasJs || hasCss)
                        && cs.optJSONArray("matches").length() > 0) {
                    kept.put(cs);
                }
            }
            if (kept.length() == 0) m.remove("content_scripts");
            else m.put("content_scripts", kept);
        }
        JSONObject icons = m.optJSONObject("icons");
        if (icons != null) {
            JSONObject kept = new JSONObject();
            java.util.Iterator<String> keys = icons.keys();
            while (keys.hasNext()) {
                String size = keys.next();
                String path = cleanPath(icons.optString(size));
                if (exists(entries, prefix, path)) kept.put(size, path);
            }
            if (kept.length() == 0) m.remove("icons");
            else m.put("icons", kept);
        }
        JSONArray[] perms = splitPermissions(
                m.optJSONArray("permissions"), mv);
        JSONArray hostPermissions = dedupe(merge(
                fixPatterns(m.optJSONArray("host_permissions")),
                mv == 3 ? perms[1] : new JSONArray()));
        JSONArray plain = mv == 3 ? perms[0]
                : dedupe(merge(merge(perms[0], perms[1]),
                        fixPatterns(m.optJSONArray("host_permissions"))));
        if (plain.length() > 0) m.put("permissions", plain);
        else m.remove("permissions");
        if (mv == 3 && hostPermissions.length() > 0) {
            m.put("host_permissions", hostPermissions);
        } else {
            m.remove("host_permissions");
        }
        JSONArray[] optional = splitPermissions(
                m.optJSONArray("optional_permissions"), mv);
        JSONArray optionalHosts = dedupe(merge(
                fixPatterns(m.optJSONArray("optional_host_permissions")),
                optional[1]));
        if (mv == 3) {
            if (optional[0].length() > 0) {
                m.put("optional_permissions", optional[0]);
            } else {
                m.remove("optional_permissions");
            }
            if (optionalHosts.length() > 0) {
                m.put("optional_host_permissions", optionalHosts);
            } else {
                m.remove("optional_host_permissions");
            }
        } else {
            JSONArray merged = dedupe(merge(optional[0], optionalHosts));
            if (merged.length() > 0) m.put("optional_permissions", merged);
            else m.remove("optional_permissions");
            m.remove("optional_host_permissions");
        }
        if (mv == 2) {
            m.remove("declarative_net_request");
        } else {
            JSONObject dnr = m.optJSONObject("declarative_net_request");
            if (dnr != null) {
                JSONArray rules = dnr.optJSONArray("rule_resources");
                JSONArray kept = new JSONArray();
                Set<String> seenIds = new HashSet<>();
                if (rules != null) {
                    for (int i = 0; i < rules.length(); i++) {
                        JSONObject rule = rules.optJSONObject(i);
                        if (rule == null || rule.optString("id").isEmpty()
                                || !seenIds.add(rule.optString("id"))) {
                            continue;
                        }
                        String path = cleanPath(rule.optString("path", ""));
                        if (!exists(entries, prefix, path)) continue;
                        JSONObject keptRule = new JSONObject();
                        keptRule.put("id", rule.optString("id"));
                        keptRule.put("enabled",
                                rule.optBoolean("enabled", false));
                        keptRule.put("path", path);
                        kept.put(keptRule);
                    }
                }
                if (kept.length() > 50) {
                    JSONArray sorted = new JSONArray();
                    for (int i = 0; i < kept.length(); i++) {
                        if (kept.optJSONObject(i).optBoolean("enabled")) {
                            sorted.put(kept.opt(i));
                        }
                    }
                    for (int i = 0; i < kept.length(); i++) {
                        if (!kept.optJSONObject(i).optBoolean("enabled")) {
                            sorted.put(kept.opt(i));
                        }
                    }
                    kept = new JSONArray();
                    for (int i = 0; i < 50; i++) kept.put(sorted.opt(i));
                }
                int enabledCount = 0;
                for (int i = 0; i < kept.length(); i++) {
                    JSONObject rule = kept.optJSONObject(i);
                    if (rule.optBoolean("enabled")) {
                        enabledCount++;
                        if (enabledCount > 10) rule.put("enabled", false);
                    }
                }
                if (kept.length() > 0) {
                    JSONObject keptDnr = new JSONObject();
                    keptDnr.put("rule_resources", kept);
                    m.put("declarative_net_request", keptDnr);
                    JSONArray withDnr = m.optJSONArray("permissions");
                    if (withDnr == null) withDnr = new JSONArray();
                    withDnr.put("declarativeNetRequest");
                    m.put("permissions", dedupe(withDnr));
                } else {
                    m.remove("declarative_net_request");
                }
            }
        }
        String locale = m.optString("default_locale", "");
        if (!locale.isEmpty() && !exists(entries, prefix,
                "_locales/" + locale + "/messages.json")) {
            m.remove("default_locale");
            locale = "";
        }
        if (locale.isEmpty()) {
            m.put("name", resolveMessage(m.optString("name", ""), entries,
                    prefix, seed));
            if (m.has("description")) {
                m.put("description", resolveMessage(
                        m.optString("description", ""), entries, prefix, ""));
            }
            if (m.has("short_name")) {
                m.put("short_name", resolveMessage(
                        m.optString("short_name", ""), entries, prefix, ""));
            }
        }
        JSONObject specific = m.optJSONObject("browser_specific_settings");
        if (specific == null) specific = new JSONObject();
        JSONObject gecko = specific.optJSONObject("gecko");
        if (gecko == null) gecko = new JSONObject();
        String gid = gecko.optString("id", "");
        if (gid.isEmpty() || (!gid.contains("@") && !gid.startsWith("{"))) {
            gecko.put("id", extensionId(seed, m.optString("name", seed)));
        }
        gecko.remove("strict_min_version");
        gecko.remove("strict_max_version");
        specific.put("gecko", gecko);
        specific.remove("safari");
        JSONObject geckoAndroid = specific.optJSONObject("gecko_android");
        if (geckoAndroid != null) {
            geckoAndroid.remove("strict_min_version");
            geckoAndroid.remove("strict_max_version");
            if (geckoAndroid.length() == 0) {
                specific.remove("gecko_android");
            }
        }
        m.put("browser_specific_settings", specific);
        m.put("version", sanitizeVersion(m.optString("version", "")));
        if (!m.has("name") || m.optString("name").isEmpty()) {
            m.put("name", seed);
        }
    }

    private static JSONArray merge(JSONArray first, JSONArray second) {
        JSONArray out = new JSONArray();
        if (first != null) {
            for (int i = 0; i < first.length(); i++) out.put(first.opt(i));
        }
        if (second != null) {
            for (int i = 0; i < second.length(); i++) out.put(second.opt(i));
        }
        return out;
    }

    private static JSONArray[] splitPermissions(JSONArray permissions,
                                                int mv) {
        JSONArray plain = new JSONArray();
        JSONArray hosts = new JSONArray();
        if (permissions != null) {
            for (int i = 0; i < permissions.length(); i++) {
                String value = permissions.optString(i);
                if (isHostPattern(value)) {
                    String fixed = fixMatchPattern(value);
                    if (fixed != null) hosts.put(fixed);
                } else if (!KNOWN_PERMISSIONS.contains(value)) {
                    continue;
                } else if (mv == 2
                        && (value.startsWith("declarativeNetRequest")
                                || "scripting".equals(value))) {
                    continue;
                } else {
                    plain.put(value);
                }
            }
        }
        return new JSONArray[]{dedupe(plain), dedupe(hosts)};
    }

    private static JSONArray sanitizeDnrRules(JSONArray rules)
            throws Exception {
        Set<String> resourceTypes = new HashSet<>(Arrays.asList(
                "main_frame", "sub_frame", "stylesheet", "script", "image",
                "font", "object", "xmlhttprequest", "ping", "csp_report",
                "media", "websocket", "other"));
        Set<String> conditionKeys = new HashSet<>(Arrays.asList(
                "urlFilter", "regexFilter", "isUrlFilterCaseSensitive",
                "initiatorDomains", "excludedInitiatorDomains",
                "requestDomains", "excludedRequestDomains", "domainType",
                "resourceTypes", "excludedResourceTypes", "requestMethods",
                "excludedRequestMethods", "tabIds", "excludedTabIds",
                "responseHeaders", "excludedResponseHeaders"));
        Set<String> actionTypes = new HashSet<>(Arrays.asList(
                "block", "redirect", "allow", "allowAllRequests",
                "upgradeScheme", "modifyHeaders"));
        JSONArray out = new JSONArray();
        Set<Integer> ids = new HashSet<>();
        int maxId = 0;
        if (rules == null) return out;
        for (int i = 0; i < rules.length(); i++) {
            JSONObject source = rules.optJSONObject(i);
            if (source == null) continue;
            JSONObject rule = new JSONObject(source.toString());
            JSONObject action = rule.optJSONObject("action");
            JSONObject condition = rule.optJSONObject("condition");
            if (action == null || condition == null
                    || !actionTypes.contains(action.optString("type"))) {
                continue;
            }
            java.util.Iterator<String> keys = condition.keys();
            List<String> dropKeys = new ArrayList<>();
            while (keys.hasNext()) {
                String key = keys.next();
                if (!conditionKeys.contains(key)) dropKeys.add(key);
            }
            for (String key : dropKeys) condition.remove(key);
            if (condition.has("urlFilter") && condition.has("regexFilter")) {
                condition.remove("regexFilter");
            }
            if (condition.has("regexFilter")) {
                try {
                    java.util.regex.Pattern.compile(
                            condition.optString("regexFilter"));
                } catch (Exception e) {
                    continue;
                }
            }
            boolean drop = false;
            for (String key : new String[]{"resourceTypes",
                    "excludedResourceTypes"}) {
                JSONArray values = condition.optJSONArray(key);
                if (values == null) continue;
                JSONArray kept = new JSONArray();
                for (int j = 0; j < values.length(); j++) {
                    if (resourceTypes.contains(values.optString(j))) {
                        kept.put(values.opt(j));
                    }
                }
                if (values.length() > 0 && kept.length() == 0
                        && "resourceTypes".equals(key)) {
                    drop = true;
                }
                if (kept.length() == 0) condition.remove(key);
                else condition.put(key, kept);
            }
            if (drop) continue;
            String domainType = condition.optString("domainType", "");
            if (!domainType.isEmpty() && !"firstParty".equals(domainType)
                    && !"thirdParty".equals(domainType)) {
                condition.remove("domainType");
            }
            for (String key : new String[]{"requestMethods",
                    "excludedRequestMethods"}) {
                JSONArray values = condition.optJSONArray(key);
                if (values == null) continue;
                JSONArray kept = new JSONArray();
                for (int j = 0; j < values.length(); j++) {
                    String method = values.optString(j)
                            .toLowerCase(Locale.US);
                    if (method.matches(
                            "get|post|put|delete|head|options|patch|other")) {
                        kept.put(method);
                    }
                }
                if (kept.length() == 0) condition.remove(key);
                else condition.put(key, kept);
            }
            if ("redirect".equals(action.optString("type"))) {
                JSONObject redirect = action.optJSONObject("redirect");
                if (redirect != null) {
                    if (redirect.has("extensionPath")) {
                        redirect.put("extensionPath", "/"
                                + cleanPath(redirect.optString(
                                        "extensionPath")));
                    }
                    if (!redirect.has("url")
                            && !redirect.has("extensionPath")
                            && !redirect.has("regexSubstitution")
                            && !redirect.has("transform")) {
                        continue;
                    }
                }
            }
            if ("modifyHeaders".equals(action.optString("type"))) {
                for (String key : new String[]{"requestHeaders",
                        "responseHeaders"}) {
                    JSONArray values = action.optJSONArray(key);
                    if (values == null) continue;
                    JSONArray kept = new JSONArray();
                    for (int j = 0; j < values.length(); j++) {
                        JSONObject header = values.optJSONObject(j);
                        if (header != null
                                && !header.optString("header").isEmpty()
                                && header.optString("operation")
                                        .matches("append|set|remove")) {
                            kept.put(header);
                        }
                    }
                    if (kept.length() == 0) action.remove(key);
                    else action.put(key, kept);
                }
                if (!action.has("requestHeaders")
                        && !action.has("responseHeaders")) {
                    continue;
                }
            }
            int id = (int) Math.floor(rule.optDouble("id", 0));
            if (id < 1 || ids.contains(id)) id = maxId + 1;
            while (ids.contains(id)) id++;
            rule.put("id", id);
            ids.add(id);
            if (id > maxId) maxId = id;
            int priority = (int) Math.floor(rule.optDouble("priority", 0));
            if (priority >= 1) rule.put("priority", priority);
            else rule.remove("priority");
            out.put(rule);
        }
        return out;
    }

    private static String resolveMessage(String value,
                                         Map<String, byte[]> entries,
                                         String prefix, String fallback) {
        if (value == null || !value.startsWith("__MSG_")) {
            return value == null || value.isEmpty() ? fallback : value;
        }
        String key = value.replace("__MSG_", "").replace("__", "");
        for (String path : entries.keySet()) {
            if (path.contains("_locales/") && path.endsWith("/messages.json")) {
                try {
                    JSONObject messages = new JSONObject(new String(
                            entries.get(path), StandardCharsets.UTF_8));
                    JSONObject item = messages.optJSONObject(key);
                    if (item != null && !item.optString("message").isEmpty()) {
                        return item.optString("message");
                    }
                } catch (Exception ignored) {
                }
            }
        }
        return fallback.isEmpty() ? key : fallback;
    }

    private static String sanitizeVersion(String version) {
        if (version != null && version.matches("[0-9]+(\\.[0-9]+){0,3}")) {
            return version;
        }
        if (version != null) {
            java.util.regex.Matcher m = java.util.regex.Pattern
                    .compile("[0-9]+(\\.[0-9]+){0,3}").matcher(version);
            if (m.find()) return m.group();
        }
        return "1.0";
    }

    private static boolean isHostPattern(String p) {
        return p.contains("://") || p.equals("<all_urls>")
                || p.startsWith("*://");
    }

    private static String extensionId(String seed, String name) {
        String base = seed.toLowerCase(Locale.US)
                .replaceAll("[^a-z0-9._-]+", "-")
                .replaceAll("^-+|-+$", "");
        String text = base + ":" + name;
        int hash = 0x811c9dc5;
        for (int i = 0; i < text.length(); i++) {
            hash ^= text.charAt(i);
            hash *= 0x01000193;
        }
        if (base.length() < 3) base = "extension";
        return base + "-"
                + String.format(Locale.US, "%08x", hash) + "@baccus";
    }

    private static void installNative(Activity activity, byte[] data,
                                      Map<String, byte[]> entries,
                                      String manifestPath,
                                      JSONObject manifest, String label)
            throws Exception {
        String prefix = manifestPath.substring(
                0, manifestPath.length() - "manifest.json".length());
        String id = manifest.optString("id", "");
        String name = manifest.optString("name", label);
        String kind = manifest.optString("kind", "");
        String version = manifest.optString("version", "1.0");
        if (id.isEmpty()) id = extensionId(seedFromName(label), name);
        String entry = manifest.optString("entry", "");
        String themeJson = "";
        if ("theme".equals(kind)) {
            String themePath = entry.isEmpty() ? "theme.json" : entry;
            byte[] themeBytes = entries.get(prefix + themePath);
            if (themeBytes == null) themeBytes = entries.get(themePath);
            if (themeBytes == null) {
                throw new Exception("theme.jsonがありません");
            }
            themeJson = new String(themeBytes, StandardCharsets.UTF_8);
            applyTheme(activity, new JSONObject(themeJson));
        }
        File dir = new File(activity.getFilesDir(), "baccus-ext");
        dir.mkdirs();
        File file = new File(dir, id.replaceAll("[^A-Za-z0-9._-]", "-")
                + ".baccus-ext");
        FileOutputStream out = new FileOutputStream(file);
        out.write(data);
        out.close();
        JSONArray arr = nativeArray(activity);
        JSONArray next = new JSONArray();
        JSONObject item = new JSONObject();
        item.put("id", id);
        item.put("name", name);
        item.put("kind", kind);
        item.put("version", version);
        item.put("enabled", true);
        item.put("path", file.getAbsolutePath());
        item.put("theme", themeJson);
        next.put(item);
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o != null && !id.equals(o.optString("id"))) next.put(o);
        }
        FeatureStore.prefs(activity).edit()
                .putString("baccus.extensions", next.toString()).apply();
        toast(activity, "Baccusに追加しました: " + name);
        notifyChanged(activity);
    }

    public static void applyTheme(Context ctx, JSONObject theme) {
        int bg = parseColor(theme.optString("background", "#ffffff"),
                Color.WHITE);
        int surface = parseColor(theme.optString("toolbar", "#ffffff"),
                Color.WHITE);
        int text = parseColor(theme.optString("foreground", "#15141a"),
                Color.BLACK);
        int accent = parseColor(theme.optString("accent", "#0060df"),
                Color.rgb(0, 96, 223));
        boolean dark = theme.optInt("dark", 0) != 0;
        Ui.setCustomTheme(ctx, bg, surface, surface, text, accent, dark);
        android.content.SharedPreferences.Editor e =
                FeatureStore.prefs(ctx).edit();
        if (theme.has("cornerRadius")) {
            e.putInt("style.barCorner",
                    Math.max(0, Math.min(28, theme.optInt("cornerRadius", 24))));
        }
        if (theme.has("spacing")) {
            e.putInt("style.barMargin",
                    Math.max(0, Math.min(20, theme.optInt("spacing", 10))));
        }
        if (theme.has("fontScale")) {
            double scale = theme.optDouble("fontScale", 1.0);
            e.putInt("style.density", scale < 0.98 ? 0 : scale > 1.03 ? 2 : 1);
        }
        e.apply();
        String position = theme.optString("addressBarPosition", "");
        if ("上".equals(position) || "下".equals(position)) {
            Ui.setBarPositionChoice(ctx, position);
        }
    }

    private static int parseColor(String value, int fallback) {
        try {
            return Color.parseColor(value);
        } catch (Exception e) {
            return fallback;
        }
    }

    private static JSONArray nativeArray(Context ctx) {
        try {
            return new JSONArray(FeatureStore.prefs(ctx)
                    .getString("baccus.extensions", "[]"));
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    public static List<String[]> nativeExtensions(Context ctx) {
        List<String[]> out = new ArrayList<>();
        JSONArray arr = nativeArray(ctx);
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            out.add(new String[]{o.optString("id"), o.optString("name"),
                    o.optString("kind"), o.optString("version"),
                    String.valueOf(o.optBoolean("enabled", true))});
        }
        return out;
    }

    public static void setNativeEnabled(Context ctx, String id, boolean enabled) {
        JSONArray arr = nativeArray(ctx);
        JSONArray next = new JSONArray();
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            if (id.equals(o.optString("id"))) {
                try {
                    o.put("enabled", enabled);
                } catch (Exception ignored) {
                }
                if ("theme".equals(o.optString("kind"))) {
                    if (enabled && !o.optString("theme").isEmpty()) {
                        try {
                            applyTheme(ctx,
                                    new JSONObject(o.optString("theme")));
                        } catch (Exception ignored) {
                        }
                    } else if (!enabled) {
                        Ui.setTheme(ctx, "white");
                    }
                }
            }
            next.put(o);
        }
        FeatureStore.prefs(ctx).edit()
                .putString("baccus.extensions", next.toString()).apply();
    }

    public static void removeNative(Context ctx, String id) {
        JSONArray arr = nativeArray(ctx);
        JSONArray next = new JSONArray();
        for (int i = 0; i < arr.length(); i++) {
            JSONObject o = arr.optJSONObject(i);
            if (o == null) continue;
            if (id.equals(o.optString("id"))) {
                if ("theme".equals(o.optString("kind"))
                        && o.optBoolean("enabled", true)) {
                    Ui.setTheme(ctx, "white");
                }
                String path = o.optString("path", "");
                if (!path.isEmpty()) new File(path).delete();
            } else {
                next.put(o);
            }
        }
        FeatureStore.prefs(ctx).edit()
                .putString("baccus.extensions", next.toString()).apply();
    }

    private static String errorText(Throwable error) {
        String msg = error == null ? "" : String.valueOf(error.getMessage());
        if (error instanceof WebExtension.InstallException) {
            int code = ((WebExtension.InstallException) error).code;
            String hint = "";
            if (code == WebExtension.InstallException.ErrorCodes
                    .ERROR_CORRUPT_FILE) {
                hint = "パッケージが壊れているか、manifest.jsonの形式が"
                        + "正しくありません";
            } else if (code == WebExtension.InstallException.ErrorCodes
                    .ERROR_FILE_ACCESS) {
                hint = "ファイルにアクセスできませんでした";
            } else if (code == WebExtension.InstallException.ErrorCodes
                    .ERROR_SIGNEDSTATE_REQUIRED) {
                hint = "署名が必要な形式です。Firefox版の署名済み"
                        + "パッケージを使ってください";
            } else if (code == WebExtension.InstallException.ErrorCodes
                    .ERROR_INCORRECT_ID) {
                hint = "拡張機能IDが正しくありません";
            } else if (code == WebExtension.InstallException.ErrorCodes
                    .ERROR_INCOMPATIBLE) {
                hint = "このバージョンでは使えない拡張機能です";
            } else if (code == WebExtension.InstallException.ErrorCodes
                    .ERROR_NETWORK_FAILURE) {
                hint = "ネットワークに接続できませんでした";
            } else if (code == WebExtension.InstallException.ErrorCodes
                    .ERROR_BLOCKLISTED
                    || code == WebExtension.InstallException.ErrorCodes
                    .ERROR_SOFT_BLOCKED) {
                hint = "ブロックされている拡張機能です";
            }
            msg = "コード" + code
                    + (hint.isEmpty() ? "" : "（" + hint + "）")
                    + ("null".equals(msg) || msg.isEmpty() ? "" : " " + msg);
        }
        return msg.isEmpty() || "null".equals(msg) ? "不明なエラー" : msg;
    }

    private static void toast(final Activity activity, final String msg) {
        activity.runOnUiThread(() ->
                Toast.makeText(activity, msg, Toast.LENGTH_LONG).show());
    }
}
