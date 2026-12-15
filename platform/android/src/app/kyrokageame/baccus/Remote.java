package app.kyrokageame.baccus;

import android.content.Context;
import java.io.BufferedReader;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.InetAddress;
import java.net.Proxy;
import java.net.Socket;
import java.net.URLDecoder;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import javax.net.ssl.SSLSocket;
import javax.net.ssl.SSLSocketFactory;

public final class Remote {
    public interface Callback {
        void page(String title, String html);
        void downloaded(File file, boolean pdf);
        void error(String message);
    }

    private static final int CONNECT_TIMEOUT = 15000;
    private static final int READ_TIMEOUT = 30000;
    private static final long TEXT_LIMIT = 32L * 1024 * 1024;

    private Remote() {
    }

    public static void open(final Context ctx, final String url, final Callback callback) {
        new Thread(() -> {
            try {
                int action = Schemes.action(url);
                if (action == Schemes.FTP) openFtp(ctx, url, callback);
                else if (action == Schemes.GOPHER) openGopher(ctx, url, callback);
                else callback.error("対応していないURLです");
            } catch (Exception e) {
                String message = e.getMessage();
                callback.error(message == null || message.isEmpty()
                        ? "接続できませんでした" : message);
            }
        }, "baccus-remote").start();
    }

    private static class Parsed {
        String scheme;
        String user;
        String password;
        String host;
        int port;
        String path = "/";
        String query;
    }

    private static Parsed parse(String url, int defaultPort) throws Exception {
        Parsed parsed = new Parsed();
        parsed.scheme = Schemes.schemeOf(url);
        String rest = url.trim().substring(parsed.scheme.length() + 1);
        if (!rest.startsWith("//")) throw new Exception("URLの形式が正しくありません");
        rest = rest.substring(2);
        int slash = rest.indexOf('/');
        String authority = slash < 0 ? rest : rest.substring(0, slash);
        String tail = slash < 0 ? "/" : rest.substring(slash);
        int question = tail.indexOf('?');
        if (question >= 0) {
            parsed.query = tail.substring(question + 1);
            tail = tail.substring(0, question);
        }
        parsed.path = tail.isEmpty() ? "/" : tail;
        int at = authority.lastIndexOf('@');
        if (at >= 0) {
            String userinfo = authority.substring(0, at);
            authority = authority.substring(at + 1);
            int colon = userinfo.indexOf(':');
            if (colon >= 0) {
                parsed.user = decode(userinfo.substring(0, colon));
                parsed.password = decode(userinfo.substring(colon + 1));
            } else {
                parsed.user = decode(userinfo);
            }
        }
        parsed.port = defaultPort;
        if (authority.startsWith("[")) {
            int close = authority.indexOf(']');
            if (close < 0) throw new Exception("URLの形式が正しくありません");
            parsed.host = authority.substring(1, close);
            if (close + 1 < authority.length() && authority.charAt(close + 1) == ':') {
                parsed.port = Integer.parseInt(authority.substring(close + 2));
            }
        } else {
            int colon = authority.lastIndexOf(':');
            if (colon >= 0) {
                parsed.host = authority.substring(0, colon);
                parsed.port = Integer.parseInt(authority.substring(colon + 1));
            } else {
                parsed.host = authority;
            }
        }
        if (parsed.host == null || parsed.host.isEmpty()) {
            throw new Exception("ホストがありません");
        }
        return parsed;
    }

    private static String decode(String value) {
        try {
            return URLDecoder.decode(value.replace("+", "%2B"), "UTF-8");
        } catch (Exception e) {
            return value;
        }
    }

    private static String encodePath(String path) {
        StringBuilder out = new StringBuilder();
        for (String part : path.split("/", -1)) {
            if (out.length() > 0) out.append('/');
            try {
                out.append(URLEncoder.encode(part, "UTF-8")
                        .replace("+", "%20").replace("%7E", "~"));
            } catch (Exception e) {
                out.append(part);
            }
        }
        return out.toString();
    }

    private static String esc(String value) {
        return value == null ? "" : value.replace("&", "&amp;")
                .replace("<", "&lt;").replace(">", "&gt;")
                .replace("\"", "&quot;");
    }

    private static String pageHtml(String title, String body) {
        return "<html><head><meta charset='utf-8'>"
                + "<meta name='viewport' content='width=device-width,initial-scale=1'>"
                + "<title>" + esc(title) + "</title><style>"
                + "body{font-family:sans-serif;color:#e8f2ff;margin:0;padding:28px 20px 140px;"
                + "background:radial-gradient(120% 90% at 80% 0%,#0a3d7a 0%,#06122c 55%,#030612 100%)}"
                + "h1{font-size:24px;word-break:break-all}p{color:#94b0d6;word-break:break-all}"
                + "a{display:block;background:rgba(16,34,68,.82);"
                + "border:1px solid rgba(64,140,220,.5);border-radius:16px;"
                + "padding:14px 16px;margin:8px 0;color:#e8f2ff;text-decoration:none;"
                + "word-break:break-all}small{color:#94b0d6}"
                + "pre{white-space:pre-wrap;word-break:break-word;line-height:1.5}"
                + "input{width:100%;box-sizing:border-box;padding:14px;border-radius:14px;"
                + "border:1px solid rgba(64,140,220,.5);background:#0a2244;color:#e8f2ff}"
                + "button{margin-top:10px;padding:12px 22px;border:0;border-radius:14px;"
                + "background:#0060df;color:white}</style></head><body>"
                + body + "</body></html>";
    }

    private static File downloadDir(Context ctx) {
        File base = ctx.getExternalFilesDir(null);
        if (base == null) base = ctx.getFilesDir();
        File dir = new File(base, "Download");
        dir.mkdirs();
        return dir;
    }

    private static File uniqueFile(File dir, String name) {
        String safe = name == null || name.isEmpty() ? "download"
                : name.replaceAll("[\\\\/:*?\"<>|]", "_");
        File file = new File(dir, safe);
        int index = 1;
        while (file.exists()) {
            int dot = safe.lastIndexOf('.');
            String next = dot > 0
                    ? safe.substring(0, dot) + " (" + index + ")" + safe.substring(dot)
                    : safe + " (" + index + ")";
            file = new File(dir, next);
            index++;
        }
        return file;
    }

    private static Socket connect(Context ctx, String host, int port)
            throws Exception {
        boolean tor = MainActivity.torEnabled(ctx);
        if (tor && !MainActivity.torReady()) {
            throw new Exception("Tor接続済みになるまで通信を止めています");
        }
        Socket socket;
        if (tor) {
            Proxy proxy = new Proxy(Proxy.Type.SOCKS,
                    new InetSocketAddress("127.0.0.1", 9050));
            socket = new Socket(proxy);
            socket.connect(InetSocketAddress.createUnresolved(host, port),
                    CONNECT_TIMEOUT);
        } else {
            socket = new Socket();
            socket.connect(new InetSocketAddress(host, port),
                    CONNECT_TIMEOUT);
        }
        socket.setSoTimeout(READ_TIMEOUT);
        return socket;
    }

    private static class FtpSession {
        Socket socket;
        BufferedReader reader;
        OutputStream writer;
        boolean tls;
        String host;
        Context ctx;

        String command(String command) throws Exception {
            writer.write((command + "\r\n").getBytes(StandardCharsets.UTF_8));
            writer.flush();
            return readReply();
        }

        String readReply() throws Exception {
            String line = reader.readLine();
            if (line == null) throw new Exception("サーバーが接続を閉じました");
            StringBuilder reply = new StringBuilder(line);
            if (line.length() >= 4 && line.charAt(3) == '-') {
                String code = line.substring(0, 3);
                while ((line = reader.readLine()) != null) {
                    reply.append('\n').append(line);
                    if (line.length() >= 4 && line.startsWith(code)
                            && line.charAt(3) == ' ') break;
                }
            }
            return reply.toString();
        }

        int code(String reply) {
            try {
                return Integer.parseInt(reply.substring(0, 3));
            } catch (Exception e) {
                return 0;
            }
        }

        Socket dataSocket() throws Exception {
            String reply = command("EPSV");
            String hostPort = null;
            if (code(reply) == 229) {
                int open = reply.indexOf('(');
                int close = reply.indexOf(')', open);
                if (open >= 0 && close > open) {
                    String[] parts = reply.substring(open + 1, close).split("\\|", -1);
                    if (parts.length >= 4) hostPort = host + ":" + parts[3];
                }
            }
            if (hostPort == null) {
                reply = command("PASV");
                if (code(reply) != 227) throw new Exception("データ接続を開けませんでした: " + reply);
                int open = reply.indexOf('(');
                int close = reply.indexOf(')', open);
                String[] parts = reply.substring(open + 1, close).split(",");
                if (parts.length != 6) throw new Exception("PASV応答を解釈できませんでした");
                hostPort = parts[0].trim() + "." + parts[1].trim() + "."
                        + parts[2].trim() + "." + parts[3].trim() + ":"
                        + (Integer.parseInt(parts[4].trim()) * 256
                        + Integer.parseInt(parts[5].trim()));
            }
            int colon = hostPort.lastIndexOf(':');
            Socket data = connect(ctx, hostPort.substring(0, colon),
                    Integer.parseInt(hostPort.substring(colon + 1)));
            if (tls) {
                SSLSocketFactory factory =
                        (SSLSocketFactory) SSLSocketFactory.getDefault();
                SSLSocket secure = (SSLSocket) factory.createSocket(data,
                        host, data.getPort(), true);
                secure.setSoTimeout(READ_TIMEOUT);
                secure.startHandshake();
                return secure;
            }
            return data;
        }

        void close() {
            try {
                command("QUIT");
            } catch (Exception ignored) {
            }
            try {
                socket.close();
            } catch (Exception ignored) {
            }
        }
    }

    private static void openFtp(Context ctx, String url, Callback callback)
            throws Exception {
        Parsed parsed = parse(url, 21);
        String path = decode(parsed.path);
        FtpSession ftp = new FtpSession();
        ftp.host = parsed.host;
        ftp.ctx = ctx;
        ftp.tls = "ftps".equals(parsed.scheme);
        ftp.socket = connect(ctx, parsed.host, parsed.port);
        ftp.reader = new BufferedReader(new InputStreamReader(
                ftp.socket.getInputStream(), StandardCharsets.UTF_8));
        ftp.writer = ftp.socket.getOutputStream();
        try {
            if (ftp.code(ftp.readReply()) != 220) {
                throw new Exception("FTPサーバーに接続できませんでした");
            }
            if (ftp.tls) {
                if (ftp.code(ftp.command("AUTH TLS")) != 234) {
                    throw new Exception("FTPS (AUTH TLS) に対応していません");
                }
                SSLSocketFactory factory =
                        (SSLSocketFactory) SSLSocketFactory.getDefault();
                SSLSocket secure = (SSLSocket) factory.createSocket(ftp.socket,
                        parsed.host, parsed.port, true);
                secure.setSoTimeout(READ_TIMEOUT);
                secure.startHandshake();
                ftp.socket = secure;
                ftp.reader = new BufferedReader(new InputStreamReader(
                        secure.getInputStream(), StandardCharsets.UTF_8));
                ftp.writer = secure.getOutputStream();
            }
            String user = parsed.user == null || parsed.user.isEmpty()
                    ? "anonymous" : parsed.user;
            String reply = ftp.command("USER " + user);
            if (ftp.code(reply) == 331) {
                String password = parsed.password == null
                        ? "baccus@example.com" : parsed.password;
                reply = ftp.command("PASS " + password);
            }
            if (ftp.code(reply) != 230) throw new Exception("FTPログインに失敗しました: " + reply);
            if (ftp.tls) {
                ftp.command("PBSZ 0");
                ftp.command("PROT P");
            }
            ftp.command("TYPE I");
            boolean directory = path.endsWith("/");
            if (!directory) {
                reply = ftp.command("CWD " + path);
                directory = ftp.code(reply) == 250;
                if (directory) path = path + "/";
            } else if (!"/".equals(path)) {
                reply = ftp.command("CWD " + path);
                if (ftp.code(reply) != 250) throw new Exception("フォルダを開けませんでした: " + reply);
            }
            if (directory) {
                List<String[]> entries = ftpList(ftp);
                callback.page(url, ftpListingHtml(parsed, path, entries));
            } else {
                String name = path.substring(path.lastIndexOf('/') + 1);
                File file = uniqueFile(downloadDir(ctx), name);
                ftpRetrieve(ftp, path, file);
                callback.downloaded(file, Schemes.isPdfUrl(name));
            }
        } finally {
            ftp.close();
        }
    }

    private static List<String[]> ftpList(FtpSession ftp) throws Exception {
        String[] commands = {"MLSD", "LIST"};
        for (String command : commands) {
            Socket data = ftp.dataSocket();
            String reply = ftp.command(command);
            int code = ftp.code(reply);
            if (code != 150 && code != 125) {
                data.close();
                continue;
            }
            List<String> lines = new ArrayList<>();
            BufferedReader reader = new BufferedReader(new InputStreamReader(
                    data.getInputStream(), StandardCharsets.UTF_8));
            String line;
            while ((line = reader.readLine()) != null) lines.add(line);
            data.close();
            ftp.readReply();
            List<String[]> entries = new ArrayList<>();
            for (String item : lines) {
                String[] entry = "MLSD".equals(command)
                        ? parseMlsd(item) : parseList(item);
                if (entry != null && !".".equals(entry[0]) && !"..".equals(entry[0])) {
                    entries.add(entry);
                }
            }
            return entries;
        }
        throw new Exception("一覧を取得できませんでした");
    }

    private static String[] parseMlsd(String line) {
        int space = line.indexOf("; ");
        if (space < 0) return null;
        String facts = line.substring(0, space).toLowerCase(Locale.US);
        String name = line.substring(space + 2);
        if (facts.contains("type=cdir") || facts.contains("type=pdir")) return null;
        boolean dir = facts.contains("type=dir");
        String size = "";
        for (String fact : facts.split(";")) {
            if (fact.startsWith("size=")) size = fact.substring(5);
            if (fact.startsWith("modify=")) size = size + " " + fact.substring(7);
        }
        return new String[]{name, dir ? "1" : "0", size.trim()};
    }

    private static String[] parseList(String line) {
        if (line.isEmpty()) return null;
        if (line.length() > 10 && "dl-".indexOf(line.charAt(0)) >= 0) {
            String[] parts = line.split("\\s+", 9);
            if (parts.length == 9) {
                String name = parts[8];
                int arrow = name.indexOf(" -> ");
                if (arrow >= 0) name = name.substring(0, arrow);
                return new String[]{name, line.charAt(0) == 'd' ? "1" : "0",
                        parts[4] + " " + parts[5] + " " + parts[6] + " " + parts[7]};
            }
        }
        String[] parts = line.split("\\s+", 4);
        if (parts.length == 4) {
            boolean dir = "<DIR>".equalsIgnoreCase(parts[2]);
            return new String[]{parts[3], dir ? "1" : "0",
                    (dir ? "" : parts[2] + " ") + parts[0] + " " + parts[1]};
        }
        return null;
    }

    private static String ftpUrl(Parsed parsed, String path) {
        StringBuilder out = new StringBuilder();
        out.append(parsed.scheme).append("://");
        if (parsed.user != null && !parsed.user.isEmpty()) {
            out.append(encodePath(parsed.user));
            if (parsed.password != null) {
                out.append(':').append(encodePath(parsed.password));
            }
            out.append('@');
        }
        if (parsed.host.contains(":")) out.append('[').append(parsed.host).append(']');
        else out.append(parsed.host);
        int defaultPort = 21;
        if (parsed.port != defaultPort) out.append(':').append(parsed.port);
        out.append(encodePath(path));
        return out.toString();
    }

    private static String ftpListingHtml(Parsed parsed, String path,
                                         List<String[]> entries) {
        StringBuilder body = new StringBuilder();
        body.append("<h1>").append(esc(parsed.host)).append(esc(path)).append("</h1>");
        body.append("<p>").append(esc(parsed.scheme.toUpperCase(Locale.US)))
                .append(" ・ ").append(entries.size()).append("件</p>");
        if (!"/".equals(path)) {
            String trimmed = path.endsWith("/")
                    ? path.substring(0, path.length() - 1) : path;
            int slash = trimmed.lastIndexOf('/');
            String parent = slash <= 0 ? "/" : trimmed.substring(0, slash + 1);
            body.append("<a href='").append(esc(ftpUrl(parsed, parent)))
                    .append("'>↩ 上のフォルダ</a>");
        }
        for (String[] entry : entries) {
            boolean dir = "1".equals(entry[1]);
            String child = path + entry[0] + (dir ? "/" : "");
            body.append("<a href='").append(esc(ftpUrl(parsed, child))).append("'>")
                    .append(dir ? "▸ " : "・ ").append(esc(entry[0]));
            if (!entry[2].isEmpty()) {
                body.append(" <small>").append(esc(entry[2])).append("</small>");
            }
            body.append("</a>");
        }
        if (entries.isEmpty()) body.append("<p>空のフォルダです</p>");
        return pageHtml(parsed.host + path, body.toString());
    }

    private static void ftpRetrieve(FtpSession ftp, String path, File file)
            throws Exception {
        Socket data = ftp.dataSocket();
        String reply = ftp.command("RETR " + path);
        int code = ftp.code(reply);
        if (code != 150 && code != 125) {
            data.close();
            throw new Exception("ダウンロードできませんでした: " + reply);
        }
        InputStream in = data.getInputStream();
        FileOutputStream out = new FileOutputStream(file);
        byte[] buffer = new byte[65536];
        int read;
        while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
        out.close();
        data.close();
        ftp.readReply();
    }

    private static void openGopher(Context ctx, String url, Callback callback)
            throws Exception {
        Parsed parsed = parse(url, 70);
        char type = '1';
        String selector = "";
        if (parsed.path.length() > 1) {
            type = parsed.path.charAt(1);
            selector = decode(parsed.path.substring(2));
        }
        String query = null;
        if (parsed.query != null) {
            for (String pair : parsed.query.split("&")) {
                int equals = pair.indexOf('=');
                if (equals > 0 && "q".equals(pair.substring(0, equals))) {
                    query = decode(pair.substring(equals + 1).replace("+", " "));
                }
            }
        }
        if (type == '7' && (query == null || query.isEmpty())) {
            String action = gopherUrl(parsed.host, parsed.port, type, selector);
            String body = "<h1>Gopher検索</h1><p>" + esc(parsed.host)
                    + esc(selector) + "</p><form method='get' action='"
                    + esc(action) + "'><input name='q' placeholder='検索語'>"
                    + "<button type='submit'>検索</button></form>";
            callback.page("Gopher検索", pageHtml("Gopher検索", body));
            return;
        }
        Socket socket = connect(ctx, parsed.host, parsed.port);
        try {
            OutputStream out = socket.getOutputStream();
            String request = selector;
            if (type == '7' && query != null) request = selector + "\t" + query;
            out.write((request + "\r\n").getBytes(StandardCharsets.UTF_8));
            out.flush();
            InputStream in = socket.getInputStream();
            boolean binary = "9gIspd;".indexOf(type) >= 0;
            if (binary) {
                String name = selector.substring(selector.lastIndexOf('/') + 1);
                if (name.isEmpty()) name = "gopher-download";
                File file = uniqueFile(downloadDir(ctx), name);
                FileOutputStream fileOut = new FileOutputStream(file);
                byte[] buffer = new byte[65536];
                int read;
                while ((read = in.read(buffer)) > 0) fileOut.write(buffer, 0, read);
                fileOut.close();
                callback.downloaded(file, Schemes.isPdfUrl(name));
                return;
            }
            ByteArrayOutputStream data = new ByteArrayOutputStream();
            byte[] buffer = new byte[65536];
            int read;
            while ((read = in.read(buffer)) > 0) {
                data.write(buffer, 0, read);
                if (data.size() > TEXT_LIMIT) throw new Exception("応答が大きすぎます");
            }
            String text = new String(data.toByteArray(), StandardCharsets.UTF_8);
            if (type == '0') {
                String body = "<h1>" + esc(parsed.host) + "</h1><p>"
                        + esc(selector) + "</p><pre>" + esc(text) + "</pre>";
                callback.page(parsed.host + selector, pageHtml(parsed.host, body));
            } else {
                callback.page(parsed.host + selector,
                        gopherMenuHtml(parsed, selector, text));
            }
        } finally {
            socket.close();
        }
    }

    private static String gopherUrl(String host, int port, char type, String selector) {
        StringBuilder out = new StringBuilder("gopher://");
        if (host.contains(":")) out.append('[').append(host).append(']');
        else out.append(host);
        if (port != 70) out.append(':').append(port);
        out.append('/').append(type);
        if (!selector.isEmpty()) {
            if (!selector.startsWith("/")) out.append('/');
            out.append(encodePath(selector));
        }
        return out.toString();
    }

    private static String gopherMenuHtml(Parsed parsed, String selector, String text) {
        StringBuilder body = new StringBuilder();
        body.append("<h1>").append(esc(parsed.host)).append("</h1><p>Gopher")
                .append(esc(selector)).append("</p>");
        for (String line : text.split("\r?\n")) {
            if (line.isEmpty() || ".".equals(line)) continue;
            char type = line.charAt(0);
            String[] parts = line.substring(1).split("\t", -1);
            String display = parts.length > 0 ? parts[0] : "";
            if (type == 'i' || type == '3') {
                body.append("<p>").append(esc(display)).append("</p>");
                continue;
            }
            if (parts.length < 4) {
                body.append("<p>").append(esc(display)).append("</p>");
                continue;
            }
            String targetSelector = parts[1];
            String targetHost = parts[2];
            int targetPort = 70;
            try {
                targetPort = Integer.parseInt(parts[3].trim());
            } catch (Exception ignored) {
            }
            String href;
            if (type == 'h' && targetSelector.startsWith("URL:")) {
                href = targetSelector.substring(4);
            } else {
                href = gopherUrl(targetHost, targetPort, type, targetSelector);
            }
            body.append("<a href='").append(esc(href)).append("'>")
                    .append(esc(display.isEmpty() ? href : display))
                    .append(" <small>").append(esc(String.valueOf(type)))
                    .append(" ・ ").append(esc(targetHost)).append("</small></a>");
        }
        return pageHtml(parsed.host + selector, body.toString());
    }
}
