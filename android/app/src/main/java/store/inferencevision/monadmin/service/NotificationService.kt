package store.inferencevision.monadmin.service

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import store.inferencevision.monadmin.R
import store.inferencevision.monadmin.model.AdminDocument
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * Local deadline reminders. Port of iOS `NotificationService`. Parses the
 * document's `dateLimite`, schedules an alarm at 09:00 N days before, and posts
 * a notification. No-op if the deadline can't be parsed or is in the past.
 */
object NotificationService {
    const val CHANNEL_ID = "l99.reminders"
    private const val EXTRA_TITLE = "title"
    private const val EXTRA_BODY = "body"

    private val parsers = listOf(
        SimpleDateFormat("d MMMM yyyy", Locale.FRANCE),
        SimpleDateFormat("dd/MM/yyyy", Locale.FRANCE),
        SimpleDateFormat("yyyy-MM-dd", Locale.US),
    )

    fun ensureChannel(context: Context) {
        val mgr = context.getSystemService(NotificationManager::class.java)
        if (mgr.getNotificationChannel(CHANNEL_ID) == null) {
            mgr.createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Rappels", NotificationManager.IMPORTANCE_HIGH),
            )
        }
    }

    /** Returns true if a reminder was actually scheduled. */
    fun scheduleReminder(context: Context, document: AdminDocument, daysBeforeDeadline: Int): Boolean {
        val deadline = document.dateLimite?.let { parse(it) } ?: return false
        val fireAt = Calendar.getInstance().apply {
            time = deadline
            add(Calendar.DAY_OF_YEAR, -daysBeforeDeadline)
            set(Calendar.HOUR_OF_DAY, 9)
            set(Calendar.MINUTE, 0)
            set(Calendar.SECOND, 0)
        }
        if (fireAt.timeInMillis <= System.currentTimeMillis()) return false

        val body = if (daysBeforeDeadline == 0) "⚠️ Échéance aujourd'hui : ${document.titre}"
        else "⏰ Dans $daysBeforeDeadline jour(s) : ${document.titre}"

        ensureChannel(context)
        val intent = Intent(context, ReminderReceiver::class.java).apply {
            putExtra(EXTRA_TITLE, document.organisme)
            putExtra(EXTRA_BODY, body)
        }
        val requestCode = "l99.reminder.${document.id}.j$daysBeforeDeadline".hashCode()
        val pending = PendingIntent.getBroadcast(
            context, requestCode, intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        val alarm = context.getSystemService(AlarmManager::class.java)
        runCatching {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S && !alarm.canScheduleExactAlarms()) {
                alarm.set(AlarmManager.RTC_WAKEUP, fireAt.timeInMillis, pending)
            } else {
                alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, fireAt.timeInMillis, pending)
            }
        }
        return true
    }

    private fun parse(value: String): java.util.Date? {
        for (p in parsers) runCatching { return p.parse(value) }
        return null
    }

    class ReminderReceiver : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            ensureChannel(context)
            val notif = NotificationCompat.Builder(context, CHANNEL_ID)
                .setSmallIcon(R.drawable.ic_launcher_foreground)
                .setContentTitle(intent.getStringExtra(EXTRA_TITLE) ?: "Rappel")
                .setContentText(intent.getStringExtra(EXTRA_BODY) ?: "")
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setAutoCancel(true)
                .build()
            val mgr = context.getSystemService(NotificationManager::class.java)
            runCatching { mgr.notify(intent.getStringExtra(EXTRA_BODY).hashCode(), notif) }
        }
    }
}
