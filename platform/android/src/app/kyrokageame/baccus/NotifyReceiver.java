package app.kyrokageame.baccus;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.app.PendingIntent;
import android.content.BroadcastReceiver;
import android.content.Context;
import android.content.Intent;
import android.os.Build;

public class NotifyReceiver extends BroadcastReceiver {
    public static void show(Context ctx, String title, String message,
                            String url) {
        NotificationManager manager = (NotificationManager)
                ctx.getSystemService(Context.NOTIFICATION_SERVICE);
        if (manager == null) return;
        String channel = "baccus";
        if (Build.VERSION.SDK_INT >= 26) {
            NotificationChannel item = new NotificationChannel(channel,
                    "Baccus", NotificationManager.IMPORTANCE_DEFAULT);
            String mode = FeatureStore.strByKey(ctx, "notify08", "オフ");
            if (mode.contains("バイブ") || "両方".equals(mode)) {
                item.enableVibration(true);
            }
            if ("オフ".equals(mode) || "バイブレーション".equals(mode)) {
                item.setSound(null, null);
            }
            if (FeatureStore.boolByKey(ctx, "notx06", false)) {
                item.setImportance(NotificationManager.IMPORTANCE_LOW);
            }
            manager.createNotificationChannel(item);
        }
        Intent intent = new Intent(ctx, MainActivity.class);
        if (url != null && !url.isEmpty()) intent.putExtra("url", url);
        intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP
                | Intent.FLAG_ACTIVITY_SINGLE_TOP);
        PendingIntent pending = PendingIntent.getActivity(ctx,
                (title + message).hashCode(), intent,
                PendingIntent.FLAG_UPDATE_CURRENT
                        | PendingIntent.FLAG_IMMUTABLE);
        Notification.Builder builder = Build.VERSION.SDK_INT >= 26
                ? new Notification.Builder(ctx, channel)
                : new Notification.Builder(ctx);
        int icon = ctx.getResources().getIdentifier("ic_launcher_white",
                "mipmap", ctx.getPackageName());
        builder.setSmallIcon(icon == 0 ? android.R.drawable.ic_dialog_info
                        : icon)
                .setContentTitle(title)
                .setContentText(message)
                .setStyle(new Notification.BigTextStyle()
                        .bigText(message))
                .setContentIntent(pending)
                .setAutoCancel(true);
        String style = FeatureStore.strByKey(ctx, "notify18", "バナー");
        if ("なし".equals(style)) return;
        if ("アラート".equals(style)) {
            builder.setCategory(Notification.CATEGORY_ALARM);
        }
        String lock = FeatureStore.strByKey(ctx, "notify19", "オフ");
        builder.setVisibility(lock.contains("ロック")
                || "両方".equals(lock)
                ? Notification.VISIBILITY_PUBLIC
                : Notification.VISIBILITY_PRIVATE);
        if (FeatureStore.boolByKey(ctx, "notx13", false)) {
            builder.setGroup("baccus");
        }
        int id = (int) (System.currentTimeMillis() % 100000);
        manager.notify(id, builder.build());
        double seconds = FeatureStore.numByKey(ctx, "notify10", 5);
        if (seconds > 0) {
            new android.os.Handler(android.os.Looper.getMainLooper())
                    .postDelayed(() -> manager.cancel(id),
                            (long) (seconds * 1000));
        }
        FeatureActions.recordNotification(ctx, title, message, url);
    }

    @Override
    public void onReceive(Context context, Intent intent) {
        String title = intent.getStringExtra("title");
        String message = intent.getStringExtra("message");
        String url = intent.getStringExtra("url");
        show(context, title == null ? "Baccus" : title,
                message == null ? "" : message, url);
    }
}
