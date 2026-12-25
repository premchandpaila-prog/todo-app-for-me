package com.vesper.vesper_todo

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

object NotificationScheduler {
    private const val PREFS_NAME = "vesper_native_notifications"
    private const val KEY_SCHEDULED_ITEMS = "scheduled_items"
    private const val KEY_DELIVERED_OVERDUE = "delivered_overdue_keys"

    private const val CHANNEL_TIMELINE = "vesper_timeline"
    private const val CHANNEL_OVERDUE = "vesper_overdue"

    const val EXTRA_NOTIF_ID = "vesper_notif_id"
    const val EXTRA_NOTIF_TYPE = "vesper_notif_type"
    const val EXTRA_ITEM_ID = "vesper_notif_item_id"
    const val EXTRA_TITLE = "vesper_notif_title"
    const val EXTRA_BODY = "vesper_notif_body"
    const val EXTRA_OVERDUE_KEY = "vesper_notif_overdue_key"

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        val timelineChannel = NotificationChannel(
            CHANNEL_TIMELINE,
            "Upcoming Timeline Events",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Reminders before your scheduled timeline blocks begin."
            enableVibration(true)
        }

        val overdueChannel = NotificationChannel(
            CHANNEL_OVERDUE,
            "Overdue Tasks",
            NotificationManager.IMPORTANCE_HIGH
        ).apply {
            description = "Alerts when an incomplete task passes its scheduled deadline."
            enableVibration(true)
        }

        manager.createNotificationChannel(timelineChannel)
        manager.createNotificationChannel(overdueChannel)
    }

    fun syncNotifications(
        context: Context,
        items: List<Map<String, Any?>>,
        validOverdueKeys: List<String>
    ) {
        ensureChannels(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        // Cancel all previously scheduled alarms and remove stale tray notifications
        val oldJson = prefs.getString(KEY_SCHEDULED_ITEMS, "[]") ?: "[]"
        val oldArray = JSONArray(oldJson)
        val newIds = items.mapNotNull { (it["id"] as? Number)?.toInt() }.toSet()

        for (i in 0 until oldArray.length()) {
            val obj = oldArray.optJSONObject(i) ?: continue
            val oldId = obj.optInt("id", -1)
            if (oldId != -1) {
                cancelAlarm(context, alarmManager, oldId)
                if (!newIds.contains(oldId)) {
                    notificationManager.cancel(oldId)
                }
            }
        }

        // Prune delivered overdue keys so completed, deleted, or rescheduled deadlines
        // do not retain stale locks.
        val validSet = validOverdueKeys.toSet()
        val prevDelivered =
            prefs.getStringSet(KEY_DELIVERED_OVERDUE, emptySet()) ?: emptySet()
        val prunedDelivered = prevDelivered.filter { validSet.contains(it) }.toSet()

        val now = System.currentTimeMillis()
        val toPersist = JSONArray()

        for (raw in items) {
            val id = (raw["id"] as? Number)?.toInt() ?: continue
            val type = raw["type"] as? String ?: continue
            val itemId = raw["itemId"] as? String ?: continue
            val title = raw["title"] as? String ?: continue
            val body = raw["body"] as? String ?: ""
            val triggerAtMillis = (raw["triggerAtMillis"] as? Number)?.toLong() ?: continue
            val overdueKey = raw["overdueKey"] as? String ?: ""

            if (type == "overdue" && overdueKey.isNotEmpty() && prunedDelivered.contains(overdueKey)) {
                continue
            }
            if (type == "timeline" && triggerAtMillis <= now - 60_000L) {
                continue
            }

            val obj = JSONObject().apply {
                put("id", id)
                put("type", type)
                put("itemId", itemId)
                put("title", title)
                put("body", body)
                put("triggerAtMillis", triggerAtMillis)
                put("overdueKey", overdueKey)
            }
            toPersist.put(obj)

            val effectiveTrigger = if (triggerAtMillis <= now) now + 750L else triggerAtMillis
            scheduleAlarm(
                context = context,
                alarmManager = alarmManager,
                id = id,
                type = type,
                itemId = itemId,
                title = title,
                body = body,
                triggerAtMillis = effectiveTrigger,
                overdueKey = overdueKey
            )
        }

        prefs.edit()
            .putString(KEY_SCHEDULED_ITEMS, toPersist.toString())
            .putStringSet(KEY_DELIVERED_OVERDUE, prunedDelivered)
            .apply()
    }

    fun restoreFromPrefs(context: Context) {
        ensureChannels(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val delivered =
            prefs.getStringSet(KEY_DELIVERED_OVERDUE, emptySet()) ?: emptySet()
        val array = JSONArray(prefs.getString(KEY_SCHEDULED_ITEMS, "[]") ?: "[]")
        val now = System.currentTimeMillis()
        val kept = JSONArray()

        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            val id = obj.optInt("id", -1)
            val type = obj.optString("type", "")
            val itemId = obj.optString("itemId", "")
            val title = obj.optString("title", "")
            val body = obj.optString("body", "")
            val triggerAtMillis = obj.optLong("triggerAtMillis", 0L)
            val overdueKey = obj.optString("overdueKey", "")

            if (id == -1 || type.isEmpty() || itemId.isEmpty()) continue
            if (type == "overdue" && overdueKey.isNotEmpty() && delivered.contains(overdueKey)) {
                continue
            }
            if (type == "timeline" && triggerAtMillis <= now - 60_000L) {
                continue
            }

            kept.put(obj)
            val effectiveTrigger = if (triggerAtMillis <= now) now + 1500L else triggerAtMillis
            scheduleAlarm(
                context = context,
                alarmManager = alarmManager,
                id = id,
                type = type,
                itemId = itemId,
                title = title,
                body = body,
                triggerAtMillis = effectiveTrigger,
                overdueKey = overdueKey
            )
        }

        prefs.edit().putString(KEY_SCHEDULED_ITEMS, kept.toString()).apply()
    }

    fun handleAlarm(context: Context, intent: Intent) {
        ensureChannels(context)
        val id = intent.getIntExtra(EXTRA_NOTIF_ID, -1)
        val type = intent.getStringExtra(EXTRA_NOTIF_TYPE) ?: return
        val itemId = intent.getStringExtra(EXTRA_ITEM_ID) ?: return
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "Vesper"
        val body = intent.getStringExtra(EXTRA_BODY) ?: ""
        val overdueKey = intent.getStringExtra(EXTRA_OVERDUE_KEY) ?: ""
        if (id == -1) return

        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        if (type == "overdue" && overdueKey.isNotEmpty()) {
            val delivered =
                (prefs.getStringSet(KEY_DELIVERED_OVERDUE, emptySet()) ?: emptySet()).toMutableSet()
            if (delivered.contains(overdueKey)) {
                return
            }
            delivered.add(overdueKey)
            prefs.edit().putStringSet(KEY_DELIVERED_OVERDUE, delivered).apply()
        }

        // Remove fired item from persisted scheduled queue
        val array = JSONArray(prefs.getString(KEY_SCHEDULED_ITEMS, "[]") ?: "[]")
        val remaining = JSONArray()
        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            if (obj.optInt("id", -1) != id) {
                remaining.put(obj)
            }
        }
        prefs.edit().putString(KEY_SCHEDULED_ITEMS, remaining.toString()).apply()

        val tapIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_NOTIF_TYPE, type)
            putExtra(EXTRA_ITEM_ID, itemId)
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            id,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val channelId = if (type == "overdue") CHANNEL_OVERDUE else CHANNEL_TIMELINE
        val notification = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setColor(0xFFD5FA65.toInt())
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .build()

        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(id, notification)
    }

    private fun scheduleAlarm(
        context: Context,
        alarmManager: AlarmManager,
        id: Int,
        type: String,
        itemId: String,
        title: String,
        body: String,
        triggerAtMillis: Long,
        overdueKey: String
    ) {
        val intent = Intent(context, NotificationAlarmReceiver::class.java).apply {
            putExtra(EXTRA_NOTIF_ID, id)
            putExtra(EXTRA_NOTIF_TYPE, type)
            putExtra(EXTRA_ITEM_ID, itemId)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_OVERDUE_KEY, overdueKey)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }
            if (canExact) {
                alarmManager.setExactAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
            } else {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMillis,
                    pendingIntent
                )
            }
        } catch (_: SecurityException) {
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMillis,
                pendingIntent
            )
        }
    }

    private fun cancelAlarm(context: Context, alarmManager: AlarmManager, id: Int) {
        val intent = Intent(context, NotificationAlarmReceiver::class.java)
        val pending = PendingIntent.getBroadcast(
            context,
            id,
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pending != null) {
            alarmManager.cancel(pending)
            pending.cancel()
        }
    }
}

class NotificationAlarmReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        NotificationScheduler.handleAlarm(context, intent)
    }
}

class NotificationBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == "android.intent.action.QUICKBOOT_POWERON"
        ) {
            NotificationScheduler.restoreFromPrefs(context)
        }
    }
}
