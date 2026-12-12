package com.ghiras.app

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetPlugin

class AthkarWidgetProvider : AppWidgetProvider() {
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
        val views = RemoteViews(context.packageName, R.layout.athkar_widget)

        val thikrText = widgetData.getString("thikr_text", "سبحان الله وبحمده")
        val thikrCategory = widgetData.getString("thikr_category", "أذكار الصباح")

        views.setTextViewText(R.id.thikr_text, thikrText)
        views.setTextViewText(R.id.thikr_category, thikrCategory)

        appWidgetManager.updateAppWidget(appWidgetId, views)
    }
}
