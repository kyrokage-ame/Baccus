package app.kyrokageame.baccus;

import android.app.Activity;
import android.Manifest;
import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.pm.ActivityInfo;
import android.content.pm.PackageManager;
import android.content.res.Configuration;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Rect;
import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;
import android.media.MediaRecorder;
import android.media.projection.MediaProjection;
import android.media.projection.MediaProjectionManager;
import android.os.Build;
import android.os.Handler;
import android.os.Looper;
import android.os.PowerManager;
import android.print.PrintAttributes;
import android.print.PrintDocumentAdapter;
import android.print.PrintManager;
import android.speech.RecognizerIntent;
import android.view.HapticFeedbackConstants;
import android.view.KeyEvent;
import android.view.PixelCopy;
import android.view.WindowManager;
import android.content.ActivityNotFoundException;
import android.content.ClipData;
import android.app.AlertDialog;
import android.content.ClipboardManager;
import android.content.Intent;
import android.content.pm.ShortcutInfo;
import android.content.pm.ShortcutManager;
import android.graphics.drawable.Icon;
import android.content.res.ColorStateList;
import android.database.Cursor;
import android.graphics.Bitmap;
import android.graphics.BitmapFactory;
import android.graphics.Color;
import android.net.Uri;
import android.os.Bundle;
import android.provider.OpenableColumns;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.InputMethodManager;
import android.widget.ImageView;
import android.widget.Button;
import android.widget.EditText;
import android.widget.FrameLayout;
import android.widget.LinearLayout;
import android.widget.ProgressBar;
import android.widget.ScrollView;
import android.widget.TextView;
import android.widget.Toast;
import org.json.JSONArray;
import org.json.JSONObject;
import org.mozilla.geckoview.AllowOrDeny;
import org.mozilla.geckoview.GeckoResult;
import org.mozilla.geckoview.GeckoRuntime;
import org.mozilla.geckoview.GeckoRuntimeSettings;
import org.mozilla.geckoview.GeckoSession;
import org.mozilla.geckoview.GeckoSessionSettings;
import org.mozilla.geckoview.GeckoView;
import org.mozilla.geckoview.WebExtension;
import org.mozilla.geckoview.WebResponse;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.FileWriter;
import java.io.FileInputStream;
import java.io.InputStream;
import java.io.OutputStream;
import java.io.UnsupportedEncodingException;
import java.net.HttpURLConnection;
import java.net.URL;
import java.lang.ref.WeakReference;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;

public class MainActivity extends Activity {
    private static class Tab {
        GeckoSession session;
        String url = "about:blank";
        String title = "";
        boolean canGoBack;
        boolean canGoForward;
        String uaOverride;
        Bitmap favicon;
        String faviconHost;
        boolean suspended;
        boolean pinned;
        boolean privateMode;
        boolean desktop;
        boolean mediaPlaying;
        boolean muted;
        String container = "";
        String group = "";
        String workspace = "メイン";
        String pwaId = "";
        String pwaScope = "";
        String pwaDisplay = "";
        String pwaTheme = "";
        String pwaBackground = "";
        String pwaOrientation = "";
        String pwaName = "";
        String pwaIcon = "";
        long lastUsed = System.currentTimeMillis();
        long created = System.currentTimeMillis();
    }

    private static GeckoRuntime runtime;
    private static WebExtension injectExtension;
    private static WeakReference<MainActivity> currentActivity;
    private static final List<WebExtension.Port> ports = new ArrayList<>();
    private static Process torProcess;
    private static volatile int torState = 0;
    private static volatile int torPercent = 0;
    private static volatile String torError = "";
    private Tab pendingTorTab;
    private String pendingTorUrl;
    private long lastTorToastAt = 0;
    private static final int REQUEST_EXT_FILE = 41;
    private static final int REQUEST_PDF_FILE = 43;
    private static final int REQUEST_FILE_PROMPT = 44;
    private static final int REQUEST_IMPORT_FILE = 45;
    private static final int REQUEST_VOICE = 46;
    private static final int REQUEST_SCREEN_RECORD = 47;
    private static final int REQUEST_ANDROID_PERMISSION = 48;
    private static final String WELCOME_PREF = "welcome.shown.1.0";
    private static final String HOME_URL = "home://page";
    private static final String HOME_TITLE = "Home Page";
    private static final String[] WELCOME_FILES = {
        "welcome.html", "icon.png"
    };
    private static final String DESKTOP_CHROME_UA =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 "
                    + "(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36";
    private static final String DESKTOP_FIREFOX_UA =
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:162.0) "
                    + "Gecko/20100101 Firefox/162.0";

    private FrameLayout rootView;
    private GeckoView geckoView;
    private EditText address;
    private ProgressBar progress;
    private Ui.IconView backButton;
    private Ui.IconView forwardButton;
    private Ui.IconView tabsButton;
    private View barView;
    private FrameLayout sidebarScrim;
    private LinearLayout sidebarPanel;
    private LinearLayout sidebarSections;
    private LinearLayout sidebarContent;
    private ScrollView sidebarScroll;
    private Tab welcomeTab;
    private Tab welcomeReturnTab;
    private final Map<String, Bitmap> faviconCache = new HashMap<>();
    private final Set<String> faviconPending = new HashSet<>();
    private String sidebarSection = "tabs";
    private LinearLayout myRailHolder;
    private LinearLayout findBar;
    private EditText findInput;
    private TextView findCount;
    private String uiStamp = "";
    private final List<Tab> tabs = new ArrayList<>();
    private int currentTab = 0;
    private boolean nativeLoaded = false;
    private GeckoSession.PromptDelegate.FilePrompt pendingFilePrompt;
    private GeckoResult<GeckoSession.PromptDelegate.PromptResponse> pendingFileResult;
    private final List<String[]> closedTabs = new ArrayList<>();
    private final Handler mainHandler = new Handler(Looper.getMainLooper());
    private final Set<String> expandedMyGroups = new HashSet<>();
    private String currentWorkspace = "メイン";
    private Tab splitTab;
    private GeckoView splitView;
    private boolean splitVisible;
    private boolean fullscreen;
    private boolean vaultUnlocked;
    private String pendingImportKind;
    private MediaRecorder screenRecorder;
    private MediaProjection mediaProjection;
    private android.hardware.display.VirtualDisplay virtualDisplay;
    private File screenRecordFile;
    private SensorManager sensorManager;
    private SensorEventListener shakeListener;
    private long lastShakeAt;
    private long lastAutomationAt;
    private boolean appLocked;
    private long backgroundAt;
    private GeckoSession.PermissionDelegate.Callback pendingAndroidPermission;
    private final Map<String, String> sitePermissionChoices = new HashMap<>();

    static {
        try {
            System.loadLibrary("baccus");
        } catch (Throwable ignored) {
        }
    }

    public native int nativeFeatureCount();

    public static GeckoRuntime runtimeOrNull() {
        return runtime;
    }

    public void refreshExtensionsUi() {
        runOnUiThread(() -> {
            if (sidebarScrim != null
                    && sidebarScrim.getVisibility() == View.VISIBLE) {
                renderSidebar();
            }
        });
    }

    public static Activity foregroundActivity() {
        return currentActivity == null ? null : currentActivity.get();
    }

    private int dp(int v) {
        return Ui.dp(this, v);
    }

    public static boolean jitOff(android.content.Context ctx) {
        return FeatureStore.prefs(ctx).getBoolean("jit.disabled", false);
    }

    private String writeRuntimeConfig(boolean lite, boolean tor, boolean hwAccel) {
        try {
            File file = new File(getFilesDir(), "geckoview-config.yaml");
            FileWriter w = new FileWriter(file);
            w.write("prefs:\n");
            if (lite) {
                java.util.regex.Matcher m = java.util.regex.Pattern
                        .compile("user_pref\\(\"([^\"]+)\",\\s*(.+?)\\);")
                        .matcher(assetText("profile-user.js"));
                while (m.find()) {
                    String key = m.group(1);
                    if (key.startsWith("network.proxy.")
                            || key.startsWith("network.trr.")
                            || key.startsWith("baccus.dns.")
                            || key.startsWith("pdfjs.")
                            || key.startsWith("gfx.webrender")
                            || key.equals("layers.acceleration.force-enabled")
                            || key.equals("browser.cache.disk.enable")
                            || key.startsWith("dom.ipc.processCount")
                            || key.equals("network.dns.blockDotOnion")
                            || key.equals("media.peerconnection.enabled")
                            || key.equals("geo.enabled")
                            || key.equals("fission.autostart")
                            || key.equals("javascript.options.disable_jit")
                            || key.equals("javascript.options.baselinejit")
                            || key.equals("javascript.options.ion")
                            || key.equals("javascript.options.warp")
                            || key.equals("javascript.options.wasm_baselinejit")
                            || key.equals("javascript.options.wasm_ionjit")) continue;
                    w.write("  " + key + ": " + m.group(2).trim() + "\n");
                }
            }
            w.write("  xpinstall.signatures.required: false\n");
            w.write("  xpinstall.whitelist.required: false\n");
            w.write("  extensions.autoDisableScopes: 0\n");
            w.write("  extensions.enabledScopes: 15\n");
            w.write("  extensions.install.requireBuiltInCerts: false\n");
            w.write("  extensions.langpacks.signatures.required: false\n");
            w.write("  extensions.webextensions.remote: true\n");
            w.write("  extensions.webextensions.background-delayed-startup: false\n");
            w.write("  extensions.webextensions.content_scripts.primeOnStartup: true\n");
            w.write("  extensions.webextensions.userScripts.enabled: true\n");
            w.write("  extensions.webextensions.scripting.enabled: true\n");
            w.write("  extensions.webextensions.dnr.enabled: true\n");
            w.write("  extensions.webextensions.mv3.enabled: true\n");
            w.write("  extensions.webextensions.mv3.background_service_worker: true\n");
            w.write("  extensions.webextensions.declarativeNetRequest.enabled: true\n");
            w.write("  extensions.webextensions.webRequestBlocking.enabled: true\n");
            w.write("  extensions.dnr.feedback: true\n");
            w.write("  extensions.webextensions.sidebar.enabled: true\n");
            w.write("  extensions.webextensions.theme.enabled: true\n");
            boolean jitOff = jitOff(this);
            w.write("  javascript.options.disable_jit: " + jitOff + "\n");
            w.write("  javascript.options.baselinejit: " + !jitOff + "\n");
            w.write("  javascript.options.ion: " + !jitOff + "\n");
            w.write("  javascript.options.warp: " + !jitOff + "\n");
            w.write("  javascript.options.wasm_baselinejit: "
                    + !jitOff + "\n");
            w.write("  javascript.options.wasm_ionjit: " + !jitOff + "\n");
            w.write("  gfx.webrender.all: " + hwAccel + "\n");
            w.write("  gfx.webrender.software: " + !hwAccel + "\n");
            w.write("  layers.acceleration.force-enabled: " + hwAccel + "\n");
            w.write("  apz.allow_zooming: true\n");
            w.write("  apz.overscroll.enabled: true\n");
            w.write("  browser.cache.disk.enable: true\n");
            w.write("  browser.cache.disk.capacity: 262144\n");
            w.write("  browser.cache.memory.enable: true\n");
            w.write("  dom.ipc.processCount: " + (lite ? 2 : 4) + "\n");
            w.write("  network.http.max-persistent-connections-per-server: 6\n");
            w.write("  image.mem.decode_bytes_at_a_time: 65536\n");
            if (tor) {
                w.write("  network.proxy.type: 1\n");
                w.write("  network.proxy.socks: \"127.0.0.1\"\n");
                w.write("  network.proxy.socks_port: 9050\n");
                w.write("  network.proxy.socks_version: 5\n");
                w.write("  network.proxy.socks_remote_dns: true\n");
                w.write("  network.proxy.no_proxies_on: \"\"\n");
                w.write("  network.dns.blockDotOnion: false\n");
                w.write("  media.peerconnection.enabled: false\n");
                w.write("  geo.enabled: false\n");
            } else {
                w.write("  network.proxy.type: 0\n");
                w.write("  network.dns.blockDotOnion: true\n");
                w.write("  media.peerconnection.enabled: true\n");
                w.write("  geo.enabled: true\n");
            }
            w.write(Pdf.yamlLines(this));
            w.write(Dns.yamlLines(this));
            w.close();
            return file.getAbsolutePath();
        } catch (Exception e) {
            return null;
        }
    }

    public static boolean torEnabled(android.content.Context ctx) {
        return FeatureStore.prefs(ctx).getBoolean("tor.enabled", false);
    }

    public static boolean torReady() {
        return torState == 2;
    }

    public static String torShortStatus(android.content.Context ctx) {
        if (!torEnabled(ctx)) return "未接続";
        if (torState == 2) return "接続済み";
        if (torState == 1) return "接続中 " + torPercent + "%";
        if (torState == 3) return "失敗";
        return "再起動で接続";
    }

    public static String torStatusText(android.content.Context ctx) {
        if (!torEnabled(ctx)) return "未接続";
        if (torState == 2) {
            return "接続済み";
        }
        if (torState == 1) {
            return "接続中 " + torPercent
                    + "%・完了まで通信を止めています";
        }
        if (torState == 3) {
            return "失敗"
                    + (torError.isEmpty() ? "" : ": " + torError)
                    + "・通信を止めています";
        }
        return "ON・アプリ再起動で接続します";
    }

    private boolean torBlocks(String url) {
        if (!torEnabled(this) || torState == 2 || url == null) return false;
        String value = url.toLowerCase(java.util.Locale.US);
        return value.startsWith("http://") || value.startsWith("https://");
    }

    private void noteTorBlocked(Tab tab, String url) {
        pendingTorTab = tab;
        pendingTorUrl = url;
        long now = System.currentTimeMillis();
        if (now - lastTorToastAt > 5000) {
            lastTorToastAt = now;
            toast(torState == 3
                    ? "Torに接続できていないため通信を止めています"
                    : torState == 0
                            ? "Torはアプリ再起動後に接続します。"
                                    + "再起動するまで通信を止めています"
                            : "Tor接続中 " + torPercent
                                    + "%・接続済みになってから開きます");
        }
    }

    private void onTorReady() {
        toast("Torに接続しました");
        Tab tab = pendingTorTab != null && tabs.contains(pendingTorTab)
                ? pendingTorTab : current();
        String url = pendingTorUrl;
        pendingTorTab = null;
        pendingTorUrl = null;
        if (tab != null && url != null && !url.isEmpty()) {
            tab.url = url;
            if (tab == current()) refreshAddress();
            tab.session.loadUri(url);
        }
    }

    private void startTor() {
        if (torProcess != null && torProcess.isAlive()) return;
        torState = 1;
        torPercent = 0;
        torError = "";
        try {
            File data = new File(getFilesDir(), "tor");
            data.mkdirs();
            String exe = getApplicationInfo().nativeLibraryDir + "/libtor.so";
            if (!new File(exe).exists()) {
                throw new Exception("libtorが見つかりません");
            }
            java.util.List<String> cmd = new java.util.ArrayList<>();
            cmd.add(exe);
            cmd.add("--SocksPort");
            cmd.add("127.0.0.1:9050");
            cmd.add("--DataDirectory");
            cmd.add(data.getAbsolutePath());
            for (String name : new String[] {"geoip", "geoip6"}) {
                File out = new File(data, name);
                if (!out.exists()) {
                    try (java.io.InputStream in =
                                 getAssets().open("tor/" + name);
                         java.io.OutputStream os =
                                 new java.io.FileOutputStream(out)) {
                        byte[] buf = new byte[65536];
                        int n;
                        while ((n = in.read(buf)) > 0) os.write(buf, 0, n);
                    } catch (Exception ignored) {
                    }
                }
                if (out.exists()) {
                    cmd.add(name.equals("geoip")
                            ? "--GeoIPFile" : "--GeoIPv6File");
                    cmd.add(out.getAbsolutePath());
                }
            }
            cmd.add("--ClientOnly");
            cmd.add("1");
            cmd.add("--SafeLogging");
            cmd.add("1");
            cmd.add("--Log");
            cmd.add("notice stdout");
            final Process process = new ProcessBuilder(cmd)
                    .redirectErrorStream(true)
                    .start();
            torProcess = process;
            new Thread(() -> {
                try {
                    java.io.BufferedReader reader = new java.io.BufferedReader(
                            new java.io.InputStreamReader(
                                    process.getInputStream(),
                                    StandardCharsets.UTF_8));
                    String line;
                    java.util.regex.Pattern boot = java.util.regex.Pattern
                            .compile("Bootstrapped (\\d+)%");
                    while ((line = reader.readLine()) != null) {
                        java.util.regex.Matcher m = boot.matcher(line);
                        if (m.find()) {
                            torPercent = Integer.parseInt(m.group(1));
                            if (torPercent >= 100 && torState != 2) {
                                torState = 2;
                                runOnUiThread(this::onTorReady);
                            }
                        } else if (line.contains("[err]")) {
                            torError = line.length() > 160
                                    ? line.substring(0, 160) : line;
                        }
                    }
                } catch (Exception ignored) {
                }
                int code = -1;
                try {
                    code = process.waitFor();
                } catch (Exception ignored) {
                }
                if (torProcess == process) {
                    torProcess = null;
                    torState = 3;
                    if (torError.isEmpty()) {
                        torError = "Torが終了しました（コード" + code + "）";
                    }
                    toast("Torが停止しました。通信を止めています");
                }
            }, "baccus-tor-log").start();
            new Thread(() -> {
                try {
                    Thread.sleep(90000);
                } catch (Exception ignored) {
                }
                if (torState == 1 && torProcess == process
                        && process.isAlive()) {
                    torState = 3;
                    torError = "接続が時間切れです（" + torPercent + "%）";
                    toast("Torの接続が時間切れです。通信を止めています");
                }
            }, "baccus-tor-timeout").start();
        } catch (Exception e) {
            torProcess = null;
            torState = 3;
            torError = e.getMessage() == null
                    ? "Torを起動できませんでした" : e.getMessage();
            toast("Torを起動できませんでした。通信を止めています");
        }
    }

    private GeckoRuntime runtime() {
        if (runtime == null) {
            boolean lite = FeatureStore.boolByKey(this, "liteMode", false);
            boolean tor = FeatureStore.prefs(this).getBoolean("tor.enabled", false);
            boolean hwAccel = FeatureStore.prefs(this).getBoolean("perf.hwaccel", true);
            if (tor) startTor();
            GeckoRuntimeSettings.Builder builder = new GeckoRuntimeSettings.Builder()
                    .javaScriptEnabled(true)
                    .lowMemoryDetection(true)
                    .fissionEnabled(!lite)
                    .aboutConfigEnabled(true)
                    .trustedRecursiveResolverMode(Dns.trrMode(this))
                    .glMsaaLevel(0);
            if (!Dns.dohUrl(this).isEmpty()) {
                builder.trustedRecursiveResolverUri(Dns.dohUrl(this));
                builder.defaultRecursiveResolverUri(Dns.dohUrl(this));
            }
            String config = writeRuntimeConfig(lite, tor, hwAccel);
            if (config != null) builder.configFilePath(config);
            applyJitSetting(builder, !jitOff(this));
            GeckoRuntimeSettings settings = builder.build();
            applyJitSetting(settings, !jitOff(this));
            runtime = GeckoRuntime.create(this, settings);
            runtime.getWebExtensionController().setPromptDelegate(
                    Ext.promptDelegate(this));
            runtime.getWebExtensionController().setAddonManagerDelegate(
                    Ext.addonManagerDelegate(this));
            runtime.getWebExtensionController().list().accept(list -> {
                if (list != null) {
                    for (WebExtension extension : list) {
                        if (!"baccus-inject@kyrokage-ame".equals(extension.id)
                                && !extension.isBuiltIn) {
                            Ext.remember(this, extension);
                            Ext.attachDelegates(this, extension);
                        }
                    }
                }
            }, error -> {
            });
            runtime.getWebExtensionController()
                    .installBuiltIn("resource://android/assets/baccus-inject/")
                    .accept(extension -> {
                        injectExtension = extension;
                        for (Tab tab : tabs) attachInject(tab.session);
                    }, error -> {
                    });
        }
        return runtime;
    }

    private void applyJitSetting(Object target, boolean jitEnabled) {
        for (String name : new String[]{"javaScriptJitEnabled",
                "setJavaScriptJitEnabled", "jitEnabled", "setJitEnabled"}) {
            try {
                target.getClass().getMethod(name, boolean.class)
                        .invoke(target, jitEnabled);
                return;
            } catch (Exception ignored) {
            }
        }
    }

    private final WebExtension.MessageDelegate messageDelegate =
            new WebExtension.MessageDelegate() {
                @Override
                public void onConnect(WebExtension.Port port) {
                    synchronized (ports) {
                        ports.add(port);
                    }
                    port.setDelegate(new WebExtension.PortDelegate() {
                        @Override
                        public void onPortMessage(Object message, WebExtension.Port p) {
                            if (!(message instanceof JSONObject)) return;
                            JSONObject json = (JSONObject) message;
                            String type = json.optString("type");
                            if ("ready".equals(type)) {
                                p.postMessage(injectPayload(json.optString("url")));
                            } else if ("baccus".equals(type)) {
                                if (isStartUrl(json.optString("json"))) {
                                    runOnUiThread(() -> finishWelcome(current()));
                                }
                            } else if ("homeWidgets".equals(type)) {
                                try {
                                    JSONArray widgets = new JSONArray(
                                            json.optString("json"));
                                    FeatureStore.prefs(MainActivity.this).edit()
                                            .putString("home.widgets",
                                                    widgets.toString())
                                            .apply();
                                } catch (Exception ignored) {
                                }
                            } else if (!"store".equals(type)) {
                                handleFeatureBridge(type,
                                        json.optString("json"), p);
                            } else if ("store".equals(type)) {
                                try {
                                    JSONObject store = new JSONObject(json.optString("json"));
                                    String title = store.optString("title");
                                    if (title.isEmpty() && current() != null) {
                                        title = current().title;
                                    }
                                    Ext.installFromStore(MainActivity.this, runtime(),
                                            store.optString("store"),
                                            store.optString("url"),
                                            title);
                                } catch (Exception ignored) {
                                }
                            }
                        }

                        @Override
                        public void onDisconnect(WebExtension.Port p) {
                            synchronized (ports) {
                                ports.remove(p);
                            }
                        }
                    });
                }
            };

    private void attachInject(GeckoSession session) {
        if (injectExtension != null) {
            session.getWebExtensionController()
                    .setMessageDelegate(injectExtension, messageDelegate, "baccus");
        }
    }

    private String assetText(String name) {
        try {
            InputStream in = getAssets().open(name);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] buf = new byte[65536];
            int read;
            while ((read = in.read(buf)) > 0) out.write(buf, 0, read);
            in.close();
            return new String(out.toByteArray(), StandardCharsets.UTF_8);
        } catch (Exception e) {
            return "";
        }
        }

    private static boolean isStoreUrl(String url) {
        if (url == null) return false;
        return url.contains("addons.mozilla.org")
                || url.contains("chromewebstore.google.com")
                || url.contains("chrome.google.com/webstore")
                || url.contains("addons.opera.com")
                || url.contains("apps.apple.com");
    }

    private JSONObject injectPayload(String url) {
        JSONObject payload = new JSONObject();
        try {
            JSONArray scripts = new JSONArray();
            scripts.put("if(!window.__baccusStartHook){window.__baccusStartHook=1;"
                    + "document.addEventListener('click',function(e){"
                    + "var a=e.target&&e.target.closest?e.target.closest('a'):null;"
                    + "if(a&&a.href&&a.href.indexOf('baccus://')===0){"
                    + "e.preventDefault();"
                    + "window.postMessage({__baccusBridge:1,kind:'baccus',"
                    + "json:a.href},'*');}},true);}");
            if (isHomeUrl(url)) {
                scripts.put("if(location.href.indexOf("
                        + "'/home/home.html')>=0){window.dispatchEvent("
                        + "new CustomEvent('baccus-theme',"
                        + "{detail:" + Ui.photoJson(this) + "}));}");
                String widgets = FeatureStore.prefs(this)
                        .getString("home.widgets", null);
                if (widgets != null) {
                    try {
                        new JSONArray(widgets);
                        scripts.put("if(location.href.indexOf("
                                + "'/home/home.html')>=0){window.dispatchEvent("
                                + "new CustomEvent('baccus-home-widgets',"
                                + "{detail:" + widgets + "}));}");
                    } catch (Exception ignored) {
                    }
                }
            }
            scripts.put(FeatureStore.buildInjection(this));
            for (String code : UserScripts.injectionScripts(this, url)) {
                scripts.put(code);
            }
            payload.put("type", "inject");
            payload.put("scripts", scripts);
        } catch (Exception ignored) {
        }
        return payload;
    }

    private void pushInjection() {
        Tab tab = current();
        if (tab == null) return;
        synchronized (ports) {
            for (WebExtension.Port port : ports) {
                try {
                    port.postMessage(injectPayload(tab.url));
                } catch (Exception ignored) {
                }
            }
        }
    }

    private String storeUa(String url) {
        if (url == null) return null;
        if (url.contains("chromewebstore.google.com")
                || url.contains("chrome.google.com/webstore")
                || url.contains("addons.opera.com")) {
            return DESKTOP_CHROME_UA;
        }
        if (url.contains("addons.mozilla.org")) return DESKTOP_FIREFOX_UA;
        return null;
    }

    private Tab createTab() {
        Tab tab = new Tab();
        attachSession(tab);
        return tab;
    }

    private void attachSession(final Tab tab) {
        boolean desktop = tab.desktop
                || FeatureStore.boolByKey(this, "desktopSite", false);
        tab.desktop = desktop;
        String contextId = tab.container == null || tab.container.isEmpty()
                ? null : "baccus-" + Math.abs(tab.container.hashCode());
        int displayMode = "fullscreen".equals(tab.pwaDisplay)
                ? GeckoSessionSettings.DISPLAY_MODE_FULLSCREEN
                : "standalone".equals(tab.pwaDisplay)
                        || "minimal-ui".equals(tab.pwaDisplay)
                        ? GeckoSessionSettings.DISPLAY_MODE_STANDALONE
                        : GeckoSessionSettings.DISPLAY_MODE_BROWSER;
        GeckoSessionSettings settings = new GeckoSessionSettings.Builder()
                .allowJavascript(true)
                .suspendMediaWhenInactive(!FeatureStore.boolByKey(
                        this, "backgroundAudio", false))
                .usePrivateMode(tab.privateMode)
                .contextId(contextId)
                .displayMode(displayMode)
                .useTrackingProtection(!"オフ".equals(FeatureStore.strByKey(
                        this, "trackerBlock", "標準")))
                .userAgentMode(desktop
                        ? GeckoSessionSettings.USER_AGENT_MODE_DESKTOP
                        : GeckoSessionSettings.USER_AGENT_MODE_MOBILE)
                .viewportMode(desktop
                        ? GeckoSessionSettings.VIEWPORT_MODE_DESKTOP
                        : GeckoSessionSettings.VIEWPORT_MODE_MOBILE)
                .build();
        tab.session = new GeckoSession(settings);
        tab.session.setNavigationDelegate(new GeckoSession.NavigationDelegate() {
            @Override
            public GeckoResult<AllowOrDeny> onLoadRequest(GeckoSession session,
                    LoadRequest request) {
                if (isHomeScheme(request.uri)) {
                    final Tab target = tab;
                    runOnUiThread(() -> showHomeIn(target));
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                if (isStartUrl(request.uri)) {
                    final Tab target = tab;
                    runOnUiThread(() -> finishWelcome(target));
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                if (request.uri != null
                        && request.uri.contains("/welcome/welcome.html#")) {
                    final Tab target = tab;
                    runOnUiThread(() -> finishWelcome(target));
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                if (Ext.isExtensionUrl(request.uri)) {
                    final String target = request.uri;
                    runOnUiThread(() -> Ext.installFromUrl(
                            MainActivity.this, runtime(), target, null));
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                if (torBlocks(request.uri)) {
                    final Tab target = tab;
                    final String blocked = request.uri;
                    runOnUiThread(() -> noteTorBlocked(target, blocked));
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                if (!allowNavigation(tab, request.uri,
                        request.hasUserGesture
                                || request.isDirectNavigation)) {
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                if (Schemes.action(request.uri) != Schemes.ENGINE) {
                    handleSchemeUrl(tab, request.uri,
                            request.hasUserGesture || request.isDirectNavigation);
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                String ua = storeUa(request.uri);
                if (ua != null && !ua.equals(tab.uaOverride)) {
                    tab.uaOverride = ua;
                    session.getSettings().setUserAgentOverride(ua);
                    session.loadUri(request.uri);
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                if (ua == null && tab.uaOverride != null) {
                    tab.uaOverride = null;
                    session.getSettings().setUserAgentOverride(null);
                }
                return GeckoResult.fromValue(AllowOrDeny.ALLOW);
            }

            @Override
            public GeckoResult<AllowOrDeny> onSubframeLoadRequest(
                    GeckoSession session, LoadRequest request) {
                if (torBlocks(request.uri)) {
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                if (Schemes.action(request.uri) != Schemes.ENGINE) {
                    return GeckoResult.fromValue(AllowOrDeny.DENY);
                }
                return GeckoResult.fromValue(AllowOrDeny.ALLOW);
            }

            @Override
            public void onLocationChange(GeckoSession session, String url,
                    List<GeckoSession.PermissionDelegate.ContentPermission> perms,
                    Boolean hasUserGesture) {
                if (url == null || url.startsWith("data:")) return;
                tab.url = isHomeUrl(url) ? HOME_URL : url;
                tab.lastUsed = System.currentTimeMillis();
                String host = hostOf(url);
                if (host == null ? tab.faviconHost != null
                        : !host.equals(tab.faviconHost)) {
                    tab.faviconHost = host;
                    tab.favicon = null;
                }
                if (isHomeUrl(url)) tab.title = HOME_TITLE;
                if (tab == current()) refreshAddress();
                if (!tab.privateMode && !isWelcomeUrl(url) && !isHomeUrl(url)
                        && !"about:blank".equals(url)) {
                    BrowserStore.addHistory(MainActivity.this, tab.title, url);
                    applyHistoryAutomation();
                }
                if (tab == current()) applyPwaChrome(tab);
            }

            @Override
            public void onCanGoBack(GeckoSession session, boolean canGoBack) {
                tab.canGoBack = canGoBack;
                if (tab == current()) updateNavButtons();
            }

            @Override
            public void onCanGoForward(GeckoSession session, boolean canGoForward) {
                tab.canGoForward = canGoForward;
                if (tab == current()) updateNavButtons();
            }

            @Override
            public GeckoResult<GeckoSession> onNewSession(GeckoSession session, String uri) {
                Tab created = new Tab();
                created.privateMode = tab.privateMode;
                created.container = tab.container;
                created.group = tab.group;
                created.workspace = tab.workspace;
                created.desktop = tab.desktop;
                attachSession(created);
                if (uri != null) created.url = uri;
                tabs.add(created);
                switchTab(tabs.size() - 1);
                return GeckoResult.fromValue(created.session);
            }
        });
        tab.session.setProgressDelegate(new GeckoSession.ProgressDelegate() {
            @Override
            public void onProgressChange(GeckoSession session, int value) {
                if (tab != current()) return;
                progress.setProgress(value);
                progress.setVisibility(value >= 100 ? View.GONE : View.VISIBLE);
            }

            @Override
            public void onPageStop(GeckoSession session, boolean success) {
                if (tab != current()) return;
                progress.setVisibility(View.GONE);
                if (!tab.privateMode && !isWelcomeUrl(tab.url)
                        && !isHomeUrl(tab.url)
                        && !"about:blank".equals(tab.url)) {
                    BrowserStore.addHistory(MainActivity.this, tab.title, tab.url);
                }
                runAutomation();
            }
        });
        tab.session.setContentDelegate(new GeckoSession.ContentDelegate() {
            @Override
            public void onTitleChange(GeckoSession session, String title) {
                tab.title = isHomeUrl(tab.url) ? HOME_TITLE
                        : title == null ? "" : title;
            }

            @Override
            public void onFullScreen(GeckoSession session, boolean fullScreen) {
                runOnUiThread(() -> setFullscreen(fullScreen));
            }

            @Override
            public void onWebAppManifest(GeckoSession session,
                                         JSONObject manifest) {
                try {
                    JSONObject info = new JSONObject();
                    info.put("url", tab.url);
                    info.put("origin", originOf(tab.url));
                    info.put("title", tab.title);
                    info.put("manifest", manifest);
                    info.put("manifestUrl", "");
                    info.put("hasServiceWorker", false);
                    Pwa.rememberInfo(MainActivity.this, info);
                } catch (Exception ignored) {
                }
            }

            @Override
            public void onContextMenu(GeckoSession session, int screenX,
                    int screenY,
                    GeckoSession.ContentDelegate.ContextElement element) {
                if (!FeatureStore.boolByKey(MainActivity.this,
                        "longPressMenu", true)) return;
                runOnUiThread(() -> showContextMenu(tab, element));
            }

            @Override
            public void onCloseRequest(GeckoSession session) {
                closeTab(tab);
            }

            @Override
            public void onExternalResponse(GeckoSession session, WebResponse response) {
                saveDownload(response);
            }

            @Override
            public void onCrash(GeckoSession session) {
                CrashLog.log(MainActivity.this, "content crash url="
                        + tab.url);
                runOnUiThread(() -> CrashLog.show(MainActivity.this,
                        "タブがクラッシュしました", tab.url,
                        () -> switchTab(tabs.indexOf(tab))));
            }

            @Override
            public void onKill(GeckoSession session) {
                CrashLog.log(MainActivity.this, "content kill url="
                        + tab.url);
                runOnUiThread(() -> CrashLog.show(MainActivity.this,
                        "タブが終了しました", tab.url,
                        () -> switchTab(tabs.indexOf(tab))));
            }
        });
        tab.session.setPromptDelegate(new GeckoSession.PromptDelegate() {
            @Override
            public GeckoResult<GeckoSession.PromptDelegate.PromptResponse>
                    onFilePrompt(GeckoSession session,
                                 GeckoSession.PromptDelegate.FilePrompt prompt) {
                pendingFilePrompt = prompt;
                pendingFileResult = new GeckoResult<>();
                Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
                intent.addCategory(Intent.CATEGORY_OPENABLE);
                intent.setType("*/*");
                if (prompt.mimeTypes != null && prompt.mimeTypes.length > 0) {
                    intent.putExtra(Intent.EXTRA_MIME_TYPES, prompt.mimeTypes);
                }
                if (prompt.type
                        == GeckoSession.PromptDelegate.FilePrompt.Type.MULTIPLE) {
                    intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
                }
                try {
                    startActivityForResult(intent, REQUEST_FILE_PROMPT);
                } catch (Exception e) {
                    pendingFileResult.complete(prompt.dismiss());
                    pendingFilePrompt = null;
                    pendingFileResult = null;
                }
                return pendingFileResult;
            }
        });
        tab.session.setPermissionDelegate(permissionDelegate(tab));
        tab.session.setMediaSessionDelegate(new org.mozilla.geckoview.MediaSession.Delegate() {
            @Override
            public void onPlay(GeckoSession session,
                               org.mozilla.geckoview.MediaSession media) {
                tab.mediaPlaying = true;
            }
            @Override
            public void onPause(GeckoSession session,
                                org.mozilla.geckoview.MediaSession media) {
                tab.mediaPlaying = false;
            }
            @Override
            public void onStop(GeckoSession session,
                               org.mozilla.geckoview.MediaSession media) {
                tab.mediaPlaying = false;
            }
        });
        tab.session.open(runtime());
        attachInject(tab.session);
        tab.suspended = false;
    }

    private void suspendTab(Tab tab) {
        if (tab == null || tab.suspended || tab.pinned) return;
        if (tab == current() && tabs.size() > 1) {
            int index = tabs.indexOf(tab);
            switchTab(index + 1 < tabs.size() ? index + 1 : index - 1);
        }
        tab.suspended = true;
        if (tab.session != null) tab.session.close();
        tab.session = null;
    }

    private void resumeTab(Tab tab) {
        if (tab == null || !tab.suspended) return;
        attachSession(tab);
        if (isHomeUrl(tab.url)) {
            File page = copyHomeAssets();
            tab.url = HOME_URL;
            tab.title = HOME_TITLE;
            tab.session.loadUri(Uri.fromFile(page).toString());
        } else if (!"about:blank".equals(tab.url)
                && !isWelcomeUrl(tab.url)) {
            tab.session.loadUri(tab.url);
        }
    }

    private String downloadName(WebResponse response) {
        String disposition = response.headers == null ? null
                : response.headers.get("Content-Disposition");
        if (disposition == null && response.headers != null) {
            disposition = response.headers.get("content-disposition");
        }
        if (disposition != null) {
            java.util.regex.Matcher matcher = java.util.regex.Pattern
                    .compile("filename\\*?=(?:UTF-8''|\")?([^\";]+)")
                    .matcher(disposition);
            if (matcher.find()) {
                try {
                    return java.net.URLDecoder.decode(
                            matcher.group(1).trim(), "UTF-8");
                } catch (Exception ignored) {
                    return matcher.group(1).trim();
                }
            }
        }
        String name = Uri.parse(response.uri).getLastPathSegment();
        return name == null || name.isEmpty() ? "download" : name;
    }

    private void saveDownload(WebResponse response) {
        String downloadType = response.headers == null ? null
                : response.headers.get("Content-Type");
        if (downloadType == null && response.headers != null) {
            downloadType = response.headers.get("content-type");
        }
        if (Ext.isExtensionPackage(downloadName(response), response.uri,
                downloadType)) {
            Ext.installFromStream(this, runtime(), response.body,
                    downloadName(response));
            return;
        }
        if (response.requestExternalApp
                && Schemes.action(response.uri) == Schemes.EXTERNAL) {
            confirmExternal(response.uri);
            return;
        }
        String contentType = response.headers == null ? null
                : response.headers.get("Content-Type");
        if (contentType == null && response.headers != null) {
            contentType = response.headers.get("content-type");
        }
        final String name = downloadName(response);
        final boolean pdf = Pdf.isPdf(name, contentType);
        new Thread(() -> {
            try {
                File file = Pdf.saveStream(this, response.body, name);
                runOnUiThread(() -> {
                    if (pdf) {
                        new AlertDialog.Builder(this)
                                .setTitle("PDFを保存しました")
                                .setMessage(file.getName())
                                .setPositiveButton("開く", (dialog, which) ->
                                        openPdfFile(file))
                                .setNegativeButton("閉じる", null)
                                .show();
                    } else {
                        toast("保存しました: " + file.getName());
                    }
                });
            } catch (Exception e) {
                runOnUiThread(() -> toast("ダウンロードできませんでした"));
            }
        }, "baccus-download").start();
    }

    private void openPdfFile(File file) {
        Tab tab = current();
        if (tab == null) return;
        String url = Uri.fromFile(file).toString();
        tab.url = url;
        tab.title = file.getName();
        refreshAddress();
        tab.session.loadUri(url);
    }

    private void pickPdfFile() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("application/pdf");
        intent.putExtra(Intent.EXTRA_MIME_TYPES,
                new String[]{"application/pdf", "application/x-pdf"});
        startActivityForResult(intent, REQUEST_PDF_FILE);
    }

    private void openPdfUri(Uri uri) {
        new Thread(() -> {
            try {
                File file = Pdf.copyUri(this, uri);
                runOnUiThread(() -> openPdfFile(file));
            } catch (Exception e) {
                runOnUiThread(() -> toast("PDFを開けませんでした"));
            }
        }, "baccus-pdf-open").start();
    }

    private void showDownloads() {
        openSidebar("downloads");
    }

    private void confirmExternal(String url) {
        runOnUiThread(() -> new AlertDialog.Builder(this)
                .setTitle(Schemes.label(url) + "を外部アプリで開きますか？")
                .setMessage(url)
                .setPositiveButton("開く", (dialog, which) -> openExternal(url))
                .setNegativeButton("キャンセル", null)
                .show());
    }

    private void openExternal(String url) {
        try {
            Intent intent;
            if ("intent".equals(Schemes.schemeOf(url))) {
                intent = Intent.parseUri(url, Intent.URI_INTENT_SCHEME);
                intent.addCategory(Intent.CATEGORY_BROWSABLE);
                intent.setComponent(null);
                intent.setSelector(null);
            } else {
                intent = new Intent(Intent.ACTION_VIEW, Uri.parse(url));
                intent.addCategory(Intent.CATEGORY_BROWSABLE);
            }
            startActivity(intent);
        } catch (ActivityNotFoundException e) {
            String fallback = Schemes.intentFallback(url);
            if (fallback != null) openInput(fallback);
            else toast("開けるアプリがありません: " + Schemes.label(url));
        } catch (Exception e) {
            toast("外部アプリを開けませんでした");
        }
    }

    private void handleSchemeUrl(final Tab tab, final String url, boolean userGesture) {
        if (isHomeScheme(url)) {
            showHomeIn(tab);
            return;
        }
        if (torEnabled(this) && !torReady()
                && (Schemes.action(url) == Schemes.FTP
                || Schemes.action(url) == Schemes.GOPHER
                || Schemes.action(url) == Schemes.GATEWAY)) {
            noteTorBlocked(tab, url);
            return;
        }
        if (isStartUrl(url)) {
            finishWelcome(tab);
            return;
        }
        int action = Schemes.action(url);
        if (action == Schemes.FTP || action == Schemes.GOPHER) {
            tab.url = url;
            tab.title = url;
            if (tab == current()) refreshAddress();
            if (!tab.privateMode) BrowserStore.addHistory(this, url, url);
            Remote.open(this, url, new Remote.Callback() {
                @Override
                public void page(String title, String html) {
                    runOnUiThread(() -> {
                        tab.title = title;
                        tab.session.load(new GeckoSession.Loader()
                                .data(html, "text/html"));
                    });
                }

                @Override
                public void downloaded(File file, boolean pdf) {
                    runOnUiThread(() -> {
                        if (Ext.isExtensionPackage(file.getName(),
                                null, null)) {
                            Ext.installFromLocalFile(MainActivity.this,
                                    runtime(), file, true);
                        } else if (pdf) {
                            new AlertDialog.Builder(MainActivity.this)
                                    .setTitle("PDFを保存しました")
                                    .setMessage(file.getName())
                                    .setPositiveButton("開く", (dialog, which) ->
                                            openPdfFile(file))
                                    .setNegativeButton("閉じる", null)
                                    .show();
                        } else if (Schemes.isPdfUrl(file.getName())
                                || file.getName().toLowerCase().matches(
                                        ".*\\.(png|jpe?g|gif|webp|txt|html?)$")) {
                            tab.session.loadUri(Uri.fromFile(file).toString());
                            toast("保存しました: " + file.getName());
                        } else {
                            toast("保存しました: " + file.getName());
                        }
                    });
                }

                @Override
                public void error(String message) {
                    runOnUiThread(() -> {
                        String html = "<html><head><meta charset='utf-8'>"
                                + "<meta name='viewport' content='width=device-width,"
                                + "initial-scale=1'><style>body{font-family:sans-serif;"
                                + "color:#111;background:#f2f2f7;padding:36px 22px}"
                                + "p{color:#6e6e73;word-break:break-all}</style></head>"
                                + "<body><h1>開けませんでした</h1><p>"
                                + android.text.TextUtils.htmlEncode(url) + "</p><p>"
                                + android.text.TextUtils.htmlEncode(message)
                                + "</p></body></html>";
                        tab.session.load(new GeckoSession.Loader()
                                .data(html, "text/html"));
                    });
                }
            });
        } else if (action == Schemes.GATEWAY) {
            String gateway = Schemes.gatewayUrl(url);
            toast(Schemes.label(url) + "をゲートウェイ経由で開きます");
            if (gateway != null) {
                tab.url = gateway;
                if (tab == current()) refreshAddress();
                tab.session.loadUri(gateway);
            }
        } else if (action == Schemes.EXTERNAL) {
            if (userGesture) confirmExternal(url);
            else toast("外部アプリへの移動を止めました: " + Schemes.label(url));
        } else if (action == Schemes.NOTICE) {
            if ("urn".equals(Schemes.schemeOf(url))) {
                String query = url.substring(url.indexOf(':') + 1)
                        .replace(':', ' ');
                openInput(query);
            } else {
                toast(Schemes.label(url) + "はページとして開けません");
            }
        }
    }

    private void promptRemoteUrl() {
        EditText input = new EditText(this);
        input.setHint("ftp:// / gopher://");
        input.setSingleLine(true);
        new AlertDialog.Builder(this)
                .setTitle("FTP / Gopherを開く")
                .setView(input)
                .setPositiveButton("開く", (dialog, which) ->
                        openInput(input.getText().toString()))
                .setNegativeButton("キャンセル", null)
                .show();
    }

    private Tab current() {
        return tabs.isEmpty() ? null : tabs.get(Math.min(currentTab, tabs.size() - 1));
    }

    private void switchTab(int index) {
        if (tabs.isEmpty()) return;
        index = Math.max(0, Math.min(index, tabs.size() - 1));
        Tab old = current();
        if (old != null && index != currentTab && old.session != null) {
            old.session.setActive(false);
        }
        currentTab = index;
        Tab tab = current();
        tab.lastUsed = System.currentTimeMillis();
        currentWorkspace = tab.workspace;
        resumeTab(tab);
        applyPwaChrome(tab);
        applySidebarPerSite(tab);
        tab.session.setActive(true);
        geckoView.setSession(tab.session);
        refreshAddress();
        updateNavButtons();
    }

    private void closeTab(Tab tab) {
        int index = tabs.indexOf(tab);
        if (index < 0) return;
        if (!tab.privateMode && !isBlankUrl(tab.url)
                && FeatureStore.boolByKey(this, "undoCloseTab", true)) {
            closedTabs.add(0, new String[]{tab.title, tab.url,
                    tab.group, tab.workspace, tab.container});
            while (closedTabs.size() > 50) {
                closedTabs.remove(closedTabs.size() - 1);
            }
            saveClosedTabs();
        }
        if (tab == splitTab) toggleSplit(null);
        if (tab == welcomeTab) {
            welcomeTab = null;
            welcomeReturnTab = null;
        }
        if (tab.session != null) tab.session.close();
        tabs.remove(index);
        if (tabs.isEmpty()) {
            tabs.add(createTab());
            currentTab = 0;
            switchTab(0);
            showStartPage();
        } else {
            switchTab(Math.min(index, tabs.size() - 1));
        }
        updateNavButtons();
    }

    private void updateNavButtons() {
        Tab tab = current();
        if (backButton != null) {
            backButton.setAlpha(tab != null && tab.canGoBack ? 1f : 0.3f);
        }
        if (forwardButton != null) {
            forwardButton.setVisibility(tab != null && tab.canGoForward
                    ? View.VISIBLE : View.GONE);
        }
        if (tabsButton != null) {
            tabsButton.setBadge(FeatureStore.boolByKey(
                    this, "tabCountBadge", true)
                    ? String.valueOf(tabs.size()) : "");
        }
    }

    private String computeUiStamp() {
        Ui.Palette palette = Ui.palette(this);
        StringBuilder sb = new StringBuilder();
        sb.append(palette.bg).append('/').append(palette.surface).append('/')
                .append(palette.text).append('/').append(palette.accent)
                .append('/').append(Ui.presetId(this))
                .append('/').append(Ui.barPosition(this))
                .append('/').append(Ui.barHeight(this))
                .append('/').append(Ui.barCorner(this))
                .append('/').append(Ui.barMargin(this))
                .append('/').append(Ui.barOpacity(this))
                .append('/').append(Ui.barBorder(this))
                .append('/').append(Ui.iconSize(this))
                .append('/').append(Ui.iconStroke(this))
                .append('/').append(Ui.rowHeight(this))
                .append('/').append(Ui.tabsLayout(this))
                .append('/').append(Ui.toolbarTabsButton(this))
                .append('/').append(Ui.photoStamp(this))
                .append('/').append(Ui.pinnedVisible(this))
                .append('/').append(Ui.pinnedItems(this).toString());
        for (String id : Ui.sidebarOrder(this)) {
            sb.append('/').append(id).append(Ui.sidebarEnabled(this, id) ? 1 : 0);
        }
        return sb.toString();
    }

    private void toast(String msg) {
        runOnUiThread(() -> Toast.makeText(this, msg, Toast.LENGTH_SHORT).show());
    }

    @Override
    protected void onCreate(Bundle saved) {
        super.onCreate(saved);
        CrashLog.install(this);
        currentActivity = new WeakReference<>(this);
        Ext.noteForeground(this);
        try {
            nativeLoaded = nativeFeatureCount() > 0;
        } catch (Throwable t) {
            nativeLoaded = false;
        }
        Ui.migrateSidebar(this);
        Ui.myItems(this);
        Ui.pinnedItems(this);
        Ui.syncBarPositionFromFeature(this);
        Ui.syncTabsLayoutFromFeature(this);
        Ui.applyWindow(this);
        rootView = new FrameLayout(this);
        rootView.setBackground(Ui.pageBackground(this));
        geckoView = new GeckoView(this);
        rootView.addView(geckoView, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT));
        progress = new ProgressBar(this, null,
                android.R.attr.progressBarStyleHorizontal);
        progress.setMax(100);
        progress.setProgressTintList(
                ColorStateList.valueOf(Ui.palette(this).accent));
        progress.setProgressBackgroundTintList(
                ColorStateList.valueOf(Color.TRANSPARENT));
        progress.setVisibility(View.GONE);
        FrameLayout.LayoutParams progressParams = new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(2));
        progressParams.gravity = Gravity.TOP;
        rootView.addView(progress, progressParams);
        rootView.addView(edgeStrip(Gravity.LEFT, 1));
        rootView.addView(edgeStrip(Gravity.RIGHT, 2));
        rootView.addView(edgeStrip(Gravity.TOP, 3));
        buildChrome();
        setContentView(rootView);
        requestRuntimePermissions();
        restoreSessionTabs();
        if (tabs.isEmpty()) tabs.add(createTab());
        switchTab(Math.min(currentTab, tabs.size() - 1));
        handleIntent(getIntent(), true);
        startAutomation();
        startShakeWatcher();
        FeatureActions.autoBackup(this);
        applyAppLock(false);
        CrashLog.consumePending(this);
    }

    private void buildChrome() {
        uiStamp = computeUiStamp();
        Ui.applyWindow(this);
        rootView.setBackground(Ui.pageBackground(this));
        progress.setProgressTintList(
                ColorStateList.valueOf(Ui.palette(this).accent));
        barView = buildBar();
        rootView.addView(barView);
        FrameLayout.LayoutParams barParams =
            (FrameLayout.LayoutParams) barView.getLayoutParams();
        FrameLayout.LayoutParams progressParams = new FrameLayout.LayoutParams(
            ViewGroup.LayoutParams.MATCH_PARENT, dp(2));
        progressParams.gravity = barParams.gravity;
        progressParams.setMargins(barParams.leftMargin, barParams.topMargin,
            barParams.rightMargin, barParams.bottomMargin);
        progress.setLayoutParams(progressParams);
        rootView.bringChildToFront(progress);
        buildSidebar(rootView);
        buildFindBar(rootView);
        updateNavButtons();
    }

    private void rebuildChromeIfNeeded() {
        Ui.syncBarPositionFromFeature(this);
        Ui.syncTabsLayoutFromFeature(this);
        if (computeUiStamp().equals(uiStamp)) return;
        copyHomeAssets();
        String addressText = address == null ? "" : address.getText().toString();
        boolean addressFocused = address != null && address.hasFocus();
        if (barView != null) rootView.removeView(barView);
        if (sidebarScrim != null) rootView.removeView(sidebarScrim);
        if (findBar != null) rootView.removeView(findBar);
        buildChrome();
        if (splitVisible && splitTab != null) showSplit();
        if (addressFocused) {
            address.setText(addressText);
            address.requestFocus();
            address.selectAll();
        } else {
            refreshAddress();
        }
    }

    private View buildBar() {
        Ui.Palette palette = Ui.palette(this);
        int iconTouch = Math.min(
                Math.max(34, Ui.iconSize(this) + 14),
                Math.max(34, Ui.barHeight(this)));
        LinearLayout bar = new LinearLayout(this);
        bar.setOrientation(LinearLayout.HORIZONTAL);
        bar.setGravity(Gravity.CENTER_VERTICAL);
        bar.setClipChildren(true);
        bar.setClipToPadding(true);
        int barColor = Color.argb(Ui.barOpacity(this) * 255 / 100,
                Color.red(palette.bar), Color.green(palette.bar),
                Color.blue(palette.bar));
        android.graphics.drawable.Drawable barPhoto =
                Ui.photoBarBackground(this, Ui.barCorner(this),
                        Ui.barBorder(this));
        bar.setBackground(barPhoto != null ? barPhoto
                : Ui.barBorder(this)
                ? Ui.roundedStroke(this, barColor, Ui.barCorner(this), palette.line)
                : Ui.rounded(this, barColor, Ui.barCorner(this)));
        bar.setElevation(0);
        bar.setPadding(dp(4), 0, dp(4), 0);
        Ui.IconView sidebar = Ui.iconButton(this, "sidebar", "サイドバー",
                v -> openSidebar(sidebarSection));
        bar.addView(sidebar, new LinearLayout.LayoutParams(
                dp(iconTouch), ViewGroup.LayoutParams.MATCH_PARENT));
        backButton = Ui.iconButton(this, "back", "戻る", v -> {
            Tab tab = current();
            if (tab != null && tab.session != null && tab.canGoBack) tab.session.goBack();
        });
        bar.addView(backButton, new LinearLayout.LayoutParams(
                dp(iconTouch), ViewGroup.LayoutParams.MATCH_PARENT));
        forwardButton = Ui.iconButton(this, "forward", "進む", v -> {
            Tab tab = current();
            if (tab != null && tab.session != null && tab.canGoForward) tab.session.goForward();
        });
        forwardButton.setVisibility(View.GONE);
        bar.addView(forwardButton, new LinearLayout.LayoutParams(
                dp(iconTouch), ViewGroup.LayoutParams.MATCH_PARENT));
        FrameLayout addressWrap = new FrameLayout(this);
        addressWrap.setMinimumWidth(0);
        address = new EditText(this);
        address.setMinimumWidth(0);
        address.setMinWidth(0);
        address.setTextSize(15);
        address.setTextColor(palette.text);
        address.setHint("");
        address.setSingleLine(true);
        address.setEllipsize(android.text.TextUtils.TruncateAt.MIDDLE);
        address.setGravity(Gravity.CENTER);
        address.setBackgroundColor(Color.TRANSPARENT);
        address.setPadding(dp(6), 0, dp(30), 0);
        address.setImeOptions(EditorInfo.IME_ACTION_GO);
        address.setInputType(android.text.InputType.TYPE_CLASS_TEXT
                | android.text.InputType.TYPE_TEXT_FLAG_NO_SUGGESTIONS);
        address.setOnEditorActionListener((v, actionId, event) -> {
            openInput(address.getText().toString());
            address.clearFocus();
            hideKeyboard();
            return true;
        });
        address.setOnFocusChangeListener((v, hasFocus) -> {
            address.setGravity(hasFocus
                    ? Gravity.CENTER_VERTICAL | Gravity.LEFT : Gravity.CENTER);
            if (hasFocus) {
                Tab tab = current();
                address.setText(tab == null || isBlankUrl(tab.url)
                        ? "" : tab.url);
                address.selectAll();
            } else {
                refreshAddress();
            }
        });
        addressWrap.addView(address, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT));
        Ui.IconView reload = Ui.iconButton(this, "reload", "再読込", v -> {
            Tab tab = current();
            if (tab != null && tab.session != null) tab.session.reload();
        });
        reload.setIconColor(palette.muted);
        FrameLayout.LayoutParams reloadParams = new FrameLayout.LayoutParams(
                dp(30), ViewGroup.LayoutParams.MATCH_PARENT);
        reloadParams.gravity = Gravity.RIGHT | Gravity.CENTER_VERTICAL;
        addressWrap.addView(reload, reloadParams);
        address.setOnLongClickListener(v -> {
            if (!FeatureStore.boolByKey(this, "pasteAndGo", true)) {
                return false;
            }
            ClipboardManager clipboard = (ClipboardManager)
                    getSystemService(CLIPBOARD_SERVICE);
            if (clipboard != null && clipboard.hasPrimaryClip()
                    && clipboard.getPrimaryClip().getItemCount() > 0) {
                CharSequence text = clipboard.getPrimaryClip()
                        .getItemAt(0).coerceToText(this);
                if (text != null && !text.toString().trim().isEmpty()) {
                    openInput(text.toString().trim());
                    return true;
                }
            }
            return false;
        });
        attachAddressSwipe(addressWrap);
        LinearLayout.LayoutParams addressParams = new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.MATCH_PARENT, 1f);
        bar.addView(addressWrap, addressParams);
        tabsButton = Ui.iconButton(this, "tabs", "タブ一覧",
                v -> openSidebar("tabs"));
        tabsButton.setBadge(String.valueOf(Math.max(1, tabs.size())));
        tabsButton.setOnLongClickListener(v -> {
            newTab("about:blank");
            return true;
        });
        if (Ui.toolbarTabsButton(this)) {
            bar.addView(tabsButton, new LinearLayout.LayoutParams(
                    dp(iconTouch), ViewGroup.LayoutParams.MATCH_PARENT));
        }
        if (Ui.pinnedVisible(this)) {
            JSONArray pinned = Ui.pinnedItems(this);
            int pinnedCount = Math.min(4, pinned.length());
            for (int i = 0; i < pinnedCount; i++) {
                JSONObject item = pinned.optJSONObject(i);
                if (item == null) continue;
                Ui.IconView pinnedButton = Ui.iconButton(this,
                        Ui.itemIcon(item), Ui.itemTitle(this, item),
                        v -> runItem(item, false));
                pinnedButton.setOnLongClickListener(v -> {
                    openSettingsMode("pinned");
                    return true;
                });
                bar.addView(pinnedButton, new LinearLayout.LayoutParams(
                        dp(iconTouch),
                        ViewGroup.LayoutParams.MATCH_PARENT));
            }
        }
        bar.setOnTouchListener(new View.OnTouchListener() {
            private float downX;
            private float downY;
            @Override
            public boolean onTouch(View v, MotionEvent event) {
                if (event.getAction() == MotionEvent.ACTION_DOWN) {
                    downX = event.getX();
                    downY = event.getY();
                } else if (event.getAction() == MotionEvent.ACTION_UP) {
                    float dx = event.getX() - downX;
                    float dy = event.getY() - downY;
                    if (Math.abs(dx) > dp(72)
                            && Math.abs(dx) > Math.abs(dy) * 2) {
                        String mode = FeatureStore.strByKey(
                                MainActivity.this, "tabBarSwipe",
                                "タブバー横スワイプ");
                        if (mode.contains("タブ")) {
                            swipeAddressTab(dx);
                        } else {
                            Tab tab = current();
                            if (tab != null && tab.session != null) {
                                if (dx > 0 && tab.canGoBack) {
                                    tab.session.goBack();
                                } else if (dx < 0 && tab.canGoForward) {
                                    tab.session.goForward();
                                }
                            }
                        }
                        haptic();
                        return true;
                    }
                }
                return false;
            }
        });
        FrameLayout.LayoutParams params = new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(Ui.barHeight(this)));
        int margin = Ui.barMargin(this);
        if ("top".equals(Ui.barPosition(this))) {
            params.gravity = Gravity.TOP;
            params.setMargins(dp(margin), dp(margin), dp(margin), 0);
        } else {
            params.gravity = Gravity.BOTTOM;
            params.setMargins(dp(margin), 0, dp(margin),
                    dp(margin == 0 ? 0 : Math.max(8, margin)));
        }
        bar.setLayoutParams(params);
        return bar;
    }

    private void attachAddressSwipe(final View wrap) {
        address.setOnTouchListener(new View.OnTouchListener() {
            private float downX;
            private float downY;
            private long downTime;
            private boolean swiping;
            private boolean tracking;

            @Override
            public boolean onTouch(View v, MotionEvent event) {
                if (address.hasFocus()) return false;
                switch (event.getActionMasked()) {
                    case MotionEvent.ACTION_DOWN:
                        downX = event.getRawX();
                        downY = event.getRawY();
                        downTime = event.getEventTime();
                        swiping = false;
                        tracking = true;
                        return true;
                    case MotionEvent.ACTION_MOVE:
                        if (!tracking) return true;
                        float dx = event.getRawX() - downX;
                        float dy = event.getRawY() - downY;
                        if (!swiping && Math.abs(dx) > dp(14)
                                && Math.abs(dx) > Math.abs(dy) * 1.5f) {
                            swiping = true;
                            if (wrap.getParent() != null) {
                                wrap.getParent()
                                        .requestDisallowInterceptTouchEvent(true);
                            }
                        }
                        if (swiping) {
                            float shift = Math.max(-dp(72),
                                    Math.min(dp(72), dx * 0.35f));
                            wrap.setTranslationX(shift);
                        }
                        return true;
                    case MotionEvent.ACTION_UP:
                        if (!tracking) return true;
                        tracking = false;
                        float upDx = event.getRawX() - downX;
                        float upDy = event.getRawY() - downY;
                        wrap.animate().translationX(0).setDuration(140).start();
                        int threshold = (int) Math.max(28,
                                84 - FeatureStore.numByKey(
                                        MainActivity.this,
                                        "gestureSensitivity", 50));
                        if (swiping && Math.abs(upDx) > dp(threshold)
                                && Math.abs(upDx) > Math.abs(upDy) * 1.5f) {
                            swipeAddressTab(upDx);
                        } else if (!swiping
                                && Math.abs(upDx) <= dp(14)
                                && Math.abs(upDy) <= dp(14)) {
                            address.requestFocus();
                            InputMethodManager imm = (InputMethodManager)
                                    getSystemService(INPUT_METHOD_SERVICE);
                            if (imm != null) {
                                imm.showSoftInput(address,
                                        InputMethodManager.SHOW_IMPLICIT);
                            }
                            if (event.getEventTime() - downTime > 450) {
                                address.post(() -> address.performLongClick());
                            }
                        }
                        swiping = false;
                        return true;
                    case MotionEvent.ACTION_CANCEL:
                        tracking = false;
                        swiping = false;
                        wrap.animate().translationX(0).setDuration(120).start();
                        return true;
                    default:
                        return true;
                }
            }
        });
    }

    private void swipeAddressTab(float dx) {
        if (tabs.isEmpty()) return;
        if (dx < -dp(180)) {
            newTab("about:blank");
        } else if (dx < 0) {
            if (currentTab + 1 < tabs.size()) switchTab(currentTab + 1);
            else newTab("about:blank");
        } else if (currentTab > 0) {
            switchTab(currentTab - 1);
        }
        updateNavButtons();
    }

    private boolean insideView(View view, float rawX, float rawY) {
        if (view == null || view.getVisibility() != View.VISIBLE) return false;
        int[] location = new int[2];
        view.getLocationOnScreen(location);
        return rawX >= location[0] && rawX < location[0] + view.getWidth()
                && rawY >= location[1]
                && rawY < location[1] + view.getHeight();
    }

    @Override
    public boolean dispatchTouchEvent(MotionEvent event) {
        if (event.getActionMasked() == MotionEvent.ACTION_DOWN
                && getCurrentFocus() != null
                && !insideView(barView, event.getRawX(), event.getRawY())
                && !insideView(findBar, event.getRawX(), event.getRawY())
                && !insideView(sidebarScrim, event.getRawX(),
                        event.getRawY())) {
            if (address != null && address.hasFocus()) address.clearFocus();
            if (findInput != null && findInput.hasFocus()) {
                findInput.clearFocus();
            }
            hideKeyboard();
        }
        return super.dispatchTouchEvent(event);
    }

    private void raiseSidebarAboveKeyboard() {
        if (sidebarScrim == null || rootView == null) return;
        android.graphics.Rect visible = new android.graphics.Rect();
        rootView.getWindowVisibleDisplayFrame(visible);
        int[] location = new int[2];
        rootView.getLocationOnScreen(location);
        int overlap = Math.max(0,
                location[1] + rootView.getHeight() - visible.bottom);
        sidebarScrim.setPadding(0, 0, 0, overlap);
    }

    private void hideKeyboard() {
        InputMethodManager imm = (InputMethodManager)
                getSystemService(INPUT_METHOD_SERVICE);
        if (imm != null && getCurrentFocus() != null) {
            imm.hideSoftInputFromWindow(
                    getCurrentFocus().getWindowToken(), 0);
        }
    }

    private void buildFindBar(FrameLayout root) {
        Ui.Palette palette = Ui.palette(this);
        findBar = new LinearLayout(this);
        findBar.setOrientation(LinearLayout.HORIZONTAL);
        findBar.setGravity(Gravity.CENTER_VERTICAL);
        android.graphics.drawable.Drawable findPhoto =
                Ui.photoBarBackground(this, 22, true);
        findBar.setBackground(findPhoto != null ? findPhoto
                : Ui.roundedStroke(this, palette.surface, 22,
                palette.line));
        findBar.setElevation(0);
        findBar.setPadding(dp(12), 0, dp(4), 0);
        findBar.setVisibility(View.GONE);
        findInput = new EditText(this);
        findInput.setTextSize(15);
        findInput.setTextColor(palette.text);
        findInput.setHint("");
        findInput.setSingleLine(true);
        findInput.setBackgroundColor(Color.TRANSPARENT);
        findInput.setImeOptions(EditorInfo.IME_ACTION_SEARCH);
        findInput.setOnEditorActionListener((v, actionId, event) -> {
            runFind(true);
            return true;
        });
        findBar.addView(findInput, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.MATCH_PARENT, 1f));
        findCount = Ui.text(this, "", 13, palette.muted, false);
        findBar.addView(findCount);
        Ui.IconView prev = Ui.iconButton(this, "chevronUp", "前へ",
                v -> runFind(false));
        findBar.addView(prev, new LinearLayout.LayoutParams(
                dp(36), ViewGroup.LayoutParams.MATCH_PARENT));
        Ui.IconView next = Ui.iconButton(this, "chevronDown", "次へ",
                v -> runFind(true));
        findBar.addView(next, new LinearLayout.LayoutParams(
                dp(36), ViewGroup.LayoutParams.MATCH_PARENT));
        Ui.IconView close = Ui.iconButton(this, "x", "閉じる",
                v -> closeFind());
        findBar.addView(close, new LinearLayout.LayoutParams(
                dp(36), ViewGroup.LayoutParams.MATCH_PARENT));
        FrameLayout.LayoutParams params = new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(44));
        int offset = Ui.barHeight(this) + Ui.barMargin(this) * 2 + 6;
        if ("top".equals(Ui.barPosition(this))) {
            params.gravity = Gravity.TOP;
            params.setMargins(dp(10), dp(offset), dp(10), 0);
        } else {
            params.gravity = Gravity.BOTTOM;
            params.setMargins(dp(10), 0, dp(10), dp(offset));
        }
        root.addView(findBar, params);
    }

    private void openFind() {
        findBar.setVisibility(View.VISIBLE);
        findInput.requestFocus();
        InputMethodManager imm = (InputMethodManager)
                getSystemService(INPUT_METHOD_SERVICE);
        if (imm != null) {
            imm.showSoftInput(findInput, InputMethodManager.SHOW_IMPLICIT);
        }
    }

    private void closeFind() {
        findBar.setVisibility(View.GONE);
        hideKeyboard();
        Tab tab = current();
        if (tab != null) tab.session.getFinder().clear();
    }

    private void runFind(boolean forward) {
        Tab tab = current();
        String query = findInput.getText().toString();
        if (tab == null || query.isEmpty()) return;
        tab.session.getFinder().setDisplayFlags(
                GeckoSession.FINDER_DISPLAY_HIGHLIGHT_ALL);
        int flags = forward ? GeckoSession.FINDER_FIND_FORWARD
                : GeckoSession.FINDER_FIND_BACKWARDS;
        tab.session.getFinder().find(query, flags).accept(result -> {
            runOnUiThread(() -> findCount.setText(result.total > 0
                    ? result.current + "/" + result.total : "0件"));
        }, error -> {
        });
    }

    private View edgeStrip(final int gravity, final int kind) {
        View strip = new View(this);
        FrameLayout.LayoutParams params;
        if (kind == 3) {
            params = new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT, dp(20));
        } else {
            int edgeWidth = (int) Math.max(8, Math.min(48,
                    FeatureStore.numByKey(this, "edgeSwipeWidth", 24)));
            params = new FrameLayout.LayoutParams(dp(edgeWidth),
                    ViewGroup.LayoutParams.MATCH_PARENT);
            params.bottomMargin = dp(72);
        }
        params.gravity = gravity;
        strip.setLayoutParams(params);
        strip.setOnTouchListener(new View.OnTouchListener() {
            private float downX;
            private float downY;
            @Override
            public boolean onTouch(View v, MotionEvent event) {
                if (event.getAction() == MotionEvent.ACTION_DOWN) {
                    downX = event.getRawX();
                    downY = event.getRawY();
                    return true;
                }
                if (event.getAction() == MotionEvent.ACTION_UP) {
                    float dx = event.getRawX() - downX;
                    float dy = event.getRawY() - downY;
                    Tab tab = current();
                    String edgeMode = FeatureStore.strByKey(
                            MainActivity.this, "edgeSwipeAction",
                            "戻る／進む");
                    if (kind == 1 && dx > dp(48)
                            && Math.abs(dx) > Math.abs(dy)) {
                        if (edgeMode.contains("サイドバー")
                                || edgeMode.contains("戻る")) {
                            openSidebar("tabs");
                        } else if (tab != null && tab.session != null
                                && tab.canGoBack) {
                            tab.session.goBack();
                        }
                        haptic();
                    } else if (kind == 2 && dx < -dp(48)
                            && Math.abs(dx) > Math.abs(dy)) {
                        if (tab != null && tab.session != null
                                && tab.canGoForward) {
                            tab.session.goForward();
                        }
                        haptic();
                    } else if (kind == 3 && dy > dp(56)
                            && Math.abs(dy) > Math.abs(dx)) {
                        String pull = FeatureStore.strByKey(
                                MainActivity.this, "pullRefresh",
                                "引っ張る");
                        if (!"オフ".equals(pull) && tab != null
                                && tab.session != null) {
                            tab.session.reload();
                            haptic();
                        }
                    }
                    return true;
                }
                return true;
            }
        });
        return strip;
    }

    private void buildSidebar(FrameLayout root) {
        Ui.Palette palette = Ui.palette(this);
        sidebarScrim = new FrameLayout(this);
        sidebarScrim.setBackgroundColor(palette.scrim);
        sidebarScrim.setVisibility(View.GONE);
        sidebarScrim.setOnClickListener(v -> closeSidebar());
        int width = Math.min(dp(340),
                (int) (getResources().getDisplayMetrics().widthPixels * 0.92f));
        boolean top = Ui.barAtTop(this);
        sidebarPanel = new LinearLayout(this);
        sidebarPanel.setOrientation(LinearLayout.HORIZONTAL);
        android.graphics.drawable.Drawable sidebarPhoto =
                Ui.photoBackground(this, 0);
        if (sidebarPhoto != null) sidebarPanel.setBackground(sidebarPhoto);
        else sidebarPanel.setBackgroundColor(palette.bg);
        sidebarPanel.setOnClickListener(v -> {
        });
        sidebarSections = new LinearLayout(this);
        sidebarSections.setOrientation(LinearLayout.VERTICAL);
        sidebarSections.setGravity(top ? Gravity.TOP : Gravity.BOTTOM);
        sidebarSections.setBackgroundColor(Color.TRANSPARENT);
        sidebarSections.setPadding(dp(6), dp(top ? 10 : 18), dp(6),
                dp(top ? 18 : 10));
        ScrollView railScroll = new ScrollView(this);
        railScroll.setFillViewport(true);
        railScroll.setBackgroundColor(Color.TRANSPARENT);
        railScroll.addView(sidebarSections, new ScrollView.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        LinearLayout railColumn = new LinearLayout(this);
        railColumn.setOrientation(LinearLayout.VERTICAL);
        railColumn.setBackgroundColor(Color.TRANSPARENT);
        railColumn.addView(railScroll, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, 0, 1f));
        myRailHolder = new LinearLayout(this);
        myRailHolder.setOrientation(LinearLayout.VERTICAL);
        myRailHolder.setPadding(dp(6), dp(4), dp(6), dp(10));
        railColumn.addView(myRailHolder, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        sidebarPanel.addView(railColumn, new LinearLayout.LayoutParams(
                dp(64), ViewGroup.LayoutParams.MATCH_PARENT));
        sidebarScroll = new ScrollView(this);
        sidebarScroll.setFillViewport(true);
        sidebarContent = new LinearLayout(this);
        sidebarContent.setOrientation(LinearLayout.VERTICAL);
        sidebarContent.setGravity(top ? Gravity.TOP : Gravity.BOTTOM);
        sidebarContent.setPadding(dp(12), dp(top ? 10 : 18), dp(12),
                dp(top ? 18 : 10));
        sidebarScroll.addView(sidebarContent);
        sidebarPanel.addView(sidebarScroll, new LinearLayout.LayoutParams(
                0, ViewGroup.LayoutParams.MATCH_PARENT, 1f));
        FrameLayout.LayoutParams panelParams = new FrameLayout.LayoutParams(
                width, ViewGroup.LayoutParams.MATCH_PARENT);
        panelParams.gravity = Gravity.LEFT;
        sidebarScrim.addView(sidebarPanel, panelParams);
        root.addView(sidebarScrim, new FrameLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT));
        root.addOnLayoutChangeListener((v, l, t, r, b, ol, ot, or, ob) -> {
            if (sidebarScrim.getVisibility() == View.VISIBLE)
                raiseSidebarAboveKeyboard();
        });
    }

    private LinearLayout sidebarRailItem(String icon, String label,
                                         boolean active,
                                         View.OnClickListener click) {
        Ui.Palette palette = Ui.palette(this);
        LinearLayout item = new LinearLayout(this);
        item.setOrientation(LinearLayout.VERTICAL);
        item.setGravity(Gravity.CENTER);
        item.setBackground(Ui.rounded(this,
                active ? palette.surface2 : Color.TRANSPARENT, 12));
        item.setPadding(dp(2), dp(6), dp(2), dp(6));
        Ui.IconView iconView = new Ui.IconView(this, icon,
                active ? palette.accent : palette.muted);
        item.addView(iconView, new LinearLayout.LayoutParams(dp(22), dp(22)));
        TextView text = Ui.text(this, label, 10,
                active ? palette.text : palette.muted, active);
        text.setSingleLine(true);
        text.setEllipsize(android.text.TextUtils.TruncateAt.END);
        text.setGravity(Gravity.CENTER);
        text.setPadding(0, dp(3), 0, 0);
        item.addView(text, new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT));
        item.setOnClickListener(click);
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT, dp(54));
        params.setMargins(0, dp(2), 0, dp(2));
        item.setLayoutParams(params);
        return item;
    }

    private void renderSidebarSections() {
        sidebarSections.removeAllViews();
        if (myRailHolder != null) {
            myRailHolder.removeAllViews();
            myRailHolder.addView(sidebarRailItem("my", "My",
                    "my".equals(sidebarSection), v -> {
                        sidebarSection = "my";
                        renderSidebar();
                    }));
        }
        boolean top = Ui.barAtTop(this);
        List<String> order = new ArrayList<>();
        for (String id : Ui.sidebarOrder(this)) {
            if (Ui.sidebarEnabled(this, id)) order.add(id);
        }
        for (int n = 0; n < order.size(); n++) {
            String id = top ? order.get(n) : order.get(order.size() - 1 - n);
            final String sectionId = id;
            sidebarSections.addView(sidebarRailItem(Ui.sidebarIcon(id),
                    Ui.sidebarName(this, id), id.equals(sidebarSection), v -> {
                        if (sectionId.startsWith("act:")) {
                            closeSidebar();
                            FeatureActions.run(MainActivity.this,
                                    sectionId.substring(4));
                            return;
                        }
                        if ("pdf".equals(sectionId)) {
                            closeSidebar();
                            pickPdfFile();
                            return;
                        }
                        if ("store".equals(sectionId)) {
                            closeSidebar();
                            showStorePicker();
                            return;
                        }
                        if ("settings".equals(sectionId)) {
                            closeSidebar();
                            startActivity(new Intent(this,
                                    SettingsActivity.class));
                            return;
                        }
                        sidebarSection = sectionId;
                        renderSidebar();
                    }));
        }
    }

    private void openSidebar(String section) {
        if (section != null && section.startsWith("act:")) {
            FeatureActions.run(this, section.substring(4));
            return;
        }
        if ("pdf".equals(section)) {
            pickPdfFile();
            return;
        }
        if ("store".equals(section)) {
            showStorePicker();
            return;
        }
        if ("my".equals(section) || "widgets".equals(section)) {
            sidebarSection = "my";
            renderSidebar();
            raiseSidebarAboveKeyboard();
            rootView.bringChildToFront(sidebarScrim);
            sidebarScrim.setVisibility(View.VISIBLE);
            sidebarPanel.setTranslationX(-dp(340));
            sidebarPanel.animate().translationX(0).setDuration(180).start();
            return;
        }
        if (Ui.sidebarEnabled(this, section)) sidebarSection = section;
        else {
            for (String id : Ui.sidebarOrder(this)) {
                if (!id.startsWith("act:") && Ui.sidebarEnabled(this, id)) {
                    sidebarSection = id;
                    break;
                }
            }
        }
        renderSidebar();
        raiseSidebarAboveKeyboard();
        rootView.bringChildToFront(sidebarScrim);
        sidebarScrim.setVisibility(View.VISIBLE);
        sidebarPanel.setTranslationX(-dp(340));
        sidebarPanel.animate().translationX(0).setDuration(180).start();
    }

    private void closeSidebar() {
        if (sidebarScrim.getVisibility() != View.VISIBLE) return;
        sidebarPanel.animate().translationX(-dp(340)).setDuration(150)
                .withEndAction(() -> sidebarScrim.setVisibility(View.GONE))
                .start();
    }

    private TextView sidebarEmpty(String text) {
        Ui.Palette palette = Ui.palette(this);
        TextView t = Ui.text(this, text, 14, palette.muted, false);
        t.setGravity(Gravity.CENTER);
        t.setPadding(0, dp(28), 0, dp(28));
        return t;
    }

    private LinearLayout entryCard() {
        LinearLayout card = Ui.card(this);
        LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT);
        params.setMargins(0, 0, 0, dp(14));
        card.setLayoutParams(params);
        return card;
    }

    private void reverseChildren(LinearLayout parent) {
        List<View> children = new ArrayList<>();
        for (int i = 0; i < parent.getChildCount(); i++) {
            children.add(parent.getChildAt(i));
        }
        parent.removeAllViews();
        for (int i = children.size() - 1; i >= 0; i--) {
            parent.addView(children.get(i));
        }
    }

    private void renderSidebar() {
        renderSidebarSections();
        sidebarContent.removeAllViews();
        if ("tabs".equals(sidebarSection)) renderTabsSection();
        else if ("bookmarks".equals(sidebarSection)
                || "history".equals(sidebarSection)) renderEntriesSection();
        else if ("extensions".equals(sidebarSection)) renderExtensionsSection();
        else if ("downloads".equals(sidebarSection)) renderDownloadsSection();
        else if ("userscripts".equals(sidebarSection)) renderUserScriptsSection();
        else if ("my".equals(sidebarSection)
                || "widgets".equals(sidebarSection)) renderMySection();
        else if ("clock".equals(sidebarSection)) renderClockSection();
        else if ("settings".equals(sidebarSection)) renderSettingsSection();
        if (!Ui.barAtTop(this) && !"tabs".equals(sidebarSection)
                && !"my".equals(sidebarSection)
                && !"widgets".equals(sidebarSection)
                && !"clock".equals(sidebarSection)) {
            for (int i = 0; i < sidebarContent.getChildCount(); i++) {
                View child = sidebarContent.getChildAt(i);
                if (child instanceof LinearLayout) {
                    reverseChildren((LinearLayout) child);
                }
            }
            reverseChildren(sidebarContent);
        }
        if (sidebarScroll != null) {
            final boolean top = Ui.barAtTop(this);
            boolean scrollable = !"tabs".equals(sidebarSection)
                    || tabs.size() > tabStackLimit();
            if ("my".equals(sidebarSection)) scrollable = true;
            sidebarScroll.setVerticalScrollBarEnabled(scrollable);
            sidebarScroll.post(() -> sidebarScroll.fullScroll(
                    top ? View.FOCUS_UP : View.FOCUS_DOWN));
        }
    }

    private View tabCloseButton(int index) {
        Ui.Palette palette = Ui.palette(this);
        Ui.IconView close = Ui.iconButton(this, "x", "タブを閉じる", v -> {
            closeTab(tabs.get(index));
            renderSidebar();
        });
        close.setIconColor(palette.muted);
        return close;
    }

    private int tabStackLimit() {
        float density = getResources().getDisplayMetrics().density;
        int screenDp = (int) (getResources().getDisplayMetrics().heightPixels
                / density);
        int available = Math.max(200, screenDp - 190);
        return Math.max(6, Math.min(16, available / 54));
    }

    private String hostOf(String url) {
        if (url == null) return null;
        try {
            String host = Uri.parse(url).getHost();
            return host == null || host.isEmpty() ? null : host;
        } catch (Exception e) {
            return null;
        }
    }

    private void fetchFavicon(final Tab tab) {
        String host = hostOf(tab.url);
        if (host == null) return;
        if (!host.equals(tab.faviconHost)) {
            tab.faviconHost = host;
            tab.favicon = null;
        }
        if (tab.favicon != null) return;
        Bitmap cached = faviconCache.get(host);
        if (cached != null) {
            tab.favicon = cached;
            return;
        }
        if (FeatureStore.prefs(this).getBoolean("tor.enabled", false)) return;
        synchronized (faviconPending) {
            if (faviconPending.contains(host)) return;
            faviconPending.add(host);
        }
        new Thread(() -> {
            Bitmap bitmap = null;
            for (String scheme : new String[]{"https", "http"}) {
                HttpURLConnection conn = null;
                try {
                    conn = (HttpURLConnection) new URL(
                            scheme + "://" + host + "/favicon.ico")
                            .openConnection();
                    conn.setConnectTimeout(3000);
                    conn.setReadTimeout(3000);
                    conn.setInstanceFollowRedirects(true);
                    conn.setRequestProperty("User-Agent", "Baccus/1.0");
                    if (conn.getResponseCode() != 200) continue;
                    InputStream in = conn.getInputStream();
                    ByteArrayOutputStream out = new ByteArrayOutputStream();
                    byte[] buf = new byte[8192];
                    int read;
                    while ((read = in.read(buf)) > 0
                            && out.size() < 262144) {
                        out.write(buf, 0, read);
                    }
                    in.close();
                    byte[] bytes = out.toByteArray();
                    bitmap = BitmapFactory.decodeByteArray(
                            bytes, 0, bytes.length);
                    if (bitmap != null) break;
                } catch (Exception ignored) {
                } finally {
                    if (conn != null) conn.disconnect();
                }
            }
            synchronized (faviconPending) {
                faviconPending.remove(host);
            }
            if (bitmap == null) return;
            Bitmap scaled = bitmap;
            if (bitmap.getWidth() > 64 || bitmap.getHeight() > 64) {
                scaled = Bitmap.createScaledBitmap(bitmap, 64, 64, true);
            }
            final Bitmap result = scaled;
            faviconCache.put(host, result);
            runOnUiThread(() -> {
                for (Tab t : tabs) {
                    if (host.equals(hostOf(t.url))) {
                        t.faviconHost = host;
                        t.favicon = result;
                    }
                }
                if (sidebarScrim != null
                        && sidebarScrim.getVisibility() == View.VISIBLE
                        && "tabs".equals(sidebarSection)) {
                    renderSidebar();
                }
            });
        }, "baccus-favicon").start();
    }

    private View faviconView(Tab tab, int sizeDp) {
        Ui.Palette palette = Ui.palette(this);
        fetchFavicon(tab);
        FrameLayout box = new FrameLayout(this);
        box.setBackground(Ui.rounded(this, palette.surface2, 8));
        box.setClipToOutline(true);
        if (isHomeUrl(tab.url)) {
            box.setBackground(Ui.rounded(this, Color.WHITE, 8));
            ImageView image = new ImageView(this);
            image.setImageResource(R.mipmap.ic_launcher_white);
            image.setScaleType(ImageView.ScaleType.FIT_CENTER);
            box.addView(image, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT));
        } else if (tab.favicon != null) {
            ImageView image = new ImageView(this);
            image.setImageBitmap(tab.favicon);
            image.setScaleType(ImageView.ScaleType.FIT_CENTER);
            int pad = dp(Math.max(3, sizeDp / 7));
            image.setPadding(pad, pad, pad, pad);
            box.addView(image, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT));
        } else {
            TextView initial = Ui.text(this, initialOf(tab),
                    sizeDp >= 40 ? 20 : 14, palette.muted, true);
            initial.setGravity(Gravity.CENTER);
            box.addView(initial, new FrameLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.MATCH_PARENT));
        }
        return box;
    }

    private void attachTabSwipe(final View cell, final int index) {
        cell.setOnTouchListener(new View.OnTouchListener() {
            private float downX;
            private float downY;
            private boolean dragging;

            @Override
            public boolean onTouch(View v, MotionEvent event) {
                switch (event.getActionMasked()) {
                    case MotionEvent.ACTION_DOWN:
                        downX = event.getRawX();
                        downY = event.getRawY();
                        dragging = false;
                        return true;
                    case MotionEvent.ACTION_MOVE:
                        float dx = event.getRawX() - downX;
                        float dy = event.getRawY() - downY;
                        if (!dragging && Math.abs(dx) > dp(14)
                                && Math.abs(dx) > Math.abs(dy) * 1.5f) {
                            dragging = true;
                            if (v.getParent() != null) {
                                v.getParent()
                                        .requestDisallowInterceptTouchEvent(true);
                            }
                        }
                        if (dragging) {
                            v.setTranslationX(dx);
                            float fade = Math.min(0.55f,
                                    Math.abs(dx) / Math.max(1f, v.getWidth()));
                            v.setAlpha(1f - fade);
                        }
                        return true;
                    case MotionEvent.ACTION_UP:
                        float upDx = event.getRawX() - downX;
                        float upDy = event.getRawY() - downY;
                        if (dragging && (Math.abs(upDx) > dp(72)
                                || Math.abs(upDx) > v.getWidth() * 0.4f)) {
                            if (index < tabs.size()
                                    && FeatureStore.boolByKey(
                                            MainActivity.this,
                                            "swipeCloseTab", true)) {
                                if (upDx < 0) {
                                    closeTab(tabs.get(index));
                                } else {
                                    suspendTab(tabs.get(index));
                                }
                            }
                            renderSidebar();
                        } else if (dragging) {
                            v.animate().translationX(0).alpha(1f)
                                    .setDuration(150).start();
                        } else if (Math.abs(upDx) <= dp(14)
                                && Math.abs(upDy) <= dp(14)) {
                            v.performClick();
                        }
                        dragging = false;
                        return true;
                    case MotionEvent.ACTION_CANCEL:
                        dragging = false;
                        v.animate().translationX(0).alpha(1f)
                                .setDuration(120).start();
                        return true;
                    default:
                        return true;
                }
            }
        });
    }

    private LinearLayout tabCard(int index, int heightDp, int faviconDp,
                                 boolean showUrl) {
        Ui.Palette palette = Ui.palette(this);
        Tab tab = tabs.get(index);
        LinearLayout cell = new LinearLayout(this);
        cell.setOrientation(LinearLayout.HORIZONTAL);
        cell.setGravity(Gravity.CENTER_VERTICAL);
        cell.setBackground(index == currentTab
                ? Ui.roundedStroke(this, palette.surface, 12, palette.accent, 2f)
                : Ui.roundedStroke(this, palette.surface, 12, palette.line));
        cell.setPadding(dp(10), dp(6), dp(4), dp(6));
        cell.setMinimumHeight(dp(heightDp));
        cell.setElevation(dp(1));
        cell.addView(faviconView(tab, faviconDp),
                new LinearLayout.LayoutParams(dp(faviconDp), dp(faviconDp)));
        LinearLayout texts = new LinearLayout(this);
        texts.setOrientation(LinearLayout.VERTICAL);
        texts.setPadding(dp(10), 0, 0, 0);
        TextView title = Ui.text(this,
                isHomeUrl(tab.url) ? HOME_TITLE
                        : tab.title.isEmpty() ? "新しいタブ" : tab.title,
                14, palette.text, index == currentTab);
        title.setSingleLine(true);
        title.setEllipsize(android.text.TextUtils.TruncateAt.END);
        texts.addView(title);
        if (showUrl) {
            TextView url = Ui.text(this,
                    isHomeUrl(tab.url) ? HOME_URL
                            : isWelcomeUrl(tab.url) ? "Welcome to Baccus"
                            : "about:blank".equals(tab.url) ? "" : tab.url,
                    11, palette.muted, false);
            url.setSingleLine(true);
            url.setEllipsize(android.text.TextUtils.TruncateAt.END);
            url.setPadding(0, dp(2), 0, 0);
            texts.addView(url);
        }
        cell.addView(texts, new LinearLayout.LayoutParams(0,
                ViewGroup.LayoutParams.WRAP_CONTENT, 1f));
        String tabBadge = tab.pinned ? "固定"
                : tab.privateMode ? "プライベート"
                : !tab.group.isEmpty() ? tab.group
                : !tab.container.isEmpty() ? tab.container
                : tab.mediaPlaying ? "再生中" : "";
        if (!tabBadge.isEmpty()) {
            TextView badge = Ui.text(this, tabBadge, 11,
                    tab.privateMode
                            && FeatureStore.boolByKey(this,
                                    "privateTabColor", true)
                            ? palette.accent : palette.muted, false);
            badge.setPadding(dp(4), 0, dp(2), 0);
            cell.addView(badge);
        }
        if (tab.suspended) {
            TextView badge = Ui.text(this, "停止中", 11, palette.muted,
                    false);
            badge.setPadding(dp(4), 0, dp(2), 0);
            cell.addView(badge);
            cell.setAlpha(0.55f);
        }
        cell.addView(tabCloseButton(index),
                new LinearLayout.LayoutParams(dp(30), dp(30)));
        cell.setOnClickListener(v -> {
            switchTab(index);
            closeSidebar();
        });
        attachTabSwipe(cell, index);
        return cell;
    }

    private void renderTabsSection() {
        boolean top = Ui.barAtTop(this);
        if (FeatureStore.boolByKey(this, "tabSearch", true)) {
            LinearLayout searchCard = entryCard();
            searchCard.addView(Ui.row(this, "search", "タブ検索",
                    currentWorkspace, null, true, v -> tabSearchDialog()));
            sidebarContent.addView(searchCard);
        }
        LinearLayout actions = entryCard();
        actions.addView(Ui.row(this, "plus", "新しいタブ", null, null, false,
                v -> {
                    closeSidebar();
                    newTab("about:blank");
                }));
        if (!top) sidebarContent.addView(actions);
        for (int i = 0; i < tabs.size(); i++) {
            LinearLayout cell = tabCard(i, 44, 26, true);
            LinearLayout.LayoutParams params =
                    new LinearLayout.LayoutParams(
                            ViewGroup.LayoutParams.MATCH_PARENT,
                            ViewGroup.LayoutParams.WRAP_CONTENT);
            params.setMargins(0, dp(3), 0, dp(3));
            sidebarContent.addView(cell, params);
        }
        if (top) sidebarContent.addView(actions);
    }

    private String initialOf(Tab tab) {
        if (isHomeUrl(tab.url)) return "H";
        String source = tab.title.isEmpty() ? tab.url : tab.title;
        source = source.replace("https://", "").replace("http://", "");
        return source.isEmpty() ? "b"
                : source.substring(0, 1).toUpperCase();
    }

    private void renderEntriesSection() {
        List<BrowserStore.Entry> entries =
                BrowserStore.list(this, sidebarSection);
        if (entries.isEmpty()) {
            sidebarContent.addView(sidebarEmpty("まだありません"));
            return;
        }
        LinearLayout card = entryCard();
        for (int i = 0; i < entries.size(); i++) {
            BrowserStore.Entry entry = entries.get(i);
            card.addView(Ui.row(this, null, entry.title, entry.url, null,
                    false, v -> {
                        closeSidebar();
                        openInput(entry.url);
                    }));
            if (i + 1 < entries.size()) card.addView(Ui.divider(this, 16));
        }
        sidebarContent.addView(card);
        if ("history".equals(sidebarSection)) {
            LinearLayout actions = entryCard();
            actions.addView(Ui.row(this, "trash", "履歴を消す", null, null,
                    false, v -> {
                        BrowserStore.clearHistory(this);
                        renderSidebar();
                    }));
            sidebarContent.addView(actions);
        }
    }

    private long extensionsSyncedAt = 0;

    private void renderExtensionsSection() {
        if (runtimeOrNull() != null
                && System.currentTimeMillis() - extensionsSyncedAt > 3000) {
            extensionsSyncedAt = System.currentTimeMillis();
            runtimeOrNull().getWebExtensionController().list()
                    .accept(list -> {
                        if (list != null) {
                            for (WebExtension e : list) {
                                if (!e.isBuiltIn
                                        && !"baccus-inject@kyrokage-ame"
                                                .equals(e.id)) {
                                    Ext.remember(this, e);
                                    Ext.attachDelegates(this, e);
                                }
                            }
                        }
                        runOnUiThread(() -> {
                            if (sidebarScrim != null
                                    && sidebarScrim.getVisibility()
                                            == View.VISIBLE
                                    && "extensions".equals(sidebarSection)) {
                                renderSidebar();
                            }
                        });
                    }, error -> {
                    });
        }
        List<String[]> installed = installedExtensions();
        List<String[]> nativeList = Ext.nativeExtensions(this);
        if (installed.isEmpty() && nativeList.isEmpty()) {
            sidebarContent.addView(sidebarEmpty("まだありません"));
        } else {
            LinearLayout card = entryCard();
            boolean first = true;
            for (String[] ext : installed) {
                if (!first) card.addView(Ui.divider(this, 16));
                first = false;
                LinearLayout extRow = Ui.row(this, "puzzle", ext[1],
                        ext[2] + ("true".equals(ext[3]) ? "・有効" : "・無効"),
                        null, true, v -> {
                            closeSidebar();
                            openExtensionById(ext[0]);
                        });
                extRow.setOnLongClickListener(v -> {
                    extensionActionsById(ext[0]);
                    return true;
                });
                card.addView(extRow);
            }
            for (String[] ext : nativeList) {
                if (!first) card.addView(Ui.divider(this, 16));
                first = false;
                card.addView(Ui.row(this, "puzzle", ext[1],
                        ext[3] + ("true".equals(ext[4]) ? "・有効" : "・無効"),
                        null, true, v -> openSettingsMode("extensions")));
            }
            sidebarContent.addView(card);
        }
        LinearLayout actions = entryCard();
        actions.addView(Ui.row(this, "store", "拡張機能ストアを開く",
                "Firefox", null, true, v -> {
                    closeSidebar();
                    showStorePicker();
                }));
        actions.addView(Ui.divider(this, 54));
        actions.addView(Ui.row(this, "file", "ファイルから追加",
                ".xpi / .crx / .zip / .baccus-ext", null, true, v -> {
                    closeSidebar();
                    pickExtensionFile();
                }));
        sidebarContent.addView(actions);
    }

    private void renderDownloadsSection() {
        File[] files = Pdf.downloadDir(this).listFiles();
        if (files == null || files.length == 0) {
            sidebarContent.addView(sidebarEmpty("まだありません"));
            return;
        }
        java.util.Arrays.sort(files,
                (a, b) -> Long.compare(b.lastModified(), a.lastModified()));
        LinearLayout card = entryCard();
        for (int i = 0; i < files.length; i++) {
            File file = files[i];
            boolean extPackage = Ext.isExtensionPackage(file.getName(),
                    null, null)
                    || file.getName().toLowerCase().endsWith(".zip");
            card.addView(Ui.row(this, extPackage ? "puzzle" : "file",
                    file.getName(),
                    Math.max(1, file.length() / 1024) + " KB"
                            + (extPackage ? "・タップで追加" : ""),
                    null, false,
                    v -> {
                        if (extPackage) {
                            closeSidebar();
                            Ext.installFromLocalFile(this, runtime(),
                                    file, false);
                        } else if (Schemes.isPdfUrl(file.getName())) {
                            closeSidebar();
                            openPdfFile(file);
                        } else {
                            toast(file.getAbsolutePath());
                        }
                    }));
            if (i + 1 < files.length) card.addView(Ui.divider(this, 54));
        }
        sidebarContent.addView(card);
    }

    private void renderUserScriptsSection() {
        List<UserScripts.Script> scripts = UserScripts.list(this);
        if (scripts.isEmpty()) {
            sidebarContent.addView(sidebarEmpty("まだありません"));
        } else {
            LinearLayout card = entryCard();
            for (int i = 0; i < scripts.size(); i++) {
                UserScripts.Script script = scripts.get(i);
                card.addView(Ui.row(this, "script", script.name, script.match,
                        script.enabled ? "有効" : "無効", true,
                        v -> openSettingsMode("userscripts")));
                if (i + 1 < scripts.size()) card.addView(Ui.divider(this, 54));
            }
            sidebarContent.addView(card);
        }
        LinearLayout actions = entryCard();
        actions.addView(Ui.row(this, "plus", "ユーザースクリプトを管理",
                "追加・テンプレート・有効/無効", null, true,
                v -> openSettingsMode("userscripts")));
        sidebarContent.addView(actions);
    }

    private void renderClockSection() {
        Ui.Palette palette = Ui.palette(this);
        LinearLayout clock = entryCard();
        java.text.SimpleDateFormat format =
                new java.text.SimpleDateFormat("HH:mm", java.util.Locale.JAPAN);
        TextView time = Ui.text(this,
                format.format(new java.util.Date()), 30, palette.text, false);
        time.setGravity(Gravity.CENTER);
        time.setPadding(0, dp(14), 0, dp(2));
        clock.addView(time);
        java.text.SimpleDateFormat dateFormat =
                new java.text.SimpleDateFormat("M月d日 EEEE",
                        java.util.Locale.JAPAN);
        TextView date = Ui.text(this,
                dateFormat.format(new java.util.Date()), 13, palette.muted,
                false);
        date.setGravity(Gravity.CENTER);
        date.setPadding(0, 0, 0, dp(14));
        clock.addView(date);
        sidebarContent.addView(clock);
    }

    private String myItemValue(JSONObject item) {
        String kind = Ui.itemKind(item);
        String key = Ui.itemValue(item);
        if ("act".equals(kind) && "net17".equals(key)) {
            return torShortStatus(this);
        }
        if ("act".equals(kind) && "desktopSiteToggle".equals(key)) {
            return current() != null && current().desktop ? "オン" : "オフ";
        }
        if ("act".equals(kind) && "bookmark".equals(key)
                && current() != null
                && BrowserStore.isBookmarked(this, current().url)) {
            return "済";
        }
        if ("act".equals(kind) && "openStore".equals(key)) return "Firefox";
        if ("sec".equals(kind) && "tabs".equals(key)) {
            return String.valueOf(tabs.size());
        }
        return null;
    }

    private void renderMySection() {
        JSONArray items = Ui.myItems(this);
        boolean top = Ui.barAtTop(this);
        List<List<JSONObject>> runs = new ArrayList<>();
        List<String> categories = new ArrayList<>();
        for (int i = 0; i < items.length(); i++) {
            JSONObject item = items.optJSONObject(i);
            if (item == null) continue;
            String category = Ui.itemCategory(this, item);
            if (categories.isEmpty()
                    || !category.equals(categories.get(categories.size() - 1))) {
                categories.add(category);
                runs.add(new ArrayList<>());
            }
            runs.get(runs.size() - 1).add(item);
        }
        if (runs.isEmpty()) {
            sidebarContent.addView(sidebarEmpty("まだありません"));
            LinearLayout card = entryCard();
            card.addView(Ui.row(this, "my", "Myを編集", null,
                    null, true, v -> openSettingsMode("my")));
            sidebarContent.addView(card);
            return;
        }
        if (expandedMyGroups.isEmpty()) {
            expandedMyGroups.add(categories.get(0));
        }
        List<View> cards = new ArrayList<>();
        for (int r = 0; r < runs.size(); r++) {
            String category = categories.get(r);
            List<JSONObject> run = runs.get(r);
            LinearLayout card = Ui.card(this);
            boolean expanded = expandedMyGroups.contains(category);
            card.addView(Ui.row(this,
                    expanded ? "chevronUp" : "chevronDown", category, null,
                    expanded ? "開" : "閉", true, v -> {
                        if (expandedMyGroups.contains(category)) {
                            expandedMyGroups.remove(category);
                        } else {
                            expandedMyGroups.add(category);
                        }
                        renderSidebar();
                    }));
            if (expanded) {
                for (JSONObject item : run) {
                    card.addView(Ui.divider(this, 54));
                    String sub = null;
                    if ("site".equals(Ui.itemKind(item))
                            || "rss".equals(Ui.itemKind(item))) {
                        sub = Ui.itemUrl(item);
                    }
                    card.addView(Ui.row(this, Ui.itemIcon(item),
                            Ui.itemTitle(this, item), sub,
                            myItemValue(item), false,
                            v -> runItem(item, true)));
                }
            }
            LinearLayout.LayoutParams params = new LinearLayout.LayoutParams(
                    ViewGroup.LayoutParams.MATCH_PARENT,
                    ViewGroup.LayoutParams.WRAP_CONTENT);
            params.setMargins(0, dp(top ? 0 : 10), 0, dp(top ? 10 : 0));
            card.setLayoutParams(params);
            cards.add(card);
        }
        if (top) {
            for (View card : cards) sidebarContent.addView(card);
        } else {
            for (int i = cards.size() - 1; i >= 0; i--) {
                sidebarContent.addView(cards.get(i));
            }
        }
        LinearLayout editCard = entryCard();
        editCard.addView(Ui.row(this, "my", "Myを編集", null, null, true,
                v -> openSettingsMode("my")));
        sidebarContent.addView(editCard);
    }

    private void runItem(JSONObject item, boolean fromSidebar) {
        if (item == null) return;
        String kind = Ui.itemKind(item);
        if ("act".equals(kind)) {
            if (fromSidebar) closeSidebar();
            FeatureActions.run(this, Ui.itemValue(item));
            return;
        }
        if ("sec".equals(kind)) {
            String id = Ui.itemValue(item);
            if ("my".equals(id) || "widgets".equals(id)) {
                openSidebar("my");
                return;
            }
            if ("pdf".equals(id)) {
                closeSidebar();
                pickPdfFile();
                return;
            }
            if ("store".equals(id)) {
                closeSidebar();
                showStorePicker();
                return;
            }
            if ("settings".equals(id)) {
                closeSidebar();
                startActivity(new Intent(this, SettingsActivity.class));
                return;
            }
            if (sidebarScrim != null
                    && sidebarScrim.getVisibility() == View.VISIBLE) {
                sidebarSection = id;
                renderSidebar();
            } else {
                openSidebar(id);
            }
            return;
        }
        if ("site".equals(kind)) {
            if (fromSidebar) closeSidebar();
            openInput(Ui.itemUrl(item));
            return;
        }
        if ("rss".equals(kind)) {
            if (fromSidebar) closeSidebar();
            showRss(Ui.itemTitle(this, item), Ui.itemUrl(item));
        }
    }

    private String rssText(String raw) {
        if (raw == null) return "";
        String text = raw.trim();
        if (text.startsWith("<![CDATA[") && text.endsWith("]]>")) {
            text = text.substring(9, text.length() - 3);
        }
        return text.replace("&amp;", "&").replace("&lt;", "<")
                .replace("&gt;", ">").replace("&quot;", "\"")
                .replace("&#39;", "'").trim();
    }

    private void showRss(String title, String feedUrl) {
        if (feedUrl == null || feedUrl.isEmpty()) return;
        if (FeatureStore.prefs(this).getBoolean("tor.enabled", false)) {
            openInput(feedUrl);
            return;
        }
        toast("RSSを読み込み中");
        new Thread(() -> {
            List<String[]> entries = new ArrayList<>();
            try {
                HttpURLConnection conn = (HttpURLConnection)
                        new URL(feedUrl).openConnection();
                conn.setConnectTimeout(6000);
                conn.setReadTimeout(6000);
                conn.setInstanceFollowRedirects(true);
                conn.setRequestProperty("User-Agent", "Baccus/1.0");
                InputStream in = conn.getInputStream();
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buf = new byte[8192];
                int read;
                while ((read = in.read(buf)) > 0 && out.size() < 1048576) {
                    out.write(buf, 0, read);
                }
                in.close();
                String xml = new String(out.toByteArray(),
                        StandardCharsets.UTF_8);
                java.util.regex.Matcher blocks = java.util.regex.Pattern
                        .compile("(?is)<(item|entry)\\b.*?</\\1>")
                        .matcher(xml);
                while (blocks.find() && entries.size() < 50) {
                    String block = blocks.group();
                    String entryTitle = "";
                    String entryLink = "";
                    java.util.regex.Matcher titleMatch =
                            java.util.regex.Pattern.compile(
                                    "(?is)<title[^>]*>(.*?)</title>")
                                    .matcher(block);
                    if (titleMatch.find()) {
                        entryTitle = rssText(titleMatch.group(1));
                    }
                    java.util.regex.Matcher linkMatch =
                            java.util.regex.Pattern.compile(
                                    "(?is)<link[^>]*href=[\"']([^\"']+)[\"']")
                                    .matcher(block);
                    if (linkMatch.find()) {
                        entryLink = rssText(linkMatch.group(1));
                    } else {
                        java.util.regex.Matcher plainLink =
                                java.util.regex.Pattern.compile(
                                        "(?is)<link[^>]*>(.*?)</link>")
                                        .matcher(block);
                        if (plainLink.find()) {
                            entryLink = rssText(plainLink.group(1));
                        }
                    }
                    if (!entryTitle.isEmpty() && !entryLink.isEmpty()) {
                        entries.add(new String[]{entryTitle, entryLink});
                    }
                }
            } catch (Exception ignored) {
            }
            runOnUiThread(() -> {
                if (entries.isEmpty()) {
                    toast("RSSを読み込めませんでした");
                    openInput(feedUrl);
                    return;
                }
                String[] names = new String[entries.size()];
                for (int i = 0; i < entries.size(); i++) {
                    names[i] = entries.get(i)[0];
                }
                new AlertDialog.Builder(this)
                        .setTitle(title == null || title.isEmpty()
                                ? "RSS" : title)
                        .setItems(names, (dialog, which) ->
                                openInput(entries.get(which)[1]))
                        .setNeutralButton("フィードを開く",
                                (dialog, which) -> openInput(feedUrl))
                        .setNegativeButton("閉じる", null)
                        .show();
            });
        }, "baccus-rss").start();
    }

    private void renderSettingsSection() {
        LinearLayout card = entryCard();
        card.addView(Ui.row(this, "settings", "設定", null, null, true,
                v -> openSettingsMode("basic")));
        card.addView(Ui.divider(this, 54));
        card.addView(Ui.row(this, "widget", "カスタム機能", null, null, true,
                v -> openSettingsMode("custom")));
        card.addView(Ui.divider(this, 54));
        card.addView(Ui.row(this, "brush", "スタイルとテーマ", null, null,
                true, v -> openSettingsMode("style")));
        card.addView(Ui.divider(this, 54));
        card.addView(Ui.row(this, "sidebar", "サイドバー項目", null, null,
                true, v -> openSettingsMode("sidebar")));
        card.addView(Ui.divider(this, 54));
        card.addView(Ui.row(this, "my", "My", null, null,
                true, v -> openSettingsMode("my")));
        card.addView(Ui.divider(this, 54));
        card.addView(Ui.row(this, "rss", "固定ボタン", null, null,
                true, v -> openSettingsMode("pinned")));
        card.addView(Ui.divider(this, 54));
        card.addView(Ui.row(this, "home", "ホームページ", null, null,
                true, v -> openSettingsMode("home")));
        sidebarContent.addView(card);
    }

    private void openSettingsMode(String mode) {
        closeSidebar();
        Intent intent = new Intent(this, SettingsActivity.class);
        intent.putExtra("mode", mode);
        startActivity(intent);
    }

    private List<String[]> installedExtensions() {
        List<String[]> out = new ArrayList<>();
        try {
            JSONArray arr = new JSONArray(
                    FeatureStore.prefs(this).getString("extensions.installed", "[]"));
            for (int i = 0; i < arr.length(); i++) {
                JSONObject o = arr.optJSONObject(i);
                if (o != null) {
                    out.add(new String[]{o.optString("id"), o.optString("name"),
                            o.optString("version"), String.valueOf(o.optBoolean("enabled", true))});
                }
            }
        } catch (Exception ignored) {
        }
        return out;
    }

    private void addToHome(Tab tab) {
        try {
            ShortcutManager manager = getSystemService(ShortcutManager.class);
            if (manager == null || !manager.isRequestPinShortcutSupported()) {
                toast("ホーム画面への追加に対応していないランチャーです");
                return;
            }
            Intent intent = new Intent(this, MainActivity.class);
            intent.setAction(Intent.ACTION_VIEW);
            intent.putExtra("url", tab.url);
            String label = tab.title.isEmpty() ? "Baccus" : tab.title;
            if (label.length() > 24) label = label.substring(0, 24);
            ShortcutInfo info = new ShortcutInfo.Builder(this,
                    "baccus-" + Math.abs(tab.url.hashCode()))
                    .setShortLabel(label)
                    .setLongLabel(label)
                    .setIcon(Icon.createWithResource(this,
                            appIconResource()))
                    .setIntent(intent)
                    .build();
            manager.requestPinShortcut(info, null);
        } catch (Exception e) {
            toast("ホーム画面に追加できませんでした");
        }
    }

    private void showStorePicker() {
        closeSidebar();
        newTab("https://addons.mozilla.org/ja/android/");
    }

    private void pickExtensionFile() {
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        intent.putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true);
        startActivityForResult(intent, REQUEST_EXT_FILE);
    }

    private void openExtensionManager() {
        runtime().getWebExtensionController().list().accept(list -> {
            runOnUiThread(() -> {
                List<WebExtension> extensions = new ArrayList<>();
                if (list != null) {
                    for (WebExtension e : list) {
                        if (!e.isBuiltIn
                                && !"baccus-inject@kyrokage-ame".equals(e.id)) {
                            extensions.add(e);
                            Ext.remember(this, e);
                            Ext.attachDelegates(this, e);
                        }
                    }
                }
                if (extensions.isEmpty()) {
                    toast("拡張機能はまだありません");
                    return;
                }
                String[] names = new String[extensions.size()];
                for (int i = 0; i < extensions.size(); i++) {
                    WebExtension e = extensions.get(i);
                    names[i] = Ext.displayName(e) + (e.metaData.enabled ? "（有効）" : "（無効）");
                }
                Ui.dialogItems(this, "拡張機能", names, which ->
                        extensionActions(extensions.get(which)));
            });
        }, error -> toast("拡張機能を取得できませんでした"));
    }

    public void openExtensionUrl(String url) {
        Tab tab = createTab();
        tabs.add(tab);
        switchTab(tabs.size() - 1);
        tab.url = url;
        tab.title = "";
        refreshAddress();
        tab.session.loadUri(url);
    }

    public GeckoResult<GeckoSession> createExtensionTab(String url,
                                                        boolean active) {
        Tab tab = createTab();
        tabs.add(tab);
        if (active) switchTab(tabs.size() - 1);
        if (url != null && !url.isEmpty()) {
            tab.url = url;
            if (active) refreshAddress();
            tab.session.loadUri(url);
        }
        return GeckoResult.fromValue(tab.session);
    }

    private void openExtensionById(String id) {
        runtime().getWebExtensionController().list().accept(list -> {
            WebExtension target = null;
            if (list != null) {
                for (WebExtension e : list) {
                    if (id.equals(e.id)) target = e;
                }
            }
            final WebExtension found = target;
            runOnUiThread(() -> {
                if (found == null) {
                    Ext.showError(this, "拡張機能が見つかりません",
                            "一覧を更新しました。もう一度追加してください。");
                    Ext.forget(this, id);
                    return;
                }
                Ext.remember(this, found);
                Ext.attachDelegates(this, found);
                if (Ext.openExtensionPage(this, found, false)) return;
                if (Ext.openExtensionPage(this, found, true)) return;
                extensionActions(found);
            });
        }, error -> Ext.showError(this, "拡張機能を取得できませんでした",
                String.valueOf(error.getMessage())));
    }

    private void extensionActionsById(String id) {
        runtime().getWebExtensionController().list().accept(list -> {
            WebExtension target = null;
            if (list != null) {
                for (WebExtension e : list) {
                    if (id.equals(e.id)) target = e;
                }
            }
            final WebExtension found = target;
            runOnUiThread(() -> {
                if (found == null) {
                    toast("拡張機能が見つかりません");
                    Ext.forget(this, id);
                    renderSidebar();
                    return;
                }
                Ext.attachDelegates(this, found);
                extensionActions(found);
            });
        }, error -> toast("拡張機能を取得できませんでした"));
    }

    private void extensionActions(WebExtension extension) {
        boolean enabled = extension.metaData != null
                && extension.metaData.enabled;
        String[] actions = {"設定ページを開く", "ポップアップを開く",
                enabled ? "無効にする" : "有効にする", "権限", "削除"};
        Ui.dialogItems(this, Ext.displayName(extension), actions, which -> {
            if (which == 0) {
                closeSidebar();
                if (!Ext.openExtensionPage(this, extension, false)) {
                    Ext.showError(this, "設定ページがありません",
                            Ext.displayName(extension)
                                    + " には設定ページがありません");
                }
            } else if (which == 1) {
                closeSidebar();
                if (!Ext.openExtensionPage(this, extension, true)) {
                    Ext.showError(this, "ポップアップがありません",
                            Ext.displayName(extension)
                                    + " にはポップアップがありません");
                }
            } else if (which == 2) {
                if (enabled) {
                    runtime().getWebExtensionController().disable(extension,
                            org.mozilla.geckoview.WebExtensionController
                                    .EnableSource.USER)
                            .accept(e -> {
                                Ext.remember(this, e);
                                toast("無効にしました");
                                renderSidebar();
                            }, error -> Ext.showError(this,
                                    "変更できませんでした",
                                    String.valueOf(error.getMessage())
                                            + Ext.stateText(extension)));
                } else {
                    runtime().getWebExtensionController().enable(extension,
                            org.mozilla.geckoview.WebExtensionController
                                    .EnableSource.USER)
                            .accept(e -> {
                                Ext.remember(this, e);
                                Ext.attachDelegates(this, e);
                                toast(e.metaData != null && e.metaData.enabled
                                        ? "有効にしました"
                                        : "有効になっていません");
                                renderSidebar();
                            }, error -> Ext.showError(this,
                                    "有効化できませんでした",
                                    String.valueOf(error.getMessage())
                                            + Ext.stateText(extension)));
                }
            } else if (which == 3) {
                Ui.dialog(this, "権限", Ext.permissionsText(extension),
                        "閉じる", null, null, null);
            } else {
                runtime().getWebExtensionController().uninstall(extension)
                        .accept(v -> {
                            Ext.forget(this, extension.id);
                            toast("削除しました");
                            renderSidebar();
                        }, error -> Ext.showError(this,
                                "削除できませんでした",
                                String.valueOf(error.getMessage())));
            }
        });
    }

    @Override
    protected void onActivityResult(int requestCode, int resultCode, Intent data) {
        super.onActivityResult(requestCode, resultCode, data);
        if (requestCode == REQUEST_EXT_FILE && resultCode == RESULT_OK
                && data != null) {
            ClipData clip = data.getClipData();
            if (clip != null && clip.getItemCount() > 1) {
                List<Uri> uris = new ArrayList<>();
                for (int i = 0; i < clip.getItemCount(); i++) {
                    uris.add(clip.getItemAt(i).getUri());
                }
                Ext.installFromFiles(this, runtime(), uris);
            } else if (data.getData() != null) {
                Uri uri = data.getData();
                Ext.installFromFile(this, runtime(), uri,
                        Ext.displayName(this, uri));
            } else if (clip != null && clip.getItemCount() == 1
                    && clip.getItemAt(0).getUri() != null) {
                Uri uri = clip.getItemAt(0).getUri();
                Ext.installFromFile(this, runtime(), uri,
                        Ext.displayName(this, uri));
            } else {
                Ext.showError(this, "追加できませんでした",
                        "選んだファイルを受け取れませんでした");
            }
        } else if (requestCode == REQUEST_PDF_FILE && resultCode == RESULT_OK
                && data != null && data.getData() != null) {
            openPdfUri(data.getData());
        } else if (requestCode == REQUEST_IMPORT_FILE
                && resultCode == RESULT_OK && data != null
                && data.getData() != null) {
            importFile(data.getData(), pendingImportKind);
        } else if (requestCode == REQUEST_VOICE
                && resultCode == RESULT_OK && data != null) {
            java.util.ArrayList<String> results = data.getStringArrayListExtra(
                    RecognizerIntent.EXTRA_RESULTS);
            if (results != null && !results.isEmpty()) {
                openInput(results.get(0));
            }
        } else if (requestCode == REQUEST_SCREEN_RECORD) {
            if (resultCode == RESULT_OK && data != null) {
                startScreenRecord(data);
            } else {
                toast("画面録画を開始できませんでした");
            }
        } else if (requestCode == REQUEST_FILE_PROMPT) {
            GeckoSession.PromptDelegate.FilePrompt prompt = pendingFilePrompt;
            GeckoResult<GeckoSession.PromptDelegate.PromptResponse> result =
                    pendingFileResult;
            pendingFilePrompt = null;
            pendingFileResult = null;
            if (prompt == null || result == null) return;
            if (resultCode != RESULT_OK || data == null) {
                result.complete(prompt.dismiss());
                return;
            }
            ClipData clip = data.getClipData();
            if (clip != null && clip.getItemCount() > 0) {
                Uri[] uris = new Uri[clip.getItemCount()];
                for (int i = 0; i < clip.getItemCount(); i++) {
                    uris[i] = clip.getItemAt(i).getUri();
                }
                result.complete(prompt.confirm(this, uris));
            } else if (data.getData() != null) {
                result.complete(prompt.confirm(this, data.getData()));
            } else {
                result.complete(prompt.dismiss());
            }
        }
    }

    @Override
    public void onRequestPermissionsResult(int requestCode,
            String[] permissions, int[] grantResults) {
        super.onRequestPermissionsResult(requestCode, permissions,
                grantResults);
        if (requestCode == REQUEST_ANDROID_PERMISSION
                && pendingAndroidPermission != null) {
            boolean granted = grantResults.length > 0;
            for (int result : grantResults) {
                if (result != PackageManager.PERMISSION_GRANTED) {
                    granted = false;
                }
            }
            if (granted) pendingAndroidPermission.grant();
            else pendingAndroidPermission.reject();
            pendingAndroidPermission = null;
        }
    }

    private void handleIntent(Intent intent, boolean initial) {
        String action = intent.getStringExtra("action");
        if ("featureAction".equals(action)) {
            String key = intent.getStringExtra("key");
            if (initial) showStartPage();
            if (key != null) {
                mainHandler.postDelayed(() ->
                        FeatureActions.run(this, key), 300);
            }
            return;
        }
        if (intent.hasExtra("pwaId")) {
            applyPwaIntent(intent, initial);
            return;
        }
        if ("welcome".equals(action)) {
            showWelcome();
            return;
        }
        if ("installExt".equals(action) && intent.getData() != null) {
            if (initial) showStartPage();
            Uri uri = intent.getData();
            Ext.installFromFile(this, runtime(), uri,
                    Ext.displayName(this, uri));
            return;
        }
        if ("openPdf".equals(action)) {
            if (initial) showStartPage();
            pickPdfFile();
            return;
        }
        if ("downloads".equals(action)) {
            if (initial) showStartPage();
            openSidebar("downloads");
            return;
        }
        String url = intent.getStringExtra("url");
        if (url == null && Intent.ACTION_SEND.equals(intent.getAction())) {
            url = intent.getStringExtra(Intent.EXTRA_TEXT);
        }
        Uri data = intent.getData();
        String type = intent.getType();
        if (url == null && data != null) {
            String s = data.toString();
            String lower = s.toLowerCase();
            if (Pdf.isPdf(Ext.displayName(this, data), type)
                    && ("content".equals(data.getScheme())
                    || "file".equals(data.getScheme()))) {
                openPdfUri(data);
                return;
            }
            if ((type != null && (type.contains("xpinstall")
                    || type.contains("chrome-extension")))
                    || lower.endsWith(".xpi") || lower.endsWith(".crx")
                    || lower.endsWith(".zip") || lower.endsWith(".baccus-ext")) {
                Ext.installFromFile(this, runtime(), data,
                        Ext.displayName(this, data));
                if (initial) showStartPage();
                return;
            }
            url = s;
        }
        if (url != null) {
            if (!initial && FeatureStore.boolByKey(this,
                    "input03", false)) {
                newTabUrl(url, false);
            } else {
                openInput(url);
            }
        } else if (initial) {
            String startup = FeatureStore.strByKey(this, "auto01",
                    "前回タブ復元");
            if ("ホーム".equals(startup)
                    || "スタートページ".equals(startup)) {
                showInitialPage();
            } else if (current() != null
                    && !"about:blank".equals(current().url)
                    && !isHomeUrl(current().url)) {
                openInput(current().url);
            } else {
                showInitialPage();
            }
        }
    }

    @Override
    protected void onNewIntent(Intent intent) {
        super.onNewIntent(intent);
        setIntent(intent);
        handleIntent(intent, false);
    }

    @Override
    protected void onResume() {
        super.onResume();
        currentActivity = new WeakReference<>(this);
        Ext.noteForeground(this);
        rebuildChromeIfNeeded();
        pushInjection();
        if (backgroundAt > 0) applyAppLock(true);
        backgroundAt = 0;
        runAutomation();
    }

    @Override
    protected void onPause() {
        saveSessionTabs();
        backgroundAt = System.currentTimeMillis();
        super.onPause();
    }

    @Override
    protected void onStop() {
        saveSessionTabs();
        if (FeatureStore.boolByKey(this, "appSwitcherBlur", false)) {
            getWindow().addFlags(WindowManager.LayoutParams.FLAG_SECURE);
        }
        super.onStop();
    }

    @Override
    protected void onDestroy() {
        if (FeatureStore.boolByKey(this, "clearOnExit", false)) {
            clearBrowsingData("all");
        }
        saveSessionTabs();
        stopShakeWatcher();
        if (screenRecorder != null) stopScreenRecord();
        super.onDestroy();
    }

    @Override
    public void onConfigurationChanged(Configuration newConfig) {
        super.onConfigurationChanged(newConfig);
        rebuildChromeIfNeeded();
    }

    @Override
    public boolean dispatchKeyEvent(KeyEvent event) {
        if (event.getAction() == KeyEvent.ACTION_DOWN) {
            boolean ctrl = event.isCtrlPressed() || event.isMetaPressed();
            if (ctrl && event.isShiftPressed()
                    && event.getKeyCode() == KeyEvent.KEYCODE_S) {
                toggleSidebarPublic();
                return true;
            }
            if (ctrl && event.isShiftPressed()
                    && event.getKeyCode() == KeyEvent.KEYCODE_D) {
                toggleSplit(null);
                return true;
            }
            if (ctrl && event.getKeyCode() == KeyEvent.KEYCODE_P) {
                printCurrent();
                return true;
            }
            if (event.isAltPressed()
                    && event.getKeyCode() >= KeyEvent.KEYCODE_1
                    && event.getKeyCode() <= KeyEvent.KEYCODE_9) {
                int index = event.getKeyCode() - KeyEvent.KEYCODE_1;
                JSONArray list = FeatureActions.workspaces(this);
                if (index < list.length()) {
                    switchWorkspace(list.optJSONObject(index)
                            .optString("name"));
                }
                return true;
            }
        }
        return super.dispatchKeyEvent(event);
    }

    private boolean isWelcomeUrl(String url) {
        return url != null && url.contains("/welcome/welcome.html");
    }

    private boolean isHomeUrl(String url) {
        return url != null && (HOME_URL.equals(url)
                || url.contains("/home/home.html"));
    }

    private static boolean isHomeScheme(String url) {
        if (url == null) return false;
        String value = url.trim().toLowerCase(java.util.Locale.US);
        return value.equals(HOME_URL) || value.equals(HOME_URL + "/");
    }

    private void showHomeIn(Tab tab) {
        if (tab == null) return;
        int index = tabs.indexOf(tab);
        if (index >= 0 && tab != current()) switchTab(index);
        showStartPage();
    }

    private boolean isBlankUrl(String url) {
        return url == null || "about:blank".equals(url)
                || isWelcomeUrl(url) || isHomeUrl(url);
    }

    private String domainOf(String url) {
        if (url == null || url.startsWith("moz-extension://")) return "";
        Uri uri = Uri.parse(url);
        String host = uri.getHost();
        if (host == null || host.isEmpty()) return url;
        try {
            host = java.net.IDN.toUnicode(host);
        } catch (Exception ignored) {
        }
        int port = uri.getPort();
        return port > 0 ? host + ":" + port : host;
    }

    private void refreshAddress() {
        if (address == null || address.hasFocus()) return;
        Tab tab = current();
        address.setText(tab == null || isBlankUrl(tab.url)
                ? "" : domainOf(tab.url));
    }

    private int appIconResource() {
        String id = Ui.appIconId(this);
        String name = "default".equals(id) ? "ic_launcher"
                : "ic_launcher_" + id;
        int res = getResources().getIdentifier(name, "mipmap",
                getPackageName());
        return res != 0 ? res : R.mipmap.ic_launcher_white;
    }

    private static boolean isStartUrl(String url) {
        if (url == null) return false;
        String value = url.trim().toLowerCase(java.util.Locale.US);
        return value.equals("baccus://start")
                || value.startsWith("baccus://start/")
                || value.startsWith("baccus://start?")
                || value.startsWith("baccus://start#");
    }

    private void finishWelcome(Tab from) {
        FeatureStore.prefs(this).edit()
                .putBoolean(WELCOME_PREF, true).apply();
        hideKeyboard();
        if (sidebarScrim != null
                && sidebarScrim.getVisibility() == View.VISIBLE) {
            closeSidebar();
        }
        Tab target = from != null && tabs.contains(from) ? from
                : welcomeTab != null && tabs.contains(welcomeTab)
                        ? welcomeTab : current();
        Tab back = welcomeReturnTab;
        boolean wasWelcome = target != null
                && (isWelcomeUrl(target.url) || target == welcomeTab);
        welcomeTab = null;
        welcomeReturnTab = null;
        if (target != null && tabs.size() > 1 && wasWelcome) {
            int index = tabs.indexOf(target);
            target.session.close();
            tabs.remove(index);
            int next = back != null && tabs.contains(back)
                    ? tabs.indexOf(back)
                    : Math.min(index, tabs.size() - 1);
            switchTab(next);
            if (isWelcomeUrl(current().url)) showStartPage();
        } else {
            if (target != null && target != current()) {
                switchTab(tabs.indexOf(target));
            }
            showStartPage();
        }
        updateNavButtons();
    }

    private void showInitialPage() {
        if (!FeatureStore.prefs(this).getBoolean(WELCOME_PREF, false)) {
            FeatureStore.prefs(this).edit().putBoolean(WELCOME_PREF, true).apply();
            showWelcome();
        } else {
            showStartPage();
        }
    }

    private void showWelcome() {
        File dir = new File(getFilesDir(), "welcome");
        dir.mkdirs();
        for (String name : WELCOME_FILES) {
            try {
                InputStream in = getAssets().open("welcome/" + name);
                FileOutputStream out = new FileOutputStream(new File(dir, name));
                byte[] buf = new byte[65536];
                int read;
                while ((read = in.read(buf)) > 0) out.write(buf, 0, read);
                in.close();
                out.close();
            } catch (Exception ignored) {
            }
        }
        File page = new File(dir, "welcome.html");
        if (!page.exists()) {
            showStartPage();
            return;
        }
        Tab tab = current();
        boolean reusable = tab == null || "about:blank".equals(tab.url)
                || isWelcomeUrl(tab.url);
        if (!reusable) {
            welcomeReturnTab = tab;
            tab = createTab();
            tabs.add(tab);
            switchTab(tabs.size() - 1);
        } else if (welcomeTab == null || welcomeTab == tab) {
            welcomeReturnTab = null;
        }
        welcomeTab = tab;
        resumeTab(tab);
        tab.url = Uri.fromFile(page).toString();
        tab.title = "Welcome to Baccus";
        tab.favicon = null;
        tab.faviconHost = null;
        tab.session.loadUri(tab.url);
        address.setText("");
        updateNavButtons();
    }

    private String hex(int color) {
        return String.format("#%06x", color & 0xffffff);
    }

    private File copyHomeAssets() {
        File dir = new File(getFilesDir(), "home");
        dir.mkdirs();
        for (String name : new String[]{"home.html", "home.js", "logo.png",
                "icon.png"}) {
            try {
                InputStream in = getAssets().open("home/" + name);
                FileOutputStream out = new FileOutputStream(new File(dir, name));
                byte[] buf = new byte[65536];
                int read;
                while ((read = in.read(buf)) > 0) out.write(buf, 0, read);
                in.close();
                out.close();
            } catch (Exception ignored) {
            }
        }
        try {
            File photoTarget = new File(dir, "theme-photo.jpg");
            if (Ui.photoEnabled(this) && Ui.hasPhoto(this)) {
                InputStream in = new java.io.FileInputStream(
                        Ui.photoFile(this));
                FileOutputStream out = new FileOutputStream(photoTarget);
                byte[] buf = new byte[65536];
                int read;
                while ((read = in.read(buf)) > 0) out.write(buf, 0, read);
                in.close();
                out.close();
            } else if (photoTarget.exists()) {
                photoTarget.delete();
            }
            FileOutputStream themeOut = new FileOutputStream(
                    new File(dir, "theme.js"));
            themeOut.write(("window.__baccusTheme=" + Ui.photoJson(this)
                    + ";").getBytes(StandardCharsets.UTF_8));
            themeOut.close();
        } catch (Exception ignored) {
        }
        String widgets = FeatureStore.prefs(this)
                .getString("home.widgets", null);
        if (widgets != null) {
            try {
                new JSONArray(widgets);
                FileOutputStream out = new FileOutputStream(
                        new File(dir, "widgets.js"));
                out.write(("window.__baccusHomeWidgets=" + widgets + ";")
                        .getBytes(StandardCharsets.UTF_8));
                out.close();
            } catch (Exception ignored) {
            }
        } else {
            try {
                FileOutputStream out = new FileOutputStream(
                        new File(dir, "widgets.js"));
                out.write("window.__baccusHomeWidgets=null;"
                        .getBytes(StandardCharsets.UTF_8));
                out.close();
            } catch (Exception ignored) {
            }
        }
        return new File(dir, "home.html");
    }

    private void showStartPage() {
        File page = copyHomeAssets();
        Tab tab = current();
        if (tab == null) return;
        resumeTab(tab);
        tab.url = HOME_URL;
        tab.title = HOME_TITLE;
        tab.favicon = null;
        tab.faviconHost = null;
        tab.session.loadUri(Uri.fromFile(page).toString());
        if (address != null && !address.hasFocus()) address.setText("");
        applyPwaChrome(tab);
    }

    private void newTab(String url) {
        if (!canAddTab()) return;
        Tab created = createTab();
        created.workspace = currentWorkspace;
        tabs.add(created);
        switchTab(tabs.size() - 1);
        if ("about:blank".equals(url)) showStartPage();
        else openInput(url);
    }

    private String searchTemplate(String engine) {
        switch (engine) {
            case "Google": return "https://www.google.com/search?q=";
            case "Bing": return "https://www.bing.com/search?q=";
            case "Yahoo! JAPAN": return "https://search.yahoo.co.jp/search?p=";
            case "Brave": return "https://search.brave.com/search?q=";
            case "Startpage": return "https://www.startpage.com/sp/search?query=";
            case "Ecosia": return "https://www.ecosia.org/search?q=";
            case "Mojeek": return "https://www.mojeek.com/search?q=";
            case "Yandex": return "https://yandex.com/search/?text=";
            case "Baidu": return "https://www.baidu.com/s?wd=";
            case "Naver": return "https://search.naver.com/search.naver?query=";
            case "Qwant": return "https://www.qwant.com/?q=";
            case "Swisscows": return "https://swisscows.com/en/web?query=";
            case "MetaGer": return "https://metager.org/meta/meta.ger3?eingabe=";
            case "SearXNG": return "https://searx.be/search?q=";
            case "Wikipedia": return "https://ja.wikipedia.org/w/index.php?search=";
            case "YouTube": return "https://www.youtube.com/results?search_query=";
            case "GitHub": return "https://github.com/search?q=";
            case "カスタム": {
                String custom = FeatureStore.prefs(this)
                        .getString("search.customTemplate", "");
                if (custom != null && custom.contains("%s")) return custom;
                if (custom != null && !custom.isEmpty()) return custom;
                return "https://duckduckgo.com/?q=";
            }
            default: return "https://duckduckgo.com/?q=";
        }
    }

    private void openInput(String input) {
        if (input == null) return;
        String s = input.trim();
        if (s.isEmpty()) return;
        if (isStartUrl(s)) {
            finishWelcome(current());
            return;
        }
        if (isHomeScheme(s)) {
            showStartPage();
            return;
        }
        if (Ext.isExtensionUrl(s)) {
            Ext.installFromUrl(this, runtime(), s, null);
            return;
        }
        if (s.startsWith("view-source:")) {
            runPageAction("viewSource");
            return;
        }
        int schemeAction = Schemes.action(s);
        if (schemeAction != Schemes.ENGINE && schemeAction != Schemes.SEARCH) {
            handleSchemeUrl(current(), s, true);
            return;
        }
        String url;
        if (schemeAction == Schemes.ENGINE) {
            url = s;
        } else if (!s.contains(" ") && s.contains(".")) {
            url = "https://" + s;
        } else {
            String engine = FeatureStore.strByKey(this, "searchEngine", "DuckDuckGo");
            String template = searchTemplate(engine);
            try {
                url = template.contains("%s") ? template.replace("%s", URLEncoder.encode(s, "UTF-8")) : template + URLEncoder.encode(s, "UTF-8");
            } catch (UnsupportedEncodingException e) {
                url = template.contains("%s") ? template.replace("%s", s) : template + s;
            }
        }
        Tab tab = current();
        resumeTab(tab);
        tab.url = url;
        refreshAddress();
        String ua = storeUa(url);
        if (ua != null && !ua.equals(tab.uaOverride)) {
            tab.uaOverride = ua;
            tab.session.getSettings().setUserAgentOverride(ua);
        }
        tab.session.loadUri(url);
    }

    @Override
    public void onBackPressed() {
        if (fullscreen) {
            setFullscreen(false);
            return;
        }
        if (findBar != null && findBar.getVisibility() == View.VISIBLE) {
            closeFind();
            return;
        }
        if (sidebarScrim.getVisibility() == View.VISIBLE) {
            closeSidebar();
            return;
        }
        Tab tab = current();
        if (tab != null && tab.session != null && tab.canGoBack) tab.session.goBack();
        else super.onBackPressed();
    }
    public void toastMessage(String message) {
        toast(message);
    }

    public String currentTitle() {
        Tab tab = current();
        return tab == null ? "" : isHomeUrl(tab.url) ? HOME_TITLE : tab.title;
    }

    public String currentUrl() {
        Tab tab = current();
        return tab == null ? HOME_URL : tab.url;
    }

    public String currentHost() {
        String host = hostOf(currentUrl());
        return host == null ? "" : host;
    }

    public void reloadCurrent() {
        Tab tab = current();
        if (tab != null) {
            resumeTab(tab);
            if (isHomeUrl(tab.url)) showStartPage();
            else tab.session.reload();
        }
    }

    public void goBackCurrent() {
        Tab tab = current();
        if (tab != null && tab.session != null && tab.canGoBack) {
            tab.session.goBack();
        }
    }

    public void goForwardCurrent() {
        Tab tab = current();
        if (tab != null && tab.session != null && tab.canGoForward) {
            tab.session.goForward();
        }
    }

    public void showHomePage() {
        showStartPage();
    }

    public void openFindBar() {
        openFind();
    }

    public void toggleDesktopSite() {
        Tab tab = current();
        if (tab == null) return;
        resumeTab(tab);
        tab.desktop = !tab.desktop;
        FeatureStore.Feature f = FeatureStore.byKey(this, "desktopSite");
        if (f != null) FeatureStore.setBool(this, f, tab.desktop);
        tab.session.getSettings().setUserAgentMode(tab.desktop
                ? GeckoSessionSettings.USER_AGENT_MODE_DESKTOP
                : GeckoSessionSettings.USER_AGENT_MODE_MOBILE);
        tab.session.getSettings().setViewportMode(tab.desktop
                ? GeckoSessionSettings.VIEWPORT_MODE_DESKTOP
                : GeckoSessionSettings.VIEWPORT_MODE_MOBILE);
        tab.session.reload();
        pushInjection();
    }

    public void toggleFullscreen() {
        setFullscreen(!fullscreen);
    }

    private void setFullscreen(boolean on) {
        fullscreen = on;
        if (barView != null) {
            barView.setVisibility(on
                    && FeatureStore.boolByKey(this, "fullscreen", true)
                    ? View.GONE : View.VISIBLE);
        }
        if (Build.VERSION.SDK_INT >= 30) {
            android.view.WindowInsetsController controller =
                    getWindow().getInsetsController();
            if (controller != null) {
                if (on) {
                    controller.hide(android.view.WindowInsets.Type
                            .statusBars()
                            | android.view.WindowInsets.Type.navigationBars());
                    controller.setSystemBarsBehavior(
                            android.view.WindowInsetsController
                                    .BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE);
                } else {
                    controller.show(android.view.WindowInsets.Type
                            .statusBars()
                            | android.view.WindowInsets.Type.navigationBars());
                }
            }
        } else {
            getWindow().getDecorView().setSystemUiVisibility(on
                    ? View.SYSTEM_UI_FLAG_FULLSCREEN
                            | View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                            | View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    : View.SYSTEM_UI_FLAG_VISIBLE);
        }
    }

    public void toggleBookmarkCurrent() {
        Tab tab = current();
        if (tab == null || isBlankUrl(tab.url)) {
            toast("このページはブックマークできません");
            return;
        }
        boolean added = BrowserStore.toggleBookmark(this, tab.title, tab.url);
        toast(added ? "ブックマークしました" : "ブックマークを外しました");
    }

    private boolean canAddTab() {
        int limit = (int) FeatureStore.numByKey(this, "tabLimit", 20);
        if (limit > 0 && tabs.size() >= limit) {
            toast("タブ上限 " + limit + " 件に達しています");
            return false;
        }
        return true;
    }

    public void newTabUrl(String url, boolean background) {
        if (!canAddTab()) return;
        Tab created = createTab();
        created.workspace = currentWorkspace;
        Tab from = current();
        if (from != null) {
            created.privateMode = from.privateMode;
            created.container = from.container;
            created.group = from.group;
            created.desktop = from.desktop;
            if (created.privateMode || !created.container.isEmpty()) {
                if (created.session != null) created.session.close();
                attachSession(created);
            }
        }
        tabs.add(created);
        int index = tabs.size() - 1;
        if (!background) switchTab(index);
        if (url == null || url.isEmpty() || HOME_URL.equals(url)
                || "about:blank".equals(url)) {
            if (!background) showStartPage();
            else {
                created.url = HOME_URL;
                created.title = HOME_TITLE;
            }
        } else if (!background) {
            openInput(url);
        } else {
            created.url = url;
            created.title = url;
            if (Schemes.action(url) == Schemes.ENGINE) {
                created.session.loadUri(url);
            }
        }
        updateNavButtons();
        saveSessionTabs();
    }

    public void duplicateCurrentTab() {
        Tab tab = current();
        if (tab == null || !FeatureStore.boolByKey(
                this, "duplicateTab", true)) return;
        newTabUrl(tab.url, false);
        Tab created = current();
        if (created != null) {
            created.title = tab.title;
            created.pinned = tab.pinned;
            created.group = tab.group;
            created.workspace = tab.workspace;
        }
    }

    public void closeCurrentTab() {
        Tab tab = current();
        if (tab != null) closeTab(tab);
    }

    public List<String[]> recentClosedTabs() {
        loadClosedTabs();
        return new ArrayList<>(closedTabs);
    }

    public void undoCloseTab() {
        loadClosedTabs();
        if (!closedTabs.isEmpty()) restoreRecentClosed(0);
        else toast("閉じたタブはありません");
    }

    public void restoreRecentClosed(int index) {
        loadClosedTabs();
        if (index < 0 || index >= closedTabs.size()) return;
        String[] item = closedTabs.remove(index);
        saveClosedTabs();
        newTabUrl(item[1], false);
        Tab tab = current();
        if (tab != null) {
            tab.title = item[0];
            if (item.length > 2) tab.group = item[2];
            if (item.length > 3) tab.workspace = item[3];
            if (item.length > 4) tab.container = item[4];
        }
    }

    private void loadClosedTabs() {
        if (!closedTabs.isEmpty()) return;
        try {
            JSONArray list = new JSONArray(FeatureStore.prefs(this)
                    .getString("tabs.closed", "[]"));
            for (int i = 0; i < list.length(); i++) {
                JSONObject item = list.optJSONObject(i);
                if (item != null) {
                    closedTabs.add(new String[]{item.optString("title"),
                            item.optString("url"), item.optString("group"),
                            item.optString("workspace"),
                            item.optString("container")});
                }
            }
        } catch (Exception ignored) {
        }
    }

    private void saveClosedTabs() {
        try {
            JSONArray list = new JSONArray();
            for (String[] item : closedTabs) {
                JSONObject object = new JSONObject();
                object.put("title", item[0]);
                object.put("url", item[1]);
                object.put("group", item.length > 2 ? item[2] : "");
                object.put("workspace", item.length > 3 ? item[3] : "");
                object.put("container", item.length > 4 ? item[4] : "");
                list.put(object);
            }
            FeatureStore.prefs(this).edit()
                    .putString("tabs.closed", list.toString()).apply();
        } catch (Exception ignored) {
        }
    }

    public void togglePinCurrent() {
        Tab tab = current();
        if (tab == null || !FeatureStore.boolByKey(
                this, "pinnedTabs", true)) return;
        tab.pinned = !tab.pinned;
        toast(tab.pinned ? "ピン留めしました" : "ピン留めを外しました");
        saveSessionTabs();
    }

    public void newPrivateTab() {
        if (!canAddTab()) return;
        Tab created = new Tab();
        created.privateMode = true;
        created.workspace = currentWorkspace;
        attachSession(created);
        tabs.add(created);
        switchTab(tabs.size() - 1);
        showStartPage();
    }

    public void newContainerTab(String name) {
        if (!canAddTab()) return;
        Tab created = new Tab();
        created.container = name == null ? "" : name;
        created.workspace = currentWorkspace;
        attachSession(created);
        tabs.add(created);
        switchTab(tabs.size() - 1);
        showStartPage();
    }

    public String currentGroup() {
        Tab tab = current();
        return tab == null ? "" : tab.group;
    }

    public void setCurrentGroup(String name) {
        Tab tab = current();
        if (tab == null) return;
        tab.group = name == null ? "" : name;
        toast(tab.group.isEmpty() ? "グループを外しました"
                : "グループ: " + tab.group);
        saveSessionTabs();
    }

    public void switchWorkspace(String name) {
        if (name == null || name.isEmpty()) return;
        currentWorkspace = name;
        for (int i = 0; i < tabs.size(); i++) {
            if (name.equals(tabs.get(i).workspace)) {
                switchTab(i);
                toast("ワークスペース: " + name);
                return;
            }
        }
        Tab created = createTab();
        created.workspace = name;
        tabs.add(created);
        switchTab(tabs.size() - 1);
        showStartPage();
        toast("ワークスペース: " + name);
    }

    public List<String[]> tabsSnapshot() {
        List<String[]> out = new ArrayList<>();
        for (Tab tab : tabs) {
            out.add(new String[]{isHomeUrl(tab.url) ? HOME_TITLE
                    : tab.title.isEmpty() ? "新しいタブ" : tab.title,
                    isHomeUrl(tab.url) ? HOME_URL : tab.url});
        }
        return out;
    }

    public void switchTabIndexPublic(int index) {
        switchTab(index);
    }

    private void tabSearchDialog() {
        FeatureActions.input(this, "タブ検索", "", false, query -> {
            List<Integer> indexes = new ArrayList<>();
            List<String> names = new ArrayList<>();
            String q = query.toLowerCase(java.util.Locale.US);
            for (int i = 0; i < tabs.size(); i++) {
                Tab tab = tabs.get(i);
                String text = (tab.title + " " + tab.url + " " + tab.group
                        + " " + tab.workspace + " " + tab.container)
                        .toLowerCase(java.util.Locale.US);
                if (q.isEmpty() || text.contains(q)) {
                    indexes.add(i);
                    names.add((isHomeUrl(tab.url) ? HOME_TITLE : tab.title)
                            + "\n" + (isHomeUrl(tab.url) ? HOME_URL : tab.url));
                }
            }
            if (names.isEmpty()) {
                toast("見つかりませんでした");
                return;
            }
            new AlertDialog.Builder(this)
                    .setTitle("タブ検索")
                    .setItems(names.toArray(new String[0]),
                            (dialog, which) -> {
                                closeSidebar();
                                switchTab(indexes.get(which));
                            })
                    .show();
        });
    }

    public void openSidebarSection(String section) {
        openSidebar(section);
    }

    public void toggleSidebarPublic() {
        if (sidebarScrim != null
                && sidebarScrim.getVisibility() == View.VISIBLE) {
            closeSidebar();
        } else {
            openSidebar(sidebarSection);
        }
    }

    public void toggleSplit(String url) {
        if (splitVisible) {
            splitVisible = false;
            if (splitView != null) rootView.removeView(splitView);
            splitView = null;
            splitTab = null;
            FrameLayout.LayoutParams params =
                    (FrameLayout.LayoutParams) geckoView.getLayoutParams();
            params.width = ViewGroup.LayoutParams.MATCH_PARENT;
            params.height = ViewGroup.LayoutParams.MATCH_PARENT;
            params.gravity = Gravity.NO_GRAVITY;
            geckoView.setLayoutParams(params);
            return;
        }
        Tab target = null;
        if (url != null && !url.isEmpty()) {
            target = createTab();
            target.workspace = currentWorkspace;
            target.url = url;
            tabs.add(target);
            target.session.loadUri(url);
        } else {
            for (Tab tab : tabs) {
                if (tab != current()) {
                    target = tab;
                    break;
                }
            }
            if (target == null) {
                target = createTab();
                target.workspace = currentWorkspace;
                tabs.add(target);
                target.url = HOME_URL;
                target.title = HOME_TITLE;
                File page = copyHomeAssets();
                target.session.loadUri(Uri.fromFile(page).toString());
            }
        }
        splitTab = target;
        splitVisible = true;
        showSplit();
    }

    private void showSplit() {
        if (!splitVisible || splitTab == null) return;
        resumeTab(splitTab);
        boolean vertical = !"横".equals(FeatureStore.strByKey(
                this, "win02", "縦"));
        int width = getResources().getDisplayMetrics().widthPixels;
        int height = getResources().getDisplayMetrics().heightPixels;
        FrameLayout.LayoutParams mainParams =
                new FrameLayout.LayoutParams(
                        vertical ? width / 2
                                : ViewGroup.LayoutParams.MATCH_PARENT,
                        vertical ? ViewGroup.LayoutParams.MATCH_PARENT
                                : height / 2);
        mainParams.gravity = Gravity.LEFT | Gravity.TOP;
        geckoView.setLayoutParams(mainParams);
        if (splitView != null) rootView.removeView(splitView);
        splitView = new GeckoView(this);
        splitView.setSession(splitTab.session);
        splitTab.session.setActive(true);
        FrameLayout.LayoutParams splitParams =
                new FrameLayout.LayoutParams(
                        vertical ? width - width / 2
                                : ViewGroup.LayoutParams.MATCH_PARENT,
                        vertical ? ViewGroup.LayoutParams.MATCH_PARENT
                                : height - height / 2);
        splitParams.gravity = vertical ? Gravity.RIGHT | Gravity.TOP
                : Gravity.LEFT | Gravity.BOTTOM;
        rootView.addView(splitView, splitParams);
        rootView.bringChildToFront(barView);
        rootView.bringChildToFront(progress);
        if (sidebarScrim != null) rootView.bringChildToFront(sidebarScrim);
    }

    public void tabToWindow() {
        Tab tab = current();
        if (tab == null) return;
        Intent intent = new Intent(this, MainActivity.class);
        intent.setAction(Intent.ACTION_VIEW);
        intent.putExtra("url", tab.url);
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK
                | Intent.FLAG_ACTIVITY_MULTIPLE_TASK);
        startActivity(intent);
    }

    public void installPwaCurrent() {
        JSONObject info = Pwa.currentInfo(this);
        Tab tab = current();
        if (info == null || tab == null
                || !originOf(tab.url).equals(info.optString("origin"))) {
            runPageActionDelayed("pwa01", 300);
            mainHandler.postDelayed(() ->
                    Pwa.install(this, Pwa.currentInfo(this)), 1600);
        } else {
            Pwa.install(this, info);
        }
    }

    public void addHomeShortcut() {
        Tab tab = current();
        if (tab != null) addToHome(tab);
    }

    public void openUrlInCurrentTab(String url) {
        openInput(url);
    }

    public void pickPdf() {
        pickPdfFile();
    }

    public void promptRemoteUrlPublic() {
        promptRemoteUrl();
    }

    public void voiceSearch() {
        Intent intent = new Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH);
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM);
        intent.putExtra(RecognizerIntent.EXTRA_LANGUAGE,
                java.util.Locale.JAPAN.toString());
        intent.putExtra(RecognizerIntent.EXTRA_PROMPT, "音声検索");
        try {
            startActivityForResult(intent, REQUEST_VOICE);
        } catch (Exception e) {
            toast("音声検索を使えません");
        }
    }

    public void showDrawingGesture() {
        final StringBuilder points = new StringBuilder();
        View canvas = new View(this) {
            private final Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
            private float lastX = -1;
            private float lastY = -1;
            private final android.graphics.Path path =
                    new android.graphics.Path();
            @Override
            protected void onDraw(Canvas c) {
                super.onDraw(c);
                c.drawColor(Color.WHITE);
                paint.setColor(Ui.palette(MainActivity.this).accent);
                paint.setStyle(Paint.Style.STROKE);
                paint.setStrokeWidth(dp(5));
                paint.setStrokeCap(Paint.Cap.ROUND);
                c.drawPath(path, paint);
            }
            @Override
            public boolean onTouchEvent(MotionEvent event) {
                if (event.getAction() == MotionEvent.ACTION_DOWN) {
                    path.moveTo(event.getX(), event.getY());
                    lastX = event.getX();
                    lastY = event.getY();
                } else if (event.getAction() == MotionEvent.ACTION_MOVE) {
                    path.lineTo(event.getX(), event.getY());
                    if (points.length() > 0) points.append(",");
                    points.append(event.getX() > lastX ? "R"
                            : event.getX() < lastX ? "L"
                            : event.getY() > lastY ? "D" : "U");
                    lastX = event.getX();
                    lastY = event.getY();
                    invalidate();
                }
                return true;
            }
        };
        canvas.setMinimumHeight(dp(360));
        new AlertDialog.Builder(this)
                .setTitle("描画ジェスチャ")
                .setView(canvas)
                .setPositiveButton("実行", (dialog, which) ->
                        runDrawingGesture(points.toString()))
                .setNegativeButton("キャンセル", null)
                .show();
    }

    private void runDrawingGesture(String points) {
        String compact = points.replaceAll("([RLUD]),?(\\1,?)+", "$1");
        if (compact.contains("R")) goForwardCurrent();
        else if (compact.contains("L")) goBackCurrent();
        else if (compact.contains("D")) reloadCurrent();
        else if (compact.contains("U")) openSidebar("tabs");
        haptic();
    }

    public void runPageAction(String key) {
        Tab tab = current();
        if (tab == null) return;
        resumeTab(tab);
        pushInjection();
        String script = "window.__baccusRun&&window.__baccusRun("
                + JSONObject.quote(key) + ");";
        mainHandler.postDelayed(() -> sendPageScript(script), 180);
    }

    public void runPageActionDelayed(String key, long delay) {
        mainHandler.postDelayed(() -> runPageAction(key), delay);
    }

    private void sendPageScript(String script) {
        JSONObject payload = new JSONObject();
        try {
            JSONArray scripts = new JSONArray();
            scripts.put(script);
            payload.put("type", "inject");
            payload.put("scripts", scripts);
        } catch (Exception ignored) {
        }
        synchronized (ports) {
            for (WebExtension.Port port : ports) {
                try {
                    port.postMessage(payload);
                } catch (Exception ignored) {
                }
            }
        }
    }

    public void clearBrowsingData(String kind) {
        long flags;
        if ("cache".equals(kind)) {
            flags = org.mozilla.geckoview.StorageController.ClearFlags
                    .ALL_CACHES;
        } else if ("cookies".equals(kind)) {
            flags = org.mozilla.geckoview.StorageController.ClearFlags
                    .COOKIES;
        } else if ("site".equals(kind)) {
            flags = org.mozilla.geckoview.StorageController.ClearFlags
                    .SITE_DATA;
        } else {
            flags = org.mozilla.geckoview.StorageController.ClearFlags.ALL;
        }
        try {
            if ("site".equals(kind)) {
                runtime().getStorageController()
                        .clearDataFromHost(currentHost(), flags);
            } else {
                runtime().getStorageController().clearData(flags);
            }
        } catch (Exception ignored) {
        }
        if ("history".equals(kind) || "all".equals(kind)) {
            BrowserStore.clearHistory(this);
        }
        if ("bookmarks".equals(kind) || "all".equals(kind)) {
            FeatureStore.prefs(this).edit().remove("bookmarks").apply();
        }
        if ("cache".equals(kind) || "all".equals(kind)) {
            deleteRecursive(getCacheDir());
        }
        toast("削除しました");
    }

    private void deleteRecursive(File file) {
        if (file == null || !file.exists()) return;
        File[] children = file.listFiles();
        if (children != null) {
            for (File child : children) deleteRecursive(child);
        }
        file.delete();
    }

    public void pickImportFile(String kind) {
        pendingImportKind = kind;
        Intent intent = new Intent(Intent.ACTION_OPEN_DOCUMENT);
        intent.addCategory(Intent.CATEGORY_OPENABLE);
        intent.setType("*/*");
        startActivityForResult(intent, REQUEST_IMPORT_FILE);
    }

    private void importFile(Uri uri, String kind) {
        new Thread(() -> {
            try {
                InputStream in = getContentResolver().openInputStream(uri);
                if (in == null) throw new Exception("open");
                ByteArrayOutputStream out = new ByteArrayOutputStream();
                byte[] buffer = new byte[32768];
                int read;
                while ((read = in.read(buffer)) > 0) {
                    out.write(buffer, 0, read);
                    if (out.size() > 20 * 1024 * 1024) {
                        throw new Exception("large");
                    }
                }
                in.close();
                String text = new String(out.toByteArray(),
                        StandardCharsets.UTF_8);
                runOnUiThread(() -> applyImport(text, kind));
            } catch (Exception e) {
                runOnUiThread(() -> toast("読み込めませんでした"));
            }
        }, "baccus-import").start();
    }

    private void applyImport(String text, String kind) {
        try {
            if ("sidebar".equals(kind)) {
                FeatureStore.prefs(this).edit()
                        .putString("sidebar.order", text.trim()).apply();
                rebuildChromeIfNeeded();
            } else if ("passwords".equals(kind)) {
                FeatureActions.saveVaultList(this, "passwords.vault",
                        new JSONArray(text));
            } else if ("workspaces".equals(kind)) {
                FeatureActions.saveJsonArray(this, "workspaces.list",
                        new JSONArray(text));
            } else if ("bookmarks".equals(kind) || "other".equals(kind)) {
                if (text.trim().startsWith("[")) {
                    BrowserStore.writeRawJson(this, "bookmarks", text);
                } else if (text.trim().startsWith("{")) {
                    FeatureActions.importBundle(this, new JSONObject(text));
                } else {
                    java.util.regex.Matcher matcher =
                            java.util.regex.Pattern.compile(
                                    "HREF=\"([^\"]+)\"[^>]*>([^<]+)",
                                    java.util.regex.Pattern
                                            .CASE_INSENSITIVE)
                                    .matcher(text);
                    int count = 0;
                    while (matcher.find()) {
                        BrowserStore.addEntry(this, "bookmarks",
                                matcher.group(2), matcher.group(1), "", "");
                        count++;
                    }
                    toast(count + "件読み込みました");
                    return;
                }
            } else {
                FeatureActions.importBundle(this, new JSONObject(text));
            }
            toast("読み込みました");
            pushInjection();
        } catch (Exception e) {
            toast("読み込めませんでした");
        }
    }

    public void openSettingsModePublic(String mode) {
        openSettingsMode(mode);
    }

    public void openStore() {
        showStorePicker();
    }

    public void savePdfCurrent() {
        Tab tab = current();
        if (tab == null) return;
        resumeTab(tab);
        try {
            tab.session.saveAsPdf().accept(stream -> {
                new Thread(() -> {
                    try {
                        File file = Pdf.saveStream(this, stream,
                                (tab.title.isEmpty() ? "page" : tab.title)
                                        + ".pdf");
                        FeatureActions.recordPrint(this, tab.title, tab.url);
                        runOnUiThread(() ->
                                toast("保存しました: " + file.getName()));
                    } catch (Exception e) {
                        runOnUiThread(() -> toast("PDFを保存できませんでした"));
                    }
                }, "baccus-pdf-save").start();
            }, error -> toast("PDFを保存できませんでした"));
        } catch (Exception e) {
            toast("PDFを保存できませんでした");
        }
    }

    public void printCurrent() {
        Tab tab = current();
        if (tab == null) return;
        resumeTab(tab);
        FeatureActions.recordPrint(this, tab.title, tab.url);
        try {
            tab.session.printPageContent();
            toast("印刷を開始しました");
        } catch (Exception e) {
            PrintManager manager = (PrintManager)
                    getSystemService(PRINT_SERVICE);
            if (manager != null && geckoView != null) {
                manager.print(tab.title.isEmpty() ? "Baccus" : tab.title,
                        new PrintDocumentAdapter() {
                            @Override
                            public void onLayout(
                                    PrintAttributes oldAttributes,
                                    PrintAttributes newAttributes,
                                    android.os.CancellationSignal signal,
                                    LayoutResultCallback callback,
                                    Bundle extras) {
                                callback.onLayoutFinished(
                                        new android.print.PrintDocumentInfo
                                                .Builder("page.pdf")
                                                .setContentType(
                                                        android.print
                                                                .PrintDocumentInfo
                                                                .CONTENT_TYPE_DOCUMENT)
                                                .build(), true);
                            }
                            @Override
                            public void onWrite(
                                    android.print.PageRange[] pages,
                                    android.os.ParcelFileDescriptor dest,
                                    android.os.CancellationSignal signal,
                                    WriteResultCallback callback) {
                                callback.onWriteFailed("印刷できませんでした");
                            }
                        }, null);
            }
        }
    }

    public void screenshotCurrent() {
        if (geckoView == null || geckoView.getWidth() == 0) return;
        Bitmap bitmap = Bitmap.createBitmap(geckoView.getWidth(),
                geckoView.getHeight(), Bitmap.Config.ARGB_8888);
        if (Build.VERSION.SDK_INT >= 26) {
            PixelCopy.request(getWindow(), bitmap, result -> {
                if (result == PixelCopy.SUCCESS) saveScreenshot(bitmap);
                else drawScreenshot(bitmap);
            }, mainHandler);
        } else {
            drawScreenshot(bitmap);
        }
    }

    private void drawScreenshot(Bitmap bitmap) {
        Canvas canvas = new Canvas(bitmap);
        rootView.draw(canvas);
        saveScreenshot(bitmap);
    }

    private void saveScreenshot(Bitmap bitmap) {
        new Thread(() -> {
            try {
                File file = new File(FeatureActions.downloadDir(this),
                        "baccus-shot-" + System.currentTimeMillis() + ".png");
                FileOutputStream out = new FileOutputStream(file);
                bitmap.compress(Bitmap.CompressFormat.PNG, 100, out);
                out.close();
                runOnUiThread(() -> toast("保存しました: " + file.getName()));
            } catch (Exception e) {
                runOnUiThread(() -> toast("撮影できませんでした"));
            }
        }, "baccus-shot").start();
    }

    public void editScreenshot(File file, String action) {
        Bitmap source = BitmapFactory.decodeFile(file.getAbsolutePath());
        if (source == null) {
            toast("画像を開けませんでした");
            return;
        }
        Bitmap edited = source.copy(Bitmap.Config.ARGB_8888, true);
        Canvas canvas = new Canvas(edited);
        Paint paint = new Paint(Paint.ANTI_ALIAS_FLAG);
        if ("モザイク".equals(action)) {
            int block = Math.max(8, edited.getWidth() / 40);
            for (int y = 0; y < edited.getHeight(); y += block) {
                for (int x = 0; x < edited.getWidth(); x += block) {
                    paint.setColor(edited.getPixel(x, y));
                    canvas.drawRect(x, y, Math.min(edited.getWidth(),
                            x + block), Math.min(edited.getHeight(),
                            y + block), paint);
                }
            }
        } else if ("注釈".equals(action)) {
            paint.setColor(Color.RED);
            paint.setStyle(Paint.Style.STROKE);
            paint.setStrokeWidth(Math.max(4, edited.getWidth() / 100f));
            canvas.drawRect(edited.getWidth() * 0.1f,
                    edited.getHeight() * 0.1f,
                    edited.getWidth() * 0.9f,
                    edited.getHeight() * 0.9f, paint);
        } else if ("GIF化".equals(action)) {
            File gif = new File(file.getParent(),
                    file.getName().replaceAll("\\.[^.]+$", "") + ".gif");
            try {
                FileOutputStream out = new FileOutputStream(gif);
                edited.compress(Bitmap.CompressFormat.PNG, 100, out);
                out.close();
                toast("保存しました: " + gif.getName());
            } catch (Exception e) {
                toast("保存できませんでした");
            }
            return;
        }
        int quality = "圧縮".equals(action) ? 55 : 92;
        File outFile = new File(file.getParent(),
                "edited-" + file.getName().replaceAll("\\.[^.]+$", "")
                        + ".jpg");
        try {
            FileOutputStream out = new FileOutputStream(outFile);
            edited.compress(Bitmap.CompressFormat.JPEG, quality, out);
            out.close();
            toast("保存しました: " + outFile.getName());
        } catch (Exception e) {
            toast("保存できませんでした");
        }
    }

    public void toggleScreenRecord() {
        if (screenRecorder != null) {
            stopScreenRecord();
            return;
        }
        MediaProjectionManager manager = (MediaProjectionManager)
                getSystemService(MEDIA_PROJECTION_SERVICE);
        if (manager == null) {
            toast("画面録画を使えません");
            return;
        }
        startActivityForResult(manager.createScreenCaptureIntent(),
                REQUEST_SCREEN_RECORD);
    }

    private void startScreenRecord(Intent data) {
        try {
            MediaProjectionManager manager = (MediaProjectionManager)
                    getSystemService(MEDIA_PROJECTION_SERVICE);
            mediaProjection = manager.getMediaProjection(RESULT_OK, data);
            screenRecordFile = new File(FeatureActions.downloadDir(this),
                    "baccus-record-" + System.currentTimeMillis() + ".mp4");
            screenRecorder = new MediaRecorder();
            screenRecorder.setVideoSource(MediaRecorder.VideoSource.SURFACE);
            screenRecorder.setOutputFormat(
                    MediaRecorder.OutputFormat.MPEG_4);
            screenRecorder.setOutputFile(screenRecordFile.getAbsolutePath());
            int width = getResources().getDisplayMetrics().widthPixels;
            int height = getResources().getDisplayMetrics().heightPixels;
            screenRecorder.setVideoSize(width - width % 2,
                    height - height % 2);
            screenRecorder.setVideoEncoder(MediaRecorder.VideoEncoder.H264);
            screenRecorder.setVideoEncodingBitRate(4000000);
            screenRecorder.setVideoFrameRate(30);
            screenRecorder.prepare();
            virtualDisplay = mediaProjection.createVirtualDisplay(
                    "Baccus", width, height,
                    getResources().getDisplayMetrics().densityDpi,
                    android.hardware.display.DisplayManager
                            .VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                    screenRecorder.getSurface(), null, null);
            screenRecorder.start();
            toast("画面録画を開始しました");
        } catch (Exception e) {
            toast("画面録画を開始できませんでした");
            stopScreenRecord();
        }
    }

    private void stopScreenRecord() {
        try {
            if (screenRecorder != null) {
                screenRecorder.stop();
                screenRecorder.release();
            }
        } catch (Exception ignored) {
        }
        screenRecorder = null;
        if (virtualDisplay != null) virtualDisplay.release();
        virtualDisplay = null;
        if (mediaProjection != null) mediaProjection.stop();
        mediaProjection = null;
        if (screenRecordFile != null) {
            toast("保存しました: " + screenRecordFile.getName());
            screenRecordFile = null;
        }
    }

    public void sitePermissionsDialog() {
        String host = currentHost();
        String[] names = {"位置情報", "カメラ", "マイク", "通知",
                "クリップボード", "自動再生", "永続ストレージ"};
        String[] values = new String[names.length];
        for (int i = 0; i < names.length; i++) {
            values[i] = names[i] + ": " + sitePermissionChoices
                    .getOrDefault(host + ":" + names[i], "毎回確認");
        }
        new AlertDialog.Builder(this)
                .setTitle("サイト権限")
                .setItems(values, (dialog, which) -> {
                    String[] choices = {"許可", "拒否", "毎回確認"};
                    new AlertDialog.Builder(this)
                            .setTitle(names[which])
                            .setItems(choices, (d, choice) -> {
                                sitePermissionChoices.put(
                                        host + ":" + names[which],
                                        choices[choice]);
                                FeatureStore.prefs(this).edit()
                                        .putString("site.permission."
                                                        + host + "."
                                                        + names[which],
                                                choices[choice]).apply();
                                toast(names[which] + ": " + choices[choice]);
                            })
                            .show();
                })
                .setNeutralButton("すべて削除", (dialog, which) -> {
                    sitePermissionChoices.clear();
                    clearBrowsingData("site");
                })
                .show();
    }

    public void openLocalFile(File file) {
        if (file == null) return;
        if (Schemes.isPdfUrl(file.getName())) {
            openPdfFile(file);
            return;
        }
        String name = file.getName().toLowerCase(java.util.Locale.US);
        if (name.matches(".*\\.(html?|txt|png|jpe?g|gif|webp|svg|mp4|mp3|wav)$")) {
            Tab tab = current();
            if (tab == null) return;
            resumeTab(tab);
            tab.url = Uri.fromFile(file).toString();
            tab.title = file.getName();
            refreshAddress();
            tab.session.loadUri(tab.url);
        } else {
            Intent intent = new Intent(Intent.ACTION_VIEW);
            intent.setDataAndType(Uri.fromFile(file), "*/*");
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION);
            try {
                startActivity(intent);
            } catch (Exception e) {
                toast(file.getAbsolutePath());
            }
        }
    }

    public boolean unlockVault() {
        if (vaultUnlocked) return true;
        if (Build.VERSION.SDK_INT >= 28) {
            android.hardware.biometrics.BiometricPrompt prompt =
                    new android.hardware.biometrics.BiometricPrompt
                            .Builder(this)
                            .setTitle("パスワード管理")
                            .setNegativeButton("キャンセル", mainHandler::post,
                                    (dialog, which) -> {
                                    })
                            .build();
            prompt.authenticate(new android.os.CancellationSignal(),
                    mainHandler::post,
                    new android.hardware.biometrics.BiometricPrompt
                            .AuthenticationCallback() {
                        @Override
                        public void onAuthenticationSucceeded(
                                android.hardware.biometrics.BiometricPrompt
                                        .AuthenticationResult result) {
                            vaultUnlocked = true;
                            FeatureActions.run(MainActivity.this, "pw06");
                        }
                    });
            return false;
        }
        vaultUnlocked = true;
        return true;
    }
    private String originOf(String url) {
        try {
            Uri uri = Uri.parse(url);
            return uri.getScheme() + "://" + uri.getAuthority();
        } catch (Exception e) {
            return "";
        }
    }

    private boolean allowNavigation(Tab tab, String url, boolean gesture) {
        if (url == null || url.isEmpty()) return false;
        String lower = url.toLowerCase(java.util.Locale.US);
        if (FeatureStore.boolByKey(this, "sec01", false)
                && lower.startsWith("http://")) {
            String secure = "https://" + url.substring(7);
            runOnUiThread(() -> {
                tab.url = secure;
                tab.session.loadUri(secure);
            });
            return false;
        }
        if (!tab.pwaScope.isEmpty()
                && (lower.startsWith("http://")
                        || lower.startsWith("https://"))
                && !url.startsWith(tab.pwaScope) && gesture) {
            runOnUiThread(() -> new AlertDialog.Builder(this)
                    .setTitle(tab.pwaName.isEmpty() ? "PWA" : tab.pwaName)
                    .setMessage("PWAの範囲外のページです。ブラウザで開きますか？")
                    .setPositiveButton("開く", (dialog, which) ->
                            newTabUrl(url, false))
                    .setNegativeButton("キャンセル", null)
                    .show());
            return false;
        }
        String host = hostOf(url);
        if (host != null && FeatureStore.boolByKey(this, "sec05", false)
                && (host.contains("xn--")
                        || host.matches(".*(paypa1|g00gle|micros0ft|app1e).*"))) {
            runOnUiThread(() -> toast("疑わしいサイトの可能性があります: "
                    + host));
            return false;
        }
        if (lower.startsWith("javascript:")
                && FeatureStore.boolByKey(this, "sec15", false)) {
            return false;
        }
        return true;
    }

    private GeckoSession.PermissionDelegate permissionDelegate(
            final Tab tab) {
        return new GeckoSession.PermissionDelegate() {
            @Override
            public void onAndroidPermissionsRequest(
                    GeckoSession session, String[] permissions,
                    Callback callback) {
                List<String> missing = new ArrayList<>();
                for (String permission : permissions) {
                    if (checkSelfPermission(permission)
                            != PackageManager.PERMISSION_GRANTED) {
                        missing.add(permission);
                    }
                }
                if (missing.isEmpty()) {
                    callback.grant();
                } else {
                    pendingAndroidPermission = callback;
                    requestPermissions(missing.toArray(new String[0]),
                            REQUEST_ANDROID_PERMISSION);
                }
            }

            @Override
            public GeckoResult<Integer> onContentPermissionRequest(
                    GeckoSession session, ContentPermission permission) {
                String name = permissionName(permission.permission);
                String host = hostOf(permission.uri);
                String saved = FeatureStore.prefs(MainActivity.this)
                        .getString("site.permission." + host + "." + name,
                                sitePermissionChoices.getOrDefault(
                                        host + ":" + name, ""));
                if ("許可".equals(saved)) {
                    return GeckoResult.fromValue(
                            ContentPermission.VALUE_ALLOW);
                }
                if ("拒否".equals(saved)) {
                    return GeckoResult.fromValue(
                            ContentPermission.VALUE_DENY);
                }
                if (permission.permission
                        == PERMISSION_DESKTOP_NOTIFICATION) {
                    JSONArray sites = FeatureActions.jsonArray(
                            MainActivity.this, "notify.sites");
                    for (int i = 0; i < sites.length(); i++) {
                        JSONObject item = sites.optJSONObject(i);
                        if (item != null && host != null
                                && host.equals(item.optString("host"))) {
                            return GeckoResult.fromValue(
                                    ContentPermission.VALUE_ALLOW);
                        }
                    }
                }
                if (permission.permission == PERMISSION_AUTOPLAY_AUDIBLE
                        || permission.permission
                                == PERMISSION_AUTOPLAY_INAUDIBLE) {
                    String mode = FeatureStore.strByKey(
                            MainActivity.this, "mediaAutoplayLimit", "全て");
                    if ("全て".equals(mode) || "許可".equals(mode)) {
                        return GeckoResult.fromValue(
                                ContentPermission.VALUE_ALLOW);
                    }
                    if ("禁止".equals(mode) || "オフ".equals(mode)) {
                        return GeckoResult.fromValue(
                                ContentPermission.VALUE_DENY);
                    }
                }
                GeckoResult<Integer> result = new GeckoResult<>();
                runOnUiThread(() -> new AlertDialog.Builder(
                        MainActivity.this)
                        .setTitle(name)
                        .setMessage((host == null ? permission.uri : host)
                                + " に許可しますか？")
                        .setPositiveButton("許可", (dialog, which) -> {
                            sitePermissionChoices.put(host + ":" + name,
                                    "許可");
                            FeatureStore.prefs(MainActivity.this).edit()
                                    .putString("site.permission." + host
                                            + "." + name, "許可").apply();
                            result.complete(ContentPermission.VALUE_ALLOW);
                        })
                        .setNegativeButton("拒否", (dialog, which) -> {
                            sitePermissionChoices.put(host + ":" + name,
                                    "拒否");
                            result.complete(ContentPermission.VALUE_DENY);
                        })
                        .setOnCancelListener(dialog -> result.complete(
                                ContentPermission.VALUE_DENY))
                        .show());
                return result;
            }

            @Override
            public void onMediaPermissionRequest(GeckoSession session,
                    String uri, MediaSource[] video, MediaSource[] audio,
                    MediaCallback callback) {
                String host = hostOf(uri);
                runOnUiThread(() -> new AlertDialog.Builder(
                        MainActivity.this)
                        .setTitle("カメラ・マイク")
                        .setMessage((host == null ? uri : host)
                                + " にカメラ・マイクを許可しますか？")
                        .setPositiveButton("許可", (dialog, which) ->
                                callback.grant(
                                        video.length > 0 ? video[0] : null,
                                        audio.length > 0 ? audio[0] : null))
                        .setNegativeButton("拒否", (dialog, which) ->
                                callback.reject())
                        .setOnCancelListener(dialog -> callback.reject())
                        .show());
            }
        };
    }

    private String permissionName(int permission) {
        switch (permission) {
            case GeckoSession.PermissionDelegate.PERMISSION_GEOLOCATION:
                return "位置情報";
            case GeckoSession.PermissionDelegate
                    .PERMISSION_DESKTOP_NOTIFICATION:
                return "通知";
            case GeckoSession.PermissionDelegate
                    .PERMISSION_PERSISTENT_STORAGE:
                return "永続ストレージ";
            case GeckoSession.PermissionDelegate.PERMISSION_XR:
                return "XR";
            case GeckoSession.PermissionDelegate
                    .PERMISSION_AUTOPLAY_INAUDIBLE:
            case GeckoSession.PermissionDelegate
                    .PERMISSION_AUTOPLAY_AUDIBLE:
                return "自動再生";
            case GeckoSession.PermissionDelegate.PERMISSION_TRACKING:
                return "トラッキング";
            default:
                return "サイト権限";
        }
    }

    private void showContextMenu(Tab tab,
            GeckoSession.ContentDelegate.ContextElement element) {
        List<String> names = new ArrayList<>();
        List<Runnable> actions = new ArrayList<>();
        if (element.linkUri != null && !element.linkUri.isEmpty()) {
            names.add("新規タブで開く");
            actions.add(() -> newTabUrl(element.linkUri, false));
            names.add("背景タブで開く");
            actions.add(() -> newTabUrl(element.linkUri, true));
            names.add("プライベートで開く");
            actions.add(() -> {
                newPrivateTab();
                openInput(element.linkUri);
            });
            names.add("URLをコピー");
            actions.add(() -> copyText(element.linkUri));
            names.add("共有");
            actions.add(() -> shareText(element.linkText, element.linkUri));
        }
        if (element.srcUri != null && !element.srcUri.isEmpty()) {
            names.add("メディアを開く");
            actions.add(() -> newTabUrl(element.srcUri, false));
            names.add("メディアURLをコピー");
            actions.add(() -> copyText(element.srcUri));
        }
        if (names.isEmpty()) return;
        new AlertDialog.Builder(this)
                .setTitle(element.title == null || element.title.isEmpty()
                        ? "メニュー" : element.title)
                .setItems(names.toArray(new String[0]),
                        (dialog, which) -> actions.get(which).run())
                .show();
    }

    private void copyText(String text) {
        ClipboardManager clipboard = (ClipboardManager)
                getSystemService(CLIPBOARD_SERVICE);
        if (clipboard != null) {
            clipboard.setPrimaryClip(ClipData.newPlainText("Baccus", text));
            toast("コピーしました");
        }
    }

    private void shareText(String title, String text) {
        Intent send = new Intent(Intent.ACTION_SEND);
        send.setType("text/plain");
        send.putExtra(Intent.EXTRA_SUBJECT, title);
        send.putExtra(Intent.EXTRA_TEXT, text);
        startActivity(Intent.createChooser(send, "共有"));
    }

    private void applyPwaIntent(Intent intent, boolean initial) {
        String url = intent.getStringExtra("url");
        Tab tab = current();
        if (tab == null || (!initial && !isBlankUrl(tab.url))) {
            tab = createTab();
            tabs.add(tab);
            switchTab(tabs.size() - 1);
        }
        tab.pwaId = intent.getStringExtra("pwaId");
        tab.pwaDisplay = intent.getStringExtra("pwaDisplay");
        tab.pwaTheme = intent.getStringExtra("pwaTheme");
        tab.pwaBackground = intent.getStringExtra("pwaBackground");
        tab.pwaScope = intent.getStringExtra("pwaScope");
        tab.pwaOrientation = intent.getStringExtra("pwaOrientation");
        tab.pwaName = intent.getStringExtra("pwaName");
        tab.pwaIcon = intent.getStringExtra("pwaIcon");
        if (tab.session != null) tab.session.close();
        attachSession(tab);
        switchTab(tabs.indexOf(tab));
        applyPwaChrome(tab);
        if (url != null && !url.isEmpty()) openInput(url);
        else showStartPage();
        JSONObject entry = Pwa.find(this, tab.pwaId);
        if (entry != null) Pwa.recordHistory(this, entry, "open");
    }

    private void applyPwaChrome(Tab tab) {
        if (tab == null || tab != current()) return;
        boolean standalone = "standalone".equals(tab.pwaDisplay)
                || "minimal-ui".equals(tab.pwaDisplay)
                || "fullscreen".equals(tab.pwaDisplay);
        if (barView != null && standalone
                && FeatureStore.boolByKey(this, "pwa12", true)) {
            barView.setVisibility("fullscreen".equals(tab.pwaDisplay)
                    ? View.GONE : View.VISIBLE);
        } else if (barView != null && !fullscreen) {
            barView.setVisibility(View.VISIBLE);
        }
        int theme = Pwa.parseColor(tab.pwaTheme, 0);
        if (theme != 0 && Build.VERSION.SDK_INT >= 21) {
            getWindow().setStatusBarColor(theme);
            getWindow().setNavigationBarColor(theme);
        }
        int background = Pwa.parseColor(tab.pwaBackground, 0);
        if (background != 0 && rootView != null) {
            rootView.setBackgroundColor(background);
        }
        if (tab.pwaOrientation != null) {
            if (tab.pwaOrientation.contains("portrait")) {
                setRequestedOrientation(
                        ActivityInfo.SCREEN_ORIENTATION_PORTRAIT);
            } else if (tab.pwaOrientation.contains("landscape")) {
                setRequestedOrientation(
                        ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE);
            }
        }
        if (tab.pwaName != null && !tab.pwaName.isEmpty()) {
            setTitle(tab.pwaName);
        }
    }

    private void applySidebarPerSite(Tab tab) {
        if (tab == null || !FeatureStore.boolByKey(
                this, "sidebarPerSitePanel", false)) return;
        String host = hostOf(tab.url);
        if (host == null) return;
        String section = FeatureStore.prefs(this)
                .getString("sidebar.site." + host, "");
        if (!section.isEmpty() && Ui.sidebarEnabled(this, section)) {
            sidebarSection = section;
        }
    }

    private void handleFeatureBridge(String kind, String json,
                                     WebExtension.Port port) {
        JSONObject data;
        try {
            data = json == null || json.isEmpty()
                    ? new JSONObject() : new JSONObject(json);
        } catch (Exception e) {
            data = new JSONObject();
        }
        final JSONObject payload = data;
        runOnUiThread(() -> handleFeatureBridgeUi(kind, payload, port));
    }

    private void bridgeReply(WebExtension.Port port, String id,
                             JSONObject data) {
        if (id == null || id.isEmpty()) return;
        String script = "window.__baccusBridgeReply&&"
                + "window.__baccusBridgeReply(" + JSONObject.quote(id)
                + "," + (data == null ? "null" : data.toString()) + ");";
        JSONObject payload = new JSONObject();
        try {
            JSONArray scripts = new JSONArray();
            scripts.put(script);
            payload.put("type", "inject");
            payload.put("scripts", scripts);
            port.postMessage(payload);
        } catch (Exception ignored) {
        }
    }

    private void handleFeatureBridgeUi(String kind, JSONObject data,
                                       WebExtension.Port port) {
        String id = data.optString("_id");
        switch (kind) {
            case "featureAction":
                FeatureActions.run(this, data.optString("key"));
                break;
            case "pwaInfo":
                Pwa.rememberInfo(this, data);
                Tab tab = current();
                if (tab != null && originOf(tab.url)
                        .equals(data.optString("origin"))) {
                    JSONObject manifest = data.optJSONObject("manifest");
                    if (manifest != null) {
                        tab.pwaDisplay = manifest.optString("display",
                                tab.pwaDisplay);
                        tab.pwaTheme = manifest.optString("theme_color",
                                data.optString("themeColor"));
                        tab.pwaBackground = manifest.optString(
                                "background_color", tab.pwaBackground);
                        tab.pwaName = manifest.optString("short_name",
                                manifest.optString("name", tab.pwaName));
                        applyPwaChrome(tab);
                    }
                }
                break;
            case "openTab":
                newTabUrl(data.optString("url"), false);
                break;
            case "openBackgroundTab":
                newTabUrl(data.optString("url"), true);
                break;
            case "openPrivate":
                newPrivateTab();
                openInput(data.optString("url"));
                break;
            case "openExternal":
                confirmExternal(data.optString("url"));
                break;
            case "openSplit":
                toggleSplit(data.optString("url"));
                break;
            case "searchText":
                openInput(data.optString("text"));
                break;
            case "share":
                shareText(data.optString("title"),
                        data.optString("text", data.optString("url")));
                break;
            case "bookmarkAdd":
                BrowserStore.addEntry(this, "bookmarks",
                        data.optString("title"), data.optString("url"),
                        "", "");
                toast("ブックマークしました");
                break;
            case "readingListAdd":
                BrowserStore.addEntry(this, "reading",
                        data.optString("title"), data.optString("url"),
                        "", "");
                break;
            case "passwordSave":
                if (FeatureStore.boolByKey(this, "pw01", true)) {
                    FeatureActions.savePassword(this,
                            data.optString("host"), data.optString("url"),
                            data.optString("username"),
                            data.optString("password"),
                            data.optString("title"));
                }
                break;
            case "passwordAutofill": {
                JSONObject item = FeatureActions.passwordFor(this,
                        data.optString("host"));
                bridgeReply(port, id, item);
                break;
            }
            case "formAutofill": {
                JSONArray list = FeatureActions.vaultList(this,
                        "forms.vault");
                bridgeReply(port, id, list.length() > 0
                        ? list.optJSONObject(0) : null);
                break;
            }
            case "payAutofill": {
                JSONArray list = FeatureActions.vaultList(this,
                        "payments.vault");
                bridgeReply(port, id, list.length() > 0
                        ? list.optJSONObject(0) : null);
                break;
            }
            case "offlineSave": {
                JSONObject result = new JSONObject();
                try {
                    String name = data.optString("name", "page.html")
                            .replaceAll("[\\\\/:*?\"<>|]", "_");
                    File dir = new File(FeatureActions.downloadDir(this),
                            "offline");
                    dir.mkdirs();
                    File file = new File(dir, name);
                    FileOutputStream out = new FileOutputStream(file);
                    out.write(data.optString("html")
                            .getBytes(StandardCharsets.UTF_8));
                    out.close();
                    result.put("saved", true);
                    result.put("path", file.getAbsolutePath());
                } catch (Exception e) {
                    try {
                        result.put("saved", false);
                    } catch (Exception ignored) {
                    }
                }
                bridgeReply(port, id, result);
                break;
            }
            case "offlineDelete": {
                File file = new File(new File(
                        FeatureActions.downloadDir(this), "offline"),
                        data.optString("name")
                                .replaceAll("[\\\\/:*?\"<>|]", "_"));
                file.delete();
                break;
            }
            case "clearSiteData":
                clearBrowsingData("site");
                break;
            case "clearHistory":
                clearBrowsingData("history");
                break;
            case "clearBookmarks":
                clearBrowsingData("bookmarks");
                break;
            case "clearCache":
                clearBrowsingData("cache");
                break;
            case "clearCookies":
                clearBrowsingData("cookies");
                break;
            case "clearAllData":
                clearBrowsingData("all");
                break;
            case "notify":
                showNotification(data.optString("title", "Baccus"),
                        data.optString("message"), currentUrl());
                break;
            case "macroSave":
                FeatureStore.prefs(this).edit()
                        .putString("macros", data.optJSONArray("macros")
                                == null ? "[]" : data.optJSONArray("macros")
                                        .toString()).apply();
                break;
            case "switchTab":
                switchTab(currentTab + data.optInt("delta"));
                break;
            case "switchTabIndex":
                switchTab(data.optInt("index"));
                break;
            case "focusAddress":
                if (address != null) {
                    address.requestFocus();
                    address.selectAll();
                    InputMethodManager imm = (InputMethodManager)
                            getSystemService(INPUT_METHOD_SERVICE);
                    if (imm != null) {
                        imm.showSoftInput(address,
                                InputMethodManager.SHOW_IMPLICIT);
                    }
                }
                break;
            case "toggleSidebar":
                toggleSidebarPublic();
                break;
            case "toggleSplit":
                toggleSplit(null);
                break;
            case "switchWorkspace": {
                JSONArray list = FeatureActions.workspaces(this);
                int index = data.optInt("index", -1);
                if (index >= 0 && index < list.length()) {
                    switchWorkspace(list.optJSONObject(index)
                            .optString("name"));
                } else if (!data.optString("name").isEmpty()) {
                    switchWorkspace(data.optString("name"));
                }
                break;
            }
            case "findInPage":
                openFind();
                break;
            case "voiceSearch":
                voiceSearch();
                break;
            case "pictureInPicture":
                enterPictureInPicture();
                break;
            case "gameMode":
                setFullscreen(true);
                getWindow().addFlags(
                        WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON);
                break;
            case "externalDisplay":
            case "displayLink":
                toast("外部表示: " + data.optString("url", currentUrl()));
                break;
            case "rotationLock":
                setRequestedOrientation(data.optBoolean("locked", true)
                        ? ActivityInfo.SCREEN_ORIENTATION_LOCKED
                        : ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED);
                break;
            case "showSidebar":
                openSidebar(data.optString("section", sidebarSection));
                break;
            case "startAutoAdd":
                BrowserStore.addEntry(this, "startSites",
                        data.optString("title", currentTitle()),
                        data.optString("url", currentUrl()), "", "");
                break;
            case "duplicateCheck":
                checkDuplicateTabs();
                break;
            case "autoGroupTabs":
                autoGroupTabs();
                break;
            case "workspaceAutoSwitch":
                autoSwitchWorkspace();
                break;
            case "sidebarPerSite": {
                String host = currentHost();
                if (!host.isEmpty()) {
                    FeatureStore.prefs(this).edit()
                            .putString("sidebar.site." + host,
                                    data.optString("section",
                                            sidebarSection)).apply();
                }
                break;
            }
            case "syncScroll":
                if (splitTab != null && splitVisible) {
                    double ratio = data.optDouble("ratio", 0);
                    sendPageScript("window.scrollTo(0,document.body"
                            + ".scrollHeight*" + ratio + ");");
                }
                break;
            case "mediaState": {
                Tab current = current();
                if (current != null) {
                    current.mediaPlaying = data.optBoolean("playing");
                }
                break;
            }
            case "aiOrganize":
                autoGroupTabs();
                toast("タブ整理の提案を適用しました");
                break;
            case "privateStart":
                newPrivateTab();
                break;
            case "closeTab":
                closeCurrentTab();
                break;
            default:
                break;
        }
    }

    private void enterPictureInPicture() {
        if (Build.VERSION.SDK_INT >= 26) {
            try {
                enterPictureInPictureMode(
                        new android.app.PictureInPictureParams.Builder()
                                .setAspectRatio(new android.util.Rational(
                                        16, 9)).build());
                return;
            } catch (Exception ignored) {
            }
        }
        runPageAction("pictureInPicture");
    }

    private void showNotification(String title, String message, String url) {
        FeatureActions.recordNotification(this, title, message, url);
        if (!FeatureStore.boolByKey(this, "pwa05", true)
                && !FeatureStore.boolByKey(this, "notify07", true)) {
            return;
        }
        Intent intent = new Intent(this, NotifyReceiver.class);
        intent.putExtra("title", title);
        intent.putExtra("message", message);
        intent.putExtra("url", url);
        sendBroadcast(intent);
    }

    private void checkDuplicateTabs() {
        Set<String> seen = new HashSet<>();
        List<Tab> duplicates = new ArrayList<>();
        for (Tab tab : tabs) {
            if (!isBlankUrl(tab.url) && !seen.add(tab.url)) {
                duplicates.add(tab);
            }
        }
        if (duplicates.isEmpty()) {
            toast("重複タブはありません");
            return;
        }
        new AlertDialog.Builder(this)
                .setTitle("重複タブ")
                .setMessage(duplicates.size() + "件の重複があります")
                .setPositiveButton("閉じる", (dialog, which) -> {
                    for (Tab tab : duplicates) closeTab(tab);
                })
                .setNegativeButton("残す", null)
                .show();
    }

    private void autoGroupTabs() {
        for (Tab tab : tabs) {
            String host = hostOf(tab.url);
            if (host != null && tab.group.isEmpty()) {
                String[] parts = host.split("\\.");
                tab.group = parts.length >= 2
                        ? parts[parts.length - 2] : host;
            }
        }
        saveSessionTabs();
    }

    private void autoSwitchWorkspace() {
        String host = currentHost();
        JSONArray list = FeatureActions.workspaces(this);
        for (int i = 0; i < list.length(); i++) {
            String name = list.optJSONObject(i).optString("name");
            if (host.contains(name.toLowerCase(java.util.Locale.US))) {
                switchWorkspace(name);
                return;
            }
        }
    }
    private void saveSessionTabs() {
        try {
            JSONArray list = new JSONArray();
            for (Tab tab : tabs) {
                if (tab.privateMode) continue;
                JSONObject item = new JSONObject();
                item.put("url", isHomeUrl(tab.url) ? HOME_URL : tab.url);
                item.put("title", tab.title);
                item.put("pinned", tab.pinned);
                item.put("group", tab.group);
                item.put("workspace", tab.workspace);
                item.put("container", tab.container);
                item.put("desktop", tab.desktop);
                item.put("lastUsed", tab.lastUsed);
                list.put(item);
            }
            FeatureStore.prefs(this).edit()
                    .putString("session.tabs", list.toString())
                    .putInt("session.current", currentTab)
                    .putString("session.workspace", currentWorkspace)
                    .apply();
        } catch (Exception ignored) {
        }
    }

    private void restoreSessionTabs() {
        loadClosedTabs();
        String startup = FeatureStore.strByKey(this, "auto01",
                "前回タブ復元");
        if (!"前回タブ復元".equals(startup)
                && !"前回".equals(startup)) {
            return;
        }
        try {
            JSONArray list = new JSONArray(FeatureStore.prefs(this)
                    .getString("session.tabs", "[]"));
            for (int i = 0; i < list.length(); i++) {
                JSONObject item = list.optJSONObject(i);
                if (item == null) continue;
                Tab tab = new Tab();
                tab.url = item.optString("url", HOME_URL);
                tab.title = item.optString("title");
                tab.pinned = item.optBoolean("pinned");
                tab.group = item.optString("group");
                tab.workspace = item.optString("workspace", "メイン");
                tab.container = item.optString("container");
                tab.desktop = item.optBoolean("desktop");
                tab.lastUsed = item.optLong("lastUsed",
                        System.currentTimeMillis());
                attachSession(tab);
                if (i != FeatureStore.prefs(this)
                        .getInt("session.current", 0)) {
                    tab.suspended = true;
                    if (tab.session != null) tab.session.close();
                    tab.session = null;
                }
                tabs.add(tab);
            }
            currentTab = FeatureStore.prefs(this)
                    .getInt("session.current", 0);
            currentWorkspace = FeatureStore.prefs(this)
                    .getString("session.workspace", "メイン");
        } catch (Exception ignored) {
        }
    }

    private void requestRuntimePermissions() {
        if (Build.VERSION.SDK_INT < 23) return;
        List<String> permissions = new ArrayList<>();
        if (Build.VERSION.SDK_INT >= 33
                && checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)
                        != PackageManager.PERMISSION_GRANTED) {
            permissions.add(Manifest.permission.POST_NOTIFICATIONS);
        }
        if (!permissions.isEmpty()) {
            requestPermissions(permissions.toArray(new String[0]),
                    REQUEST_ANDROID_PERMISSION);
        }
    }

    private void startAutomation() {
        mainHandler.postDelayed(new Runnable() {
            @Override
            public void run() {
                runAutomation();
                mainHandler.postDelayed(this, 60000);
            }
        }, 60000);
    }

    private void runAutomation() {
        long now = System.currentTimeMillis();
        if (now - lastAutomationAt < 10000) return;
        lastAutomationAt = now;
        applyHistoryAutomation();
        double freezeMinutes = FeatureStore.numByKey(this,
                "tabFreezeMinutes", 5);
        if (freezeMinutes > 0) {
            for (Tab tab : new ArrayList<>(tabs)) {
                if (tab != current() && !tab.pinned && !tab.mediaPlaying
                        && now - tab.lastUsed
                                > freezeMinutes * 60000) {
                    suspendTab(tab);
                }
            }
        }
        double closeHours = FeatureStore.numByKey(this, "auto08", 0);
        if (closeHours > 0) {
            for (Tab tab : new ArrayList<>(tabs)) {
                if (tab != current() && !tab.pinned
                        && now - tab.lastUsed > closeHours * 3600000) {
                    closeTab(tab);
                }
            }
        }
        PowerManager power = (PowerManager)
                getSystemService(POWER_SERVICE);
        if (power != null && power.isPowerSaveMode()
                && FeatureStore.boolByKey(this, "batterySaver", false)) {
            for (Tab tab : new ArrayList<>(tabs)) {
                if (tab != current() && !tab.pinned) suspendTab(tab);
            }
        }
        FeatureActions.autoBackup(this);
        saveSessionTabs();
    }

    private void applyHistoryAutomation() {
        double days = FeatureStore.numByKey(this, "data208", 0);
        if (days > 0) BrowserStore.pruneHistory(this, (int) days);
    }

    private void applyAppLock(boolean resumed) {
        boolean lock = FeatureStore.boolByKey(this, "sec10", false)
                || FeatureStore.boolByKey(this, "pw12", false);
        if (!lock || appLocked) return;
        double minutes = FeatureStore.numByKey(this, "pw13", 5);
        if (resumed && backgroundAt > 0
                && System.currentTimeMillis() - backgroundAt
                        < minutes * 60000) {
            return;
        }
        if (Build.VERSION.SDK_INT >= 28) {
            appLocked = true;
            android.hardware.biometrics.BiometricPrompt prompt =
                    new android.hardware.biometrics.BiometricPrompt
                            .Builder(this)
                            .setTitle("Baccus")
                            .setNegativeButton("キャンセル", mainHandler::post,
                                    (dialog, which) -> finish())
                            .build();
            prompt.authenticate(new android.os.CancellationSignal(),
                    mainHandler::post,
                    new android.hardware.biometrics.BiometricPrompt
                            .AuthenticationCallback() {
                        @Override
                        public void onAuthenticationSucceeded(
                                android.hardware.biometrics.BiometricPrompt
                                        .AuthenticationResult result) {
                            appLocked = false;
                            vaultUnlocked = true;
                        }
                        @Override
                        public void onAuthenticationError(int errorCode,
                                CharSequence errString) {
                            appLocked = false;
                        }
                    });
        }
    }

    private void startShakeWatcher() {
        String action = FeatureStore.strByKey(this, "shakeAction", "戻す");
        if ("オフ".equals(action)) return;
        sensorManager = (SensorManager) getSystemService(SENSOR_SERVICE);
        if (sensorManager == null) return;
        Sensor sensor = sensorManager.getDefaultSensor(
                Sensor.TYPE_ACCELEROMETER);
        if (sensor == null) return;
        shakeListener = new SensorEventListener() {
            @Override
            public void onSensorChanged(SensorEvent event) {
                float x = event.values[0];
                float y = event.values[1];
                float z = event.values[2];
                double force = Math.sqrt(x * x + y * y + z * z);
                long now = System.currentTimeMillis();
                if (force > 28 && now - lastShakeAt > 1500) {
                    lastShakeAt = now;
                    haptic();
                    String mode = FeatureStore.strByKey(
                            MainActivity.this, "shakeAction", "戻す");
                    if ("戻す".equals(mode)) undoCloseTab();
                    else if ("再読込".equals(mode)) reloadCurrent();
                    else if ("新しいタブ".equals(mode)) {
                        newTabUrl(HOME_URL, false);
                    } else if ("タブ一覧".equals(mode)) {
                        openSidebar("tabs");
                    }
                }
            }
            @Override
            public void onAccuracyChanged(Sensor sensor, int accuracy) {
            }
        };
        sensorManager.registerListener(shakeListener, sensor,
                SensorManager.SENSOR_DELAY_UI);
    }

    private void stopShakeWatcher() {
        if (sensorManager != null && shakeListener != null) {
            sensorManager.unregisterListener(shakeListener);
        }
    }

    private void haptic() {
        String mode = FeatureStore.strByKey(this, "haptics", "中");
        if ("オフ".equals(mode) || rootView == null) return;
        rootView.performHapticFeedback(
                HapticFeedbackConstants.VIRTUAL_KEY);
    }
}
