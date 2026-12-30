package com.vesper.vesper_todo

import android.Manifest
import android.content.Intent
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.content.pm.Signature
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest

class MainActivity : FlutterActivity() {
    private val updaterChannel = "com.vesper.vesper_todo/updater"
    private val notificationsChannelName = "com.vesper.vesper_todo/notifications"
    private val requestPostNotificationsCode = 4091

    private var notificationsChannel: MethodChannel? = null
    private var pendingTapPayload: Map<String, String>? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        extractNotificationPayload(intent)?.let {
            pendingTapPayload = it
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = extractNotificationPayload(intent) ?: return
        val channel = notificationsChannel
        if (channel != null) {
            channel.invokeMethod("onNotificationTapped", payload)
        } else {
            pendingTapPayload = payload
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, updaterChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "installApk" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "APK path is required.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            val status = launchApkInstaller(path)
                            result.success(status)
                        } catch (e: Exception) {
                            result.error("INSTALL_FAILED", e.message, null)
                        }
                    }
                    "verifyApk" -> {
                        val path = call.argument<String>("path")
                        val expectedSha256 = call.argument<String>("expectedSha256")
                        if (path.isNullOrBlank()) {
                            result.success(
                                mapOf(
                                    "valid" to false,
                                    "errorCode" to "INVALID_PATH",
                                    "errorMessage" to "Downloaded APK path is missing."
                                )
                            )
                            return@setMethodCallHandler
                        }
                        try {
                            result.success(verifyDownloadedApk(path, expectedSha256))
                        } catch (e: Exception) {
                            result.success(
                                mapOf(
                                    "valid" to false,
                                    "errorCode" to "VERIFY_ERROR",
                                    "errorMessage" to (e.message ?: "Failed to verify APK integrity.")
                                )
                            )
                        }
                    }
                    "canInstallPackages" -> {
                        val allowed = Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
                            packageManager.canRequestPackageInstalls()
                        result.success(allowed)
                    }
                    "openInstallPermissionSettings" -> {
                        try {
                            openUnknownAppsSettings()
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("SETTINGS_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        notificationsChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            notificationsChannelName
        ).also { channel ->
            NotificationScheduler.actionCallback = { payload ->
                runOnUiThread {
                    channel.invokeMethod("onNotificationAction", payload)
                }
            }
            channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestPermission" -> requestNotificationPermission(result)
                    "syncNotifications" -> {
                        @Suppress("UNCHECKED_CAST")
                        val items = call.argument<List<Map<String, Any?>>>("items") ?: emptyList()
                        val validOverdueKeys =
                            call.argument<List<String>>("validOverdueKeys") ?: emptyList()
                        val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
                        val vibrationEnabled = call.argument<Boolean>("vibrationEnabled") ?: true
                        val snoozeMinutes = call.argument<Int>("snoozeMinutes") ?: 10
                        val soundType = call.argument<String>("soundType") ?: "default"
                        val syncResult = NotificationScheduler.syncNotifications(
                            this,
                            items,
                            validOverdueKeys,
                            soundEnabled,
                            vibrationEnabled,
                            snoozeMinutes,
                            soundType
                        )
                        result.success(syncResult)
                    }
                    "previewSound" -> {
                        val soundType = call.argument<String>("soundType") ?: "default"
                        NotificationScheduler.previewSound(this, soundType)
                        result.success(true)
                    }
                    "sendTestNotification" -> {
                        val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
                        val vibrationEnabled = call.argument<Boolean>("vibrationEnabled") ?: true
                        val soundType = call.argument<String>("soundType") ?: "default"
                        val testResult = NotificationScheduler.sendTestNotification(
                            this,
                            soundEnabled,
                            vibrationEnabled,
                            soundType
                        )
                        result.success(testResult)
                    }
                    "scheduleTestInOneMinute" -> {
                        val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
                        val vibrationEnabled = call.argument<Boolean>("vibrationEnabled") ?: true
                        val soundType = call.argument<String>("soundType") ?: "default"
                        val testResult = NotificationScheduler.scheduleTestInOneMinute(
                            this,
                            soundEnabled,
                            vibrationEnabled,
                            soundType
                        )
                        result.success(testResult)
                    }
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val subject = call.argument<String>("subject")
                        if (text.isBlank()) {
                            result.success(false)
                        } else {
                            NotificationScheduler.shareText(this, text, subject)
                            result.success(true)
                        }
                    }
                    "getPermissionStatus" -> {
                        result.success(NotificationScheduler.getPermissionStatus(this))
                    }
                    "openNotificationSettings" -> {
                        NotificationScheduler.openNotificationSettings(this)
                        result.success(true)
                    }
                    "openExactAlarmSettings" -> {
                        NotificationScheduler.openExactAlarmSettings(this)
                        result.success(true)
                    }
                    "openBatterySettings" -> {
                        NotificationScheduler.openBatterySettings(this)
                        result.success(true)
                    }
                    "updateFocusNotification" -> {
                        val title = call.argument<String>("title") ?: "Deep Focus"
                        val timeText = call.argument<String>("timeText") ?: "25:00"
                        val isRunning = call.argument<Boolean>("isRunning") ?: false
                        val endTimeMillis = call.argument<Number>("endTimeMillis")?.toLong() ?: 0L
                        NotificationScheduler.updateFocusNotification(
                            this,
                            title,
                            timeText,
                            isRunning,
                            endTimeMillis
                        )
                        result.success(true)
                    }
                    "cancelFocusNotification" -> {
                        NotificationScheduler.cancelFocusNotification(this)
                        result.success(true)
                    }
                    "scheduleFocusCompleteAlarm" -> {
                        val triggerAt = call.argument<Number>("triggerAtMillis")?.toLong() ?: 0L
                        val title = call.argument<String>("title") ?: "Focus session complete"
                        val body = call.argument<String>("body") ?: ""
                        val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
                        val vibrationEnabled = call.argument<Boolean>("vibrationEnabled") ?: true
                        val soundType = call.argument<String>("soundType") ?: "default"
                        if (triggerAt > 0L) {
                            NotificationScheduler.scheduleFocusCompleteAlarm(
                                this,
                                triggerAt,
                                title,
                                body,
                                soundEnabled,
                                vibrationEnabled,
                                soundType
                            )
                        }
                        result.success(true)
                    }
                    "cancelFocusCompleteAlarm" -> {
                        NotificationScheduler.cancelFocusCompleteAlarm(this)
                        result.success(true)
                    }
                    "showFocusAlert" -> {
                        val title = call.argument<String>("title") ?: "Focus complete"
                        val body = call.argument<String>("body") ?: ""
                        val soundEnabled = call.argument<Boolean>("soundEnabled") ?: true
                        val vibrationEnabled = call.argument<Boolean>("vibrationEnabled") ?: true
                        val soundType = call.argument<String>("soundType") ?: "default"
                        NotificationScheduler.showFocusAlert(
                            this,
                            title,
                            body,
                            soundEnabled,
                            vibrationEnabled,
                            soundType
                        )
                        result.success(true)
                    }
                    "scheduleOneShot" -> {
                        val id = call.argument<Int>("id") ?: 50000
                        val type = call.argument<String>("type") ?: "task"
                        val itemId = call.argument<String>("itemId") ?: ""
                        val title = call.argument<String>("title") ?: "Vesper"
                        val body = call.argument<String>("body") ?: ""
                        val triggerAt = call.argument<Number>("triggerAtMillis")?.toLong() ?: 0L
                        if (itemId.isNotEmpty() && triggerAt > 0L) {
                            NotificationScheduler.scheduleOneShot(
                                this,
                                id,
                                type,
                                itemId,
                                title,
                                body,
                                triggerAt
                            )
                        }
                        result.success(true)
                    }
                    "getPendingActions" -> {
                        result.success(NotificationScheduler.consumePendingActions(this))
                    }
                    "getInitialNotification" -> {
                        val payload = pendingTapPayload
                        pendingTapPayload = null
                        result.success(payload)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun extractNotificationPayload(intent: Intent?): Map<String, String>? {
        if (intent == null) return null
        val type = intent.getStringExtra(NotificationScheduler.EXTRA_NOTIF_TYPE)
        val itemId = intent.getStringExtra(NotificationScheduler.EXTRA_ITEM_ID)
        if (type.isNullOrBlank() || itemId.isNullOrBlank()) return null
        val action = intent.getStringExtra(NotificationScheduler.EXTRA_ACTION)
        intent.removeExtra(NotificationScheduler.EXTRA_NOTIF_TYPE)
        intent.removeExtra(NotificationScheduler.EXTRA_ITEM_ID)
        intent.removeExtra(NotificationScheduler.EXTRA_ACTION)
        val map = mutableMapOf("type" to type, "itemId" to itemId)
        if (!action.isNullOrBlank()) {
            map["action"] = action
        }
        return map
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        pendingPermissionResult?.success(false)
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            requestPostNotificationsCode
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == requestPostNotificationsCode) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(granted)
            pendingPermissionResult = null
        }
    }

    private fun canonicalUpdateFile(path: String): File {
        val updatesDir = File(cacheDir, "updates").canonicalFile
        val apkFile = File(path).canonicalFile
        if (!apkFile.exists() || !apkFile.path.startsWith(updatesDir.path)) {
            throw SecurityException("Update APK must exist inside the app updates cache directory.")
        }
        return apkFile
    }

    private fun computeSha256Hex(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        FileInputStream(file).use { input ->
            val buffer = ByteArray(8192)
            while (true) {
                val read = input.read(buffer)
                if (read <= 0) break
                digest.update(buffer, 0, read)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    @Suppress("DEPRECATION")
    private fun extractSigningDigests(pkgInfo: PackageInfo): Set<String> {
        val signatures: Array<Signature> = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            val signingInfo = pkgInfo.signingInfo ?: return emptySet()
            if (signingInfo.hasMultipleSigners()) {
                signingInfo.apkContentsSigners
            } else {
                signingInfo.signingCertificateHistory
            }
        } else {
            pkgInfo.signatures ?: emptyArray()
        }
        return signatures.map { sig ->
            val md = MessageDigest.getInstance("SHA-256")
            md.digest(sig.toByteArray()).joinToString("") { "%02x".format(it) }
        }.toSet()
    }

    @Suppress("DEPRECATION")
    private fun getVersionCode(pkgInfo: PackageInfo): Long {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            pkgInfo.longVersionCode
        } else {
            pkgInfo.versionCode.toLong()
        }
    }

    @Suppress("DEPRECATION")
    private fun verifyDownloadedApk(path: String, expectedSha256: String?): Map<String, Any?> {
        val apkFile = canonicalUpdateFile(path)
        val actualSha256 = computeSha256Hex(apkFile)

        if (!expectedSha256.isNullOrBlank() &&
            !actualSha256.equals(expectedSha256.trim(), ignoreCase = true)
        ) {
            return mapOf(
                "valid" to false,
                "sha256" to actualSha256,
                "errorCode" to "CHECKSUM_MISMATCH",
                "errorMessage" to "Downloaded file checksum verification failed. Please retry."
            )
        }

        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            PackageManager.GET_SIGNING_CERTIFICATES
        } else {
            PackageManager.GET_SIGNATURES
        }

        val archiveInfo = packageManager.getPackageArchiveInfo(apkFile.path, flags)
            ?: return mapOf(
                "valid" to false,
                "sha256" to actualSha256,
                "errorCode" to "INVALID_APK",
                "errorMessage" to "The downloaded file is not a valid Android package."
            )

        val installedInfo = packageManager.getPackageInfo(packageName, flags)

        if (archiveInfo.packageName != packageName) {
            return mapOf(
                "valid" to false,
                "sha256" to actualSha256,
                "packageName" to archiveInfo.packageName,
                "errorCode" to "PACKAGE_MISMATCH",
                "errorMessage" to "Package name mismatch. Update rejected for safety."
            )
        }

        val archiveVersionCode = getVersionCode(archiveInfo)
        val installedVersionCode = getVersionCode(installedInfo)
        if (archiveVersionCode <= installedVersionCode) {
            return mapOf(
                "valid" to false,
                "sha256" to actualSha256,
                "versionCode" to archiveVersionCode,
                "versionName" to archiveInfo.versionName,
                "errorCode" to "VERSION_NOT_NEWER",
                "errorMessage" to "Downloaded version is not newer than the installed version."
            )
        }

        val installedSigners = extractSigningDigests(installedInfo)
        val archiveSigners = extractSigningDigests(archiveInfo)
        if (installedSigners.isEmpty() || archiveSigners.isEmpty() ||
            installedSigners.intersect(archiveSigners).isEmpty()
        ) {
            return mapOf(
                "valid" to false,
                "sha256" to actualSha256,
                "versionCode" to archiveVersionCode,
                "versionName" to archiveInfo.versionName,
                "errorCode" to "SIGNATURE_MISMATCH",
                "errorMessage" to "Signing certificate does not match the installed app. Update rejected to protect your data."
            )
        }

        return mapOf(
            "valid" to true,
            "sha256" to actualSha256,
            "packageName" to archiveInfo.packageName,
            "versionCode" to archiveVersionCode,
            "versionName" to archiveInfo.versionName
        )
    }

    private fun openUnknownAppsSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val settingsIntent = Intent(
                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                Uri.parse("package:$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(settingsIntent)
        }
    }

    private fun launchApkInstaller(path: String): String {
        val apkFile = canonicalUpdateFile(path)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            !packageManager.canRequestPackageInstalls()
        ) {
            openUnknownAppsSettings()
            return "needs_permission"
        }

        val apkUri = FileProvider.getUriForFile(
            this,
            "$packageName.fileprovider",
            apkFile
        )
        val installIntent = Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(apkUri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        startActivity(installIntent)
        return "launched"
    }
}
