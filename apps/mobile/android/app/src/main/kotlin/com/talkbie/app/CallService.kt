package com.talkbie.app

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.app.Person

/// A call goes on when I leave the app (another app, Home, the screen off, TalkBie swiped away). Without this, Android
/// takes the microphone away from an app that isn't on screen, and the others stop hearing me. This service holds the
/// notice "Ongoing call" (with Hang up; a tap goes back to the call) for as long as I'm in a call. Started from
/// lib/services/call_screen.dart (`notice`) through MainActivity, channel talkbie/call_screen.
class CallService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        running = this
        // the call goes on with the screen off (let go with the service; the time limit is only a safety net)
        awake = (getSystemService(Context.POWER_SERVICE) as PowerManager).newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "talkbie:ongoing_call").apply {
            setReferenceCounted(false)
            acquire(4 * 60 * 60 * 1000L)
        }
    }

    private var awake: PowerManager.WakeLock? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == HANG_UP) {
            // (the app ends the call, then stops this service; nobody there to do it: it stops by itself)
            onHangUp?.invoke() ?: stop(this)
            return START_NOT_STICKY
        }
        val w = wanted
        if (w == null) {
            stopSelf()
            return START_NOT_STICKY
        }
        try {
            val notice = draw(this, w)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) startForeground(ID, notice, ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE)
            else startForeground(ID, notice)
            holds = MainActivity.inFront || holds
        } catch (e: Exception) {
            // (Android refuses it while the app isn't on screen: again when it is, MainActivity.onResume)
            Log.w("TalkBie", "the call's notice could not start: ${e.message}")
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        running = null
        holds = false
        awake?.let { if (it.isHeld) it.release() }
        awake = null
        super.onDestroy()
    }

    /// what the notice says. [since]: when the call connected (its timer), 0 before that
    data class Words(val name: String, val text: String, val channel: String, val since: Long)

    companion object {
        private const val CHANNEL = "ongoing_call"
        private const val ID = 4712
        private const val HANG_UP = "com.talkbie.app.HANG_UP"

        private var wanted: Words? = null
        private var running: CallService? = null

        /// it was started with the app on screen: Android lets it use the microphone
        private var holds = false

        /// Hang up was tapped on the notice
        var onHangUp: (() -> Unit)? = null

        /// I'm in a call
        val on get() = wanted != null

        /// I'm in a call: the notice runs, or says something new.
        fun show(c: Context, w: Words) {
            wanted = w
            if (running == null || !holds) return begin(c)
            try {
                (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).notify(ID, draw(c, w))
            } catch (e: Exception) {
                Log.w("TalkBie", "the call's notice was not changed: ${e.message}")
            }
        }

        /// The app is on screen: what Android refused before works now.
        fun again(c: Context) {
            if (wanted != null && !holds) begin(c)
        }

        fun stop(c: Context) {
            wanted = null
            c.stopService(Intent(c, CallService::class.java))
        }

        // (startService, not startForegroundService: that one crashes the app when the notice is refused)
        private fun begin(c: Context) {
            try {
                c.startService(Intent(c, CallService::class.java))
            } catch (e: Exception) {
                Log.w("TalkBie", "the call's service could not start: ${e.message}")
            }
        }

        private fun draw(c: Context, w: Words): Notification {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                (c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager)
                    .createNotificationChannel(NotificationChannel(CHANNEL, w.channel, NotificationManager.IMPORTANCE_LOW))
            }
            // a tap goes back to the call
            val open = PendingIntent.getActivity(
                c, ID,
                Intent(c, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val end = PendingIntent.getService(
                c, ID, Intent(c, CallService::class.java).setAction(HANG_UP), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
            val b = NotificationCompat.Builder(c, CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_talkbie)
                .setContentTitle(w.name)
                .setContentText(w.text)
                .setContentIntent(open)
                .setCategory(NotificationCompat.CATEGORY_CALL)
                .setForegroundServiceBehavior(NotificationCompat.FOREGROUND_SERVICE_IMMEDIATE)
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                // (the phone's own look for a call, with its own word for "Hang up")
                .setStyle(NotificationCompat.CallStyle.forOngoingCall(Person.Builder().setName(w.name.ifBlank { "TalkBie" }).setImportant(true).build(), end))
            if (w.since > 0) b.setWhen(w.since).setShowWhen(true).setUsesChronometer(true) else b.setShowWhen(false)
            return b.build()
        }
    }
}
