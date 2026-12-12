package com.ghiras.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class PrayerTimesWidgetProvider : AppWidgetProvider() {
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
        val views = RemoteViews(context.packageName, R.layout.prayer_times_widget)

        val nextPrayer = widgetData.getString("next_prayer", "الظهر")
        val nextPrayerTime = widgetData.getString("next_prayer_time", "12:00")

        val fajrTime = widgetData.getString("fajr_time", "05:00")
        val dhuhrTime = widgetData.getString("dhuhr_time", "12:00")
        val asrTime = widgetData.getString("asr_time", "15:30")
        val maghribTime = widgetData.getString("maghrib_time", "18:00")
        val ishaTime = widgetData.getString("isha_time", "19:30")

        views.setTextViewText(R.id.next_prayer_name, nextPrayer)
        views.setTextViewText(R.id.next_prayer_time, nextPrayerTime)
        views.setTextViewText(R.id.fajr_time, fajrTime)
        views.setTextViewText(R.id.dhuhr_time, dhuhrTime)
        views.setTextViewText(R.id.asr_time, asrTime)
        views.setTextViewText(R.id.maghrib_time, maghribTime)
        views.setTextViewText(R.id.isha_time, ishaTime)

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
