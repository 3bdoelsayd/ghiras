package com.ghiras.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class VerseOfDayWidgetProvider : AppWidgetProvider() {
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
        val views = RemoteViews(context.packageName, R.layout.verse_of_day_widget)

        val verseText = widgetData.getString("verse_of_day", "بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ")
        val surahName = widgetData.getString("surah_name", "سورة الفاتحة")
        val ayahNumber = widgetData.getInt("ayah_number", 1)

        views.setTextViewText(R.id.verse_text, verseText)
        views.setTextViewText(R.id.surah_info, "$surahName - آية $ayahNumber")

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
