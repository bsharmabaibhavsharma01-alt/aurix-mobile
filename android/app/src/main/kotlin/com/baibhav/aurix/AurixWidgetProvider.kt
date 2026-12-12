package com.baibhav.aurix

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/**
 * Home-screen widget (V2): shows the summary AURIX last saved (today's
 * plan, phone calendar, habits left). Tapping it opens AURIX.
 * The app writes "widget.title" and "widget.lines" through
 * shared_preferences, which keeps them in FlutterSharedPreferences.
 */
class AurixWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { draw(context, manager, it) }
    }

    companion object {
        private const val PREFS = "FlutterSharedPreferences"

        fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, AurixWidgetProvider::class.java))
            ids.forEach { draw(context, manager, it) }
        }

        private fun draw(context: Context, manager: AppWidgetManager, id: Int) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val title = prefs.getString("flutter.widget.title", null) ?: "Today"
            val lines = prefs.getString("flutter.widget.lines", null)
                ?: "Open AURIX to see your day."
            val views = RemoteViews(context.packageName, R.layout.aurix_widget)
            views.setTextViewText(R.id.widget_title, title)
            views.setTextViewText(R.id.widget_lines, lines)
            val open = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            views.setOnClickPendingIntent(
                R.id.widget_root,
                PendingIntent.getActivity(
                    context, 0, open,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                )
            )
            manager.updateAppWidget(id, views)
        }
    }
}
