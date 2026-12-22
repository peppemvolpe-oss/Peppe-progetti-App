package com.peppemvolpe.progetti

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import androidx.core.app.NotificationCompat
import androidx.core.app.ServiceCompat

/**
 * Servizio in primo piano di riserva per Fox Radio.
 *
 * Il servizio del plugin audio a volte non riesce a partire sui
 * telefoni recenti: niente notifica e la radio si ferma a schermo
 * spento. Quando succede, questo servizio tiene viva la riproduzione
 * con la sua notifica e il pulsante pausa.
 */
class RadioForegroundService : Service() {

    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_PAUSE -> {
                pauseListener?.invoke()
                stopForegroundService()
            }
            ACTION_STOP -> stopForegroundService()
            ACTION_START -> startForegroundService(
                intent.getStringExtra(EXTRA_TITLE) ?: "Fox Radio",
                intent.getStringExtra(EXTRA_TEXT) ?: ""
            )
            else -> stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        releaseWakeLock()
        super.onDestroy()
    }

    private fun startForegroundService(title: String, text: String) {
        createChannel()
        val notification = buildNotification(title, text)
        // Da Android 14 il tipo va dichiarato anche nella chiamata,
        // non solo nel manifest: senza, il sistema rifiuta il
        // servizio in primo piano e la notifica non compare.
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK
        } else {
            0
        }
        ServiceCompat.startForeground(this, NOTIFICATION_ID, notification, type)
        acquireWakeLock()
    }

    private fun stopForegroundService() {
        ServiceCompat.stopForeground(this, ServiceCompat.STOP_FOREGROUND_REMOVE)
        releaseWakeLock()
        stopSelf()
    }

    private fun buildNotification(title: String, text: String): Notification {
        val openAppIntent = PendingIntent.getActivity(
            this,
            0,
            Intent(this, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
            },
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val pauseIntent = PendingIntent.getService(
            this,
            1,
            Intent(this, RadioForegroundService::class.java).setAction(ACTION_PAUSE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(text)
            .setContentIntent(openAppIntent)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setCategory(NotificationCompat.CATEGORY_TRANSPORT)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .addAction(android.R.drawable.ic_media_pause, "Pausa", pauseIntent)
            .build()
    }

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        if (manager.getNotificationChannel(CHANNEL_ID) != null) return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Fox Radio",
            NotificationManager.IMPORTANCE_DEFAULT
        )
        channel.setShowBadge(false)
        channel.setSound(null, null)
        manager.createNotificationChannel(channel)
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        val powerManager = getSystemService(PowerManager::class.java)
        wakeLock = powerManager.newWakeLock(
            PowerManager.PARTIAL_WAKE_LOCK,
            "com.peppemvolpe.progetti:radio"
        ).apply { acquire() }
    }

    private fun releaseWakeLock() {
        if (wakeLock?.isHeld == true) wakeLock?.release()
        wakeLock = null
    }

    companion object {
        const val ACTION_START = "com.peppemvolpe.progetti.radio.START"
        const val ACTION_PAUSE = "com.peppemvolpe.progetti.radio.PAUSE"
        const val ACTION_STOP = "com.peppemvolpe.progetti.radio.STOP"
        const val EXTRA_TITLE = "title"
        const val EXTRA_TEXT = "text"

        private const val CHANNEL_ID = "com.peppemvolpe.progetti.channel.radio.playback"
        private const val NOTIFICATION_ID = 25948

        /** Chiamato quando l'utente tocca Pausa nella notifica. */
        var pauseListener: (() -> Unit)? = null
    }
}
