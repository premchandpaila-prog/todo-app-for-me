package com.vesper.vesper_todo

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.provider.Settings
import androidx.core.app.NotificationCompat
import org.json.JSONArray
import org.json.JSONObject

object NotificationScheduler {
    private const val PREFS_NAME = "vesper_native_notifications"
    private const val KEY_SCHEDULED_ITEMS = "scheduled_items"
    private const val KEY_DELIVERED_OVERDUE = "delivered_overdue_keys"
    private const val KEY_PENDING_ACTIONS = "pending_actions"
    private const val KEY_SOUND_ENABLED = "sound_enabled"
    private const val KEY_VIBRATION_ENABLED = "vibration_enabled"
    private const val KEY_SNOOZE_MINUTES = "snooze_minutes"
    private const val KEY_SOUND_TYPE = "sound_type"
    private const val KEY_LAST_EXACT_ALLOWED = "last_exact_allowed"

    // Versioned v3 channel IDs per sound tone so Android 8+ plays the EXACT selected tone
    // and never gets stuck on a previously cached silent or wrong-tone channel.
    private const val CHANNEL_FOCUS_LIVE = "vesper_focus_live_v3"
    private val CHANNEL_TYPES = listOf("timeline", "task", "overdue", "habit", "focus_alert")
    private val SOUND_TONES = listOf("default", "alarm", "ringtone", "silent")

    private val OBSOLETE_CHANNELS = listOf(
        "vesper_timeline", "vesper_overdue", "vesper_tasks", "vesper_habits",
        "vesper_focus_live", "vesper_focus_alert",
        "vesper_timeline_v2", "vesper_timeline_silent_v2",
        "vesper_overdue_v2", "vesper_overdue_silent_v2",
        "vesper_tasks_v2", "vesper_tasks_silent_v2",
        "vesper_habits_v2", "vesper_habits_silent_v2",
        "vesper_focus_live_v2",
        "vesper_focus_alert_v2", "vesper_focus_alert_silent_v2"
    )

    const val FOCUS_NOTIF_ID = 900001
    const val FOCUS_ALERT_ID = 900002
    const val TEST_NOTIF_ID = 900003
    const val TEST_ONE_MIN_NOTIF_ID = 900004
    const val FOCUS_ALARM_ID = 900005

    const val EXTRA_NOTIF_ID = "vesper_notif_id"
    const val EXTRA_NOTIF_TYPE = "vesper_notif_type"
    const val EXTRA_ITEM_ID = "vesper_notif_item_id"
    const val EXTRA_TITLE = "vesper_notif_title"
    const val EXTRA_BODY = "vesper_notif_body"
    const val EXTRA_OVERDUE_KEY = "vesper_notif_overdue_key"
    const val EXTRA_ACTION = "vesper_notif_action"

    const val ACTION_MARK_DONE = "mark_done"
    const val ACTION_SNOOZE = "snooze"
    const val ACTION_START_FOCUS = "start_focus"
    const val ACTION_FOCUS_PAUSE = "focus_pause"
    const val ACTION_FOCUS_RESUME = "focus_resume"
    const val ACTION_FOCUS_END = "focus_end"

    var actionCallback: ((Map<String, String>) -> Unit)? = null

    private fun resolveSoundUri(soundType: String): Uri? {
        val fallback = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
            ?: Settings.System.DEFAULT_NOTIFICATION_URI
        return when (soundType) {
            "alarm" -> RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM) ?: fallback
            "ringtone" -> RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE) ?: fallback
            "silent" -> null
            else -> fallback
        }
    }

    private fun channelDisplayName(type: String): String = when (type) {
        "overdue" -> "Overdue Tasks"
        "task" -> "Task Reminders"
        "habit" -> "Habit Reminders"
        "focus_alert" -> "Focus Alerts"
        else -> "Timeline Events"
    }

    private fun toneDisplayName(tone: String): String = when (tone) {
        "alarm" -> "Alarm"
        "ringtone" -> "Ringtone"
        "silent" -> "Silent"
        else -> "Default"
    }

    private fun resolveChannelId(type: String, soundEnabled: Boolean, soundType: String = "default"): String {
        val normalizedType = if (CHANNEL_TYPES.contains(type)) type else "timeline"
        val effectiveTone = if (!soundEnabled || soundType == "silent") {
            "silent"
        } else if (SOUND_TONES.contains(soundType)) {
            soundType
        } else {
            "default"
        }
        return "vesper_${normalizedType}_${effectiveTone}_v3"
    }

    fun previewSound(context: Context, soundType: String) {
        val uri = resolveSoundUri(soundType) ?: return
        try {
            val ringtone = RingtoneManager.getRingtone(context, uri)
            ringtone?.play()
        } catch (_: Exception) {}
    }

    fun shareText(context: Context, text: String, subject: String?): Boolean {
        return try {
            val sendIntent = Intent(Intent.ACTION_SEND).apply {
                type = "text/plain"
                putExtra(Intent.EXTRA_TEXT, text)
                if (!subject.isNullOrBlank()) {
                    putExtra(Intent.EXTRA_SUBJECT, subject)
                }
            }
            val chooser = Intent.createChooser(sendIntent, subject ?: "Share checklist").apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(chooser)
            true
        } catch (_: Exception) {
            false
        }
    }

    fun ensureChannels(context: Context) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

        // Clean up obsolete v1/v2 channels so stale silent channels never interfere
        OBSOLETE_CHANNELS.forEach { oldId ->
            try {
                manager.deleteNotificationChannel(oldId)
            } catch (_: Exception) {}
        }

        for (type in CHANNEL_TYPES) {
            for (tone in SOUND_TONES) {
                val id = "vesper_${type}_${tone}_v3"
                val name = "${channelDisplayName(type)} · ${toneDisplayName(tone)}"
                val channel = NotificationChannel(
                    id,
                    name,
                    NotificationManager.IMPORTANCE_HIGH
                ).apply {
                    description = "Alerts for ${channelDisplayName(type).lowercase()} ($tone tone)."
                    lockscreenVisibility = Notification.VISIBILITY_PUBLIC
                    if (tone == "silent") {
                        setSound(null, null)
                        enableVibration(false)
                    } else {
                        val usage = if (tone == "alarm") {
                            AudioAttributes.USAGE_ALARM
                        } else {
                            AudioAttributes.USAGE_NOTIFICATION
                        }
                        val attrs = AudioAttributes.Builder()
                            .setUsage(usage)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                        setSound(resolveSoundUri(tone), attrs)
                        enableVibration(true)
                        enableLights(true)
                        lightColor = 0xFFD5FA65.toInt()
                    }
                }
                manager.createNotificationChannel(channel)
            }
        }

        val liveChannel = NotificationChannel(
            CHANNEL_FOCUS_LIVE,
            "Focus Timer",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Live silent countdown notification for active Focus sessions."
            setSound(null, null)
            enableVibration(false)
            lockscreenVisibility = Notification.VISIBILITY_PUBLIC
        }
        manager.createNotificationChannel(liveChannel)
    }

    fun getPermissionStatus(context: Context): Map<String, Boolean> {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notificationsAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            nm.areNotificationsEnabled()
        } else {
            true
        }
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val exactAlarmsAllowed = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            alarmManager.canScheduleExactAlarms()
        } else {
            true
        }
        val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
        val ignoringBatteryOpt = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            pm.isIgnoringBatteryOptimizations(context.packageName)
        } else {
            true
        }
        return mapOf(
            "notificationsAllowed" to notificationsAllowed,
            "exactAlarmsAllowed" to exactAlarmsAllowed,
            "ignoringBatteryOptimizations" to ignoringBatteryOpt
        )
    }

    fun openNotificationSettings(context: Context) {
        val intent = Intent().apply {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                action = Settings.ACTION_APP_NOTIFICATION_SETTINGS
                putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            } else {
                action = Settings.ACTION_APPLICATION_DETAILS_SETTINGS
                data = Uri.parse("package:${context.packageName}")
            }
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    fun openExactAlarmSettings(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val intent = Intent(
                Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM,
                Uri.parse("package:${context.packageName}")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(intent)
        } else {
            openNotificationSettings(context)
        }
    }

    fun openBatterySettings(context: Context) {
        val intent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    fun sendTestNotification(
        context: Context,
        soundEnabled: Boolean,
        vibrationEnabled: Boolean,
        soundType: String
    ): Map<String, Any?> {
        return try {
            ensureChannels(context)
            val perms = getPermissionStatus(context)
            if (perms["notificationsAllowed"] != true) {
                return mapOf(
                    "success" to false,
                    "error" to "Notifications permission is disabled in Android settings."
                )
            }
            val tapIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val contentIntent = PendingIntent.getActivity(
                context,
                TEST_NOTIF_ID,
                tapIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            val channelId = resolveChannelId("timeline", soundEnabled, soundType)
            val builder = NotificationCompat.Builder(context, channelId)
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("Vesper Test Notification")
                .setContentText("Your reminders and notification tone ($soundType) are working.")
                .setColor(0xFFD5FA65.toInt())
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .setAutoCancel(true)
                .setContentIntent(contentIntent)

            applyAlertStyle(builder, soundEnabled, vibrationEnabled, soundType)

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(TEST_NOTIF_ID, builder.build())
            mapOf("success" to true)
        } catch (e: Exception) {
            mapOf("success" to false, "error" to (e.message ?: "Failed to show test notification."))
        }
    }

    fun scheduleTestInOneMinute(
        context: Context,
        soundEnabled: Boolean,
        vibrationEnabled: Boolean,
        soundType: String
    ): Map<String, Any?> {
        return try {
            ensureChannels(context)
            val perms = getPermissionStatus(context)
            if (perms["notificationsAllowed"] != true) {
                return mapOf(
                    "success" to false,
                    "error" to "Enable Notifications permission first."
                )
            }
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit()
                .putBoolean(KEY_SOUND_ENABLED, soundEnabled)
                .putBoolean(KEY_VIBRATION_ENABLED, vibrationEnabled)
                .putString(KEY_SOUND_TYPE, soundType)
                .apply()

            val triggerAt = System.currentTimeMillis() + 60_000L
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            scheduleAlarm(
                context = context,
                alarmManager = alarmManager,
                id = TEST_ONE_MIN_NOTIF_ID,
                type = "timeline",
                itemId = "__test_1m__",
                title = "Vesper 1-Minute Test",
                body = "Scheduled reminder delivered with $soundType tone.",
                triggerAtMillis = triggerAt,
                overdueKey = ""
            )
            mapOf(
                "success" to true,
                "triggerAtMillis" to triggerAt,
                "exactAlarmsAllowed" to (perms["exactAlarmsAllowed"] == true)
            )
        } catch (e: Exception) {
            mapOf("success" to false, "error" to (e.message ?: "Failed to schedule 1-minute test."))
        }
    }

    fun syncNotifications(
        context: Context,
        items: List<Map<String, Any?>>,
        validOverdueKeys: List<String>,
        soundEnabled: Boolean = true,
        vibrationEnabled: Boolean = true,
        snoozeMinutes: Int = 10,
        soundType: String = "default"
    ): Map<String, Any?> {
        return try {
            ensureChannels(context)
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val notificationManager =
                context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

            val oldJson = prefs.getString(KEY_SCHEDULED_ITEMS, "[]") ?: "[]"
            val oldArray = JSONArray(oldJson)
            val newIds = items.mapNotNull { (it["id"] as? Number)?.toInt() }.toSet()

            val oldById = mutableMapOf<Int, JSONObject>()
            for (i in 0 until oldArray.length()) {
                val obj = oldArray.optJSONObject(i) ?: continue
                val oldId = obj.optInt("id", -1)
                if (oldId != -1) {
                    oldById[oldId] = obj
                    if (!newIds.contains(oldId)) {
                        cancelAlarm(context, alarmManager, oldId)
                        notificationManager.cancel(oldId)
                    }
                }
            }

            val validSet = validOverdueKeys.toSet()
            val prevDelivered =
                prefs.getStringSet(KEY_DELIVERED_OVERDUE, emptySet()) ?: emptySet()
            val prunedDelivered = prevDelivered.filter { validSet.contains(it) }.toSet()

            val perms = getPermissionStatus(context)
            val exactAllowedNow = perms["exactAlarmsAllowed"] == true
            val exactAllowedBefore = prefs.getBoolean(KEY_LAST_EXACT_ALLOWED, false)
            val exactPermissionUpgraded = exactAllowedNow && !exactAllowedBefore

            val now = System.currentTimeMillis()
            val toPersist = JSONArray()
            var scheduledCount = 0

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
                if (type != "overdue" && triggerAtMillis <= now - 15_000L) {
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
                scheduledCount++

                val prev = oldById[id]
                if (!exactPermissionUpgraded &&
                    prev != null &&
                    prev.optLong("triggerAtMillis", -1L) == triggerAtMillis &&
                    prev.optString("title", "") == title &&
                    prev.optString("body", "") == body &&
                    prev.optString("type", "") == type
                ) {
                    continue
                }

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
                .putBoolean(KEY_SOUND_ENABLED, soundEnabled)
                .putBoolean(KEY_VIBRATION_ENABLED, vibrationEnabled)
                .putInt(KEY_SNOOZE_MINUTES, snoozeMinutes.coerceIn(1, 120))
                .putString(KEY_SOUND_TYPE, soundType)
                .putBoolean(KEY_LAST_EXACT_ALLOWED, exactAllowedNow)
                .apply()

            mapOf(
                "success" to true,
                "scheduledCount" to scheduledCount,
                "notificationsAllowed" to (perms["notificationsAllowed"] == true),
                "exactAlarmsAllowed" to exactAllowedNow
            )
        } catch (e: Exception) {
            mapOf(
                "success" to false,
                "scheduledCount" to 0,
                "error" to (e.message ?: "Failed to schedule reminders.")
            )
        }
    }

    fun scheduleOneShot(
        context: Context,
        id: Int,
        type: String,
        itemId: String,
        title: String,
        body: String,
        triggerAtMillis: Long
    ) {
        ensureChannels(context)
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        scheduleAlarm(
            context = context,
            alarmManager = alarmManager,
            id = id,
            type = type,
            itemId = itemId,
            title = title,
            body = body,
            triggerAtMillis = triggerAtMillis,
            overdueKey = ""
        )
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
            if (type != "overdue" && triggerAtMillis <= now - 120_000L) {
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

    fun updateFocusNotification(
        context: Context,
        title: String,
        timeText: String,
        isRunning: Boolean,
        endTimeMillis: Long = 0L
    ) {
        ensureChannels(context)
        val tapIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_NOTIF_TYPE, "focus")
            putExtra(EXTRA_ITEM_ID, "active")
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            FOCUS_NOTIF_ID,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val toggleAction = if (isRunning) ACTION_FOCUS_PAUSE else ACTION_FOCUS_RESUME
        val toggleLabel = if (isRunning) "Pause" else "Resume"
        val toggleRequestCode = if (isRunning) FOCUS_NOTIF_ID + 10 else FOCUS_NOTIF_ID + 12

        val remainingMs = endTimeMillis - System.currentTimeMillis()
        val useChronometer = isRunning && remainingMs > 0L
        val lowerTitle = title.lowercase()
        val activeText = if (lowerTitle.contains("break")) {
            "Break in progress"
        } else {
            "Focus session active"
        }
        val builder = NotificationCompat.Builder(context, CHANNEL_FOCUS_LIVE)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(
                if (isRunning) activeText else "$timeText · Paused"
            )
            .setColor(0xFFD5FA65.toInt())
            .setOngoing(isRunning)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_PROGRESS)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setContentIntent(contentIntent)

        if (useChronometer) {
            builder.setWhen(endTimeMillis)
                .setShowWhen(true)
                .setUsesChronometer(true)
                // Auto-dismiss at 00:00 so Android's countdown chronometer never counts negative
                .setTimeoutAfter(remainingMs)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                builder.setChronometerCountDown(true)
            }
        } else {
            builder.setShowWhen(false)
                .setUsesChronometer(false)
        }

        builder.addAction(
            0,
            toggleLabel,
            actionPendingIntent(
                context,
                notifId = FOCUS_NOTIF_ID,
                requestCode = toggleRequestCode,
                type = "focus",
                itemId = "active",
                action = toggleAction,
                title = title,
                body = ""
            )
        ).addAction(
            0,
            "End",
            actionPendingIntent(
                context,
                notifId = FOCUS_NOTIF_ID,
                requestCode = FOCUS_NOTIF_ID + 11,
                type = "focus",
                itemId = "active",
                action = ACTION_FOCUS_END,
                title = title,
                body = ""
            )
        )

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(FOCUS_NOTIF_ID, builder.build())
    }

    fun cancelFocusNotification(context: Context) {
        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(FOCUS_NOTIF_ID)
        clearPendingFocusActions(context)
    }

    fun scheduleFocusCompleteAlarm(
        context: Context,
        triggerAtMillis: Long,
        title: String,
        body: String,
        soundEnabled: Boolean,
        vibrationEnabled: Boolean,
        soundType: String = "default"
    ) {
        ensureChannels(context)
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        prefs.edit()
            .putBoolean(KEY_SOUND_ENABLED, soundEnabled)
            .putBoolean(KEY_VIBRATION_ENABLED, vibrationEnabled)
            .putString(KEY_SOUND_TYPE, soundType)
            .apply()

        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        cancelAlarm(context, alarmManager, FOCUS_ALARM_ID)

        val alarmIntent = Intent(context, NotificationAlarmReceiver::class.java).apply {
            putExtra(EXTRA_NOTIF_ID, FOCUS_ALARM_ID)
            putExtra(EXTRA_NOTIF_TYPE, "focus_alert")
            putExtra(EXTRA_ITEM_ID, "complete")
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_BODY, body)
            putExtra(EXTRA_OVERDUE_KEY, "")
        }
        val pendingIntent = PendingIntent.getBroadcast(
            context,
            FOCUS_ALARM_ID,
            alarmIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val showIntent = PendingIntent.getActivity(
            context,
            FOCUS_ALARM_ID,
            Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_NOTIF_TYPE, "focus")
                putExtra(EXTRA_ITEM_ID, "complete")
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        try {
            val canExact = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                alarmManager.canScheduleExactAlarms()
            } else {
                true
            }
            if (canExact && Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                alarmManager.setAlarmClock(
                    AlarmManager.AlarmClockInfo(triggerAtMillis, showIntent),
                    pendingIntent
                )
            } else if (canExact) {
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

    fun cancelFocusCompleteAlarm(context: Context) {
        val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        cancelAlarm(context, alarmManager, FOCUS_ALARM_ID)
    }

    private fun clearPendingFocusActions(context: Context) {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_PENDING_ACTIONS, "[]") ?: "[]"
        val array = JSONArray(raw)
        if (array.length() == 0) return
        val kept = JSONArray()
        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            val act = obj.optString("action", "")
            if (act != ACTION_FOCUS_PAUSE &&
                act != ACTION_FOCUS_RESUME &&
                act != ACTION_FOCUS_END
            ) {
                kept.put(obj)
            }
        }
        prefs.edit().putString(KEY_PENDING_ACTIONS, kept.toString()).apply()
    }

    fun showFocusAlert(
        context: Context,
        title: String,
        body: String,
        soundEnabled: Boolean,
        vibrationEnabled: Boolean,
        soundType: String = "default"
    ) {
        ensureChannels(context)
        val tapIntent = Intent(context, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            putExtra(EXTRA_NOTIF_TYPE, "focus")
            putExtra(EXTRA_ITEM_ID, "complete")
        }
        val contentIntent = PendingIntent.getActivity(
            context,
            FOCUS_ALERT_ID,
            tapIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val channelId = resolveChannelId("focus_alert", soundEnabled, soundType)
        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setColor(0xFFD5FA65.toInt())
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
        applyAlertStyle(builder, soundEnabled, vibrationEnabled, soundType)

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.notify(FOCUS_ALERT_ID, builder.build())
    }

    private fun applyAlertStyle(
        builder: NotificationCompat.Builder,
        soundEnabled: Boolean,
        vibrationEnabled: Boolean,
        soundType: String
    ) {
        if (!soundEnabled || soundType == "silent") {
            builder.setSound(null)
        } else {
            val uri = resolveSoundUri(soundType)
            if (uri != null) {
                builder.setSound(uri)
            }
        }
        if (vibrationEnabled) {
            builder.setVibrate(longArrayOf(0, 220, 140, 220))
        } else {
            builder.setVibrate(null)
        }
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
        val soundEnabled = prefs.getBoolean(KEY_SOUND_ENABLED, true)
        val vibrationEnabled = prefs.getBoolean(KEY_VIBRATION_ENABLED, true)
        val soundType = prefs.getString(KEY_SOUND_TYPE, "default") ?: "default"

        // Clean focus completion alert (cancel live countdown, no task actions)
        if (type == "focus_alert") {
            cancelFocusNotification(context)
            showFocusAlert(
                context = context,
                title = title,
                body = body,
                soundEnabled = soundEnabled,
                vibrationEnabled = vibrationEnabled,
                soundType = soundType
            )
            return
        }

        if (type == "overdue" && overdueKey.isNotEmpty()) {
            val delivered =
                (prefs.getStringSet(KEY_DELIVERED_OVERDUE, emptySet()) ?: emptySet()).toMutableSet()
            if (delivered.contains(overdueKey)) return
            delivered.add(overdueKey)
            prefs.edit().putStringSet(KEY_DELIVERED_OVERDUE, delivered).apply()
        }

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

        val channelId = resolveChannelId(type, soundEnabled, soundType)

        val builder = NotificationCompat.Builder(context, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setColor(0xFFD5FA65.toInt())
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)

        applyAlertStyle(builder, soundEnabled, vibrationEnabled, soundType)

        // Mask request codes to prevent Int overflow when deriving action codes
        val baseCode = id and 0x1fffffff
        builder.addAction(
            0,
            "Mark Done",
            actionPendingIntent(context, id, baseCode + 1, type, itemId, ACTION_MARK_DONE, title, body)
        )
        builder.addAction(
            0,
            "Snooze",
            actionPendingIntent(context, id, baseCode + 2, type, itemId, ACTION_SNOOZE, title, body)
        )
        if (type == "timeline" || type == "task" || type == "overdue") {
            builder.addAction(
                0,
                "Start Focus",
                actionPendingIntent(context, id, baseCode + 3, type, itemId, ACTION_START_FOCUS, title, body, openApp = true)
            )
        }

        val notificationManager =
            context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        notificationManager.notify(id, builder.build())
    }

    fun handleAction(context: Context, intent: Intent) {
        val notifId = intent.getIntExtra(EXTRA_NOTIF_ID, -1)
        val type = intent.getStringExtra(EXTRA_NOTIF_TYPE) ?: return
        val itemId = intent.getStringExtra(EXTRA_ITEM_ID) ?: return
        val action = intent.getStringExtra(EXTRA_ACTION) ?: return
        val title = intent.getStringExtra(EXTRA_TITLE) ?: "Vesper"
        val body = intent.getStringExtra(EXTRA_BODY) ?: ""

        val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (action == ACTION_MARK_DONE || action == ACTION_SNOOZE || action == ACTION_START_FOCUS) {
            if (notifId != -1) nm.cancel(notifId)
        }
        if (action == ACTION_FOCUS_END) {
            nm.cancel(FOCUS_NOTIF_ID)
            cancelFocusCompleteAlarm(context)
            clearPendingFocusActions(context)
        }
        if (action == ACTION_FOCUS_PAUSE) {
            cancelFocusCompleteAlarm(context)
        }

        if (action == ACTION_SNOOZE) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val snoozeMins = prefs.getInt(KEY_SNOOZE_MINUTES, 10).coerceIn(1, 120)
            val triggerAt = System.currentTimeMillis() + snoozeMins * 60_000L
            val safeId = ((notifId.takeIf { it != -1 } ?: 50000) and 0x1fffffff) + 77
            scheduleOneShot(
                context = context,
                id = safeId,
                type = type,
                itemId = itemId,
                title = title,
                body = "Snoozed · $body",
                triggerAtMillis = triggerAt
            )
            return
        }

        val payload = mapOf(
            "type" to type,
            "itemId" to itemId,
            "action" to action,
            "title" to title,
            "body" to body
        )

        val callback = actionCallback
        if (callback != null) {
            callback.invoke(payload)
        } else {
            // Avoid accumulating stale focus toggles while process is dead
            if (action == ACTION_FOCUS_PAUSE ||
                action == ACTION_FOCUS_RESUME ||
                action == ACTION_FOCUS_END
            ) {
                clearPendingFocusActions(context)
            }
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val queue = JSONArray(prefs.getString(KEY_PENDING_ACTIONS, "[]") ?: "[]")
            queue.put(JSONObject(payload))
            prefs.edit().putString(KEY_PENDING_ACTIONS, queue.toString()).apply()
        }
    }

    fun consumePendingActions(context: Context): List<Map<String, String>> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_PENDING_ACTIONS, "[]") ?: "[]"
        val array = JSONArray(raw)
        if (array.length() == 0) return emptyList()
        prefs.edit().putString(KEY_PENDING_ACTIONS, "[]").apply()
        val result = mutableListOf<Map<String, String>>()
        for (i in 0 until array.length()) {
            val obj = array.optJSONObject(i) ?: continue
            result.add(
                mapOf(
                    "type" to obj.optString("type", ""),
                    "itemId" to obj.optString("itemId", ""),
                    "action" to obj.optString("action", ""),
                    "title" to obj.optString("title", ""),
                    "body" to obj.optString("body", "")
                )
            )
        }
        return result
    }

    private fun actionPendingIntent(
        context: Context,
        notifId: Int,
        requestCode: Int,
        type: String,
        itemId: String,
        action: String,
        title: String,
        body: String,
        openApp: Boolean = false
    ): PendingIntent {
        return if (openApp) {
            val intent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra(EXTRA_NOTIF_ID, notifId)
                putExtra(EXTRA_NOTIF_TYPE, type)
                putExtra(EXTRA_ITEM_ID, itemId)
                putExtra(EXTRA_ACTION, action)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
            }
            PendingIntent.getActivity(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        } else {
            val intent = Intent(context, NotificationActionReceiver::class.java).apply {
                putExtra(EXTRA_NOTIF_ID, notifId)
                putExtra(EXTRA_NOTIF_TYPE, type)
                putExtra(EXTRA_ITEM_ID, itemId)
                putExtra(EXTRA_ACTION, action)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_BODY, body)
            }
            PendingIntent.getBroadcast(
                context,
                requestCode,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
        }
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
        val pm = context.getSystemService(Context.POWER_SERVICE) as? PowerManager
        val wakeLock = pm?.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "vesper:notification_alarm"
        )
        try {
            wakeLock?.acquire(5_000L)
            NotificationScheduler.handleAlarm(context, intent)
        } finally {
            try {
                if (wakeLock?.isHeld == true) {
                    wakeLock.release()
                }
            } catch (_: Exception) {}
        }
    }
}

class NotificationActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        NotificationScheduler.handleAction(context, intent)
    }
}

class NotificationBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val action = intent.action ?: return
        if (action == Intent.ACTION_BOOT_COMPLETED ||
            action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            action == "android.intent.action.QUICKBOOT_POWERON" ||
            action == Intent.ACTION_TIME_CHANGED ||
            action == Intent.ACTION_TIMEZONE_CHANGED
        ) {
            NotificationScheduler.restoreFromPrefs(context)
        }
    }
}
