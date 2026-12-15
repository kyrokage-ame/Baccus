package app.kyrokageame.baccus;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.content.Intent;
import android.widget.RemoteViews;

public class BaccusWidgetProvider extends AppWidgetProvider {
    @Override
    public void onUpdate(Context context, AppWidgetManager manager,
                         int[] ids) {
        String kind = FeatureStore.strByKey(context, "wid01", "検索");
        for (int id : ids) {
            RemoteViews views = new RemoteViews(context.getPackageName(),
                    R.layout.baccus_widget);
            views.setTextViewText(R.id.widget_title, "Baccus");
            String sub = kind;
            if ("ブックマーク".equals(kind)) {
                java.util.List<BrowserStore.Entry> list =
                        BrowserStore.list(context, "bookmarks");
                sub = list.isEmpty() ? "ブックマークなし" : list.get(0).title;
            } else if ("履歴".equals(kind)) {
                java.util.List<BrowserStore.Entry> list =
                        BrowserStore.list(context, "history");
                sub = list.isEmpty() ? "履歴なし" : list.get(0).title;
            } else if ("時計".equals(kind)) {
                sub = new java.text.SimpleDateFormat("HH:mm",
                        java.util.Locale.JAPAN)
                        .format(new java.util.Date());
            } else if ("Tor状態".equals(kind)) {
                sub = MainActivity.torShortStatus(context);
            } else if ("テーマ".equals(kind)) {
                sub = Ui.themeName(context);
            }
            views.setTextViewText(R.id.widget_sub, sub);
            Intent intent = new Intent(context, MainActivity.class);
            if ("検索".equals(kind)) intent.putExtra("action", "focusAddress");
            intent.addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP
                    | Intent.FLAG_ACTIVITY_SINGLE_TOP);
            PendingIntent pending = PendingIntent.getActivity(context, id,
                    intent, PendingIntent.FLAG_UPDATE_CURRENT
                            | PendingIntent.FLAG_IMMUTABLE);
            views.setOnClickPendingIntent(R.id.widget_root, pending);
            manager.updateAppWidget(id, views);
        }
    }
}
