package com.revolt.game.notices

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import com.revolt.game.google.R

/** Shows one planned notice when its time has come; a tap opens the game. */
class NoticeReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            // Made again each time: that only brings its name up to date with the player's language.
            manager.createNotificationChannel(NotificationChannel(RevoltNotices.CHANNEL, intent.getStringExtra("channel") ?: "", NotificationManager.IMPORTANCE_DEFAULT))
            Notification.Builder(context, RevoltNotices.CHANNEL)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        val body = intent.getStringExtra("body") ?: ""
        builder.setSmallIcon(R.drawable.ic_notice)
            .setColor(0xFF8A3426.toInt())
            .setContentTitle(intent.getStringExtra("title") ?: "")
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
        context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
            builder.setContentIntent(PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
        }
        try {
            manager.notify(RevoltNotices.FIRST + intent.getIntExtra("id", 0), builder.build())
        } catch (e: SecurityException) {
            // The player took the permission back since it was planned: nothing to show.
        }
    }
}
