package com.monova.monova_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews

/**
 * Home-screen widget with one tap to record spending.
 * Tapping it opens the app at monova://app/quick-add, which the Dart router shows as the add-entry sheet.
 */
class QuickAddWidget : AppWidgetProvider() {

    override fun onUpdate(context: Context, manager: AppWidgetManager, appWidgetIds: IntArray) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_quick_add)

            val open = Intent(Intent.ACTION_VIEW, Uri.parse("monova://app/quick-add"))
            open.setClass(context, MainActivity::class.java)
            open.addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)

            val pending = PendingIntent.getActivity(
                context,
                id,
                open,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pending)
            manager.updateAppWidget(id, views)
        }
    }
}
