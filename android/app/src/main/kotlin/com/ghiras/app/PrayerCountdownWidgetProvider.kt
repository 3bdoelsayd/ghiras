package com.ghiras.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class PrayerCountdownWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateAppWidget(context, appWidgetManager, appWidgetId)
        }
    }

    private fun updateAppWidget(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int
    ) {
        val widgetData = HomeWidgetPlugin.getData(context)
        val views = RemoteViews(context.packageName, R.layout.prayer_countdown_widget)

        val nextPrayer = widgetData.getString("next_prayer", "الظهر")
        val countdown = widgetData.getString("countdown", "0:00")

        views.setTextViewText(R.id.prayer_name, nextPrayer)
        views.setTextViewText(R.id.countdown_timer, countdown)

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
