package app.kyrokageame.baccus;

import android.content.Context;
import android.database.Cursor;
import android.net.Uri;
import android.provider.OpenableColumns;
import java.io.File;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.util.Locale;

public final class Pdf {
    private Pdf() {
    }

    public static String yamlLines(Context ctx) {
        boolean scripting = FeatureStore.prefs(ctx)
                .getBoolean("pdf.scripting", true);
        StringBuilder out = new StringBuilder();
        out.append("  pdfjs.disabled: false\n");
        out.append("  pdfjs.enableScripting: ").append(scripting).append("\n");
        out.append("  pdfjs.enableXfa: true\n");
        out.append("  pdfjs.enableAltText: true\n");
        out.append("  pdfjs.enableHighlightEditor: true\n");
        out.append("  pdfjs.enableFreeTextEditor: true\n");
        out.append("  pdfjs.enableStampEditor: true\n");
        out.append("  pdfjs.enableSignatureEditor: true\n");
        out.append("  pdfjs.enableComment: true\n");
        out.append("  pdfjs.defaultZoomValue: \"auto\"\n");
        out.append("  pdfjs.sidebarViewOnLoad: 0\n");
        return out.toString();
    }

    public static boolean isPdf(String name, String mimeType) {
        if (mimeType != null && mimeType.toLowerCase(Locale.US)
                .contains("application/pdf")) return true;
        return Schemes.isPdfUrl(name);
    }

    public static File pdfDir(Context ctx) {
        File dir = new File(ctx.getFilesDir(), "pdf");
        dir.mkdirs();
        return dir;
    }

    public static File downloadDir(Context ctx) {
        File base = ctx.getExternalFilesDir(null);
        if (base == null) base = ctx.getFilesDir();
        File dir = new File(base, "Download");
        dir.mkdirs();
        return dir;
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
        return segment == null || segment.isEmpty() ? "document.pdf" : segment;
    }

    public static File uniqueFile(File dir, String name) {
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

    public static File copyUri(Context ctx, Uri uri) throws Exception {
        String name = displayName(ctx, uri);
        if (!Schemes.isPdfUrl(name)) name = name + ".pdf";
        File file = uniqueFile(pdfDir(ctx), name);
        InputStream in = ctx.getContentResolver().openInputStream(uri);
        if (in == null) throw new Exception("ファイルを開けませんでした");
        writeStream(in, file);
        return file;
    }

    public static File saveStream(Context ctx, InputStream in, String name)
            throws Exception {
        File file = uniqueFile(downloadDir(ctx),
                name == null || name.isEmpty() ? "document.pdf" : name);
        writeStream(in, file);
        return file;
    }

    private static void writeStream(InputStream in, File file) throws Exception {
        FileOutputStream out = new FileOutputStream(file);
        byte[] buffer = new byte[65536];
        int read;
        while ((read = in.read(buffer)) > 0) out.write(buffer, 0, read);
        out.close();
        in.close();
    }

    public interface SaveCallback {
        void done(File file);
        void error(String message);
    }

    public static void saveUrl(final Context ctx, final String url,
                               final SaveCallback callback) {
        new Thread(() -> {
            try {
                File file;
                if (url.startsWith("file://")) {
                    File source = new File(Uri.parse(url).getPath());
                    String name = source.getName();
                    file = uniqueFile(downloadDir(ctx),
                            name.isEmpty() ? "document.pdf" : name);
                    writeStream(new java.io.FileInputStream(source), file);
                } else if (url.startsWith("http://") || url.startsWith("https://")) {
                    HttpURLConnection connection =
                            (HttpURLConnection) new URL(url).openConnection();
                    connection.setConnectTimeout(15000);
                    connection.setReadTimeout(30000);
                    connection.setInstanceFollowRedirects(true);
                    String name = Uri.parse(url).getLastPathSegment();
                    file = saveStream(ctx, connection.getInputStream(),
                            name == null || name.isEmpty() ? "document.pdf" : name);
                } else {
                    throw new Exception("このPDFは直接保存できません。pdf.jsの保存ボタンを使ってください");
                }
                callback.done(file);
            } catch (Exception e) {
                String message = e.getMessage();
                callback.error(message == null || message.isEmpty()
                        ? "保存できませんでした" : message);
            }
        }, "baccus-pdf-save").start();
    }
}
