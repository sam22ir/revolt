package com.revolt.game.notices

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import org.json.JSONArray

/**
 * Godot singleton "RevoltNotices": notifications the phone shows by itself at a set time (a building is finished, a column is home), without a
 * server or Firebase. The game hands over the whole list when it goes to the background and takes it back when it returns, so nothing is ever
 * shown over the game. What to say and when is decided in GDScript (scripts/platform/notices.gd, scripts/platform/notice_model.gd).
 */
class RevoltNotices(godot: Godot) : GodotPlugin(godot) {
    override fun getPluginName() = "RevoltNotices"

    private fun context(): Context? = activity?.applicationContext

    private fun allowed(c: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 && c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        return (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).areNotificationsEnabled()
    }

    /** Whether the phone lets the game show notifications now. */
    @UsedByGodot
    fun isAllowed(): Boolean = context()?.let { allowed(it) } ?: false

    /** Shows Android's own question (Android 13 and up; older ones allow it from the start). Android shows it at most twice, then never again. */
    @UsedByGodot
    fun askPermission() {
        if (Build.VERSION.SDK_INT >= 33) activity?.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST)
    }

    /**
     * Replaces everything planned with `list`, a JSON array of {inMs, title, body}. Times are "from now", so a phone whose clock is wrong is
     * still told at the right moment. Inexact on purpose: the phone may hold one back a few minutes to save its battery.
     */
    @UsedByGodot
    fun plan(channel: String, list: String) {
        val c = context() ?: return
        cancelAll()
        if (!allowed(c)) return
        val items = try { JSONArray(list) } catch (e: org.json.JSONException) { return }
        val alarms = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        for (i in 0 until minOf(items.length(), MOST)) {
            val item = items.optJSONObject(i) ?: continue
            val intent = Intent(c, NoticeReceiver::class.java)
                .putExtra("id", i).putExtra("channel", channel).putExtra("title", item.optString("title")).putExtra("body", item.optString("body"))
            val pending = PendingIntent.getBroadcast(c, FIRST + i, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, System.currentTimeMillis() + item.optLong("inMs"), pending)
        }
    }

    /** Nothing planned any more, and what was already shown is taken down: the player is here. */
    @UsedByGodot
    fun cancelAll() {
        val c = context() ?: return
        val alarms = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val shown = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        for (i in 0 until MOST) {
            val old = PendingIntent.getBroadcast(c, FIRST + i, Intent(c, NoticeReceiver::class.java), PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE)
            if (old != null) {
                alarms.cancel(old)
                old.cancel()
            }
            shown.cancel(FIRST + i)
        }
    }

    companion object {
        const val MOST = 8
        const val FIRST = 7100
        const val REQUEST = 7101
        const val CHANNEL = "camp"
    }
}
