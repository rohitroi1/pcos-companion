package com.pcoscompanion.pcos_companion

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

object WidgetPrefs {
    private const val PREFS_NAME = "pcos_home_widgets"

    fun save(context: Context, data: Map<String, Any?>) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE).edit()
        data["caloriesRemaining"]?.let { prefs.putString("caloriesRemaining", it.toString()) }
        data["caloriesSub"]?.let { prefs.putString("caloriesSub", it.toString()) }
        data["macrosSub"]?.let { prefs.putString("macrosSub", it.toString()) }
        data["stepsCount"]?.let { prefs.putString("stepsCount", it.toString()) }
        data["stepsGoal"]?.let { prefs.putString("stepsGoal", it.toString()) }
        data["cyclePhase"]?.let { prefs.putString("cyclePhase", it.toString()) }
        data["cycleNext"]?.let { prefs.putString("cycleNext", it.toString()) }
        data["workoutStreak"]?.let { prefs.putString("workoutStreak", it.toString()) }
        prefs.apply()
    }

    fun getString(context: Context, key: String, fallback: String): String {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        return prefs.getString(key, fallback) ?: fallback
    }

    fun launchPendingIntent(context: Context): PendingIntent {
        val intent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        return PendingIntent.getActivity(
            context,
            0,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
    }

    fun refreshAll(context: Context) {
        val mgr = AppWidgetManager.getInstance(context)
        val calorieIds = mgr.getAppWidgetIds(ComponentName(context, CalorieWidgetProvider::class.java))
        if (calorieIds.isNotEmpty()) CalorieWidgetProvider.updateWidgets(context, mgr, calorieIds)

        val stepsIds = mgr.getAppWidgetIds(ComponentName(context, StepsWidgetProvider::class.java))
        if (stepsIds.isNotEmpty()) StepsWidgetProvider.updateWidgets(context, mgr, stepsIds)

        val cycleIds = mgr.getAppWidgetIds(ComponentName(context, CycleWidgetProvider::class.java))
        if (cycleIds.isNotEmpty()) CycleWidgetProvider.updateWidgets(context, mgr, cycleIds)
    }
}

class CalorieWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        fun updateWidgets(context: Context, mgr: AppWidgetManager, ids: IntArray) {
            val remaining = WidgetPrefs.getString(context, "caloriesRemaining", "1,800 kcal")
            val sub = WidgetPrefs.getString(context, "caloriesSub", "0 / 1,800 kcal eaten")
            val macros = WidgetPrefs.getString(context, "macrosSub", "P: 0g · C: 0g · Fiber: 0g")
            val pi = WidgetPrefs.launchPendingIntent(context)
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_calories).apply {
                    setTextViewText(R.id.tv_calories_remaining, remaining)
                    setTextViewText(R.id.tv_calories_sub, sub)
                    setTextViewText(R.id.tv_macros_sub, macros)
                    setOnClickPendingIntent(R.id.widget_calories_root, pi)
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

class StepsWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        fun updateWidgets(context: Context, mgr: AppWidgetManager, ids: IntArray) {
            val count = WidgetPrefs.getString(context, "stepsCount", "0")
            val goal = WidgetPrefs.getString(context, "stepsGoal", "of 8,000 goal · 0 kcal")
            val pi = WidgetPrefs.launchPendingIntent(context)
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_steps).apply {
                    setTextViewText(R.id.tv_steps_count, count)
                    setTextViewText(R.id.tv_steps_goal, goal)
                    setOnClickPendingIntent(R.id.widget_steps_root, pi)
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}

class CycleWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        updateWidgets(context, appWidgetManager, appWidgetIds)
    }

    companion object {
        fun updateWidgets(context: Context, mgr: AppWidgetManager, ids: IntArray) {
            val phase = WidgetPrefs.getString(context, "cyclePhase", "Follicular Phase")
            val next = WidgetPrefs.getString(context, "cycleNext", "Next period: Log cycle")
            val streak = WidgetPrefs.getString(context, "workoutStreak", "🔥 0d workout streak")
            val pi = WidgetPrefs.launchPendingIntent(context)
            for (id in ids) {
                val views = RemoteViews(context.packageName, R.layout.widget_cycle).apply {
                    setTextViewText(R.id.tv_cycle_phase, phase)
                    setTextViewText(R.id.tv_cycle_next, next)
                    setTextViewText(R.id.tv_workout_streak, streak)
                    setOnClickPendingIntent(R.id.widget_cycle_root, pi)
                }
                mgr.updateAppWidget(id, views)
            }
        }
    }
}
