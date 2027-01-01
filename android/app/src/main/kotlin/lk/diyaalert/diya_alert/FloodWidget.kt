package lk.diyaalert.diya_alert

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.content.res.Configuration
import android.graphics.Color
import android.os.Build
import android.util.TypedValue
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * The home screen widget: a picture of a house by the river, and whether the chosen rivers are safe.
 * The words come ready to show from lib/services/home_widget.dart.
 *
 * Android also redraws it every 30 minutes by itself (flood_widget_info.xml), without the app. That is
 * what stops an old "safe" looking current if the phone has stopped the app's background check.
 */
class FloodWidget : HomeWidgetProvider() {
    /** Card, text and border colours. Same as FloodStatus in lib/models/station.dart. */
    private class Look(
        val picture: Int, val badge: Int,
        val card: Int, val ink: Int, val border: Int,
        val cardDark: Int, val inkDark: Int, val borderDark: Int,
    )

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val views = draw(context, widgetData, System.currentTimeMillis())
        appWidgetIds.forEach { appWidgetManager.updateAppWidget(it, views) }
    }

    fun draw(context: Context, data: SharedPreferences, now: Long): RemoteViews {
        var state = data.getString("state", null) ?: "setup"
        var title = data.getString("title", null) ?: context.getString(R.string.widget_label)
        var sub = data.getString("sub", null) ?: ""
        val readAt = data.getString("read_at", null)?.toLongOrNull()
        // An old "safe" can be wrong, so it loses its green and check mark and is shown as the last
        // reading, with its time. An old flood warning stays, with its time.
        if (state == "normal" && readAt != null && now - readAt >= OLD_AFTER_MS) {
            state = "nodata"
            title = data.getString("old_title", null) ?: title
            sub = data.getString("old_sub", null) ?: sub
        }
        val look = LOOKS[state] ?: LOOKS.getValue("nodata")
        val theme = data.getString("theme", null) ?: "system"

        return RemoteViews(context.packageName, R.layout.flood_widget).apply {
            setImageViewResource(R.id.widget_picture, look.picture)
            setImageViewResource(R.id.widget_badge, look.badge)
            setViewVisibility(R.id.widget_badge, if (look.badge == 0) View.GONE else View.VISIBLE)
            setTextViewText(R.id.widget_title, title)
            // Long titles (Tamil above all) are a little smaller, so they fit a small widget in full.
            setTextViewTextSize(R.id.widget_title, TypedValue.COMPLEX_UNIT_SP, if (title.length > 20) 13f else 16f)
            setTextViewText(R.id.widget_sub, sub)
            setViewVisibility(R.id.widget_sub, if (sub.isEmpty()) View.GONE else View.VISIBLE)
            colour(context, theme, R.id.widget_card, "setColorFilter", look.card, look.cardDark)
            colour(context, theme, R.id.widget_border, "setColorFilter", look.border, look.borderDark)
            colour(context, theme, R.id.widget_badge, "setColorFilter", look.ink, look.inkDark)
            colour(context, theme, R.id.widget_title, "setTextColor", look.ink, look.inkDark)
            colour(context, theme, R.id.widget_sub, "setTextColor", look.ink, look.inkDark)
            setContentDescription(R.id.widget_root, if (sub.isEmpty()) title else "$title. $sub")
            context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
                setOnClickPendingIntent(
                    R.id.widget_root,
                    PendingIntent.getActivity(
                        context, 0, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE),
                )
            }
        }
    }

    /** Uses the appearance chosen in the app; "system" follows the phone. */
    private fun RemoteViews.colour(c: Context, theme: String, id: Int, method: String, light: Int, dark: Int) {
        when {
            theme == "light" -> setInt(id, method, light)
            theme == "dark" -> setInt(id, method, dark)
            // Android 12 and newer switch by themselves when the phone turns dark; older ones at the next redraw.
            Build.VERSION.SDK_INT >= Build.VERSION_CODES.S -> setColorInt(id, method, light, dark)
            else -> {
                val night = c.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK
                setInt(id, method, if (night == Configuration.UI_MODE_NIGHT_YES) dark else light)
            }
        }
    }

    companion object {
        /** Home shows its "last update" note after the same 6 hours. */
        const val OLD_AFTER_MS = 6 * 60 * 60 * 1000L

        private fun hex(s: String) = Color.parseColor(s)

        private val LOOKS: Map<String, Look> by lazy {
            val major = Look(
                R.drawable.widget_river_major, R.drawable.widget_badge_warning,
                hex("#FDE2E2"), hex("#A31818"), hex("#C21F1F"), hex("#C62828"), Color.WHITE, hex("#F2555A"))
            val plain = { picture: Int ->
                Look(picture, 0, Color.WHITE, hex("#0F1B2D"), hex("#E1E7EF"), hex("#162234"), hex("#E8EEF6"), hex("#2A3A52"))
            }
            mapOf(
                "normal" to Look(
                    R.drawable.widget_river_normal, R.drawable.widget_badge_check,
                    hex("#DDF3E6"), hex("#1E6B45"), hex("#DDF3E6"), hex("#0F3B2C"), hex("#7BE0AE"), hex("#0F3B2C")),
                "alert" to Look(
                    R.drawable.widget_river_alert, R.drawable.widget_badge_warning,
                    hex("#FFF1C7"), hex("#6B4A00"), hex("#D9A400"), hex("#43320C"), hex("#FFD773"), hex("#F5BC2F")),
                "minor" to Look(
                    R.drawable.widget_river_minor, R.drawable.widget_badge_warning,
                    hex("#FFE3CF"), hex("#8A3A00"), hex("#E06A10"), hex("#4A2812"), hex("#FFB68A"), hex("#FF8A3D")),
                "major" to major,
                "critical" to major,
                "nodata" to plain(R.drawable.widget_river_unknown),
                "setup" to plain(R.drawable.widget_river_normal),
            )
        }
    }
}
