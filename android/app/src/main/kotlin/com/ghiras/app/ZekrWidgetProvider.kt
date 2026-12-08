package com.ghiras.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.util.Calendar

/**
 * ويدجت الشاشة الرئيسية لتذكير الذكر.
 *
 * الإعدادات بتيجي من Flutter عن طريق [MainActivity] وبتتخزن في
 * SharedPreferences، والويدجت بتحسب الذكر بتاع الساعة دي لوحدها عشان تتغيّر
 * حتى لو التطبيق مقفول.
 */
class ZekrWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            appWidgetManager.updateAppWidget(appWidgetId, buildViews(context))
        }
    }

    companion object {
        const val CHANNEL = "ghiras/zekr_widget"

        private const val PREFS = "zekr_widget"
        private const val KEY_ENABLED = "enabled"
        private const val KEY_ITEMS = "items"
        private const val KEY_START = "startMinutes"
        private const val KEY_END = "endMinutes"
        private const val KEY_TIMES = "times"

        private const val DEFAULT_START = 8 * 60
        private const val DEFAULT_END = 22 * 60
        private const val DEFAULT_COUNT = 3
        private const val MAX_COUNT = 20
        private const val LAST_MINUTE = 24 * 60 - 1
        private const val DEFAULT_TEXT = "اللهم صلِّ على محمد ﷺ"

        fun saveAndRefresh(
            context: Context,
            enabled: Boolean,
            items: List<String>,
            startMinutes: Int,
            endMinutes: Int,
            times: List<Int>,
        ) {
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
                .edit()
                .putBoolean(KEY_ENABLED, enabled)
                .putString(KEY_ITEMS, items.joinToString("\n"))
                .putInt(KEY_START, startMinutes)
                .putInt(KEY_END, endMinutes)
                .putString(KEY_TIMES, times.joinToString(","))
                .apply()
            refreshAll(context)
        }

        fun refreshAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(
                ComponentName(context, ZekrWidgetProvider::class.java)
            )
            for (id in ids) {
                manager.updateAppWidget(id, buildViews(context))
            }
        }

        fun buildViews(context: Context): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.zekr_widget)
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val items = (prefs.getString(KEY_ITEMS, "") ?: "")
                .split("\n")
                .filter { it.isNotBlank() }
            val enabled = prefs.getBoolean(KEY_ENABLED, false)

            val text = if (enabled && items.isNotEmpty()) {
                zekrForNow(
                    items = items,
                    startMinutes = prefs.getInt(KEY_START, DEFAULT_START),
                    endMinutes = prefs.getInt(KEY_END, DEFAULT_END),
                    times = (prefs.getString(KEY_TIMES, "") ?: "")
                        .split(",")
                        .mapNotNull { it.trim().toIntOrNull() },
                )
            } else {
                DEFAULT_TEXT
            }

            views.setTextViewText(R.id.zekr_text, text)
            views.setTextViewText(
                R.id.zekr_label,
                if (enabled) "ذكر اليوم" else "اضغط لتفعيل التذكير",
            )

            val intent = Intent(context, MainActivity::class.java)
            val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            views.setOnClickPendingIntent(
                R.id.zekr_root,
                PendingIntent.getActivity(context, 0, intent, flags),
            )
            return views
        }

        /**
         * نفس حساب Flutter في `zekr_schedule.dart`: المواعيد المحفوظة هي
         * الأصل (المستخدم بيظبط كل موعد لوحده)، والذكر الحالي هو آخر واحد فات.
         * لو مفيش مواعيد محفوظة بنوزّعها بالتساوي على الفترة.
         */
        fun zekrForNow(
            items: List<String>,
            startMinutes: Int,
            endMinutes: Int,
            times: List<Int>,
        ): String {
            if (items.isEmpty()) return DEFAULT_TEXT

            val start = startMinutes.coerceIn(0, LAST_MINUTE)
            val end = endMinutes.coerceIn(start, LAST_MINUTE)
            val span = end - start

            val minutes = if (times.isNotEmpty()) {
                times.map { it.coerceIn(0, LAST_MINUTE) }
                    .distinct()
                    .sorted()
                    .take(MAX_COUNT)
            } else {
                val count = DEFAULT_COUNT.coerceIn(1, MAX_COUNT)
                if (count == 1) {
                    listOf(start + span / 2)
                } else {
                    (0 until count).map { start + span * it / (count - 1) }
                }
            }
            if (minutes.isEmpty()) return DEFAULT_TEXT

            val calendar = Calendar.getInstance()
            val now = calendar.get(Calendar.HOUR_OF_DAY) * 60 +
                calendar.get(Calendar.MINUTE)

            var index = 0
            minutes.forEachIndexed { i, minute ->
                if (now >= minute) index = i
            }
            return items[index % items.size]
        }
    }
}
