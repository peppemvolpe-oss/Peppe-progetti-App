package com.peppemvolpe.progetti

import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : AudioServiceActivity() {

    // Risposta in attesa del permesso notifiche: si completa quando
    // l'utente risponde alla finestra di sistema, così la radio
    // parte solo dopo la sua scelta.
    private var notificationPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val channel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "peppe_progetti/updater"
        )
        RadioForegroundService.pauseListener = {
            runOnUiThread { channel.invokeMethod("radioPause", null) }
        }
        channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) !=
                                PackageManager.PERMISSION_GRANTED
                        ) {
                            notificationPermissionResult?.success(false)
                            notificationPermissionResult = result
                            requestPermissions(
                                arrayOf(android.Manifest.permission.POST_NOTIFICATIONS),
                                7001
                            )
                        } else {
                            result.success(true)
                        }
                    }
                    "startRadioForeground" -> {
                        val intent = Intent(this, RadioForegroundService::class.java)
                            .setAction(RadioForegroundService.ACTION_START)
                            .putExtra(
                                RadioForegroundService.EXTRA_TITLE,
                                call.argument<String>("title") ?: "Fox Radio"
                            )
                            .putExtra(
                                RadioForegroundService.EXTRA_TEXT,
                                call.argument<String>("text") ?: ""
                            )
                        ContextCompat.startForegroundService(this, intent)
                        result.success(true)
                    }
                    "stopRadioForeground" -> {
                        stopService(Intent(this, RadioForegroundService::class.java))
                        result.success(true)
                    }
                    "downloadDir" -> {
                        val dir = File(filesDir, "updates")
                        dir.mkdirs()
                        result.success(dir.absolutePath)
                    }
                    "canInstall" -> {
                        val ok = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            packageManager.canRequestPackageInstalls()
                        } else {
                            true
                        }
                        result.success(ok)
                    }
                    "openInstallSettings" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            )
                            startActivity(intent)
                        }
                        result.success(true)
                    }
                    "verifyApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        val info = packageManager.getPackageArchiveInfo(path, 0)
                        if (info == null) {
                            result.success(null)
                        } else {
                            val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                info.longVersionCode
                            } else {
                                @Suppress("DEPRECATION")
                                info.versionCode.toLong()
                            }
                            result.success(
                                mapOf(
                                    "packageName" to info.packageName,
                                    "versionCode" to code,
                                    "versionName" to (info.versionName ?: "")
                                )
                            )
                        }
                    }
                    "installApk" -> {
                        val path = call.argument<String>("path") ?: ""
                        val file = File(path)
                        if (!file.exists()) {
                            result.success(false)
                        } else {
                            val uri = FileProvider.getUriForFile(
                                this,
                                "com.peppemvolpe.progetti.fileprovider",
                                file
                            )
                            val intent = Intent(Intent.ACTION_VIEW).apply {
                                setDataAndType(uri, "application/vnd.android.package-archive")
                                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 7001) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            notificationPermissionResult?.success(granted)
            notificationPermissionResult = null
        }
    }

    override fun onDestroy() {
        RadioForegroundService.pauseListener = null
        super.onDestroy()
    }
}
