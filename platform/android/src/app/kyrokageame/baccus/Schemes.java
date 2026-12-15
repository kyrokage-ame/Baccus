package app.kyrokageame.baccus;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public final class Schemes {
    public static final int SEARCH = 0;
    public static final int ENGINE = 1;
    public static final int FTP = 2;
    public static final int GOPHER = 3;
    public static final int GATEWAY = 4;
    public static final int EXTERNAL = 5;
    public static final int NOTICE = 6;

    private static final Pattern SCHEME =
            Pattern.compile("^([A-Za-z][A-Za-z0-9+\\-]*):(.*)$", Pattern.DOTALL);
    private static final Map<String, Integer> ACTIONS = new HashMap<>();
    private static final Map<String, String> LABELS = new HashMap<>();

    static {
        put(ENGINE, "Web", "http", "https");
        put(ENGINE, "ローカルファイル", "file");
        put(ENGINE, "データURL", "data");
        put(ENGINE, "Blob URL", "blob");
        put(ENGINE, "ソース表示", "view-source");
        put(ENGINE, "内部ページ", "about", "chrome");
        put(ENGINE, "内部リソース", "resource", "jar");
        put(ENGINE, "拡張機能", "moz-extension");
        put(ENGINE, "スクリプト", "javascript");
        put(FTP, "FTP", "ftp");
        put(FTP, "FTPS", "ftps");
        put(GOPHER, "Gopher", "gopher");
        put(GATEWAY, "IPFS", "ipfs");
        put(GATEWAY, "IPNS", "ipns");
        put(GATEWAY, "dweb", "dweb");
        put(EXTERNAL, "電話", "tel", "callto");
        put(EXTERNAL, "SMS", "sms", "smsto");
        put(EXTERNAL, "メール", "mailto");
        put(EXTERNAL, "地図", "geo");
        put(EXTERNAL, "Magnet", "magnet");
        put(EXTERNAL, "Bitcoin", "bitcoin");
        put(EXTERNAL, "Ethereum", "ethereum");
        put(EXTERNAL, "SSH", "ssh");
        put(EXTERNAL, "SFTP", "sftp");
        put(EXTERNAL, "Telnet", "telnet");
        put(EXTERNAL, "IRC", "irc", "ircs");
        put(EXTERNAL, "XMPP", "xmpp");
        put(EXTERNAL, "SIP", "sip", "sips");
        put(EXTERNAL, "Skype", "skype");
        put(EXTERNAL, "Spotify", "spotify");
        put(EXTERNAL, "ストア", "market");
        put(EXTERNAL, "Android intent", "intent");
        put(EXTERNAL, "ニュース", "news");
        put(EXTERNAL, "NNTP", "nntp");
        put(NOTICE, "Baccus", "baccus");
        put(NOTICE, "Home Page", "home");
        put(NOTICE, "URN", "urn");
        put(NOTICE, "WebSocket", "ws", "wss");
        put(NOTICE, "メッセージID", "mid");
        put(NOTICE, "コンテンツID", "cid");
    }

    private Schemes() {
    }

    private static void put(int action, String label, String... schemes) {
        for (String scheme : schemes) {
            ACTIONS.put(scheme, action);
            LABELS.put(scheme, label);
        }
    }

    public static String schemeOf(String url) {
        if (url == null) return null;
        Matcher matcher = SCHEME.matcher(url.trim());
        if (!matcher.matches()) return null;
        return matcher.group(1).toLowerCase(Locale.US);
    }

    public static int action(String url) {
        String scheme = schemeOf(url);
        if (scheme == null) return SEARCH;
        Integer action = ACTIONS.get(scheme);
        if (action != null) return action;
        String rest = url.trim().substring(scheme.length() + 1);
        if (rest.matches("[0-9]+(/.*)?")) return SEARCH;
        return EXTERNAL;
    }

    public static String label(String url) {
        String scheme = schemeOf(url);
        String label = scheme == null ? null : LABELS.get(scheme);
        return label == null ? (scheme == null ? "" : scheme) : label;
    }

    public static boolean isPdfUrl(String url) {
        if (url == null) return false;
        String value = url.trim();
        int cut = value.length();
        int query = value.indexOf('?');
        int fragment = value.indexOf('#');
        if (query >= 0) cut = Math.min(cut, query);
        if (fragment >= 0) cut = Math.min(cut, fragment);
        return value.substring(0, cut).toLowerCase(Locale.US).endsWith(".pdf");
    }

    public static String gatewayUrl(String url) {
        String scheme = schemeOf(url);
        if (scheme == null) return null;
        String rest = url.trim().substring(scheme.length() + 1);
        while (rest.startsWith("/")) rest = rest.substring(1);
        if ("ipfs".equals(scheme)) return "https://ipfs.io/ipfs/" + rest;
        if ("ipns".equals(scheme)) return "https://ipfs.io/ipns/" + rest;
        if ("dweb".equals(scheme)) return "https://dweb.link/" + rest;
        return null;
    }

    public static String intentFallback(String url) {
        if (url == null) return null;
        String marker = "S.browser_fallback_url=";
        int start = url.indexOf(marker);
        if (start < 0) return null;
        String rest = url.substring(start + marker.length());
        int end = rest.indexOf(';');
        if (end >= 0) rest = rest.substring(0, end);
        try {
            return java.net.URLDecoder.decode(rest, "UTF-8");
        } catch (Exception e) {
            return rest;
        }
    }
}
