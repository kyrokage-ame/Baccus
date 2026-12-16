package app.kyrokageame.baccus;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.ClipData;
import android.content.ClipboardManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileWriter;
import java.io.PrintWriter;
import java.io.StringWriter;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;

public final class CrashLog {
    private static final String PREFS = "baccus.crash";
    private static final String KEY_PENDING = "pending";
    private static final String KEY_REASON = "reason";
    private static boolean installed;

    private CrashLog() {
    }

    private static File logFile(Context ctx) {
        return new File(ctx.getFilesDir(), "baccus-log.txt");
    }

    public static synchronized void install(Context ctx) {
        if (installed) return;
        installed = true;
        final Context app = ctx.getApplicationContext();
        final Thread.UncaughtExceptionHandler previous =
                Thread.getDefaultUncaughtExceptionHandler();
        Thread.setDefaultUncaughtExceptionHandler((thread, error) -> {
            StringWriter sw = new StringWriter();
            error.printStackTrace(new PrintWriter(sw));
            log(app, "uncaught thread=" + thread.getName() + "\n" + sw);
            SharedPreferences prefs =
                    app.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
            prefs.edit().putBoolean(KEY_PENDING, true)
                    .putString(KEY_REASON, String.valueOf(error))
                    .commit();
            if (previous != null) previous.uncaughtException(thread, error);
            else System.exit(2);
        });
        log(app, "launch device=" + Build.MANUFACTURER + " " + Build.MODEL
                + " android=" + Build.VERSION.RELEASE
                + " sdk=" + Build.VERSION.SDK_INT);
    }

    public static synchronized void log(Context ctx, String message) {
        try {
            File file = logFile(ctx);
            if (file.length() > 4194304) {
                File old = new File(ctx.getFilesDir(), "baccus-log.txt.old");
                if (old.exists()) old.delete();
                file.renameTo(old);
            }
            String stamp = new SimpleDateFormat("yyyy-MM-dd HH:mm:ss",
                    Locale.US).format(new Date());
            try (FileWriter writer = new FileWriter(file, true)) {
                writer.write(stamp + " pid=" + android.os.Process.myPid()
                        + " " + message + "\n");
            }
        } catch (Exception ignored) {
        }
    }

    private static String tail(File file, int limit) {
        try {
            if (!file.exists()) return "";
            byte[] data = new byte[(int) Math.min(file.length(), limit)];
            try (FileInputStream in = new FileInputStream(file)) {
                in.skip(Math.max(0, file.length() - limit));
                int read = in.read(data);
                if (read <= 0) return "";
                return new String(data, 0, read, "UTF-8");
            }
        } catch (Exception e) {
            return "";
        }
    }

    public static String report(Context ctx) {
        StringBuilder out = new StringBuilder();
        out.append("Baccus 1.0\n");
        out.append("device=").append(Build.MANUFACTURER).append(' ')
                .append(Build.MODEL).append(" android=")
                .append(Build.VERSION.RELEASE).append(" sdk=")
                .append(Build.VERSION.SDK_INT).append('\n');
        SharedPreferences prefs =
                ctx.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        out.append("reason=").append(prefs.getString(KEY_REASON, ""))
                .append('\n');
        out.append("--- log ---\n");
        out.append(tail(logFile(ctx), 196608));
        String old = tail(new File(ctx.getFilesDir(), "baccus-log.txt.old"),
                65536);
        if (!old.isEmpty()) out.append("\n--- previous log ---\n").append(old);
        return out.toString();
    }

    public static void copy(Activity activity) {
        ClipboardManager clipboard = (ClipboardManager)
                activity.getSystemService(Context.CLIPBOARD_SERVICE);
        if (clipboard != null) {
            clipboard.setPrimaryClip(
                    ClipData.newPlainText("Baccus log", report(activity)));
        }
        log(activity, "log copied from crash screen");
    }

    public static boolean consumePending(Activity activity) {
        SharedPreferences prefs =
                activity.getSharedPreferences(PREFS, Context.MODE_PRIVATE);
        if (!prefs.getBoolean(KEY_PENDING, false)) return false;
        String reason = prefs.getString(KEY_REASON, "");
        prefs.edit().putBoolean(KEY_PENDING, false).apply();
        show(activity, "前回クラッシュしました", reason, null);
        return true;
    }

    public static void show(Activity activity, String title, String reason,
            Runnable retry) {
        log(activity, "crash screen shown title=" + title
                + " reason=" + reason);
        AlertDialog.Builder builder = new AlertDialog.Builder(activity);
        builder.setTitle(title);
        builder.setMessage(reason == null ? "" : reason);
        builder.setCancelable(false);
        builder.setPositiveButton("OK", (dialog, which) ->
                log(activity, "crash screen OK, proceed to UI"));
        builder.setNeutralButton("ログをコピー", (dialog, which) -> {
            copy(activity);
            show(activity, title, reason, retry);
        });
        if (retry != null) {
            builder.setNegativeButton("再試行",
                    (dialog, which) -> retry.run());
        }
        builder.show();
    }
}
