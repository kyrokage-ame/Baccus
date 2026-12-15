package app.kyrokageame.baccus;

import android.content.Context;
import android.content.SharedPreferences;
import org.mozilla.geckoview.GeckoRuntime;
import org.mozilla.geckoview.GeckoRuntimeSettings;
import org.mozilla.geckoview.StorageController;

public final class Dns {
    public static final String[] MODE_IDS = {"system", "doh-first", "doh-only"};
    public static final String[] MODE_NAMES = {
        "システムDNS", "DNS over HTTPS（優先）", "DNS over HTTPS（のみ）"
    };
    public static final String[] PROVIDER_IDS = {
        "cloudflare", "google", "quad9", "adguard",
        "controld", "mullvad", "nextdns", "custom"
    };
    public static final String[] PROVIDER_NAMES = {
        "Cloudflare", "Google", "Quad9", "AdGuard",
        "Control D", "Mullvad", "NextDNS", "カスタム"
    };
    public static final String[] PROVIDER_URLS = {
        "https://cloudflare-dns.com/dns-query",
        "https://dns.google/dns-query",
        "https://dns.quad9.net/dns-query",
        "https://dns.adguard-dns.com/dns-query",
        "https://freedns.controld.com/p0",
        "https://dns.mullvad.net/dns-query",
        "https://dns.nextdns.io",
        ""
    };
    public static final String[] PROVIDER_DOT_HOSTS = {
        "one.one.one.one", "dns.google", "dns.quad9.net",
        "dns.adguard-dns.com", "p0.freedns.controld.com",
        "dns.mullvad.net", "", ""
    };

    private Dns() {
    }

    public static String mode(Context ctx) {
        return FeatureStore.prefs(ctx).getString("dns.mode", "system");
    }

    public static String provider(Context ctx) {
        return FeatureStore.prefs(ctx).getString("dns.provider", "cloudflare");
    }

    public static String customUrl(Context ctx) {
        return FeatureStore.prefs(ctx).getString("dns.customUrl", "");
    }

    public static int providerIndex(String id) {
        for (int i = 0; i < PROVIDER_IDS.length; i++) {
            if (PROVIDER_IDS[i].equals(id)) return i;
        }
        return 0;
    }

    public static int modeIndex(String id) {
        for (int i = 0; i < MODE_IDS.length; i++) {
            if (MODE_IDS[i].equals(id)) return i;
        }
        return 0;
    }

    public static String providerName(Context ctx) {
        return PROVIDER_NAMES[providerIndex(provider(ctx))];
    }

    public static String modeName(Context ctx) {
        return MODE_NAMES[modeIndex(mode(ctx))];
    }

    public static String dohUrl(Context ctx) {
        if ("custom".equals(provider(ctx))) return customUrl(ctx).trim();
        return PROVIDER_URLS[providerIndex(provider(ctx))];
    }

    public static String dotHost(Context ctx) {
        return PROVIDER_DOT_HOSTS[providerIndex(provider(ctx))];
    }

    public static boolean torOn(Context ctx) {
        return FeatureStore.prefs(ctx).getBoolean("tor.enabled", false);
    }

    public static int trrMode(Context ctx) {
        if (torOn(ctx)) return GeckoRuntimeSettings.TRR_MODE_DISABLED;
        String mode = mode(ctx);
        if ("doh-first".equals(mode) && !dohUrl(ctx).isEmpty()) {
            return GeckoRuntimeSettings.TRR_MODE_FIRST;
        }
        if ("doh-only".equals(mode) && !dohUrl(ctx).isEmpty()) {
            return GeckoRuntimeSettings.TRR_MODE_ONLY;
        }
        return GeckoRuntimeSettings.TRR_MODE_DISABLED;
    }

    public static void save(Context ctx, String mode, String provider, String custom) {
        SharedPreferences.Editor editor = FeatureStore.prefs(ctx).edit();
        if (mode != null) editor.putString("dns.mode", mode);
        if (provider != null) editor.putString("dns.provider", provider);
        if (custom != null) editor.putString("dns.customUrl", custom.trim());
        editor.apply();
        applyLive(ctx);
    }

    public static boolean applyLive(Context ctx) {
        GeckoRuntime runtime = MainActivity.runtimeOrNull();
        if (runtime == null) return false;
        try {
            GeckoRuntimeSettings settings = runtime.getSettings();
            String url = dohUrl(ctx);
            if (!url.isEmpty()) {
                settings.setTrustedRecursiveResolverUri(url);
                settings.setDefaultRecursiveResolverUri(url);
            }
            settings.setTrustedRecursiveResolverMode(trrMode(ctx));
            return true;
        } catch (Throwable t) {
            return false;
        }
    }

    public static String yamlLines(Context ctx) {
        String url = dohUrl(ctx);
        String custom = "custom".equals(provider(ctx)) ? customUrl(ctx).trim() : "";
        StringBuilder out = new StringBuilder();
        out.append("  network.trr.mode: ").append(trrMode(ctx)).append("\n");
        out.append("  network.trr.uri: \"").append(escape(url)).append("\"\n");
        out.append("  network.trr.custom_uri: \"").append(escape(custom)).append("\"\n");
        out.append("  network.trr.default_provider_uri: \"")
                .append(escape(url)).append("\"\n");
        out.append("  baccus.dns.mode: \"").append(escape(mode(ctx))).append("\"\n");
        out.append("  baccus.dns.provider: \"")
                .append(escape(provider(ctx))).append("\"\n");
        return out.toString();
    }

    private static String escape(String value) {
        return value == null ? "" : value.replace("\\", "\\\\").replace("\"", "\\\"");
    }

    public interface ClearCallback {
        void done(boolean ok);
    }

    public static void clearCache(Context ctx, final ClearCallback callback) {
        GeckoRuntime runtime = MainActivity.runtimeOrNull();
        if (runtime == null) {
            callback.done(false);
            return;
        }
        try {
            GeckoRuntimeSettings settings = runtime.getSettings();
            int restore = trrMode(ctx);
            settings.setTrustedRecursiveResolverMode(
                    GeckoRuntimeSettings.TRR_MODE_DISABLED);
            runtime.getStorageController()
                    .clearData(StorageController.ClearFlags.NETWORK_CACHE)
                    .accept(value -> {
                        try {
                            settings.setTrustedRecursiveResolverMode(restore);
                        } catch (Throwable ignored) {
                        }
                        callback.done(true);
                    }, error -> {
                        try {
                            settings.setTrustedRecursiveResolverMode(restore);
                        } catch (Throwable ignored) {
                        }
                        callback.done(false);
                    });
        } catch (Throwable t) {
            callback.done(false);
        }
    }
}
