package com.talkbie.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import androidx.core.app.NotificationCompat
import androidx.core.app.Person
import androidx.core.app.RemoteInput
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

/// The one running copy of the app's Dart side. A reply written in a notification while the app is closed starts the
/// whole app without its screen; opening the app then shows that same copy (MainActivity.provideFlutterEngine). Two
/// copies would both use the encryption keys, and break them.
object AppEngine {
    private var engine: FlutterEngine? = null

    /// it has no screen of its own yet: started here for a reply, or kept for a call. The next screen shows it.
    private var held = false

    /// the app has its screen
    var onScreen = false
        private set

    /// the copy without a screen, for the screen that opens now (null: it makes its own)
    fun forScreen(): FlutterEngine? = if (held) engine else null

    fun screenOpened(context: Context, e: FlutterEngine) {
        engine = e
        onScreen = true
        Notices.listen(e)
        Shares.listen(context, e)
        Places.listen(context, e)
        VoiceText.listen(context, e)
        Translate.listen(context, e)
        Pictures.listen(context, e)
    }

    /// The screen is gone for good, and Flutter destroys the copy it showed (also one that was started here). [keep]: not
    /// this time, a call is on (MainActivity tells Flutter): it runs on for the next screen.
    fun screenClosed(keep: Boolean) {
        onScreen = false
        held = keep
        if (keep) return
        engine = null
        Notices.stopListening()
        Shares.stopListening()
    }

    fun start(context: Context) {
        if (engine != null) return
        val e = FlutterEngine(context.applicationContext)
        engine = e
        held = true
        Notices.listen(e)
        e.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
    }
}

/// Message notifications (lib/services/notice_service.dart): drawn here from the server's push (src/chat/push.ts, data
/// only), so they can carry a Reply button. One per chat, with its last messages.
object Notices {
    private const val ID = 7001
    private const val CHANNEL = "messages"
    const val ROOM = "notice_room"
    const val TEXT = "text"
    private const val KEPT = 8

    private var dart: MethodChannel? = null

    /// Dart said `begin`: it takes calls
    private var ready = false
    private val waiting = mutableListOf<() -> Unit>()
    private var toOpen: String? = null
    private var app: Context? = null

    fun listen(e: FlutterEngine) {
        val ch = MethodChannel(e.dartExecutor.binaryMessenger, "talkbie/notices")
        if (dart == null) ready = false
        dart = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "begin" -> {
                    ready = true
                    result.success(mapOf("front" to AppEngine.onScreen, "open" to toOpen))
                    toOpen = null
                    val todo = waiting.toList()
                    waiting.clear()
                    todo.forEach { it() }
                }
                "clear" -> {
                    app?.let { clear(it, call.argument<String>("room")) }
                    result.success(null)
                }
                // (the words come with each message)
                "words" -> result.success(null)
                else -> result.notImplemented()
            }
        }
    }

    fun stopListening() {
        dart?.setMethodCallHandler(null)
        dart = null
        ready = false
    }

    fun start(context: Context) {
        app = context.applicationContext
    }

    /// A notification was tapped: its chat.
    fun open(room: String) {
        if (ready) dart?.invokeMethod("open", mapOf("room" to room)) else toOpen = room
    }

    /// A reply: sent by the app. [done]: sent (or kept in its queue), else why not. Asked once, answered once.
    fun reply(d: Bundle, text: String, done: (Boolean, String?) -> Unit) {
        var answered = false
        val answer = { ok: Boolean, why: String? ->
            if (!answered) {
                answered = true
                done(ok, why)
            }
        }
        Handler(Looper.getMainLooper()).postDelayed({ answer(false, null) }, 45_000)
        val ask = {
            dart?.invokeMethod(
                "reply",
                mapOf("room" to d.getString("room"), "text" to text, "id" to d.getString("id"), "key" to d.getString("key")),
                object : MethodChannel.Result {
                    override fun success(r: Any?) = answer((r as? Map<*, *>)?.get("ok") == true, (r as? Map<*, *>)?.get("why") as? String)
                    override fun error(code: String, message: String?, details: Any?) = answer(false, null)
                    override fun notImplemented() = answer(false, null)
                },
            )
            Unit
        }
        if (ready) ask() else waiting.add(ask)
    }

    private fun manager(c: Context) = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    /// this chat's notification goes (null: every chat's)
    private fun clear(c: Context, room: String?) {
        val nm = manager(c)
        if (room != null) return nm.cancel(room, ID)
        nm.activeNotifications.filter { it.id == ID }.forEach { nm.cancel(it.tag, ID) }
    }

    /// A new message.
    fun show(c: Context, d: Bundle) {
        val room = d.getString("room") ?: return
        val b = base(c, room, d) ?: return
        val style = chat(c, room, d)
        style.addMessage(d.getString("said") ?: "", System.currentTimeMillis(), Person.Builder().setName(sender(d)).build())
        // a disappearing message leaves the notification too
        d.getString("until")?.toLongOrNull()?.let { b.setTimeoutAfter(maxOf(1000L, it - System.currentTimeMillis())) }
        manager(c).notify(room, ID, b.setStyle(style).build())
    }

    /// My reply went: shown under theirs for a moment, then the notification goes. (Android keeps a notification that is
    /// only cancelled after a reply, so it is drawn again with an end.)
    fun sent(c: Context, d: Bundle, text: String) {
        val room = d.getString("room") ?: return
        val b = base(c, room, d) ?: return
        val style = chat(c, room, d)
        style.addMessage(text, System.currentTimeMillis(), null as Person?)
        manager(c).notify(room, ID, b.setStyle(style).setSilent(true).setTimeoutAfter(3000).build())
    }

    /// My reply did not go: it says so and shows what I wrote. Reply is still there; a tap opens the chat.
    fun failed(c: Context, d: Bundle, text: String, why: String?) {
        val room = d.getString("room") ?: return
        val b = base(c, room, d) ?: return
        val head = listOfNotNull(d.getString("failed"), why).joinToString(" · ")
        b.setContentTitle(d.getString("title")).setContentText(head)
            .setStyle(NotificationCompat.BigTextStyle().bigText("$head\n$text"))
        manager(c).notify(room, ID, b.build())
    }

    private fun sender(d: Bundle) = d.getString("who").takeUnless { it.isNullOrEmpty() } ?: d.getString("title").takeUnless { it.isNullOrEmpty() } ?: "TalkBie"

    /// the chat as this notification shows it so far
    private fun chat(c: Context, room: String, d: Bundle): NotificationCompat.MessagingStyle {
        val style = NotificationCompat.MessagingStyle(Person.Builder().setName(d.getString("me").takeUnless { it.isNullOrEmpty() } ?: "TalkBie").build())
        val title = d.getString("title")
        if (sender(d) != title) style.setConversationTitle(title).setGroupConversation(true)
        val now = manager(c).activeNotifications.firstOrNull { it.id == ID && it.tag == room }?.notification
        if (now != null) {
            NotificationCompat.MessagingStyle.extractMessagingStyleFromNotification(now)?.messages?.takeLast(KEPT - 1)?.forEach { style.addMessage(it) }
        }
        return style
    }

    private fun base(c: Context, room: String, d: Bundle): NotificationCompat.Builder? {
        val nm = manager(c)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            nm.createNotificationChannel(NotificationChannel(CHANNEL, d.getString("channel") ?: "TalkBie", NotificationManager.IMPORTANCE_HIGH))
        }
        // the app's own start intent: it comes back to the app that is open, never a second one
        val start = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return null
        start.putExtra(ROOM, room).addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
        val open = PendingIntent.getActivity(c, room.hashCode(), start, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val b = NotificationCompat.Builder(c, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_talkbie)
            .setColor(0xFF7B1238.toInt())   // (the app's claret)
            .setContentIntent(open)
            .setAutoCancel(true)
            .setCategory(NotificationCompat.CATEGORY_MESSAGE)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
        // (no words for it: I may not write there, e.g. a channel)
        val label = d.getString("reply")
        if (!label.isNullOrEmpty()) {
            val data = Bundle(d)
            data.putString("key", UUID.randomUUID().toString())   // names this reply: handed over twice, it is sent once
            val mutable = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0   // (the text is put in it)
            val send = PendingIntent.getService(c, room.hashCode(), Intent(c, NoticeReplyService::class.java).putExtras(data), mutable or PendingIntent.FLAG_UPDATE_CURRENT)
            b.addAction(
                NotificationCompat.Action.Builder(0, label, send)
                    .addRemoteInput(RemoteInput.Builder(TEXT).setLabel(d.getString("hint") ?: label).build())
                    .setSemanticAction(NotificationCompat.Action.SEMANTIC_ACTION_REPLY)
                    .setShowsUserInterface(false)
                    .setAllowGeneratedReplies(false)
                    .setAuthenticationRequired(true)   // on a locked phone, only its owner writes in my name (Android 12+)
                    .build(),
            )
        }
        return b
    }
}

/// A push from the server while the app is not on screen: a chat message is drawn here. (Firebase hands the same push to
/// its own plugin too, which wakes the ringing code for calls.) On screen, the app shows the message itself.
class NoticePushReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val x = intent.extras ?: return
        if (x.getString("kind") != "msg" || x.getString("said") == null || MainActivity.inFront) return
        // (only the texts of the message, not Firebase's own fields: they are kept with the Reply button)
        val d = Bundle()
        for (k in listOf("room", "id", "title", "who", "said", "reply", "hint", "until", "me", "channel", "failed")) x.getString(k)?.let { d.putString(k, it) }
        Notices.show(context, d)
    }
}

/// The Reply button: hands the text to the app (started without its screen when it is closed) and shows how it went.
class NoticeReplyService : Service() {
    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val d = intent?.extras
        val text = intent?.let { RemoteInput.getResultsFromIntent(it) }?.getCharSequence(Notices.TEXT)?.toString()?.trim()
        if (d == null || text.isNullOrEmpty()) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        Notices.start(this)
        AppEngine.start(this)
        Notices.reply(d, text) { ok, why ->
            if (ok) Notices.sent(this, d, text) else Notices.failed(this, d, text, why)
            stopSelf(startId)
        }
        return START_REDELIVER_INTENT   // (closed by Android in between: it is handed over again)
    }
}
