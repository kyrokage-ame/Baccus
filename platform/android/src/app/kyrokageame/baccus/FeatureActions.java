package app.kyrokageame.baccus;

import android.app.Activity;
import android.app.AlarmManager;
import android.app.AlertDialog;
import android.app.PendingIntent;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Build;
import android.provider.Settings;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.text.InputType;
import android.util.Base64;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;
import org.json.JSONArray;
import org.json.JSONObject;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import java.security.MessageDigest;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.zip.ZipEntry;
import java.util.zip.ZipInputStream;
import java.util.zip.ZipOutputStream;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.Mac;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;
import javax.crypto.spec.SecretKeySpec;

public final class FeatureActions {
    private FeatureActions() {
    }

    public static final String[][] WEB_MENU = {
        {"ページ", "reload", "再読込"},
        {"ページ", "back", "戻る"},
        {"ページ", "forward", "進む"},
        {"ページ", "homePage", "Home Page"},
        {"ページ", "findInPage", "ページ内検索"},
        {"ページ", "readerMode", "リーダーモード"},
        {"ページ", "translatePage", "翻訳"},
        {"ページ", "restoreOriginal", "原文に戻す"},
        {"ページ", "tts01", "読み上げ"},
        {"ページ", "tts07", "読み上げ操作"},
        {"ページ", "desktopSiteToggle", "デスクトップ表示"},
        {"ページ", "fullscreen", "フルスクリーン"},
        {"ページ", "pictureInPicture", "ピクチャインピクチャ"},
        {"共有・保存", "sharePage", "共有"},
        {"共有・保存", "copyLink", "リンクをコピー"},
        {"共有・保存", "urlQRCode", "URLのQRコード"},
        {"共有・保存", "bookmark", "ブックマーク"},
        {"共有・保存", "readingListAdd", "リーディングリストに追加"},
        {"共有・保存", "offlineSave", "オフライン保存"},
        {"共有・保存", "savePDF", "PDFを保存"},
        {"共有・保存", "print01", "印刷"},
        {"共有・保存", "shot01", "スクリーンショット"},
        {"共有・保存", "shot05Toggle", "画面録画"},
        {"共有・保存", "externalAppMenu", "外部アプリで開く"},
        {"タブ・ウィンドウ", "newTab", "新しいタブ"},
        {"タブ・ウィンドウ", "duplicateTab", "タブ複製"},
        {"タブ・ウィンドウ", "closeTab", "タブを閉じる"},
        {"タブ・ウィンドウ", "undoCloseTab", "閉じたタブを戻す"},
        {"タブ・ウィンドウ", "recentClosed", "最近閉じたタブ"},
        {"タブ・ウィンドウ", "pinTab", "ピン留め"},
        {"タブ・ウィンドウ", "privateTab", "プライベートタブ"},
        {"タブ・ウィンドウ", "containerTab", "コンテナタブ"},
        {"タブ・ウィンドウ", "tabGroup", "タブグループ"},
        {"タブ・ウィンドウ", "workspace", "ワークスペース"},
        {"タブ・ウィンドウ", "splitToggle", "分割表示"},
        {"タブ・ウィンドウ", "win06", "タブを別ウィンドウ化"},
        {"タブ・ウィンドウ", "win07", "ウィンドウ一覧"},
        {"タブ・ウィンドウ", "tabSearch", "タブ検索"},
        {"PWA", "installPwa", "PWAをインストール"},
        {"PWA", "addHome", "ホーム画面に追加"},
        {"PWA", "pwa02", "PWA管理"},
        {"PWA", "pwa07", "PWA共有"},
        {"ファイル", "openPdf", "PDFを開く"},
        {"ファイル", "openDownloads", "ダウンロード"},
        {"ファイル", "downloadsList", "ダウンロード管理"},
        {"ファイル", "downloadResume", "ダウンロード再開"},
        {"ファイル", "file04", "ファイル操作"},
        {"ファイル", "ftpOpen", "FTP / Gopherを開く"},
        {"調べる", "pageInfo", "ページ情報"},
        {"調べる", "sitePermissions", "サイト権限"},
        {"調べる", "viewSource", "ページソース"},
        {"調べる", "consoleLog", "コンソールログ"},
        {"調べる", "dev05", "検査・計測"},
        {"調べる", "img17", "ページ画像一覧"},
        {"調べる", "sea07", "画像で検索"},
        {"調べる", "lang13", "辞書"},
        {"調べる", "aix01", "AI要約"},
        {"調べる", "aix03", "AI質問応答"},
        {"調べる", "aix04", "AI文章作成"},
        {"調べる", "aix07", "AI説明"},
        {"調べる", "aix11", "AI整理提案"},
        {"調べる", "aix17", "AI抽出・分析"},
        {"入力・音声", "voiceSearch", "音声検索"},
        {"入力・音声", "audio12", "音声メモ・録音"},
        {"入力・音声", "gestureTest", "ジェスチャテスト"},
        {"入力・音声", "gestureDraw", "描画ジェスチャ"},
        {"入力・音声", "macro01", "マクロ"},
        {"カメラ・位置", "cam01Panel", "カメラ読み取り"},
        {"カメラ・位置", "geo02", "位置情報・地図"},
        {"データ", "historyList", "履歴"},
        {"データ", "bookmarkList", "ブックマーク一覧"},
        {"データ", "exportImportBookmarks", "ブックマーク書き出し／読み込み"},
        {"データ", "pw06", "パスワード管理"},
        {"データ", "pw10", "パスワード書き出し／読み込み"},
        {"データ", "data201", "サイトデータ"},
        {"データ", "data202", "データ削除"},
        {"データ", "clearCache", "キャッシュ削除"},
        {"データ", "off10", "オフライン管理"},
        {"データ", "sync03", "設定の書き出し／読み込み"},
        {"データ", "sync19", "データ書き出し"},
        {"データ", "fileSync", "ファイル同期"},
        {"データ", "data210", "他ブラウザから読み込み"},
        {"データ", "data218", "リセット・初期化"},
        {"通知・その他", "notify06", "サイト通知"},
        {"通知・その他", "notify12", "通知履歴"},
        {"通知・その他", "notify16", "タイマー・リマインダー"},
        {"通知・その他", "media218", "自動再生の許可サイト"},
        {"通知・その他", "pay04", "決済・購入履歴"},
        {"通知・その他", "wid19", "ウィジェット編集"},
        {"通知・その他", "share213", "クリップボード履歴"},
        {"通知・その他", "sharex11", "共有履歴"},
        {"通知・その他", "sea19", "ショートカット一覧"},
        {"通知・その他", "panel16", "My・固定ボタン編集"},
        {"通知・その他", "sidebarAddPanel", "サイドバー項目編集"},
        {"通知・その他", "sidebarBackupLayout", "サイドバー配置の書き出し"},
        {"通知・その他", "openStore", "拡張機能ストア"},
        {"通知・その他", "extensions", "拡張機能"},
        {"通知・その他", "userscripts", "ユーザースクリプト"},
        {"通知・その他", "openSettings", "設定"}
    };

    public static String titleFor(String key) {
        for (String[] item : WEB_MENU) {
            if (item[1].equals(key)) return item[2];
        }
        return null;
    }

    public static String iconFor(String key) {
        if (key.contains("pdf") || key.contains("file")) return "file";
        if (key.contains("download")) return "download";
        if (key.contains("bookmark")) return "bookmark";
        if (key.contains("history") || key.contains("recent")) return "history";
        if (key.contains("share")) return "share";
        if (key.contains("search") || key.contains("find")) return "search";
        if (key.contains("tab") || key.contains("win")
                || key.contains("split") || key.contains("workspace")) {
            return "tabs";
        }
        if (key.contains("pwa") || key.contains("home")) return "home";
        if (key.contains("store") || key.contains("extension")) return "puzzle";
        if (key.contains("script") || key.contains("macro")
                || key.contains("dev") || key.contains("console")) {
            return "script";
        }
        if (key.contains("settings") || key.contains("panel")
                || key.contains("sidebar")) return "settings";
        if (key.contains("rss") || key.contains("feed")) return "rss";
        if (key.contains("reload")) return "reload";
        if (key.contains("back")) return "back";
        if (key.contains("forward")) return "forward";
        return "widget";
    }

    public static List<String> sidebarActionKeys(Context ctx) {
        List<String> out = new ArrayList<>();
        for (String[] item : WEB_MENU) out.add(item[1]);
        for (FeatureStore.Feature f : FeatureStore.load(ctx)) {
            if ("a".equals(f.type) && !out.contains(f.key)) out.add(f.key);
        }
        return out;
    }

    public static void toast(Activity activity, String message) {
        activity.runOnUiThread(() -> Toast.makeText(activity, message,
                Toast.LENGTH_SHORT).show());
    }

    public static void input(Activity activity, String title, String initial,
                             boolean password, InputCallback callback) {
        EditText edit = new EditText(activity);
        edit.setText(initial == null ? "" : initial);
        edit.setSingleLine(true);
        if (password) {
            edit.setInputType(InputType.TYPE_CLASS_TEXT
                    | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        }
        new AlertDialog.Builder(activity)
                .setTitle(title)
                .setView(edit)
                .setPositiveButton("OK", (dialog, which) ->
                        callback.done(edit.getText().toString()))
                .setNegativeButton("キャンセル", null)
                .show();
    }

    public interface InputCallback {
        void done(String value);
    }

    public static void textDialog(Activity activity, String title,
                                  String text) {
        TextView view = Ui.text(activity, text, 14,
                Ui.palette(activity).text, false);
        view.setPadding(Ui.dp(activity, 20), Ui.dp(activity, 12),
                Ui.dp(activity, 20), Ui.dp(activity, 12));
        ScrollView scroll = new ScrollView(activity);
        scroll.addView(view);
        new AlertDialog.Builder(activity)
                .setTitle(title)
                .setView(scroll)
                .setPositiveButton("OK", null)
                .setNeutralButton("コピー", (dialog, which) -> {
                    ClipboardManager clipboard = (ClipboardManager)
                            activity.getSystemService(
                                    Context.CLIPBOARD_SERVICE);
                    if (clipboard != null) {
                        clipboard.setPrimaryClip(
                                ClipData.newPlainText(title, text));
                    }
                })
                .show();
    }

    public static void confirm(Activity activity, String title,
                               String message, Runnable action) {
        new AlertDialog.Builder(activity)
                .setTitle(title)
                .setMessage(message)
                .setPositiveButton("実行", (dialog, which) -> action.run())
                .setNegativeButton("キャンセル", null)
                .show();
    }

    public static JSONArray jsonArray(Context ctx, String key) {
        try {
            return new JSONArray(FeatureStore.prefs(ctx)
                    .getString(key, "[]"));
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    public static void saveJsonArray(Context ctx, String key, JSONArray arr) {
        FeatureStore.prefs(ctx).edit().putString(key, arr.toString()).apply();
    }

    public static void recordNotification(Context ctx, String title,
                                          String message, String url) {
        try {
            JSONArray list = jsonArray(ctx, "notify.history");
            JSONObject item = new JSONObject();
            item.put("title", title);
            item.put("message", message);
            item.put("url", url == null ? "" : url);
            item.put("time", System.currentTimeMillis());
            JSONArray next = new JSONArray();
            next.put(item);
            for (int i = 0; i < list.length() && i < 99; i++) {
                next.put(list.opt(i));
            }
            saveJsonArray(ctx, "notify.history", next);
        } catch (Exception ignored) {
        }
    }

    private static SecretKey secretKey() throws Exception {
        KeyStore store = KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        if (store.containsAlias("baccus-vault")) {
            return ((KeyStore.SecretKeyEntry) store.getEntry(
                    "baccus-vault", null)).getSecretKey();
        }
        KeyGenerator generator = KeyGenerator.getInstance(
                KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        generator.init(new KeyGenParameterSpec.Builder("baccus-vault",
                KeyProperties.PURPOSE_ENCRYPT
                        | KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .build());
        return generator.generateKey();
    }

    public static String encrypt(String plain) {
        try {
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, secretKey());
            byte[] iv = cipher.getIV();
            byte[] body = cipher.doFinal(plain.getBytes(StandardCharsets.UTF_8));
            return Base64.encodeToString(iv, Base64.NO_WRAP) + "."
                    + Base64.encodeToString(body, Base64.NO_WRAP);
        } catch (Exception e) {
            return "";
        }
    }

    public static String decrypt(String encoded) {
        try {
            String[] parts = encoded.split("\\.", 2);
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.DECRYPT_MODE, secretKey(),
                    new GCMParameterSpec(128,
                            Base64.decode(parts[0], Base64.NO_WRAP)));
            return new String(cipher.doFinal(
                    Base64.decode(parts[1], Base64.NO_WRAP)),
                    StandardCharsets.UTF_8);
        } catch (Exception e) {
            return "";
        }
    }

    public static JSONArray vaultList(Context ctx, String key) {
        String encoded = FeatureStore.prefs(ctx).getString(key, "");
        if (encoded.isEmpty()) return new JSONArray();
        String plain = decrypt(encoded);
        try {
            return plain.isEmpty() ? new JSONArray() : new JSONArray(plain);
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    public static void saveVaultList(Context ctx, String key, JSONArray list) {
        FeatureStore.prefs(ctx).edit()
                .putString(key, encrypt(list.toString())).apply();
    }

    public static void run(MainActivity activity, String key) {
        if (key == null) return;
        switch (key) {
            case "reload": activity.reloadCurrent(); return;
            case "back": activity.goBackCurrent(); return;
            case "forward": activity.goForwardCurrent(); return;
            case "homePage": activity.showHomePage(); return;
            case "findInPage": activity.openFindBar(); return;
            case "desktopSiteToggle": activity.toggleDesktopSite(); return;
            case "fullscreen": activity.toggleFullscreen(); return;
            case "bookmark": activity.toggleBookmarkCurrent(); return;
            case "readingListAdd":
                BrowserStore.addEntry(activity, "reading", activity.currentTitle(),
                        activity.currentUrl(), "", "");
                toast(activity, "リーディングリストに追加しました");
                return;
            case "newTab": activity.newTabUrl("home://page", false); return;
            case "duplicateTab": activity.duplicateCurrentTab(); return;
            case "closeTab": activity.closeCurrentTab(); return;
            case "undoCloseTab": activity.undoCloseTab(); return;
            case "recentClosed": recentClosed(activity); return;
            case "pinTab": activity.togglePinCurrent(); return;
            case "privateTab": activity.newPrivateTab(); return;
            case "containerTab": containerPicker(activity); return;
            case "tabGroup": groupPicker(activity); return;
            case "workspace": workspacePicker(activity); return;
            case "splitToggle":
            case "split05": activity.toggleSplit(null); return;
            case "win06": activity.tabToWindow(); return;
            case "win07": windowList(activity); return;
            case "tabSearch": activity.openSidebarSection("tabs"); return;
            case "installPwa": activity.installPwaCurrent(); return;
            case "addHome": activity.addHomeShortcut(); return;
            case "pwa02": Pwa.manage(activity); return;
            case "openPdf": activity.pickPdf(); return;
            case "openDownloads":
            case "downloadsList": activity.openSidebarSection("downloads"); return;
            case "downloadResume": downloadResume(activity); return;
            case "file04": fileManager(activity); return;
            case "ftpOpen": activity.promptRemoteUrlPublic(); return;
            case "voiceSearch": activity.voiceSearch(); return;
            case "gestureDraw": activity.showDrawingGesture(); return;
            case "cam01Panel": activity.runPageAction("cam01Panel"); return;
            case "historyList": activity.openSidebarSection("history"); return;
            case "bookmarkList": activity.openSidebarSection("bookmarks"); return;
            case "exportImportBookmarks": bookmarkTransfer(activity); return;
            case "pw06": passwordManager(activity); return;
            case "pw10": passwordTransfer(activity); return;
            case "clearCache": activity.clearBrowsingData("cache"); return;
            case "sync03": settingsTransfer(activity); return;
            case "sync19": dataExport(activity); return;
            case "fileSync": fileSync(activity); return;
            case "data210": importOther(activity); return;
            case "data218": resetAll(activity); return;
            case "notify06": siteNotifications(activity); return;
            case "notify16": timerPicker(activity); return;
            case "wid19": widgetEditor(activity); return;
            case "sea19": shortcutList(activity); return;
            case "panel16": activity.openSettingsModePublic("my"); return;
            case "sidebarAddPanel":
            case "sidebarKeyboardShortcut":
                activity.openSettingsModePublic("sidebar");
                return;
            case "sidebarBackupLayout": sidebarLayoutTransfer(activity); return;
            case "openStore": activity.openStore(); return;
            case "extensions": activity.openSettingsModePublic("extensions"); return;
            case "userscripts": activity.openSettingsModePublic("userscripts"); return;
            case "openSettings": activity.openSettingsModePublic("basic"); return;
            case "savePDF": activity.savePdfCurrent(); return;
            case "print01":
            case "print17": activity.printCurrent(); return;
            case "print15": printHistory(activity); return;
            case "shot01": activity.screenshotCurrent(); return;
            case "shot05Toggle": activity.toggleScreenRecord(); return;
            case "shot11": shotShare(activity); return;
            case "shot15": shotHistory(activity); return;
            case "sitePermissions": activity.sitePermissionsDialog(); return;
            case "net17": proxyInfo(activity); return;
            case "wsx05": workspaceManager(activity); return;
            case "wsx07": workspaceSearch(activity); return;
            default:
                activity.runPageAction(key);
        }
    }

    private static void recentClosed(MainActivity activity) {
        List<String[]> closed = activity.recentClosedTabs();
        if (closed.isEmpty()) {
            toast(activity, "最近閉じたタブはありません");
            return;
        }
        String[] names = new String[closed.size()];
        for (int i = 0; i < closed.size(); i++) {
            names[i] = closed.get(i)[0] + "\n" + closed.get(i)[1];
        }
        new AlertDialog.Builder(activity)
                .setTitle("最近閉じたタブ")
                .setItems(names, (dialog, which) ->
                        activity.restoreRecentClosed(which))
                .show();
    }

    private static void containerPicker(MainActivity activity) {
        String[] names = {"個人", "仕事", "買い物", "銀行", "新規コンテナ"};
        new AlertDialog.Builder(activity)
                .setTitle("コンテナタブ")
                .setItems(names, (dialog, which) -> {
                    if (which == names.length - 1) {
                        input(activity, "コンテナ名", "", false, name -> {
                            if (!name.trim().isEmpty()) {
                                activity.newContainerTab(name.trim());
                            }
                        });
                    } else {
                        activity.newContainerTab(names[which]);
                    }
                })
                .show();
    }

    private static void groupPicker(MainActivity activity) {
        input(activity, "タブグループ名", activity.currentGroup(), false,
                name -> activity.setCurrentGroup(name.trim()));
    }

    public static JSONArray workspaces(Context ctx) {
        JSONArray list = jsonArray(ctx, "workspaces.list");
        if (list.length() == 0) {
            try {
                JSONObject item = new JSONObject();
                item.put("name", "メイン");
                item.put("color", "#007aff");
                list.put(item);
                saveJsonArray(ctx, "workspaces.list", list);
            } catch (Exception ignored) {
            }
        }
        return list;
    }

    private static void workspacePicker(MainActivity activity) {
        JSONArray list = workspaces(activity);
        String[] names = new String[list.length() + 1];
        for (int i = 0; i < list.length(); i++) {
            names[i] = list.optJSONObject(i).optString("name");
        }
        names[list.length()] = "新規ワークスペース";
        new AlertDialog.Builder(activity)
                .setTitle("ワークスペース")
                .setItems(names, (dialog, which) -> {
                    if (which == list.length()) {
                        input(activity, "ワークスペース名", "", false, name -> {
                            if (name.trim().isEmpty()) return;
                            try {
                                JSONObject item = new JSONObject();
                                item.put("name", name.trim());
                                item.put("color", "#34c759");
                                JSONArray next = workspaces(activity);
                                next.put(item);
                                saveJsonArray(activity, "workspaces.list", next);
                                activity.switchWorkspace(name.trim());
                            } catch (Exception ignored) {
                            }
                        });
                    } else {
                        activity.switchWorkspace(names[which]);
                    }
                })
                .show();
    }

    private static void workspaceManager(MainActivity activity) {
        JSONArray list = workspaces(activity);
        String[] names = new String[list.length()];
        for (int i = 0; i < list.length(); i++) {
            names[i] = list.optJSONObject(i).optString("name");
        }
        new AlertDialog.Builder(activity)
                .setTitle("ワークスペース管理")
                .setItems(names, (dialog, which) -> {
                    String name = names[which];
                    String[] actions = {"切り替え", "名前変更", "複製",
                            "書き出し", "共有", "削除"};
                    new AlertDialog.Builder(activity)
                            .setTitle(name)
                            .setItems(actions, (d, action) -> {
                                if (action == 0) {
                                    activity.switchWorkspace(name);
                                } else if (action == 1) {
                                    input(activity, "新しい名前", name, false,
                                            next -> {
                                                try {
                                                    JSONArray items =
                                                            workspaces(activity);
                                                    items.optJSONObject(which)
                                                            .put("name", next);
                                                    saveJsonArray(activity,
                                                            "workspaces.list",
                                                            items);
                                                } catch (Exception ignored) {
                                                }
                                            });
                                } else if (action == 2) {
                                    try {
                                        JSONArray items = workspaces(activity);
                                        JSONObject copy = new JSONObject(
                                                items.optJSONObject(which)
                                                        .toString());
                                        copy.put("name", name + "のコピー");
                                        items.put(copy);
                                        saveJsonArray(activity,
                                                "workspaces.list", items);
                                    } catch (Exception ignored) {
                                    }
                                } else if (action == 3 || action == 4) {
                                    shareText(activity, name,
                                            workspaces(activity).toString());
                                } else if (action == 5) {
                                    if (FeatureStore.boolByKey(activity,
                                            "wsx16", false)) {
                                        confirm(activity, "削除",
                                                name + " を削除しますか？",
                                                () -> deleteWorkspace(
                                                        activity, which));
                                    } else {
                                        deleteWorkspace(activity, which);
                                    }
                                }
                            })
                            .show();
                })
                .setNeutralButton("読み込み", (dialog, which) ->
                        activity.pickImportFile("workspaces"))
                .show();
    }

    private static void deleteWorkspace(MainActivity activity, int index) {
        JSONArray list = workspaces(activity);
        JSONArray next = new JSONArray();
        for (int i = 0; i < list.length(); i++) {
            if (i != index) next.put(list.opt(i));
        }
        if (next.length() == 0) {
            try {
                JSONObject item = new JSONObject();
                item.put("name", "メイン");
                next.put(item);
            } catch (Exception ignored) {
            }
        }
        saveJsonArray(activity, "workspaces.list", next);
        activity.switchWorkspace(next.optJSONObject(0).optString("name"));
    }

    private static void workspaceSearch(MainActivity activity) {
        input(activity, "ワークスペース検索", "", false, query -> {
            JSONArray list = workspaces(activity);
            List<String> found = new ArrayList<>();
            for (int i = 0; i < list.length(); i++) {
                String name = list.optJSONObject(i).optString("name");
                if (name.contains(query)) found.add(name);
            }
            if (found.isEmpty()) {
                toast(activity, "見つかりませんでした");
                return;
            }
            new AlertDialog.Builder(activity)
                    .setTitle("検索結果")
                    .setItems(found.toArray(new String[0]),
                            (dialog, which) ->
                                    activity.switchWorkspace(found.get(which)))
                    .show();
        });
    }

    private static void windowList(MainActivity activity) {
        List<String[]> tabs = activity.tabsSnapshot();
        String[] names = new String[tabs.size()];
        for (int i = 0; i < tabs.size(); i++) {
            names[i] = tabs.get(i)[0] + "\n" + tabs.get(i)[1];
        }
        new AlertDialog.Builder(activity)
                .setTitle("ウィンドウ・タブ一覧")
                .setItems(names, (dialog, which) ->
                        activity.switchTabIndexPublic(which))
                .show();
    }

    public static void shareText(Activity activity, String title, String text) {
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType("text/plain");
        send.putExtra(Intent.EXTRA_SUBJECT, title);
        send.putExtra(Intent.EXTRA_TEXT, text);
        activity.startActivity(Intent.createChooser(send, title));
    }

    public static File downloadDir(Context ctx) {
        File base = ctx.getExternalFilesDir(null);
        if (base == null) base = ctx.getFilesDir();
        File dir = new File(base, "Download");
        dir.mkdirs();
        return dir;
    }

    public static List<File> downloadFiles(Context ctx) {
        File[] files = downloadDir(ctx).listFiles();
        List<File> list = new ArrayList<>();
        if (files != null) list.addAll(Arrays.asList(files));
        String sort = FeatureStore.strByKey(ctx, "file03", "名前");
        if ("日付".equals(sort)) {
            Collections.sort(list, (a, b) ->
                    Long.compare(b.lastModified(), a.lastModified()));
        } else if ("サイズ".equals(sort)) {
            Collections.sort(list, (a, b) ->
                    Long.compare(b.length(), a.length()));
        } else {
            Collections.sort(list, Comparator.comparing(File::getName));
        }
        return list;
    }

    private static void downloadResume(MainActivity activity) {
        JSONArray list = jsonArray(activity, "downloads.pending");
        if (list.length() == 0) {
            toast(activity, "再開できるダウンロードはありません");
            activity.openSidebarSection("downloads");
            return;
        }
        String[] names = new String[list.length()];
        for (int i = 0; i < list.length(); i++) {
            names[i] = list.optJSONObject(i).optString("url");
        }
        new AlertDialog.Builder(activity)
                .setTitle("ダウンロード再開")
                .setItems(names, (dialog, which) ->
                        activity.openUrlInCurrentTab(names[which]))
                .show();
    }

    private static void fileManager(MainActivity activity) {
        List<File> files = downloadFiles(activity);
        if (files.isEmpty()) {
            toast(activity, "ファイルがありません");
            return;
        }
        String[] names = new String[files.size() + 1];
        for (int i = 0; i < files.size(); i++) {
            File file = files.get(i);
            names[i] = file.getName() + "（" + Math.max(1,
                    file.length() / 1024) + " KB）";
        }
        names[files.size()] = "ファイル検索";
        new AlertDialog.Builder(activity)
                .setTitle("ファイル操作")
                .setItems(names, (dialog, which) -> {
                    if (which == files.size()) {
                        input(activity, "ファイル検索", "", false, query -> {
                            List<File> found = new ArrayList<>();
                            for (File file : files) {
                                if (file.getName().contains(query)) {
                                    found.add(file);
                                }
                            }
                            textDialog(activity, "検索結果",
                                    found.isEmpty() ? "見つかりませんでした"
                                            : joinFiles(found));
                        });
                        return;
                    }
                    fileActions(activity, files.get(which));
                })
                .show();
    }

    private static String joinFiles(List<File> files) {
        StringBuilder out = new StringBuilder();
        for (File file : files) out.append(file.getName()).append("\n");
        return out.toString();
    }

    private static void fileActions(MainActivity activity, File file) {
        String[] actions = {"開く・プレビュー", "共有", "名前変更", "複製",
                "移動（整理フォルダへ）", "圧縮", "展開", "削除"};
        new AlertDialog.Builder(activity)
                .setTitle(file.getName())
                .setItems(actions, (dialog, which) -> {
                    try {
                        if (which == 0) {
                            activity.openLocalFile(file);
                        } else if (which == 1) {
                            shareText(activity, file.getName(),
                                    file.getAbsolutePath());
                        } else if (which == 2) {
                            input(activity, "新しい名前", file.getName(), false,
                                    name -> {
                                        File next = new File(file.getParent(),
                                                name);
                                        toast(activity, file.renameTo(next)
                                                ? "名前を変更しました"
                                                : "変更できませんでした");
                                    });
                        } else if (which == 3) {
                            File copy = new File(file.getParent(),
                                    "copy-" + file.getName());
                            copyFile(file, copy);
                            toast(activity, "複製しました");
                        } else if (which == 4) {
                            File dir = new File(downloadDir(activity), "整理");
                            dir.mkdirs();
                            toast(activity, file.renameTo(
                                    new File(dir, file.getName()))
                                    ? "移動しました" : "移動できませんでした");
                        } else if (which == 5) {
                            zipFile(file);
                            toast(activity, "圧縮しました");
                        } else if (which == 6) {
                            unzipFile(file, downloadDir(activity));
                            toast(activity, "展開しました");
                        } else if (which == 7) {
                            confirm(activity, "削除", file.getName(),
                                    () -> toast(activity, file.delete()
                                            ? "削除しました"
                                            : "削除できませんでした"));
                        }
                        recordFileHistory(activity, file.getName(),
                                actions[which]);
                    } catch (Exception e) {
                        toast(activity, "操作できませんでした");
                    }
                })
                .show();
    }

    private static void recordFileHistory(Context ctx, String name,
                                          String action) {
        try {
            JSONArray list = jsonArray(ctx, "files.history");
            JSONObject item = new JSONObject();
            item.put("name", name);
            item.put("action", action);
            item.put("time", System.currentTimeMillis());
            JSONArray next = new JSONArray();
            next.put(item);
            for (int i = 0; i < list.length() && i < 99; i++) {
                next.put(list.opt(i));
            }
            saveJsonArray(ctx, "files.history", next);
        } catch (Exception ignored) {
        }
    }

    public static void copyFile(File from, File to) throws Exception {
        InputStream in = new FileInputStream(from);
        FileOutputStream out = new FileOutputStream(to);
        byte[] buffer = new byte[65536];
        int read;
        while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
        in.close();
        out.close();
    }

    private static void zipFile(File file) throws Exception {
        File zip = new File(file.getParent(), file.getName() + ".zip");
        ZipOutputStream out = new ZipOutputStream(new FileOutputStream(zip));
        out.putNextEntry(new ZipEntry(file.getName()));
        InputStream in = new FileInputStream(file);
        byte[] buffer = new byte[65536];
        int read;
        while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
        in.close();
        out.closeEntry();
        out.close();
    }

    private static void unzipFile(File file, File dir) throws Exception {
        ZipInputStream in = new ZipInputStream(new FileInputStream(file));
        ZipEntry entry;
        while ((entry = in.getNextEntry()) != null) {
            String name = new File(entry.getName()).getName();
            if (name.isEmpty()) continue;
            File outFile = new File(dir, name);
            FileOutputStream out = new FileOutputStream(outFile);
            byte[] buffer = new byte[65536];
            int read;
            while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
            out.close();
            in.closeEntry();
        }
        in.close();
    }

    public static void savePassword(Context ctx, String host, String url,
                                    String username, String password,
                                    String title) {
        if (password == null || password.isEmpty()) return;
        JSONArray list = vaultList(ctx, "passwords.vault");
        JSONArray next = new JSONArray();
        try {
            JSONObject item = new JSONObject();
            item.put("host", host);
            item.put("url", url);
            item.put("username", username == null ? "" : username);
            item.put("password", password);
            item.put("title", title == null ? host : title);
            item.put("time", System.currentTimeMillis());
            next.put(item);
        } catch (Exception ignored) {
        }
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            if (item != null && !(host.equals(item.optString("host"))
                    && (username == null ? "" : username)
                            .equals(item.optString("username")))) {
                next.put(item);
            }
        }
        saveVaultList(ctx, "passwords.vault", next);
    }

    public static JSONObject passwordFor(Context ctx, String host) {
        JSONArray list = vaultList(ctx, "passwords.vault");
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            if (item != null && host.equals(item.optString("host"))) {
                return item;
            }
        }
        return null;
    }

    private static void passwordManager(MainActivity activity) {
        if (FeatureStore.boolByKey(activity, "pw12", false)
                && !activity.unlockVault()) {
            return;
        }
        JSONArray list = vaultList(activity, "passwords.vault");
        String[] names = new String[list.length() + 3];
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            names[i] = item.optString("title") + "（"
                    + item.optString("username") + "）";
        }
        names[list.length()] = "追加";
        names[list.length() + 1] = "検索";
        names[list.length() + 2] = "二要素コード・パスキー";
        new AlertDialog.Builder(activity)
                .setTitle("パスワード管理")
                .setItems(names, (dialog, which) -> {
                    if (which < list.length()) {
                        passwordDetail(activity, list, which);
                    } else if (which == list.length()) {
                        editPassword(activity, null, -1);
                    } else if (which == list.length() + 1) {
                        input(activity, "パスワード検索", "", false, query -> {
                            StringBuilder out = new StringBuilder();
                            for (int i = 0; i < list.length(); i++) {
                                JSONObject item = list.optJSONObject(i);
                                if ((item.optString("title")
                                        + item.optString("host"))
                                        .contains(query)) {
                                    out.append(item.optString("title"))
                                            .append(" ")
                                            .append(item.optString("username"))
                                            .append("\n");
                                }
                            }
                            textDialog(activity, "検索結果",
                                    out.length() == 0
                                            ? "見つかりませんでした"
                                            : out.toString());
                        });
                    } else {
                        totpPanel(activity);
                    }
                })
                .show();
    }

    private static void passwordDetail(MainActivity activity, JSONArray list,
                                       int index) {
        JSONObject item = list.optJSONObject(index);
        String[] actions = {"表示", "コピー", "編集", "履歴", "削除"};
        new AlertDialog.Builder(activity)
                .setTitle(item.optString("title"))
                .setItems(actions, (dialog, which) -> {
                    if (which == 0) {
                        textDialog(activity, item.optString("title"),
                                "URL: " + item.optString("url")
                                        + "\nユーザー: "
                                        + item.optString("username")
                                        + "\nパスワード: "
                                        + item.optString("password"));
                    } else if (which == 1) {
                        ClipboardManager clipboard = (ClipboardManager)
                                activity.getSystemService(
                                        Context.CLIPBOARD_SERVICE);
                        if (clipboard != null) {
                            clipboard.setPrimaryClip(ClipData.newPlainText(
                                    "password", item.optString("password")));
                        }
                        toast(activity, "コピーしました");
                    } else if (which == 2) {
                        editPassword(activity, item, index);
                    } else if (which == 3) {
                        textDialog(activity, "履歴",
                                new java.util.Date(item.optLong("time"))
                                        .toString());
                    } else if (which == 4) {
                        confirm(activity, "削除", item.optString("title"),
                                () -> {
                                    JSONArray next = new JSONArray();
                                    for (int i = 0; i < list.length(); i++) {
                                        if (i != index) next.put(list.opt(i));
                                    }
                                    saveVaultList(activity,
                                            "passwords.vault", next);
                                    toast(activity, "削除しました");
                                });
                    }
                })
                .show();
    }

    private static void editPassword(MainActivity activity, JSONObject item,
                                     int index) {
        LinearLayout form = new LinearLayout(activity);
        form.setOrientation(LinearLayout.VERTICAL);
        form.setPadding(Ui.dp(activity, 20), Ui.dp(activity, 8),
                Ui.dp(activity, 20), 0);
        EditText host = new EditText(activity);
        host.setHint("サイト");
        host.setText(item == null ? activity.currentHost()
                : item.optString("host"));
        EditText username = new EditText(activity);
        username.setHint("ユーザー名");
        username.setText(item == null ? "" : item.optString("username"));
        EditText password = new EditText(activity);
        password.setHint("パスワード");
        password.setInputType(InputType.TYPE_CLASS_TEXT
                | InputType.TYPE_TEXT_VARIATION_PASSWORD);
        password.setText(item == null ? "" : item.optString("password"));
        EditText totp = new EditText(activity);
        totp.setHint("二要素シークレット（任意）");
        totp.setText(item == null ? "" : item.optString("totp"));
        form.addView(host);
        form.addView(username);
        form.addView(password);
        form.addView(totp);
        new AlertDialog.Builder(activity)
                .setTitle(item == null ? "パスワード追加" : "パスワード編集")
                .setView(form)
                .setPositiveButton("保存", (dialog, which) -> {
                    JSONArray list = vaultList(activity, "passwords.vault");
                    try {
                        JSONObject next = item == null
                                ? new JSONObject() : item;
                        next.put("host", host.getText().toString());
                        next.put("url", "https://" + host.getText());
                        next.put("title", host.getText().toString());
                        next.put("username", username.getText().toString());
                        next.put("password", password.getText().toString());
                        next.put("totp", totp.getText().toString());
                        next.put("time", System.currentTimeMillis());
                        if (index >= 0) list.put(index, next);
                        else {
                            JSONArray all = new JSONArray();
                            all.put(next);
                            for (int i = 0; i < list.length(); i++) {
                                all.put(list.opt(i));
                            }
                            list = all;
                        }
                        saveVaultList(activity, "passwords.vault", list);
                        toast(activity, "保存しました");
                    } catch (Exception ignored) {
                    }
                })
                .setNeutralButton("生成", (dialog, which) -> {
                    password.setText(generatePassword());
                    editPassword(activity, item, index);
                })
                .setNegativeButton("キャンセル", null)
                .show();
    }

    public static String generatePassword() {
        String chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz"
                + "23456789!@#$%^&*";
        java.security.SecureRandom random = new java.security.SecureRandom();
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < 18; i++) {
            out.append(chars.charAt(random.nextInt(chars.length())));
        }
        return out.toString();
    }

    private static void totpPanel(MainActivity activity) {
        JSONArray list = vaultList(activity, "passwords.vault");
        StringBuilder out = new StringBuilder();
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            String secret = item.optString("totp");
            if (!secret.isEmpty()
                    && FeatureStore.boolByKey(activity, "pw16", true)) {
                out.append(item.optString("title")).append(": ")
                        .append(totpCode(secret)).append("\n");
            }
        }
        if (FeatureStore.boolByKey(activity, "pw17", true)) {
            out.append("\nパスキー: WebAuthn対応（Gecko）\n");
            out.append("保存済みアカウント: ").append(list.length()).append("件");
        }
        textDialog(activity, "二要素コード・パスキー",
                out.length() == 0 ? "二要素シークレットがありません"
                        : out.toString());
    }

    public static String totpCode(String secret) {
        try {
            String clean = secret.replaceAll("\\s", "").toUpperCase(Locale.US);
            String alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567";
            ByteArrayOutputStream bytes = new ByteArrayOutputStream();
            int buffer = 0;
            int bits = 0;
            for (char c : clean.toCharArray()) {
                int value = alphabet.indexOf(c);
                if (value < 0) continue;
                buffer = (buffer << 5) | value;
                bits += 5;
                if (bits >= 8) {
                    bytes.write((buffer >> (bits - 8)) & 0xff);
                    bits -= 8;
                }
            }
            long counter = System.currentTimeMillis() / 30000;
            byte[] message = new byte[8];
            for (int i = 7; i >= 0; i--) {
                message[i] = (byte) (counter & 0xff);
                counter >>= 8;
            }
            Mac mac = Mac.getInstance("HmacSHA1");
            mac.init(new SecretKeySpec(bytes.toByteArray(), "HmacSHA1"));
            byte[] hash = mac.doFinal(message);
            int offset = hash[hash.length - 1] & 0x0f;
            int code = ((hash[offset] & 0x7f) << 24)
                    | ((hash[offset + 1] & 0xff) << 16)
                    | ((hash[offset + 2] & 0xff) << 8)
                    | (hash[offset + 3] & 0xff);
            return String.format(Locale.US, "%06d", code % 1000000);
        } catch (Exception e) {
            return "------";
        }
    }

    private static void passwordTransfer(MainActivity activity) {
        String[] actions = {"書き出し", "読み込み", "共有"};
        new AlertDialog.Builder(activity)
                .setTitle("パスワード書き出し／読み込み")
                .setItems(actions, (dialog, which) -> {
                    if (which == 0 || which == 2) {
                        String text = vaultList(activity, "passwords.vault")
                                .toString();
                        File file = new File(downloadDir(activity),
                                "baccus-passwords.json");
                        try {
                            FileOutputStream out = new FileOutputStream(file);
                            out.write(text.getBytes(StandardCharsets.UTF_8));
                            out.close();
                            toast(activity, "保存しました: " + file.getName());
                            if (which == 2) {
                                shareText(activity, "パスワード",
                                        file.getAbsolutePath());
                            }
                        } catch (Exception e) {
                            toast(activity, "保存できませんでした");
                        }
                    } else {
                        activity.pickImportFile("passwords");
                    }
                })
                .show();
    }

    public static JSONObject exportBundle(Context ctx) {
        JSONObject bundle = new JSONObject();
        try {
            bundle.put("version", "1.0");
            bundle.put("bookmarks",
                    new JSONArray(BrowserStore.rawJson(ctx, "bookmarks")));
            bundle.put("history",
                    new JSONArray(BrowserStore.rawJson(ctx, "history")));
            bundle.put("reading",
                    new JSONArray(BrowserStore.rawJson(ctx, "reading")));
            JSONObject features = new JSONObject();
            for (FeatureStore.Feature f : FeatureStore.load(ctx)) {
                Object value = FeatureStore.prefs(ctx).getAll()
                        .get("f." + f.key);
                if (value != null) features.put(f.key, value);
            }
            bundle.put("features", features);
            bundle.put("sidebarOrder", FeatureStore.prefs(ctx)
                    .getString("sidebar.order", ""));
            bundle.put("pwa", Pwa.list(ctx));
            bundle.put("workspaces", workspaces(ctx));
        } catch (Exception ignored) {
        }
        return bundle;
    }

    public static void importBundle(Context ctx, JSONObject bundle) {
        try {
            if (bundle.has("bookmarks")) {
                BrowserStore.writeRawJson(ctx, "bookmarks",
                        bundle.optJSONArray("bookmarks").toString());
            }
            if (bundle.has("history")) {
                BrowserStore.writeRawJson(ctx, "history",
                        bundle.optJSONArray("history").toString());
            }
            if (bundle.has("reading")) {
                BrowserStore.writeRawJson(ctx, "reading",
                        bundle.optJSONArray("reading").toString());
            }
            JSONObject features = bundle.optJSONObject("features");
            if (features != null) {
                android.content.SharedPreferences.Editor editor =
                        FeatureStore.prefs(ctx).edit();
                java.util.Iterator<String> keys = features.keys();
                while (keys.hasNext()) {
                    String key = keys.next();
                    Object value = features.opt(key);
                    if (value instanceof Boolean) {
                        editor.putBoolean("f." + key, (Boolean) value);
                    } else if (value instanceof Number) {
                        editor.putFloat("f." + key,
                                ((Number) value).floatValue());
                    } else if (value instanceof String) {
                        editor.putString("f." + key, (String) value);
                    }
                }
                editor.apply();
            }
            if (bundle.has("sidebarOrder")) {
                FeatureStore.prefs(ctx).edit().putString("sidebar.order",
                        bundle.optString("sidebarOrder")).apply();
            }
        } catch (Exception ignored) {
        }
    }

    private static File writeExport(Activity activity, String name,
                                    String text) {
        try {
            File file = new File(downloadDir(activity), name);
            FileOutputStream out = new FileOutputStream(file);
            out.write(text.getBytes(StandardCharsets.UTF_8));
            out.close();
            return file;
        } catch (Exception e) {
            return null;
        }
    }

    private static void bookmarkTransfer(MainActivity activity) {
        String[] actions = {"書き出し（HTML）", "書き出し（JSON）", "読み込み"};
        new AlertDialog.Builder(activity)
                .setTitle("ブックマーク書き出し／読み込み")
                .setItems(actions, (dialog, which) -> {
                    if (which == 2) {
                        activity.pickImportFile("bookmarks");
                        return;
                    }
                    String text;
                    String name;
                    if (which == 0) {
                        StringBuilder html = new StringBuilder(
                                "<!DOCTYPE NETSCAPE-Bookmark-file-1>\n"
                                        + "<DL><p>\n");
                        for (BrowserStore.Entry e : BrowserStore.list(
                                activity, "bookmarks")) {
                            html.append("<DT><A HREF=\"").append(e.url)
                                    .append("\">").append(e.title)
                                    .append("</A>\n");
                        }
                        html.append("</DL>");
                        text = html.toString();
                        name = "baccus-bookmarks.html";
                    } else {
                        text = BrowserStore.rawJson(activity, "bookmarks");
                        name = "baccus-bookmarks.json";
                    }
                    File file = writeExport(activity, name, text);
                    toast(activity, file == null ? "保存できませんでした"
                            : "保存しました: " + file.getName());
                })
                .show();
    }

    private static void settingsTransfer(MainActivity activity) {
        String[] actions = {"書き出し", "読み込み", "共有"};
        new AlertDialog.Builder(activity)
                .setTitle("設定の書き出し／読み込み")
                .setItems(actions, (dialog, which) -> {
                    if (which == 1) {
                        activity.pickImportFile("bundle");
                    } else {
                        String text = exportBundle(activity).toString();
                        File file = writeExport(activity,
                                "baccus-settings.json", text);
                        toast(activity, file == null ? "保存できませんでした"
                                : "保存しました: " + file.getName());
                        if (which == 2 && file != null) {
                            shareText(activity, "Baccus設定",
                                    file.getAbsolutePath());
                        }
                    }
                })
                .show();
    }

    private static void dataExport(MainActivity activity) {
        String mode = FeatureStore.strByKey(activity, "sync12", "オフ");
        JSONObject bundle = exportBundle(activity);
        if (!"すべて".equals(mode) && !"オフ".equals(mode)) {
            try {
                JSONObject filtered = new JSONObject();
                filtered.put("version", "1.0");
                if (mode.contains("ブックマーク")) {
                    filtered.put("bookmarks", bundle.opt("bookmarks"));
                }
                if (mode.contains("履歴")) {
                    filtered.put("history", bundle.opt("history"));
                }
                if (mode.contains("設定")) {
                    filtered.put("features", bundle.opt("features"));
                }
                if (mode.contains("パスワード")) {
                    filtered.put("passwords",
                            vaultList(activity, "passwords.vault"));
                }
                bundle = filtered;
            } catch (Exception ignored) {
            }
        }
        File file = writeExport(activity, "baccus-data.json",
                bundle.toString());
        String status = FeatureStore.strByKey(activity, "sync17", "オフ");
        toast(activity, file == null ? "保存できませんでした"
                : "保存しました: " + file.getName()
                        + ("オフ".equals(status) ? ""
                                : " / " + Build.MODEL + " "
                                        + new java.util.Date()));
        FeatureStore.prefs(activity).edit()
                .putLong("sync.last", System.currentTimeMillis()).apply();
    }

    private static void fileSync(MainActivity activity) {
        String[] actions = {"ファイルへ同期", "ファイルから同期"};
        new AlertDialog.Builder(activity)
                .setTitle("履歴・ブックマークのファイル同期")
                .setItems(actions, (dialog, which) -> {
                    if (which == 0) {
                        File file = writeExport(activity, "baccus-sync.json",
                                exportBundle(activity).toString());
                        toast(activity, file == null ? "同期できませんでした"
                                : "同期しました: " + file.getName());
                    } else {
                        activity.pickImportFile("bundle");
                    }
                })
                .show();
    }

    private static void importOther(MainActivity activity) {
        new AlertDialog.Builder(activity)
                .setTitle("他ブラウザ・他端末から読み込み")
                .setMessage("ブックマークHTML / Baccus JSONファイルを選んでください。")
                .setPositiveButton("ファイルを選ぶ",
                        (dialog, which) -> activity.pickImportFile("other"))
                .setNegativeButton("キャンセル", null)
                .show();
    }

    private static void resetAll(MainActivity activity) {
        confirm(activity, "リセット・初期化",
                "設定・履歴・ブックマークを初期化しますか？", () -> {
                    FeatureStore.prefs(activity).edit().clear().apply();
                    toast(activity, "初期化しました。再起動で反映します");
                });
    }

    private static void siteNotifications(MainActivity activity) {
        JSONArray list = jsonArray(activity, "notify.sites");
        StringBuilder text = new StringBuilder();
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            text.append(item.optString("host")).append(": ")
                    .append(item.optString("state")).append("\n");
        }
        new AlertDialog.Builder(activity)
                .setTitle("サイト通知の許可・一覧")
                .setMessage(text.length() == 0
                        ? "通知を許可したサイトはありません" : text.toString())
                .setPositiveButton("現在のサイトを許可", (dialog, which) -> {
                    try {
                        JSONObject item = new JSONObject();
                        item.put("host", activity.currentHost());
                        item.put("state", "許可");
                        JSONArray next = jsonArray(activity, "notify.sites");
                        next.put(item);
                        saveJsonArray(activity, "notify.sites", next);
                    } catch (Exception ignored) {
                    }
                })
                .setNeutralButton("すべて削除", (dialog, which) ->
                        saveJsonArray(activity, "notify.sites",
                                new JSONArray()))
                .setNegativeButton("閉じる", null)
                .show();
    }

    private static void timerPicker(MainActivity activity) {
        input(activity, "タイマー（分）", "5", false, value -> {
            try {
                int minutes = Math.max(1, Integer.parseInt(value.trim()));
                Intent intent = new Intent(activity, NotifyReceiver.class);
                intent.putExtra("title", "タイマー");
                intent.putExtra("message", minutes + "分経ちました");
                intent.putExtra("url", activity.currentUrl());
                PendingIntent pending = PendingIntent.getBroadcast(activity,
                        (int) System.currentTimeMillis(), intent,
                        PendingIntent.FLAG_UPDATE_CURRENT
                                | PendingIntent.FLAG_IMMUTABLE);
                AlarmManager alarm = (AlarmManager)
                        activity.getSystemService(Context.ALARM_SERVICE);
                long at = System.currentTimeMillis() + minutes * 60000L;
                if (alarm != null) {
                    try {
                        alarm.setExactAndAllowWhileIdle(
                                AlarmManager.RTC_WAKEUP, at, pending);
                    } catch (Exception e) {
                        alarm.set(AlarmManager.RTC_WAKEUP, at, pending);
                    }
                }
                toast(activity, minutes + "分後に通知します");
            } catch (Exception e) {
                toast(activity, "分数を入力してください");
            }
        });
    }

    private static void widgetEditor(MainActivity activity) {
        String[] kinds = {"検索", "ブックマーク", "履歴", "タブ", "天気",
                "時計", "カレンダー", "メモ", "ダウンロード", "翻訳",
                "読み上げ", "Tor状態", "拡張機能", "テーマ", "ニュース",
                "株価", "音楽"};
        new AlertDialog.Builder(activity)
                .setTitle("ホームウィジェット")
                .setItems(kinds, (dialog, which) -> {
                    FeatureStore.Feature f =
                            FeatureStore.byKey(activity, "wid01");
                    if (f != null) {
                        FeatureStore.setStr(activity, f, kinds[which]);
                    }
                    Intent intent = new Intent(
                            android.appwidget.AppWidgetManager
                                    .ACTION_APPWIDGET_UPDATE);
                    activity.sendBroadcast(intent);
                    toast(activity, "ウィジェットを" + kinds[which]
                            + "にしました。ホーム画面に追加してください");
                })
                .show();
    }

    private static void shortcutList(MainActivity activity) {
        textDialog(activity, "ショートカット一覧",
                "アドレスバー横スワイプ: タブ切替\n"
                        + "アドレスバー長押し: 貼り付けて移動\n"
                        + "サイドバー下のMy: Web操作\n"
                        + "固定ボタン長押し: 固定ボタン設定\n"
                        + "タブ一覧ボタン長押し: 新しいタブ\n"
                        + "Ctrl+Shift+S: サイドバー\n"
                        + "Ctrl+Shift+D: 分割表示\n"
                        + "Ctrl+P: 印刷\n"
                        + "Alt+1〜9: ワークスペース");
    }

    private static void sidebarLayoutTransfer(MainActivity activity) {
        String[] actions = {"書き出し", "読み込み"};
        new AlertDialog.Builder(activity)
                .setTitle("サイドバー配置")
                .setItems(actions, (dialog, which) -> {
                    if (which == 0) {
                        String order = FeatureStore.prefs(activity)
                                .getString("sidebar.order", "");
                        File file = writeExport(activity,
                                "baccus-sidebar.txt", order);
                        toast(activity, file == null ? "保存できませんでした"
                                : "保存しました: " + file.getName());
                    } else {
                        activity.pickImportFile("sidebar");
                    }
                })
                .show();
    }

    private static void proxyInfo(MainActivity activity) {
        boolean tor = MainActivity.torEnabled(activity);
        textDialog(activity, "プロキシ設定",
                "Tor: " + MainActivity.torStatusText(activity)
                        + "\nSOCKS5: " + (tor ? "127.0.0.1:9050" : "未使用")
                        + "\nDNS: " + Dns.modeName(activity));
    }

    private static void printHistory(MainActivity activity) {
        JSONArray list = jsonArray(activity, "print.history");
        StringBuilder text = new StringBuilder();
        for (int i = 0; i < list.length(); i++) {
            JSONObject item = list.optJSONObject(i);
            text.append(new java.util.Date(item.optLong("time")))
                    .append(" ").append(item.optString("title"))
                    .append("\n");
        }
        textDialog(activity, "PDF・印刷履歴",
                text.length() == 0 ? "履歴がありません" : text.toString());
    }

    public static void recordPrint(Context ctx, String title, String url) {
        try {
            JSONArray list = jsonArray(ctx, "print.history");
            JSONObject item = new JSONObject();
            item.put("title", title);
            item.put("url", url);
            item.put("time", System.currentTimeMillis());
            JSONArray next = new JSONArray();
            next.put(item);
            for (int i = 0; i < list.length() && i < 99; i++) {
                next.put(list.opt(i));
            }
            saveJsonArray(ctx, "print.history", next);
        } catch (Exception ignored) {
        }
    }

    private static void shotShare(MainActivity activity) {
        List<File> files = new ArrayList<>();
        for (File file : downloadFiles(activity)) {
            if (file.getName().startsWith("baccus-shot")
                    || file.getName().startsWith("baccus-record")) {
                files.add(file);
            }
        }
        if (files.isEmpty()) {
            activity.screenshotCurrent();
            return;
        }
        File file = files.get(0);
        String[] actions = {"開く", "共有", "編集（切り抜き）", "注釈",
                "モザイク", "GIF化", "圧縮"};
        new AlertDialog.Builder(activity)
                .setTitle(file.getName())
                .setItems(actions, (dialog, which) -> {
                    if (which == 0) activity.openLocalFile(file);
                    else if (which == 1) {
                        shareText(activity, file.getName(),
                                file.getAbsolutePath());
                    } else {
                        activity.editScreenshot(file, actions[which]);
                    }
                })
                .show();
    }

    private static void shotHistory(MainActivity activity) {
        StringBuilder text = new StringBuilder();
        for (File file : downloadFiles(activity)) {
            if (file.getName().startsWith("baccus-shot")
                    || file.getName().startsWith("baccus-record")) {
                text.append(file.getName()).append(" ")
                        .append(Math.max(1, file.length() / 1024))
                        .append(" KB\n");
            }
        }
        textDialog(activity, "撮影履歴",
                text.length() == 0 ? "撮影履歴がありません" : text.toString());
    }

    public static void autoBackup(Context ctx) {
        String mode = FeatureStore.strByKey(ctx, "sync01", "オフ");
        if ("オフ".equals(mode)) return;
        double interval = FeatureStore.numByKey(ctx, "sync11", 24);
        long last = FeatureStore.prefs(ctx).getLong("backup.last", 0);
        if (System.currentTimeMillis() - last < interval * 3600000L) return;
        try {
            File dir = new File(ctx.getFilesDir(), "backup");
            dir.mkdirs();
            File file = new File(dir, "backup-"
                    + System.currentTimeMillis() + ".json");
            FileOutputStream out = new FileOutputStream(file);
            out.write(exportBundle(ctx).toString()
                    .getBytes(StandardCharsets.UTF_8));
            out.close();
            FeatureStore.prefs(ctx).edit()
                    .putLong("backup.last", System.currentTimeMillis())
                    .apply();
            int generations = (int) FeatureStore.numByKey(ctx, "sync10", 7);
            File[] files = dir.listFiles();
            if (files != null && files.length > generations) {
                Arrays.sort(files, (a, b) ->
                        Long.compare(a.lastModified(), b.lastModified()));
                for (int i = 0; i < files.length - generations; i++) {
                    files[i].delete();
                }
            }
        } catch (Exception ignored) {
        }
    }
}
