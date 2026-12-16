package app.kyrokageame.baccus;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.Intent;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Color;
import android.graphics.Matrix;
import android.media.ExifInterface;
import android.net.Uri;
import android.os.Bundle;
import android.text.Editable;
import android.text.TextWatcher;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.inputmethod.InputMethodManager;
import android.view.View;
import android.view.ViewGroup;
import android.widget.EditText;
import android.widget.ImageView;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.SeekBar;
import android.widget.Switch;
import android.widget.TextView;
import android.widget.Toast;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.WebExtension;
import org.mozilla.geckoview.WebExtensionController;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileWriter;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;

public class SettingsActivity extends Activity {
    private LinearLayout content;
    private LinearLayout rootView;
    private String mode = "basic";
    private String query = "";
    private final Set<String> expanded = new HashSet<>();
    private static final int REQUEST_EXT_FILE = 42;
    private static final int REQUEST_USERSCRIPT_FILE = 45;
    private static final int REQUEST_THEME_PHOTO = 46;

    private int dp(float v) {
        return Ui.dp(this, v);
    }

    @Override
    public boolean dispatchTouchEvent(MotionEvent event) {
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN
                && getCurrentFocus() instanceof EditText) {
            View focus = getCurrentFocus();
            int[] location = new int[2];
            focus.getLocationOnScreen(location);
            float x = event.getRawX();
            float y = event.getRawY();
            if (x < location[0] || x >= location[0] + focus.getWidth()
                    || y < location[1]
                    || y >= location[1] + focus.getHeight()) {
                focus.clearFocus();
                InputMethodManager imm = (InputMethodManager)
                        getSystemService(INPUT_METHOD_SERVICE);
                if (imm != null)
                    imm.hideSoftInputFromWindow(focus.getWindowToken(), 0);
            }
        }
        return super.dispatchTouchEvent(event);
    }

    private Ui.Palette palette() {
        return Ui.palette(this);
    }

    private String titleForMode() {
        if ("custom".equals(mode)) return "カスタム機能";
        if ("style".equals(mode)) return "スタイル";
        if ("sidebar".equals(mode)) return "サイドバー項目";
        if ("userscripts".equals(mode)) return "ユーザースクリプト";
        if ("extensions".equals(mode)) return "拡張機能";
        if ("home".equals(mode)) return "ホームページ";
        if ("my".equals(mode)) return "My";
        if ("pinned".equals(mode)) return "固定ボタン";
        return "設定";
    }

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        mode = getIntent().getStringExtra("mode");
        if (mode == null) mode = "basic";
        Ui.migrateSidebar(this);
        Ui.syncBarPositionFromFeature(this);
        Ui.syncTabsLayoutFromFeature(this);
        buildUi();
    }

    @Override
    protected void onResume() {
        super.onResume();
        Ext.noteForeground(this);
        if (content != null) rebuild();
        syncInstalledFromRuntime();
    }

    public void refreshExtensionsUi() {
        runOnUiThread(() -> {
            if (!isFinishing() && content != null) rebuild();
        });
    }

    private void syncInstalledFromRuntime() {
        if (MainActivity.runtimeOrNull() == null) return;
        String before = FeatureStore.prefs(this)
                .getString("extensions.installed", "[]");
        MainActivity.runtimeOrNull().getWebExtensionController().list()
                .accept(list -> {
                    if (list != null) {
                        for (WebExtension extension : list) {
                            if (!extension.isBuiltIn
                                    && !"baccus-inject@kyrokage-ame"
                                            .equals(extension.id)) {
                                Ext.remember(this, extension);
                                Ext.attachDelegates(this, extension);
                            }
                        }
                    }
                    String after = FeatureStore.prefs(this)
                            .getString("extensions.installed", "[]");
                    if (!after.equals(before)
                            && ("basic".equals(mode)
                            || "extensions".equals(mode))) {
                        refreshExtensionsUi();
                    }
                }, error -> {
                });
    }

    private void buildUi() {
        Ui.applyWindow(this);
        Ui.Palette palette = palette();
        LinearLayout root = new LinearLayout(this);
        rootView = root;
        root.setOrientation(LinearLayout.VERTICAL);
        applyPhotoBackground();
        LinearLayout header = new LinearLayout(this);
        header.setOrientation(LinearLayout.HORIZONTAL);
        header.setGravity(Gravity.CENTER_VERTICAL);
        header.setPadding(dp(6), dp(6), dp(16), dp(6));
        Ui.IconView back = Ui.iconButton(this, "back", "戻る", v -> finish());
        header.addView(back, new LinearLayout.LayoutParams(dp(38), dp(38)));
        header.addView(Ui.text(this, titleForMode(), 17, palette.text, true));
        root.addView(header);
        root.addView(Ui.divider(this, 0));
        if ("custom".equals(mode) || "my".equals(mode)
                || "pinned".equals(mode)) {
            EditText search = new EditText(this);
            search.setHint("検索");
            search.setTextSize(15);
            search.setTextColor(palette.text);
            search.setHintTextColor(palette.muted);
            search.setSingleLine(true);
            search.setBackground(Ui.rounded(this, palette.surface2, 10));
            search.setPadding(dp(12), 0, dp(12), 0);
            search.setMinHeight(0);
            search.addTextChangedListener(new TextWatcher() {
                public void beforeTextChanged(CharSequence s, int a, int b,
                                              int c) {
                }
                public void onTextChanged(CharSequence s, int a, int b, int c) {
                    query = s.toString().trim();
                    rebuild();
                }
                public void afterTextChanged(Editable s) {
                }
            });
            LinearLayout.LayoutParams searchParams = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, dp(36));
            searchParams.setMargins(dp(16), dp(8), dp(16), dp(0));
            root.addView(search, searchParams);
        }
        ScrollView scroll = new ScrollView(this);
        content = new LinearLayout(this);
        content.setOrientation(LinearLayout.VERTICAL);
        content.setPadding(dp(16), dp(2), dp(16), dp(24));
        scroll.addView(content);
        root.addView(scroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        setContentView(root);
        rebuild();
    }

    private void refreshUi() {
        buildUi();
    }

    private void applyPhotoBackground() {
        if (rootView == null) return;
        android.graphics.drawable.Drawable photo =
                Ui.photoBackground(this, 0);
        if (photo != null) rootView.setBackground(photo);
        else rootView.setBackgroundColor(palette().bg);
    }

    private void openInBrowser(String url) {
        Intent intent = new Intent(this, MainActivity.class);
        intent.putExtra("url", url);
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP
                | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        startActivity(intent);
        finish();
    }

    private void openMode(String nextMode) {
        Intent intent = new Intent(this, SettingsActivity.class);
        intent.putExtra("mode", nextMode);
        startActivity(intent);
    }

    private LinearLayout card() {
        return Ui.card(this);
    }

    private void addSection(String title, LinearLayout card) {
        if (title != null) content.addView(Ui.sectionHeader(this, title));
        content.addView(card);
    }

    private void rebuild() {
        if (content == null) return;
        content.removeAllViews();
        if ("custom".equals(mode)) rebuildCustom();
        else if ("style".equals(mode)) rebuildStyle();
        else if ("sidebar".equals(mode)) rebuildSidebar();
        else if ("userscripts".equals(mode)) rebuildUserScripts();
        else if ("extensions".equals(mode)) rebuildExtensions();
        else if ("home".equals(mode)) rebuildHome();
        else if ("my".equals(mode)) rebuildMy();
        else if ("pinned".equals(mode)) rebuildPinned();
        else rebuildBasic();
    }

    private void rebuildBasic() {
        LinearLayout privacy = card();
        privacy.addView(toggleRow("onion", "Tor", null,
                FeatureStore.prefs(this).getBoolean("tor.enabled", false),
                checked -> {
                    FeatureStore.prefs(this).edit()
                            .putBoolean("tor.enabled", checked).apply();
                    Dns.applyLive(this);
                    new AlertDialog.Builder(this)
                            .setTitle(checked ? "Tor ON" : "Tor OFF")
                            .setMessage("反映するにはアプリの再起動が必要です。"
                                    + (checked
                                    ? "再起動後、接続済みになるまで"
                                            + "通信を止めます。"
                                    : ""))
                            .setPositiveButton("今すぐ再起動", (dialog, which) -> {
                                Intent intent = getPackageManager()
                                        .getLaunchIntentForPackage(
                                                getPackageName());
                                if (intent != null) {
                                    intent.addFlags(
                                            Intent.FLAG_ACTIVITY_NEW_TASK
                                                    | Intent.FLAG_ACTIVITY_CLEAR_TASK);
                                    startActivity(intent);
                                }
                                finishAffinity();
                                System.exit(0);
                            })
                            .setNegativeButton("あとで", null)
                            .show();
                    rebuild();
                }));
        privacy.addView(Ui.divider(this, 54));
        privacy.addView(toggleRow("script", "JITオフ",
                "ONで新ノーJIT層で実行（再起動後に反映）",
                FeatureStore.prefs(this).getBoolean("jit.disabled", false),
                checked -> {
                    FeatureStore.prefs(this).edit()
                            .putBoolean("jit.disabled", checked).apply();
                    Toast.makeText(this, "アプリ再起動で反映します",
                            Toast.LENGTH_SHORT).show();
                    rebuild();
                }));
        privacy.addView(Ui.divider(this, 54));
        privacy.addView(infoRow("Tor状態",
                MainActivity.torShortStatus(this)));
        addSection("プライバシー", privacy);
        addSection("DNS設定", dnsCard());
        addSection("PDF", pdfCard());
        LinearLayout perf = card();
        perf.addView(toggleRow("eye", "ハードウェア描画",
                "スクロールを滑らかにする（再起動で反映）",
                FeatureStore.prefs(this).getBoolean("perf.hwaccel", true),
                checked -> {
                    FeatureStore.prefs(this).edit()
                            .putBoolean("perf.hwaccel", checked).apply();
                    Toast.makeText(this, "アプリ再起動で反映します",
                            Toast.LENGTH_SHORT).show();
                }));
        for (String key : FeatureStore.PERF_KEYS) {
            FeatureStore.Feature f = FeatureStore.byKey(this, key);
            if (f != null) {
                perf.addView(Ui.divider(this, 16));
                perf.addView(featureRow(f));
            }
        }
        addSection("性能", perf);
        LinearLayout basic = card();
        boolean first = true;
        for (String key : FeatureStore.BASIC_KEYS) {
            FeatureStore.Feature f = FeatureStore.byKey(this, key);
            if (f == null) continue;
            if (!first) basic.addView(Ui.divider(this, 16));
            first = false;
            basic.addView(featureRow(f));
        }
        basic.addView(Ui.divider(this, 16));
        basic.addView(Ui.row(this, "search", "カスタム検索エンジン",
                FeatureStore.prefs(this).getString("search.customTemplate", ""),
                null, true, v -> {
                    android.widget.EditText input = new android.widget.EditText(this);
                    input.setHint("https://example.com/search?q=%s");
                    input.setText(FeatureStore.prefs(this)
                            .getString("search.customTemplate", ""));
                    new AlertDialog.Builder(this)
                            .setTitle("カスタム検索エンジン")
                            .setView(input)
                            .setPositiveButton("保存", (d, w) -> {
                                FeatureStore.prefs(this).edit().putString(
                                    "search.customTemplate",
                                    input.getText().toString().trim()).apply();
                                rebuild();
                            })
                            .setNegativeButton("キャンセル", null)
                            .show();
                }));
        addSection("基本", basic);
        LinearLayout extensions = card();
        extensions.addView(Ui.row(this, "puzzle", "拡張機能",
                installedSummary(), null, true, v -> openMode("extensions")));

        extensions.addView(Ui.divider(this, 54));
        extensions.addView(Ui.row(this, "file", "ファイルから追加",
                ".xpi / .crx / .zip / .baccus-ext", null, true,
                v -> pickExtensionFile()));
        addSection("拡張機能", extensions);
        LinearLayout custom = card();
        custom.addView(Ui.row(this, "widget", "カスタム機能",
                "ジャンル別に全機能を設定", null, true,
                v -> openMode("custom")));
        addSection("カスタム", custom);
        LinearLayout style = card();
        style.addView(Ui.row(this, "brush", "スタイル",
                null, Ui.presetName(this), true, v -> openMode("style")));
        style.addView(Ui.divider(this, 54));
        style.addView(Ui.row(this, "brush", "テーマ",
                null, Ui.themeName(this), true, v -> openMode("style")));
        style.addView(Ui.divider(this, 54));
        style.addView(Ui.row(this, "widget", "アプリアイコン",
                null, Ui.appIconName(this), true, v -> openMode("style")));
        style.addView(Ui.divider(this, 54));
        style.addView(Ui.row(this, "sidebar", "サイドバー項目",
                "表示と並び順", null, true, v -> openMode("sidebar")));
        style.addView(Ui.divider(this, 54));
        style.addView(Ui.row(this, "my", "My",
                "Myの項目", null, true, v -> openMode("my")));
        style.addView(Ui.divider(this, 54));
        style.addView(Ui.row(this, "rss", "固定ボタン",
                "バーの固定ボタン", null, true,
                v -> openMode("pinned")));
        addSection("見た目", style);
        LinearLayout home = card();
        home.addView(Ui.row(this, "home", "ホームページ",
                homeWidgets().length() == 0 ? "ウィジェットなし"
                        : "ウィジェット" + homeWidgets().length() + "件",
                null, true, v -> openMode("home")));
        addSection("ホームページ", home);
        LinearLayout scripts = card();
        scripts.addView(Ui.row(this, "script", "ユーザースクリプト",
                UserScripts.list(this).size() + "件", null, true,
                v -> openMode("userscripts")));
        addSection("スクリプト", scripts);
        LinearLayout engine = card();
        engine.addView(infoRow("Gecko", "162.0"));
        engine.addView(Ui.divider(this, 16));
        engine.addView(infoRow("JIT",
                FeatureStore.prefs(this).getBoolean("jit.disabled", false)
                        ? "オフ（再起動で反映）"
                        : "有効（Baseline / Ion）"));

        engine.addView(Ui.divider(this, 16));
        engine.addView(infoRow("バージョン", "1.0"));
        addSection("エンジン", engine);
        LinearLayout about = card();
        about.addView(Ui.row(this, "globe", "About Baccus",
                "Welcomeページを表示", null, true, v -> {
                    Intent intent = new Intent(this, MainActivity.class);
                    intent.putExtra("action", "welcome");
                    intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP
                            | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                    startActivity(intent);
                    finish();
                }));
        about.addView(Ui.divider(this, 54));
        about.addView(Ui.row(this, "globe", "GitHub", null, null, true,
                v -> openInBrowser("https://github.com/kyrokage-ame/Baccus")));
        addSection("About", about);
    }


    private JSONArray homeWidgets() {
        try {
            String value = FeatureStore.prefs(this)
                    .getString("home.widgets", null);
            if (value != null) return new JSONArray(value);
        } catch (Exception ignored) {
        }
        return new JSONArray();
    }

    private void saveHomeWidgets(JSONArray widgets) {
        FeatureStore.prefs(this).edit()
                .putString("home.widgets", widgets.toString()).apply();
        rebuild();
    }

    private String homeSizeName(String size) {
        if ("wide".equals(size)) return "横長";
        if ("tall".equals(size)) return "縦長";
        if ("wide tall".equals(size)) return "大";
        return "標準";
    }

    private String homeTypeName(String type) {
        if ("site".equals(type)) return "サイト";
        if ("news".equals(type)) return "ニュース";
        return "RSS";
    }

    private void rebuildHome() {
        addSection("ホームページの壁紙",
                themePhotoCard("壁紙を使う", "壁紙を削除"));
        JSONArray widgets = homeWidgets();
        if (widgets.length() == 0) {
            LinearLayout empty = card();
            empty.addView(infoRow("ウィジェット", "まだありません"));
            addSection(null, empty);
        }
        for (int i = 0; i < widgets.length(); i++) {
            JSONObject w = widgets.optJSONObject(i);
            if (w == null) continue;
            final int index = i;
            String type = w.optString("type", "rss");
            String target = "site".equals(type) ? w.optString("url")
                    : w.optString("feed");
            String sub = homeTypeName(type) + "・" + target
                    + ("site".equals(type) ? ""
                    : "・" + w.optInt("count", 10) + "件");
            LinearLayout card = card();
            card.addView(Ui.row(this, "widget",
                    w.optString("title", homeTypeName(type)), sub,
                    null, false, null));
            card.addView(Ui.divider(this, 54));
            card.addView(Ui.row(this, null, "編集", null, null, true,
                    v -> editHomeWidget(index)));
            card.addView(Ui.divider(this, 16));
            card.addView(Ui.row(this, null, "サイズ", null,
                    homeSizeName(w.optString("size")), true, v -> {
                        String[] names = {"標準", "横長", "縦長", "大"};
                        String[] sizes = {"", "wide", "tall", "wide tall"};
                        Ui.dialogItems(this, "サイズ", names, which -> {
                            try {
                                JSONArray next = homeWidgets();
                                next.optJSONObject(index)
                                        .put("size", sizes[which]);
                                saveHomeWidgets(next);
                            } catch (Exception ignored) {
                            }
                        });
                    }));
            card.addView(Ui.divider(this, 16));
            card.addView(Ui.row(this, null, "上へ", null, null, true,
                    v -> moveHomeWidget(index, -1)));
            card.addView(Ui.divider(this, 16));
            card.addView(Ui.row(this, null, "下へ", null, null, true,
                    v -> moveHomeWidget(index, 1)));
            card.addView(Ui.divider(this, 16));
            card.addView(Ui.row(this, "trash", "削除", null, null, true,
                    v -> new AlertDialog.Builder(this)
                            .setTitle("削除しますか？")
                            .setPositiveButton("削除", (dialog, which) -> {
                                JSONArray next = homeWidgets();
                                next.remove(index);
                                saveHomeWidgets(next);
                            })
                            .setNegativeButton("キャンセル", null)
                            .show()));
            addSection(null, card);
        }
        LinearLayout add = card();
        add.addView(Ui.row(this, "plus", "サイトを追加", null, null, true,
                v -> addHomeWidget("site")));
        add.addView(Ui.divider(this, 54));
        add.addView(Ui.row(this, "plus", "RSSを追加", null, null, true,
                v -> addHomeWidget("rss")));
        add.addView(Ui.divider(this, 54));
        add.addView(Ui.row(this, "plus", "ニュースを追加", null, null, true,
                v -> addHomeWidget("news")));
        addSection("追加", add);
    }

    private void moveHomeWidget(int index, int delta) {
        JSONArray widgets = homeWidgets();
        int target = index + delta;
        if (target < 0 || target >= widgets.length()) return;
        try {
            Object value = widgets.get(index);
            widgets.put(index, widgets.get(target));
            widgets.put(target, value);
            saveHomeWidgets(widgets);
        } catch (Exception ignored) {
        }
    }

    private void addHomeWidget(String type) {
        JSONObject w = new JSONObject();
        try {
            w.put("type", type);
            w.put("title", homeTypeName(type));
            w.put("size", "site".equals(type) ? "" : "wide");
            if ("site".equals(type)) {
                w.put("url", "https://");
            } else {
                w.put("feed", "news".equals(type)
                        ? "https://www3.nhk.or.jp/rss/news/cat0.xml"
                        : "https://");
                w.put("count", 10);
            }
        } catch (Exception ignored) {
        }
        editHomeWidgetDialog(w, -1);
    }

    private void editHomeWidget(int index) {
        JSONObject w = homeWidgets().optJSONObject(index);
        if (w != null) editHomeWidgetDialog(w, index);
    }

    private void editHomeWidgetDialog(JSONObject w, int index) {
        String type = w.optString("type", "rss");
        boolean site = "site".equals(type);
        LinearLayout form = new LinearLayout(this);
        form.setOrientation(LinearLayout.VERTICAL);
        form.setPadding(dp(20), dp(8), dp(20), 0);
        EditText title = new EditText(this);
        title.setHint("タイトル");
        title.setSingleLine(true);
        title.setText(w.optString("title"));
        form.addView(title);
        EditText target = new EditText(this);
        target.setHint(site ? "サイトURL"
                : "news".equals(type) ? "ニュースのRSSフィードURL"
                : "RSSフィードURL");
        target.setSingleLine(true);
        target.setText(site ? w.optString("url") : w.optString("feed"));
        form.addView(target);
        EditText count = new EditText(this);
        if (!site) {
            count.setHint("表示件数");
            count.setSingleLine(true);
            count.setInputType(android.text.InputType.TYPE_CLASS_NUMBER);
            count.setText(String.valueOf(w.optInt("count", 10)));
            form.addView(count);
        }
        new AlertDialog.Builder(this)
                .setTitle(homeTypeName(type)
                        + (index < 0 ? "を追加" : "を編集"))
                .setView(form)
                .setPositiveButton("保存", (dialog, which) -> {
                    String value = target.getText().toString().trim();
                    if (value.isEmpty() || "https://".equals(value)) {
                        Toast.makeText(this, "URLを入力してください",
                                Toast.LENGTH_SHORT).show();
                        return;
                    }
                    if (!value.contains("://")) value = "https://" + value;
                    try {
                        JSONArray widgets = homeWidgets();
                        JSONObject next = index >= 0
                                ? widgets.optJSONObject(index) : w;
                        if (next == null) return;
                        String name = title.getText().toString().trim();
                        next.put("title", name.isEmpty()
                                ? homeTypeName(type) : name);
                        next.put(site ? "url" : "feed", value);
                        if (!site) {
                            int parsed = 10;
                            try {
                                parsed = Integer.parseInt(
                                        count.getText().toString().trim());
                            } catch (Exception ignored) {
                            }
                            next.put("count",
                                    Math.max(1, Math.min(30, parsed)));
                        }
                        if (index < 0) widgets.put(next);
                        saveHomeWidgets(widgets);
                    } catch (Exception ignored) {
                    }
                })
                .setNegativeButton("キャンセル", null)
                .show();
    }

    private String installedSummary() {
        int count = installedExtensions().size()
                + Ext.nativeExtensions(this).size();
        return count == 0 ? "まだありません" : count + "件";
    }

    private LinearLayout dnsCard() {
        LinearLayout card = card();
        String modeSub = Dns.torOn(this)
                ? "Tor ONのためDNSはTor経由（この設定は無効）"
                : Dns.modeName(this);
        card.addView(Ui.row(this, null, "DNSの方式", modeSub, null, true, v -> {
            new AlertDialog.Builder(this)
                    .setTitle("DNSの方式")
                    .setItems(Dns.MODE_NAMES, (dialog, which) -> {
                        Dns.save(this, Dns.MODE_IDS[which], null, null);
                        Toast.makeText(this, "DNS設定を反映しました",
                                Toast.LENGTH_SHORT).show();
                        rebuild();
                    })
                    .show();
        }));
        card.addView(Ui.divider(this, 16));
        card.addView(Ui.row(this, null, "DNS over HTTPSプロバイダ",
                Dns.providerName(this)
                        + ("custom".equals(Dns.provider(this)) ? ""
                        : "・" + Dns.dohUrl(this)), null, true, v -> {
            new AlertDialog.Builder(this)
                    .setTitle("DNS over HTTPSプロバイダ")
                    .setItems(Dns.PROVIDER_NAMES, (dialog, which) -> {
                        Dns.save(this, null, Dns.PROVIDER_IDS[which], null);
                        Toast.makeText(this, "DNS設定を反映しました",
                                Toast.LENGTH_SHORT).show();
                        rebuild();
                    })
                    .show();
        }));
        card.addView(Ui.divider(this, 16));
        card.addView(Ui.row(this, null, "カスタムDoH URL",
                Dns.customUrl(this).isEmpty() ? "未設定" : Dns.customUrl(this),
                null, true, v -> {
            EditText input = new EditText(this);
            input.setHint("https://example.com/dns-query");
            input.setSingleLine(true);
            input.setText(Dns.customUrl(this));
            new AlertDialog.Builder(this)
                    .setTitle("カスタムDoH URL")
                    .setView(input)
                    .setPositiveButton("保存", (dialog, which) -> {
                        String value = input.getText().toString().trim();
                        if (!value.startsWith("https://")) {
                            Toast.makeText(this,
                                    "https://で始まるURLを入力してください",
                                    Toast.LENGTH_LONG).show();
                            return;
                        }
                        Dns.save(this, null, "custom", value);
                        Toast.makeText(this, "DNS設定を反映しました",
                                Toast.LENGTH_SHORT).show();
                        rebuild();
                    })
                    .setNegativeButton("キャンセル", null)
                    .show();
        }));
        card.addView(Ui.divider(this, 16));
        String dotHost = Dns.dotHost(this);
        card.addView(Ui.row(this, null, "DNS over TLS",
                dotHost.isEmpty() ? "このプロバイダのDoTホスト名は未登録"
                        : dotHost + "（OSのプライベートDNSで設定）",
                null, true, v -> {
            if (!dotHost.isEmpty()) {
                ClipboardManager clipboard = (ClipboardManager)
                        getSystemService(Context.CLIPBOARD_SERVICE);
                if (clipboard != null) {
                    clipboard.setPrimaryClip(
                            ClipData.newPlainText("DoT host", dotHost));
                }
                Toast.makeText(this, "DoTホスト名をコピーしました",
                        Toast.LENGTH_SHORT).show();
            }
            String[] actions = {"android.settings.PRIVATE_DNS_SETTINGS",
                    android.provider.Settings.ACTION_WIRELESS_SETTINGS,
                    android.provider.Settings.ACTION_SETTINGS};
            for (String action : actions) {
                try {
                    startActivity(new Intent(action));
                    return;
                } catch (Exception ignored) {
                }
            }
        }));
        card.addView(Ui.divider(this, 16));
        card.addView(Ui.row(this, null, "DNSキャッシュをクリア",
                "ネットワークキャッシュも消去します", null, false, v -> {
            Dns.clearCache(this, ok -> runOnUiThread(() ->
                    Toast.makeText(this, ok ? "クリアしました"
                                    : "先にブラウザ画面を開いてください",
                            Toast.LENGTH_SHORT).show()));
        }));
        return card;
    }

    private LinearLayout pdfCard() {
        LinearLayout card = card();
        card.addView(toggleRow(null, "PDFフォームのスクリプト",
                "フォーム入力用（再起動で反映）",
                FeatureStore.prefs(this).getBoolean("pdf.scripting", true),
                checked -> {
                    FeatureStore.prefs(this).edit()
                            .putBoolean("pdf.scripting", checked).apply();
                    Toast.makeText(this, "アプリ再起動で反映します",
                            Toast.LENGTH_SHORT).show();
                }));
        card.addView(Ui.divider(this, 16));
        card.addView(infoRow("注釈・フォーム・保存", "pdf.jsのツールバーから"));
        return card;
    }

    private String torStatus() {
        return MainActivity.torStatusText(this);
    }

    private void rebuildStyle() {
        LinearLayout presets = card();
        for (int i = 0; i < Ui.PRESET_IDS.length; i++) {
            String id = Ui.PRESET_IDS[i];
            presets.addView(checkRow(Ui.PRESET_NAMES[i],
                    id.equals(Ui.presetId(this)), v -> {
                        Ui.applyPreset(this, id);
                        refreshUi();
                    }));
            if (i + 1 < Ui.PRESET_IDS.length) {
                presets.addView(Ui.divider(this, 16));
            }
        }
        addSection("スタイル", presets);
        LinearLayout themes = card();
        for (int i = 0; i < Ui.THEME_IDS.length; i++) {
            String id = Ui.THEME_IDS[i];
            boolean active = id.equals(Ui.themeId(this))
                    && !Ui.photoEnabled(this)
                    && !FeatureStore.prefs(this)
                            .getBoolean("theme.custom", false);
            themes.addView(checkRow(Ui.THEME_NAMES[i], active, v -> {
                Ui.setTheme(this, id);
                refreshUi();
            }));
            if (i + 1 < Ui.THEME_IDS.length) themes.addView(Ui.divider(this, 16));
        }
        addSection("テーマ", themes);
        addSection("テーマ写真",
                themePhotoCard("テーマ写真を使う", "写真を削除"));
        LinearLayout icons = card();
        for (int i = 0; i < Ui.ICON_IDS.length; i++) {
            String id = Ui.ICON_IDS[i];
            icons.addView(checkRow(Ui.ICON_NAMES[i],
                    id.equals(Ui.appIconId(this)), v -> {
                        if (Ui.applyAppIcon(this, id)) {
                            Toast.makeText(this, "アプリアイコンを変更しました",
                                    Toast.LENGTH_SHORT).show();
                        } else {
                            Toast.makeText(this, "変更できませんでした",
                                    Toast.LENGTH_SHORT).show();
                        }
                        rebuild();
                    }));
            if (i + 1 < Ui.ICON_IDS.length) icons.addView(Ui.divider(this, 16));
        }
        addSection("アプリアイコン", icons);
        LinearLayout bar = card();
        String[] positions = {"下", "上", "フローティング"};
        bar.addView(choiceRow("バー位置", Ui.barPositionChoice(this),
                positions, value -> {
                    Ui.setBarPositionChoice(this, value);
                    rebuild();
                }));
        bar.addView(Ui.divider(this, 16));
        bar.addView(sliderRow("バー高さ", Ui.barHeight(this), 38, 56,
                value -> FeatureStore.prefs(this).edit()
                        .putInt("style.barHeight", value).apply()));
        bar.addView(Ui.divider(this, 16));
        bar.addView(sliderRow("角丸", Ui.barCorner(this), 0, 28,
                value -> FeatureStore.prefs(this).edit()
                        .putInt("style.barCorner", value).apply()));
        bar.addView(Ui.divider(this, 16));
        bar.addView(sliderRow("余白", Ui.barMargin(this), 0, 20,
                value -> FeatureStore.prefs(this).edit()
                        .putInt("style.barMargin", value).apply()));
        bar.addView(Ui.divider(this, 16));
        bar.addView(sliderRow("不透明度", Ui.barOpacity(this), 60, 100,
                value -> FeatureStore.prefs(this).edit()
                        .putInt("style.barOpacity", value).apply()));
        bar.addView(Ui.divider(this, 16));
        bar.addView(toggleRow(null, "バーの枠線", null, Ui.barBorder(this),
                checked -> FeatureStore.prefs(this).edit()
                        .putBoolean("style.barBorder", checked).apply()));
        bar.addView(Ui.divider(this, 16));
        bar.addView(toggleRow(null, "タブ一覧ボタン",
                "バーに表示（既定はサイドバーに集約）",
                Ui.toolbarTabsButton(this),
                checked -> Ui.setToolbarTabsButton(this, checked)));
        addSection("バー", bar);
        LinearLayout detail = card();
        detail.addView(sliderRow("アイコンサイズ", Ui.iconSize(this), 18, 28,
                value -> FeatureStore.prefs(this).edit()
                        .putInt("style.iconSize", value).apply()));
        detail.addView(Ui.divider(this, 16));
        String[] strokes = {"細い", "標準", "太い"};
        float stroke = Ui.iconStroke(this);
        String strokeName = stroke < 1.25f ? "細い"
                : stroke > 1.75f ? "太い" : "標準";
        detail.addView(choiceRow("アイコンの線", strokeName, strokes,
                value -> {
                    float next = "細い".equals(value) ? 1.0f
                            : "太い".equals(value) ? 2.0f : 1.5f;
                    FeatureStore.prefs(this).edit()
                            .putFloat("style.iconStroke", next).apply();
                    refreshUi();
                }));
        detail.addView(Ui.divider(this, 16));
        String[] densities = {"コンパクト", "標準", "大きめ"};
        int density = FeatureStore.prefs(this).getInt("style.density", 1);
        detail.addView(choiceRow("密度", densities[density], densities,
                value -> {
                    int next = "コンパクト".equals(value) ? 0
                            : "大きめ".equals(value) ? 2 : 1;
                    FeatureStore.prefs(this).edit()
                            .putInt("style.density", next).apply();
                    refreshUi();
                }));
        detail.addView(Ui.divider(this, 16));
        detail.addView(accentRow());
        addSection("細かい調整", detail);
        List<UserScripts.Template> templates =
                UserScripts.templates(this, "styles");
        if (!templates.isEmpty()) {
            LinearLayout templateCard = card();
            for (int i = 0; i < templates.size(); i++) {
                UserScripts.Template template = templates.get(i);
                templateCard.addView(Ui.row(this, "palette", template.name,
                        null, null, false, v -> applyStyleTemplate(template)));
                if (i + 1 < templates.size()) {
                    templateCard.addView(Ui.divider(this, 54));
                }
            }
            addSection("スタイルテンプレート", templateCard);
        }
    }

    private LinearLayout themePhotoCard(String toggleLabel,
            String deleteLabel) {
        LinearLayout card = card();
        boolean has = Ui.hasPhoto(this);
        if (has) {
            BitmapFactory.Options opts = new BitmapFactory.Options();
            opts.inSampleSize = 4;
            Bitmap preview = BitmapFactory.decodeFile(
                    Ui.photoFile(this).getAbsolutePath(), opts);
            if (preview != null) {
                ImageView image = new ImageView(this);
                image.setImageBitmap(preview);
                image.setScaleType(ImageView.ScaleType.CENTER_CROP);
                image.setBackground(Ui.rounded(this, palette().surface2, 12));
                image.setClipToOutline(true);
                LinearLayout.LayoutParams params =
                        new LinearLayout.LayoutParams(
                                ViewGroup.LayoutParams.MATCH_PARENT, dp(150));
                params.setMargins(dp(16), dp(12), dp(16), dp(4));
                card.addView(image, params);
            }
        }
        card.addView(Ui.row(this, "palette", "写真を選ぶ", null,
                has ? "設定済み" : null, true, v -> pickThemePhoto()));
        card.addView(Ui.divider(this, 54));
        card.addView(toggleRow(null, toggleLabel, null,
                Ui.photoEnabled(this), checked -> {
                    if (checked && !Ui.hasPhoto(this)) {
                        Toast.makeText(this, "先に写真を選んでください",
                                Toast.LENGTH_SHORT).show();
                        rebuild();
                        return;
                    }
                    Ui.setPhotoEnabled(this, checked);
                    refreshUi();
                }));
        if (has) {
            card.addView(Ui.divider(this, 16));
            card.addView(sliderRow("オーバーレイ", Ui.photoOverlay(this),
                    0, 80, value -> {
                        FeatureStore.prefs(this).edit()
                                .putInt("theme.photoOverlay", value).apply();
                        applyPhotoBackground();
                    }));
            card.addView(Ui.divider(this, 16));
            card.addView(sliderRow("ぼかし", Ui.photoBlur(this), 0, 24,
                    value -> {
                        FeatureStore.prefs(this).edit()
                                .putInt("theme.photoBlur", value).apply();
                        applyPhotoBackground();
                    }));
            card.addView(Ui.divider(this, 16));
            card.addView(sliderRow("明るさ", Ui.photoBrightness(this),
                    -50, 50, value -> {
                        FeatureStore.prefs(this).edit()
                                .putInt("theme.photoBrightness", value)
                                .apply();
                        applyPhotoBackground();
                    }));
            card.addView(Ui.divider(this, 16));
            card.addView(Ui.row(this, "trash", deleteLabel, null, null,
                    false, v -> {
                        Ui.clearPhoto(this);
                        refreshUi();
                    }));
        }
        return card;
    }

    private void pickThemePhoto() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("image/*");
        startActivityForResult(intent, REQUEST_THEME_PHOTO);
    }

    private void saveThemePhoto(Uri uri) {
        new Thread(() -> {
            boolean ok = false;
            try {
                BitmapFactory.Options bounds = new BitmapFactory.Options();
                bounds.inJustDecodeBounds = true;
                InputStream in = getContentResolver().openInputStream(uri);
                BitmapFactory.decodeStream(in, null, bounds);
                if (in != null) in.close();
                int sample = 1;
                while (Math.max(bounds.outWidth, bounds.outHeight)
                        / (sample * 2) >= 1080) {
                    sample *= 2;
                }
                BitmapFactory.Options opts = new BitmapFactory.Options();
                opts.inSampleSize = sample;
                in = getContentResolver().openInputStream(uri);
                Bitmap bitmap = BitmapFactory.decodeStream(in, null, opts);
                if (in != null) in.close();
                if (bitmap != null) {
                    int orientation = ExifInterface.ORIENTATION_NORMAL;
                    try {
                        in = getContentResolver().openInputStream(uri);
                        if (in != null) {
                            orientation = new ExifInterface(in).getAttributeInt(
                                    ExifInterface.TAG_ORIENTATION,
                                    ExifInterface.ORIENTATION_NORMAL);
                            in.close();
                        }
                    } catch (Exception ignored) {
                    }
                    Matrix matrix = new Matrix();
                    if (orientation
                            == ExifInterface.ORIENTATION_ROTATE_90) {
                        matrix.postRotate(90);
                    } else if (orientation
                            == ExifInterface.ORIENTATION_ROTATE_180) {
                        matrix.postRotate(180);
                    } else if (orientation
                            == ExifInterface.ORIENTATION_ROTATE_270) {
                        matrix.postRotate(270);
                    } else if (orientation
                            == ExifInterface.ORIENTATION_FLIP_HORIZONTAL) {
                        matrix.postScale(-1, 1);
                    } else if (orientation
                            == ExifInterface.ORIENTATION_FLIP_VERTICAL) {
                        matrix.postScale(1, -1);
                    }
                    if (!matrix.isIdentity()) {
                        bitmap = Bitmap.createBitmap(bitmap, 0, 0,
                                bitmap.getWidth(), bitmap.getHeight(),
                                matrix, true);
                    }
                    int longest = Math.max(bitmap.getWidth(),
                            bitmap.getHeight());
                    if (longest > 1080) {
                        float scale = 1080f / longest;
                        bitmap = Bitmap.createScaledBitmap(bitmap,
                                Math.max(1, Math.round(
                                        bitmap.getWidth() * scale)),
                                Math.max(1, Math.round(
                                        bitmap.getHeight() * scale)), true);
                    }
                    ok = Ui.savePhoto(this, bitmap);
                }
            } catch (Exception ignored) {
            }
            final boolean saved = ok;
            runOnUiThread(() -> {
                Toast.makeText(this, saved ? "壁紙を設定しました"
                                : "写真を読み込めませんでした",
                        Toast.LENGTH_SHORT).show();
                if (saved) refreshUi();
            });
        }, "baccus-theme-photo").start();
    }

    private void applyStyleTemplate(UserScripts.Template template) {
        String text = UserScripts.assetText(this,
                "templates/" + template.file);
        if (text == null) {
            Toast.makeText(this, "テンプレートを読み込めませんでした",
                    Toast.LENGTH_SHORT).show();
            return;
        }
        try {
            Ext.applyTheme(this, new JSONObject(text));
            Toast.makeText(this, "適用しました: " + template.name,
                    Toast.LENGTH_SHORT).show();
            refreshUi();
        } catch (Exception e) {
            Toast.makeText(this, "適用できませんでした", Toast.LENGTH_SHORT).show();
        }
    }

    private View accentRow() {
        String[] names = {"テーマ標準", "青", "黒", "緑", "オレンジ", "紫",
                "ピンク", "赤"};
        int[] colors = {0, Color.rgb(0, 122, 255), Color.rgb(17, 17, 20),
                Color.rgb(52, 199, 89), Color.rgb(255, 149, 0),
                Color.rgb(175, 82, 222), Color.rgb(255, 45, 85),
                Color.rgb(255, 59, 48)};
        int current = FeatureStore.prefs(this).getInt("style.accent", 0);
        String currentName = names[0];
        for (int i = 0; i < colors.length; i++) {
            if (colors[i] == current) currentName = names[i];
        }
        return choiceRow("アクセントカラー", currentName, names, value -> {
            for (int i = 0; i < names.length; i++) {
                if (names[i].equals(value)) {
                    FeatureStore.prefs(this).edit()
                            .putInt("style.accent", colors[i]).apply();
                }
            }
            refreshUi();
        });
    }

    private void rebuildSidebar() {
        LinearLayout card = card();
        List<String> order = Ui.sidebarOrder(this);
        for (int i = 0; i < order.size(); i++) {
            String id = order.get(i);
            LinearLayout row = new LinearLayout(this);
            row.setOrientation(LinearLayout.HORIZONTAL);
            row.setGravity(Gravity.CENTER_VERTICAL);
            row.setPadding(dp(16), dp(4), dp(8), dp(4));
            row.setMinimumHeight(dp(Ui.rowHeight(this)));
            Ui.IconView icon = new Ui.IconView(this, Ui.sidebarIcon(id),
                    palette().accent);
            LinearLayout.LayoutParams iconParams =
                    new LinearLayout.LayoutParams(dp(26), dp(26));
            iconParams.rightMargin = dp(12);
            row.addView(icon, iconParams);
            row.addView(Ui.text(this, Ui.sidebarName(this, id), 15,
                    palette().text, false), new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            Ui.IconView up = Ui.iconButton(this, "chevronUp", "上へ", v -> {
                Ui.moveSidebarItem(this, id, -1);
                rebuild();
            });
            up.setIconColor(palette().muted);
            up.setAlpha(i == 0 ? 0.3f : 1f);
            row.addView(up, new LinearLayout.LayoutParams(dp(34), dp(38)));
            Ui.IconView down = Ui.iconButton(this, "chevronDown", "下へ",
                    v -> {
                        Ui.moveSidebarItem(this, id, 1);
                        rebuild();
                    });
            down.setIconColor(palette().muted);
            down.setAlpha(i + 1 == order.size() ? 0.3f : 1f);
            row.addView(down, new LinearLayout.LayoutParams(dp(34), dp(38)));
            Switch sw = Ui.toggle(this, Ui.sidebarEnabled(this, id));
            sw.setOnCheckedChangeListener((button, value) ->
                    Ui.setSidebarEnabled(this, id, value));
            row.addView(sw);
            card.addView(row);
            if (i + 1 < order.size()) card.addView(Ui.divider(this, 54));
        }
        addSection("サイドバー項目", card);
        LinearLayout addCard = card();
        List<String> available = new ArrayList<>();
        for (String key : FeatureActions.sidebarActionKeys(this)) {
            if (!order.contains("act:" + key)) available.add(key);
        }
        addCard.addView(Ui.row(this, "plus", "操作を追加",
                available.size() + "件", null, true, v -> {
                    String[] names = new String[available.size()];
                    for (int i = 0; i < available.size(); i++) {
                        String key = available.get(i);
                        String title = FeatureActions.titleFor(key);
                        if (title == null) {
                            FeatureStore.Feature f =
                                    FeatureStore.byKey(this, key);
                            title = f == null ? key : f.title;
                        }
                        names[i] = title;
                    }
                    new AlertDialog.Builder(this)
                            .setTitle("サイドバーに追加")
                            .setItems(names, (dialog, which) -> {
                                Ui.setSidebarEnabled(this,
                                        "act:" + available.get(which), true);
                                rebuild();
                            })
                            .show();
                }));
        addSection("追加できる操作", addCard);
        TextView note = Ui.text(this,
                "Myはサイドバーの一番下に固定です。設定はMyの中にもあります。",
                13, palette().muted, false);
        note.setPadding(dp(20), dp(12), dp(20), 0);
        content.addView(note);
    }


    private JSONArray copyItems(JSONArray items) {
        try {
            return new JSONArray(items.toString());
        } catch (Exception e) {
            return new JSONArray();
        }
    }

    private void saveItems(boolean pinned, JSONArray items) {
        if (pinned) Ui.savePinnedItems(this, items);
        else Ui.saveMyItems(this, items);
        rebuild();
    }

    private View itemEditRow(boolean pinned, JSONArray items, int index) {
        JSONObject item = items.optJSONObject(index);
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(16), dp(4), dp(8), dp(4));
        row.setMinimumHeight(dp(Ui.rowHeight(this)));
        Ui.IconView icon = new Ui.IconView(this, Ui.itemIcon(item),
                palette().accent);
        LinearLayout.LayoutParams iconParams =
                new LinearLayout.LayoutParams(dp(26), dp(26));
        iconParams.rightMargin = dp(12);
        row.addView(icon, iconParams);
        LinearLayout texts = new LinearLayout(this);
        texts.setOrientation(LinearLayout.VERTICAL);
        TextView title = Ui.text(this, Ui.itemTitle(this, item), 15,
                palette().text, false);
        title.setSingleLine(true);
        title.setEllipsize(android.text.TextUtils.TruncateAt.END);
        texts.addView(title);
        String sub = Ui.itemCategory(this, item);
        if ("site".equals(Ui.itemKind(item))
                || "rss".equals(Ui.itemKind(item))) {
            sub = sub + "・" + Ui.itemUrl(item);
        }
        TextView subView = Ui.text(this, sub, 12, palette().muted, false);
        subView.setSingleLine(true);
        subView.setEllipsize(android.text.TextUtils.TruncateAt.END);
        texts.addView(subView);
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        Ui.IconView up = Ui.iconButton(this, "chevronUp", "上へ", v -> {
            if (index <= 0) return;
            JSONArray next = copyItems(items);
            try {
                Object value = next.get(index);
                next.put(index, next.get(index - 1));
                next.put(index - 1, value);
            } catch (Exception ignored) {
            }
            saveItems(pinned, next);
        });
        up.setIconColor(palette().muted);
        up.setAlpha(index == 0 ? 0.3f : 1f);
        row.addView(up, new LinearLayout.LayoutParams(dp(34), dp(38)));
        Ui.IconView down = Ui.iconButton(this, "chevronDown", "下へ", v -> {
            if (index + 1 >= items.length()) return;
            JSONArray next = copyItems(items);
            try {
                Object value = next.get(index);
                next.put(index, next.get(index + 1));
                next.put(index + 1, value);
            } catch (Exception ignored) {
            }
            saveItems(pinned, next);
        });
        down.setIconColor(palette().muted);
        down.setAlpha(index + 1 == items.length() ? 0.3f : 1f);
        row.addView(down, new LinearLayout.LayoutParams(dp(34), dp(38)));
        if ("site".equals(Ui.itemKind(item))
                || "rss".equals(Ui.itemKind(item))) {
            Ui.IconView edit = Ui.iconButton(this, "edit", "編集", v -> {
                EditText titleInput = new EditText(this);
                titleInput.setText(item.optString("t", ""));
                titleInput.setHint("名前");
                titleInput.setSingleLine(true);
                new AlertDialog.Builder(this)
                        .setTitle("名前")
                        .setView(titleInput)
                        .setPositiveButton("次へ", (dialog, which) -> {
                            EditText urlInput = new EditText(this);
                            urlInput.setText(Ui.itemUrl(item));
                            urlInput.setHint("URL");
                            urlInput.setSingleLine(true);
                            new AlertDialog.Builder(this)
                                    .setTitle("URL")
                                    .setView(urlInput)
                                    .setPositiveButton("保存", (d, w) -> {
                                        String url = urlInput.getText()
                                                .toString().trim();
                                        if (url.isEmpty()) return;
                                        if (!url.contains("://")) {
                                            url = "https://" + url;
                                        }
                                        JSONArray next = copyItems(items);
                                        try {
                                            next.put(index, Ui.linkItem(
                                                    Ui.itemKind(item),
                                                    titleInput.getText()
                                                            .toString()
                                                            .trim(),
                                                    url));
                                        } catch (Exception ignored) {
                                        }
                                        saveItems(pinned, next);
                                    })
                                    .setNegativeButton("キャンセル", null)
                                    .show();
                        })
                        .setNegativeButton("キャンセル", null)
                        .show();
            });
            edit.setIconColor(palette().muted);
            row.addView(edit, new LinearLayout.LayoutParams(dp(34), dp(38)));
        }
        Ui.IconView remove = Ui.iconButton(this, "trash", "削除", v -> {
            JSONArray next = new JSONArray();
            for (int i = 0; i < items.length(); i++) {
                if (i != index) next.put(items.optJSONObject(i));
            }
            saveItems(pinned, next);
        });
        remove.setIconColor(palette().muted);
        row.addView(remove, new LinearLayout.LayoutParams(dp(34), dp(38)));
        return row;
    }

    private List<JSONObject> itemCandidates(JSONArray current) {
        List<JSONObject> out = new ArrayList<>();
        List<JSONObject> all = new ArrayList<>();
        for (String id : Ui.SIDEBAR_IDS) all.add(Ui.item("sec", id));
        all.add(Ui.item("sec", "my"));
        all.add(Ui.item("act", "net17"));
        for (String key : FeatureActions.sidebarActionKeys(this)) {
            all.add(Ui.item("act", key));
        }
        String q = query == null ? "" : query.trim().toLowerCase();
        for (JSONObject candidate : all) {
            boolean exists = false;
            for (int i = 0; i < current.length(); i++) {
                if (Ui.sameItem(candidate, current.optJSONObject(i))) {
                    exists = true;
                    break;
                }
            }
            if (exists) continue;
            String hay = (Ui.itemCategory(this, candidate)
                    + Ui.itemTitle(this, candidate)
                    + Ui.itemValue(candidate)).toLowerCase();
            if (!q.isEmpty() && !hay.contains(q)) continue;
            out.add(candidate);
        }
        return out;
    }

    private void addItemPicker(boolean pinned) {
        JSONArray current = pinned ? Ui.pinnedItems(this) : Ui.myItems(this);
        if (pinned && current.length() >= 4) {
            Toast.makeText(this, "固定ボタンは4件までです",
                    Toast.LENGTH_SHORT).show();
            return;
        }
        List<JSONObject> candidates = itemCandidates(current);
        if (candidates.isEmpty()) {
            Toast.makeText(this, "追加できる項目はありません",
                    Toast.LENGTH_SHORT).show();
            return;
        }
        String[] names = new String[candidates.size()];
        for (int i = 0; i < candidates.size(); i++) {
            JSONObject candidate = candidates.get(i);
            names[i] = Ui.itemTitle(this, candidate) + "（"
                    + Ui.itemCategory(this, candidate) + "）";
        }
        new AlertDialog.Builder(this)
                .setTitle(pinned ? "固定ボタンに追加" : "Myに追加")
                .setItems(names, (dialog, which) -> {
                    JSONArray next = copyItems(current);
                    next.put(candidates.get(which));
                    saveItems(pinned, next);
                })
                .show();
    }

    private void addLinkItem(boolean pinned, String kind) {
        JSONArray current = pinned ? Ui.pinnedItems(this) : Ui.myItems(this);
        if (pinned && current.length() >= 4) {
            Toast.makeText(this, "固定ボタンは4件までです",
                    Toast.LENGTH_SHORT).show();
            return;
        }
        EditText titleInput = new EditText(this);
        titleInput.setHint("名前");
        titleInput.setSingleLine(true);
        new AlertDialog.Builder(this)
                .setTitle("rss".equals(kind) ? "RSSを追加" : "サイトを追加")
                .setView(titleInput)
                .setPositiveButton("次へ", (dialog, which) -> {
                    String title = titleInput.getText().toString().trim();
                    EditText urlInput = new EditText(this);
                    urlInput.setHint("rss".equals(kind)
                            ? "RSSフィードURL" : "サイトURL");
                    urlInput.setText("https://");
                    urlInput.setSingleLine(true);
                    new AlertDialog.Builder(this)
                            .setTitle("rss".equals(kind)
                                    ? "RSSフィードURL" : "サイトURL")
                            .setView(urlInput)
                            .setPositiveButton("追加", (d, w) -> {
                                String url = urlInput.getText()
                                        .toString().trim();
                                if (url.isEmpty()
                                        || "https://".equals(url)) return;
                                if (!url.contains("://")) {
                                    url = "https://" + url;
                                }
                                JSONArray next = copyItems(current);
                                next.put(Ui.linkItem(kind,
                                        title.isEmpty()
                                                ? ("rss".equals(kind)
                                                        ? "RSS" : url)
                                                : title, url));
                                saveItems(pinned, next);
                            })
                            .setNegativeButton("キャンセル", null)
                            .show();
                })
                .setNegativeButton("キャンセル", null)
                .show();
    }

    private void itemEditorCard(boolean pinned) {
        JSONArray items = pinned ? Ui.pinnedItems(this) : Ui.myItems(this);
        String q = query == null ? "" : query.trim().toLowerCase();
        if (pinned) {
            LinearLayout visible = card();
            visible.addView(toggleRow("my", "固定ボタンを表示",
                    "オフでバーの固定ボタンを全部隠す",
                    Ui.pinnedVisible(this), checked -> {
                        Ui.setPinnedVisible(this, checked);
                        rebuild();
                    }));
            addSection("固定ボタン", visible);
        }
        LinearLayout card = card();
        if (items.length() == 0) {
            card.addView(infoRow(pinned ? "固定ボタン" : "My",
                    "まだありません"));
        }
        boolean firstRow = true;
        String lastCategory = null;
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String hay = (Ui.itemCategory(this, item)
                    + Ui.itemTitle(this, item)
                    + Ui.itemUrl(item)).toLowerCase();
            if (!q.isEmpty() && !hay.contains(q)) continue;
            String category = Ui.itemCategory(this, item);
            if (q.isEmpty() && !pinned
                    && !category.equals(lastCategory)) {
                if (!firstRow) card.addView(Ui.divider(this, 16));
                boolean expandedGroup =
                        expanded.contains("my:" + category);
                card.addView(Ui.row(this,
                        expandedGroup ? "chevronUp" : "chevronDown",
                        category, null, expandedGroup ? "開" : "閉", true,
                        v -> {
                            if (expanded.contains("my:" + category)) {
                                expanded.remove("my:" + category);
                            } else {
                                expanded.add("my:" + category);
                            }
                            rebuild();
                        }));
                firstRow = false;
                lastCategory = category;
                if (!expandedGroup) {
                    int j = i;
                    while (j + 1 < items.length()
                            && category.equals(Ui.itemCategory(this,
                                    items.optJSONObject(j + 1)))) {
                        j++;
                    }
                    i = j;
                    continue;
                }
            }
            if (!firstRow) card.addView(Ui.divider(this, 54));
            firstRow = false;
            card.addView(itemEditRow(pinned, items, i));
        }
        if (firstRow && items.length() > 0) {
            card.addView(infoRow("検索結果", "ありません"));
        }
        addSection(pinned ? "バーの固定ボタン（最大4件）"
                : "Myの項目（" + items.length() + "件）", card);
        LinearLayout add = card();
        add.addView(Ui.row(this, "plus", "機能・タブ一覧などを追加",
                "Web操作、タブ一覧、サイドバー項目", null, true,
                v -> addItemPicker(pinned)));
        add.addView(Ui.divider(this, 54));
        add.addView(Ui.row(this, "globe", "サイトを追加", null, null,
                true, v -> addLinkItem(pinned, "site")));
        add.addView(Ui.divider(this, 54));
        add.addView(Ui.row(this, "rss", "RSSを追加", null, null,
                true, v -> addLinkItem(pinned, "rss")));
        if (!pinned) {
            add.addView(Ui.divider(this, 54));
            add.addView(Ui.row(this, "reload", "初期に戻す",
                    "TorとWeb操作を全部戻す", null, false, v ->
                            new AlertDialog.Builder(this)
                                    .setTitle("初期に戻す")
                                    .setMessage("Myの項目を初期状態に戻します。")
                                    .setPositiveButton("戻す", (d, w) ->
                                            saveItems(false,
                                                    Ui.defaultMyItems()))
                                    .setNegativeButton("キャンセル", null)
                                    .show()));
        }
        addSection(pinned ? "固定ボタンに追加" : "Myに追加", add);
    }

    private void rebuildMy() {
        itemEditorCard(false);
    }

    private void rebuildPinned() {
        itemEditorCard(true);
    }

    private void rebuildUserScripts() {
        List<UserScripts.Script> scripts = UserScripts.list(this);
        if (!scripts.isEmpty()) {
            LinearLayout card = card();
            for (int i = 0; i < scripts.size(); i++) {
                UserScripts.Script script = scripts.get(i);
                LinearLayout row = new LinearLayout(this);
                row.setOrientation(LinearLayout.HORIZONTAL);
                row.setGravity(Gravity.CENTER_VERTICAL);
                row.setPadding(dp(16), dp(6), dp(12), dp(6));
                row.setMinimumHeight(dp(Ui.rowHeight(this)));
                LinearLayout texts = new LinearLayout(this);
                texts.setOrientation(LinearLayout.VERTICAL);
                TextView name = Ui.text(this, script.name, 15,
                        palette().text, false);
                name.setSingleLine(true);
                name.setEllipsize(android.text.TextUtils.TruncateAt.END);
                texts.addView(name);
                TextView match = Ui.text(this, script.match, 12,
                        palette().muted, false);
                match.setSingleLine(true);
                match.setEllipsize(android.text.TextUtils.TruncateAt.END);
                texts.addView(match);
                row.addView(texts, new LinearLayout.LayoutParams(0,
                        ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
                Switch sw = Ui.toggle(this, script.enabled);
                sw.setOnCheckedChangeListener((button, value) -> {
                    script.enabled = value;
                    UserScripts.update(this, script);
                });
                row.addView(sw);
                row.setOnClickListener(v -> editUserScript(script));
                card.addView(row);
                if (i + 1 < scripts.size()) card.addView(Ui.divider(this, 16));
            }
            addSection("インストール済み", card);
        }
        LinearLayout actions = card();
        actions.addView(Ui.row(this, "plus", "新規作成", null, null, true,
                v -> editUserScript(null)));
        actions.addView(Ui.divider(this, 54));
        actions.addView(Ui.row(this, "file", "ファイルから追加",
                ".user.js / .js", null, true, v -> pickUserScriptFile()));
        addSection("追加", actions);
        List<UserScripts.Template> templates =
                UserScripts.templates(this, "userscripts");
        if (!templates.isEmpty()) {
            LinearLayout templateCard = card();
            for (int i = 0; i < templates.size(); i++) {
                UserScripts.Template template = templates.get(i);
                templateCard.addView(Ui.row(this, "script", template.name,
                        null, "追加", false, v -> {
                            UserScripts.Script added =
                                    UserScripts.addTemplate(this, template);
                            Toast.makeText(this, added == null
                                            ? "追加できませんでした"
                                            : "追加しました: " + added.name,
                                    Toast.LENGTH_SHORT).show();
                            rebuild();
                        }));
                if (i + 1 < templates.size()) {
                    templateCard.addView(Ui.divider(this, 54));
                }
            }
            addSection("テンプレート", templateCard);
        }
    }

    private void editUserScript(UserScripts.Script existing) {
        LinearLayout form = new LinearLayout(this);
        form.setOrientation(LinearLayout.VERTICAL);
        form.setPadding(dp(20), dp(8), dp(20), 0);
        EditText name = new EditText(this);
        name.setHint("名前");
        name.setSingleLine(true);
        if (existing != null) name.setText(existing.name);
        form.addView(name);
        EditText match = new EditText(this);
        match.setHint("*://*/*");
        match.setSingleLine(true);
        if (existing != null) match.setText(existing.match);
        form.addView(match);
        EditText code = new EditText(this);
        code.setHint("JavaScript");
        code.setMinLines(8);
        code.setGravity(Gravity.TOP);
        if (existing != null) code.setText(existing.code);
        form.addView(code);
        AlertDialog.Builder builder = new AlertDialog.Builder(this)
                .setTitle(existing == null
                        ? "ユーザースクリプトを追加" : existing.name)
                .setView(form)
                .setPositiveButton("保存", (dialog, which) -> {
                    String codeText = code.getText().toString();
                    if (codeText.trim().isEmpty()) {
                        Toast.makeText(this, "コードが空です",
                                Toast.LENGTH_SHORT).show();
                        return;
                    }
                    if (existing == null) {
                        UserScripts.add(this, name.getText().toString(),
                                match.getText().toString(), codeText);
                    } else {
                        existing.name = name.getText().toString().trim()
                                .isEmpty() ? existing.name
                                : name.getText().toString().trim();
                        existing.match = match.getText().toString().trim()
                                .isEmpty() ? "*://*/*"
                                : match.getText().toString().trim();
                        existing.code = codeText;
                        UserScripts.update(this, existing);
                    }
                    rebuild();
                })
                .setNegativeButton("キャンセル", null);
        if (existing != null) {
            builder.setNeutralButton("削除", (dialog, which) -> {
                UserScripts.remove(this, existing.id);
                rebuild();
            });
        }
        builder.show();
    }

    private void pickUserScriptFile() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        startActivityForResult(intent, REQUEST_USERSCRIPT_FILE);
    }

    private void rebuildExtensions() {
        List<String[]> installed = installedExtensions();
        List<String[]> nativeList = Ext.nativeExtensions(this);
        if (installed.isEmpty() && nativeList.isEmpty()) {
            LinearLayout empty = card();
            empty.addView(infoRow("インストール済み", "まだありません"));
            addSection("拡張機能", empty);
        } else {
            LinearLayout card = card();
            boolean first = true;
            for (String[] ext : installed) {
                if (!first) card.addView(Ui.divider(this, 54));
                first = false;
                LinearLayout extRow = Ui.row(this, "puzzle", ext[1],
                        ext[2] + ("true".equals(ext[3]) ? "・有効" : "・無効")
                                + "・タップで設定、長押しで管理",
                        null, true, v -> openExtensionById(ext[0]));
                extRow.setOnLongClickListener(v -> {
                    extensionActionsById(ext[0], ext[1]);
                    return true;
                });
                card.addView(extRow);
            }
            for (String[] ext : nativeList) {
                if (!first) card.addView(Ui.divider(this, 54));
                first = false;
                String id = ext[0];
                boolean enabled = "true".equals(ext[4]);
                LinearLayout row = new LinearLayout(this);
                row.setOrientation(LinearLayout.HORIZONTAL);
                row.setGravity(Gravity.CENTER_VERTICAL);
                row.setPadding(dp(16), dp(6), dp(12), dp(6));
                row.setMinimumHeight(dp(Ui.rowHeight(this)));
                Ui.IconView icon = new Ui.IconView(this, "puzzle",
                        palette().accent);
                LinearLayout.LayoutParams iconParams =
                        new LinearLayout.LayoutParams(dp(26), dp(26));
                iconParams.rightMargin = dp(12);
                row.addView(icon, iconParams);
                LinearLayout texts = new LinearLayout(this);
                texts.setOrientation(LinearLayout.VERTICAL);
                texts.addView(Ui.text(this, ext[1], 15, palette().text,
                        false));
                texts.addView(Ui.text(this, ext[3] + "・" + ext[2], 12,
                        palette().muted, false));
                row.addView(texts, new LinearLayout.LayoutParams(0,
                        ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
                Switch sw = Ui.toggle(this, enabled);
                sw.setOnCheckedChangeListener((button, value) -> {
                    Ext.setNativeEnabled(this, id, value);
                    refreshUi();
                });
                row.addView(sw);
                Ui.IconView trash = Ui.iconButton(this, "trash", "削除", v -> {
                    Ext.removeNative(this, id);
                    refreshUi();
                });
                trash.setIconColor(palette().muted);
                row.addView(trash, new LinearLayout.LayoutParams(
                        dp(34), dp(38)));
                card.addView(row);
            }
            addSection("インストール済み", card);
        }
        LinearLayout actions = card();
        actions.addView(Ui.row(this, "file", "ファイルから追加",
                ".xpi / .crx / .zip / .baccus-ext", null, true,
                v -> pickExtensionFile()));
        addSection("追加", actions);
    }

    private void openExtensionById(String id) {
        if (MainActivity.runtimeOrNull() == null) {
            Toast.makeText(this, "先にブラウザ画面を開いてください",
                    Toast.LENGTH_LONG).show();
            return;
        }
        MainActivity.runtimeOrNull().getWebExtensionController().list()
                .accept(list -> runOnUiThread(() -> {
                    WebExtension target = null;
                    if (list != null) {
                        for (WebExtension e : list) {
                            if (id.equals(e.id)) target = e;
                        }
                    }
                    if (target == null) {
                        Ext.showError(this, "拡張機能が見つかりません",
                                "一覧を更新しました。もう一度追加してください。");
                        Ext.forget(this, id);
                        rebuild();
                        return;
                    }
                    Ext.remember(this, target);
                    Ext.attachDelegates(this, target);
                    if (Ext.openExtensionPage(this, target, false)) return;
                    if (Ext.openExtensionPage(this, target, true)) return;
                    showExtensionActions(target);
                }), error -> Ext.showError(this,
                        "拡張機能を取得できませんでした",
                        String.valueOf(error.getMessage())));
    }

    private void extensionActionsById(String id, String name) {
        if (MainActivity.runtimeOrNull() == null) {
            Toast.makeText(this, "先にブラウザ画面を開いてください",
                    Toast.LENGTH_LONG).show();
            return;
        }
        MainActivity.runtimeOrNull().getWebExtensionController().list()
                .accept(list -> runOnUiThread(() -> {
                    WebExtension target = null;
                    if (list != null) {
                        for (WebExtension e : list) {
                            if (id.equals(e.id)) target = e;
                        }
                    }
                    if (target == null) {
                        Toast.makeText(this, "拡張機能が見つかりません",
                                Toast.LENGTH_SHORT).show();
                        Ext.forget(this, id);
                        rebuild();
                        return;
                    }
                    showExtensionActions(target);
                }), error -> runOnUiThread(() ->
                        Toast.makeText(this, "拡張機能を取得できませんでした",
                                Toast.LENGTH_SHORT).show()));
    }

    private void showExtensionActions(WebExtension extension) {
        boolean enabled = extension.metaData != null
                && extension.metaData.enabled;
        String[] actions = {"設定ページを開く", "ポップアップを開く",
                enabled ? "無効にする" : "有効にする", "権限", "削除"};
        Ui.dialogItems(this, Ext.displayName(extension), actions, which -> {
            if (which == 0) {
                if (!Ext.openExtensionPage(this, extension, false)) {
                    Ext.showError(this, "設定ページがありません",
                            Ext.displayName(extension)
                                    + " には設定ページがありません");
                }
            } else if (which == 1) {
                if (!Ext.openExtensionPage(this, extension, true)) {
                    Ext.showError(this, "ポップアップがありません",
                            Ext.displayName(extension)
                                    + " にはポップアップがありません");
                }
            } else if (which == 2) {
                if (enabled) {
                    MainActivity.runtimeOrNull()
                            .getWebExtensionController()
                            .disable(extension,
                                    WebExtensionController
                                            .EnableSource.USER)
                            .accept(e -> runOnUiThread(() -> {
                                Ext.remember(this, e);
                                Toast.makeText(this, "無効にしました",
                                        Toast.LENGTH_SHORT).show();
                                rebuild();
                            }), error -> Ext.showError(this,
                                    "変更できませんでした",
                                    String.valueOf(error.getMessage())
                                            + Ext.stateText(extension)));
                } else {
                    MainActivity.runtimeOrNull()
                            .getWebExtensionController()
                            .enable(extension,
                                    WebExtensionController
                                            .EnableSource.USER)
                            .accept(e -> runOnUiThread(() -> {
                                Ext.remember(this, e);
                                Ext.attachDelegates(this, e);
                                Toast.makeText(this,
                                        e.metaData != null
                                                && e.metaData.enabled
                                                ? "有効にしました"
                                                : "有効になっていません",
                                        Toast.LENGTH_SHORT).show();
                                rebuild();
                            }), error -> Ext.showError(this,
                                    "有効化できませんでした",
                                    String.valueOf(error.getMessage())
                                            + Ext.stateText(extension)));
                }
            } else if (which == 3) {
                Ui.dialog(this, "権限", Ext.permissionsText(extension),
                        "閉じる", null, null, null);
            } else {
                MainActivity.runtimeOrNull()
                        .getWebExtensionController()
                        .uninstall(extension)
                        .accept(v -> runOnUiThread(() -> {
                            Ext.forget(this, extension.id);
                            Toast.makeText(this, "削除しました",
                                    Toast.LENGTH_SHORT).show();
                            rebuild();
                        }), error -> Ext.showError(this,
                                "削除できませんでした",
                                String.valueOf(error.getMessage())));
            }
        });
    }

    private void rebuildCustom() {
        Map<String, List<FeatureStore.Feature>> genres = new LinkedHashMap<>();
        for (FeatureStore.Feature f : FeatureStore.load(this)) {
            if (!query.isEmpty() && !f.title.contains(query)
                    && !f.key.toLowerCase().contains(query.toLowerCase())
                    && !f.category.contains(query)) {
                continue;
            }
            List<FeatureStore.Feature> list = genres.get(f.category);
            if (list == null) {
                list = new ArrayList<>();
                genres.put(f.category, list);
            }
            list.add(f);
        }
        if (genres.isEmpty()) {
            TextView empty = Ui.text(this, "見つかりませんでした", 15,
                    palette().muted, false);
            empty.setGravity(Gravity.CENTER);
            empty.setPadding(0, dp(32), 0, dp(32));
            content.addView(empty);
            return;
        }
        for (Map.Entry<String, List<FeatureStore.Feature>> genre
                : genres.entrySet()) {
            String name = genre.getKey();
            boolean open = !query.isEmpty() || expanded.contains(name);
            LinearLayout header = new LinearLayout(this);
            header.setOrientation(LinearLayout.HORIZONTAL);
            header.setGravity(Gravity.CENTER_VERTICAL);
            header.setPadding(dp(4), dp(18), dp(13), dp(6));
            header.addView(Ui.text(this, name, 13, palette().muted, false),
                    new LinearLayout.LayoutParams(0,
                            ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            header.addView(Ui.text(this,
                    String.valueOf(genre.getValue().size()), 13,
                    palette().muted, false));
            Ui.IconView chevron = new Ui.IconView(this,
                    open ? "chevronDown" : "chevron", palette().muted);
            LinearLayout.LayoutParams chevronParams =
                    new LinearLayout.LayoutParams(dp(16), dp(16));
            chevronParams.leftMargin = dp(4);
            header.addView(chevron, chevronParams);
            header.setOnClickListener(v -> {
                if (expanded.contains(name)) expanded.remove(name);
                else expanded.add(name);
                rebuild();
            });
            content.addView(header);
            if (!open) continue;
            LinearLayout card = card();
            boolean first = true;
            for (FeatureStore.Feature f : genre.getValue()) {
                if (!first) card.addView(Ui.divider(this, 16));
                first = false;
                card.addView(featureRow(f));
            }
            content.addView(card);
        }
    }

    private interface ToggleListener {
        void onToggle(boolean checked);
    }

    private interface ValueListener {
        void onValue(int value);
    }

    private interface ChoiceListener {
        void onChoice(String value);
    }

    private View toggleRow(String icon, String title, String sub,
                           boolean checked, final ToggleListener listener) {
        LinearLayout row = baseRow(icon, title, sub);
        Switch sw = Ui.toggle(this, checked);
        sw.setOnCheckedChangeListener((button, value) ->
                listener.onToggle(value));
        row.addView(sw);
        return row;
    }

    private LinearLayout baseRow(String icon, String title, String sub) {
        LinearLayout row = new LinearLayout(this);
        row.setOrientation(LinearLayout.HORIZONTAL);
        row.setGravity(Gravity.CENTER_VERTICAL);
        row.setPadding(dp(16), dp(6), dp(12), dp(6));
        row.setMinimumHeight(dp(Ui.rowHeight(this)));
        if (icon != null) {
            Ui.IconView iv = new Ui.IconView(this, icon, palette().accent);
            LinearLayout.LayoutParams params =
                    new LinearLayout.LayoutParams(dp(26), dp(26));
            params.rightMargin = dp(12);
            row.addView(iv, params);
        }
        LinearLayout texts = new LinearLayout(this);
        texts.setOrientation(LinearLayout.VERTICAL);
        TextView t = Ui.text(this, title, 15, palette().text, false);
        t.setSingleLine(true);
        t.setEllipsize(android.text.TextUtils.TruncateAt.END);
        texts.addView(t);
        if (sub != null && !sub.isEmpty()) {
            TextView s = Ui.text(this, sub, 12, palette().muted, false);
            s.setSingleLine(true);
            s.setEllipsize(android.text.TextUtils.TruncateAt.END);
            s.setPadding(0, dp(2), 0, 0);
            texts.addView(s);
        }
        row.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        return row;
    }

    private View infoRow(String title, String value) {
        LinearLayout row = baseRow(null, title, null);
        TextView v = Ui.text(this, value, 14, palette().muted, false);
        v.setSingleLine(true);
        row.addView(v);
        return row;
    }

    private View checkRow(String title, boolean active,
                          View.OnClickListener click) {
        LinearLayout row = baseRow(null, title, null);
        if (active) {
            Ui.IconView check = new Ui.IconView(this, "check",
                    palette().accent);
            row.addView(check, new LinearLayout.LayoutParams(dp(20), dp(20)));
        }
        row.setOnClickListener(click);
        return row;
    }

    private View choiceRow(String title, String value, String[] options,
                           ChoiceListener listener) {
        return Ui.row(this, null, title, null, value, true, v -> {
            int checked = -1;
            for (int i = 0; i < options.length; i++) {
                if (options[i].equals(value)) checked = i;
            }
            Ui.dialogItems(this, title, options,
                    which -> listener.onChoice(options[which]));
        });
    }

    private View sliderRow(String title, int value, int min, int max,
                           ValueListener listener) {
        LinearLayout wrap = new LinearLayout(this);
        wrap.setOrientation(LinearLayout.VERTICAL);
        wrap.setPadding(dp(16), dp(8), dp(16), dp(4));
        LinearLayout top = new LinearLayout(this);
        top.setOrientation(LinearLayout.HORIZONTAL);
        top.addView(Ui.text(this, title, 15, palette().text, false),
                new LinearLayout.LayoutParams(0,
                        ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        TextView valueText = Ui.text(this, String.valueOf(value), 14,
                palette().muted, false);
        top.addView(valueText);
        wrap.addView(top);
        SeekBar bar = new SeekBar(this);
        bar.setMax(max - min);
        bar.setProgress(value - min);
        bar.setProgressTintList(android.content.res.ColorStateList.valueOf(
                palette().accent));
        bar.setThumbTintList(android.content.res.ColorStateList.valueOf(
                palette().dark ? Color.WHITE : palette().accent));
        bar.setOnSeekBarChangeListener(new SeekBar.OnSeekBarChangeListener() {
            public void onProgressChanged(SeekBar seekBar, int progress,
                                          boolean fromUser) {
                if (fromUser) {
                    int next = min + progress;
                    valueText.setText(String.valueOf(next));
                    listener.onValue(next);
                }
            }
            public void onStartTrackingTouch(SeekBar seekBar) {
            }
            public void onStopTrackingTouch(SeekBar seekBar) {
            }
        });
        wrap.addView(bar);
        return wrap;
    }

    private View featureRow(final FeatureStore.Feature f) {
        if ("b".equals(f.type)) {
            return toggleRow(null, f.title, null,
                    FeatureStore.getBool(this, f), checked -> {
                        FeatureStore.setBool(this, f, checked);
                        if ("liteMode".equals(f.key)) {
                            Toast.makeText(this, "アプリ再起動で反映します",
                                    Toast.LENGTH_SHORT).show();
                        }
                    });
        }
        if ("s".equals(f.type)) {
            LinearLayout wrap = new LinearLayout(this);
            wrap.setOrientation(LinearLayout.VERTICAL);
            wrap.setPadding(dp(16), dp(8), dp(16), dp(4));
            LinearLayout top = new LinearLayout(this);
            top.setOrientation(LinearLayout.HORIZONTAL);
            TextView title = Ui.text(this, f.title, 15, palette().text, false);
            title.setSingleLine(true);
            title.setEllipsize(android.text.TextUtils.TruncateAt.END);
            top.addView(title, new LinearLayout.LayoutParams(0,
                    ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
            TextView value = Ui.text(this,
                    formatNum(FeatureStore.getNum(this, f)), 14,
                    palette().muted, false);
            top.addView(value);
            wrap.addView(top);
            SeekBar bar = new SeekBar(this);
            bar.setMax((int) Math.max(1, Math.round(f.max - f.min)));
            bar.setProgress((int) Math.round(
                    FeatureStore.getNum(this, f) - f.min));
            bar.setProgressTintList(
                    android.content.res.ColorStateList.valueOf(
                            palette().accent));
            bar.setThumbTintList(android.content.res.ColorStateList.valueOf(
                    palette().dark ? Color.WHITE : palette().accent));
            bar.setOnSeekBarChangeListener(
                    new SeekBar.OnSeekBarChangeListener() {
                public void onProgressChanged(SeekBar seekBar, int progress,
                                              boolean fromUser) {
                    if (fromUser) {
                        double next = f.min + progress;
                        FeatureStore.setNum(SettingsActivity.this, f, next);
                        value.setText(formatNum(next));
                    }
                }
                public void onStartTrackingTouch(SeekBar seekBar) {
                }
                public void onStopTrackingTouch(SeekBar seekBar) {
                }
            });
            wrap.addView(bar);
            return wrap;
        }
        if ("c".equals(f.type)) {
            String[] options = f.options.toArray(new String[0]);
            return choiceRow(f.title, FeatureStore.getStr(this, f), options,
                    value -> {
                        FeatureStore.setStr(this, f, value);
                        if ("addressBarPosition".equals(f.key)) {
                            Ui.setBarPositionChoice(this, value);
                        }
                        rebuild();
                    });
        }
        return Ui.row(this, null, f.title, null, null, true,
                v -> runAction(f));
    }

    private String formatNum(double v) {
        if (v == Math.round(v)) return String.valueOf(Math.round(v));
        return String.valueOf(Math.round(v * 10) / 10.0);
    }

    private List<String[]> installedExtensions() {
        List<String[]> out = new ArrayList<>();
        try {
            JSONArray arr = new JSONArray(
                    FeatureStore.prefs(this)
                            .getString("extensions.installed", "[]"));
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.optJSONObject(i);
                if (o != null) {
                    out.add(new String[]{o.optString("id"),
                            o.optString("name"), o.optString("version"),
                            String.valueOf(o.optBoolean("enabled", true))});
                }
            }
        } catch (Exception ignored) {
        }
        return out;
    }

    private void showStorePicker() {
        openInBrowser("https://addons.mozilla.org/ja/android/");
    }

    private void pickExtensionFile() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
        startActivityForResult(intent, REQUEST_EXT_FILE);
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode,
                                    Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQUEST_EXT_FILE && resultCode == RESULT_OK
                && data != null) {
            ClipData clip = data.getClipData();
            Uri single = data.getData();
            if (single == null && clip != null
                    && clip.getItemCount() == 1) {
                single = clip.getItemAt(0).getUri();
            }
            if (MainActivity.runtimeOrNull() == null) {
                if (single != null) {
                    Intent intent = new Intent(this, MainActivity.class);
                    intent.putExtra("action", "installExt");
                    intent.setData(single);
                    intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION
                            | Intent.FLAG_ACTIVITY_CLEAR_TOP
                            | Intent.FLAG_ACTIVITY_SINGLE_TOP);
                    startActivity(intent);
                    finish();
                } else {
                    Ext.showError(this, "追加できませんでした",
                            "ブラウザ画面を開いてからもう一度試してください");
                }
                return;
            }
            if (clip != null && clip.getItemCount() > 1) {
                List<Uri> uris = new ArrayList<>();
                for (int i = 0; i < clip.getItemCount(); i++) {
                    uris.add(clip.getItemAt(i).getUri());
                }
                Ext.installFromFiles(this, MainActivity.runtimeOrNull(), uris);
            } else if (single != null) {
                Ext.installFromFile(this, MainActivity.runtimeOrNull(), single,
                        Ext.displayName(this, single));
            } else {
                Ext.showError(this, "追加できませんでした",
                        "選んだファイルを受け取れませんでした");
            }
        } else if (requestCode == REQUEST_THEME_PHOTO
                && resultCode == RESULT_OK && data != null
                && data.getData() != null) {
            saveThemePhoto(data.getData());
        } else if (requestCode == REQUEST_USERSCRIPT_FILE
                && resultCode == RESULT_OK && data != null
                && data.getData() != null) {
            Uri uri = data.getData();
            new Thread(() -> {
                try {
                    InputStream in = getContentResolver().openInputStream(uri);
                    if (in == null) throw new Exception("open failed");
                    ByteArrayOutputStream buf = new ByteArrayOutputStream();
                    byte[] chunk = new byte[16384];
                    int read;
                    while ((read = in.read(chunk)) > 0) {
                        buf.write(chunk, 0, read);
                        if (buf.size() > 5 * 1024 * 1024) {
                            throw new Exception("too large");
                        }
                    }
                    in.close();
                    String code = new String(buf.toByteArray(),
                            StandardCharsets.UTF_8);
                    runOnUiThread(() -> {
                        UserScripts.Script added = UserScripts.add(this,
                                UserScripts.meta(code, "name",
                                        Ext.displayName(this, uri)),
                                UserScripts.meta(code, "match", "*://*/*"),
                                code);
                        Toast.makeText(this, "追加しました: " + added.name,
                                Toast.LENGTH_SHORT).show();
                        rebuild();
                    });
                } catch (Exception e) {
                    runOnUiThread(() -> Toast.makeText(this,
                            "読み込めませんでした", Toast.LENGTH_SHORT).show());
                }
            }, "baccus-userscript-file").start();
        }
    }

    private void runAction(FeatureStore.Feature f) {
        Intent intent = new Intent(this, MainActivity.class);
        intent.putExtra("action", "featureAction");
        intent.putExtra("key", f.key);
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP
                | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        startActivity(intent);
        finish();
    }

    private void exportSettings(FeatureStore.Feature f) {
        try {
            File dir = getExternalFilesDir(null);
            File file = new File(dir, "baccus-" + f.key + ".txt");
            FileWriter writer = new FileWriter(file);
            writer.write(f.title + "\n");
            for (FeatureStore.Feature item : FeatureStore.load(this)) {
                Object value = FeatureStore.prefs(this).getAll()
                        .get("f." + item.key);
                if (value != null) writer.write(item.key + "=" + value + "\n");
            }
            writer.close();
            Intent send = new Intent(Intent.ACTION_SEND);
            send.setType("text/plain");
            send.putExtra(Intent.EXTRA_TEXT, file.getAbsolutePath());
            startActivity(Intent.createChooser(send, f.title));
        } catch (Exception e) {
            Toast.makeText(this, "失敗しました", Toast.LENGTH_SHORT).show();
        }
    }

    private void deleteRecursive(File file) {
        if (file == null || !file.exists()) return;
        File[] children = file.listFiles();
        if (children != null) {
            for (File child : children) deleteRecursive(child);
        }
        file.delete();
    }
}
