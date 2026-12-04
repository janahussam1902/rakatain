package com.rakatain.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import org.json.JSONObject

/**
 * Home screen widget: the next prayer and the verse of the day. The app writes
 * the coming prayer times ahead, so the widget picks the next one on its own
 * between app launches.
 */
class PrayerWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { manager.updateAppWidget(it, render(context)) }
    }

    companion object {
        private const val PREFS = "rakatain_widget"
        private const val KEY = "data"

        fun save(context: Context, data: String) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, data).apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, PrayerWidgetProvider::class.java))
            ids.forEach { manager.updateAppWidget(it, render(context)) }
        }

        private fun render(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.prayer_widget)
            val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)
            if (raw != null) {
                runCatching {
                    val json = JSONObject(raw)
                    val now = System.currentTimeMillis()
                    val prayers = json.getJSONArray("prayers")
                    for (i in 0 until prayers.length()) {
                        val p = prayers.getJSONObject(i)
                        if (p.getLong("at") > now) {
                            views.setTextViewText(R.id.widget_prayer, p.getString("name"))
                            views.setTextViewText(R.id.widget_time, p.getString("time"))
                            break
                        }
                    }
                    views.setTextViewText(R.id.widget_label, json.optString("label"))
                    views.setTextViewText(R.id.widget_verse, json.optString("verse"))
                    views.setTextViewText(R.id.widget_ref, json.optString("ref"))
                }
            }
            val open = Intent(context, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            val pending = PendingIntent.getActivity(
                context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            return views
        }
    }
}
