package com.talkbie.app

import android.app.PictureInPictureParams
import android.content.Context
import android.content.Intent
import android.content.res.Configuration
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.util.Rational
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragment
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// (a FragmentActivity: the fingerprint / face dialog of app lock needs one)
class MainActivity : FlutterFragmentActivity() {
    /// app lock is on: no picture of the chats in the list of recent apps (lib/services/phone_lock.dart)
    private var hideInRecents = false

    /// a view-once photo is open: no screenshot, no recording
    private var secure = false

    /// held during a voice call: the screen goes dark when the phone is at the ear (lib/services/call_screen.dart)
    private var ear: PowerManager.WakeLock? = null

    /// a video call is on: leaving the app shrinks it into a small window over other apps (picture in picture)
    private var pipAllowed = false
    private var channel: MethodChannel? = null

    // a reply from a notification may have started the app without its screen: this is that same app (Notices.kt)
    override fun provideFlutterEngine(context: Context): FlutterEngine? = AppEngine.forScreen()

    // The screen goes for good (TalkBie swiped away). In a call the app runs on without it, and the call with it; the
    // notice (CallService) brings the screen back. (Flutter asks the fragment right after this whether to destroy it.)
    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        val keep = CallService.on
        fragment()?.arguments?.putBoolean(DESTROY_ENGINE, !keep)
        AppEngine.screenClosed(flutterEngine, keep)
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private var shown: FlutterFragment? = null
    private fun fragment() = shown ?: supportFragmentManager.fragments.firstNotNullOfOrNull { it as? FlutterFragment }

    override fun createFlutterFragment(): FlutterFragment = super.createFlutterFragment().also { shown = it }

    override fun onCreate(savedInstanceState: Bundle?) {
        Notices.start(this)
        // (opened again from the list of recent apps, Android repeats the old tap: not a new one)
        if (savedInstanceState == null && intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) tapped(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        tapped(intent)
    }

    /// a message notification was tapped: its chat opens. Or something was shared from another app (Shares.kt).
    private fun tapped(intent: Intent) {
        Shares.offered(intent)
        // (one the system showed by itself — an invitation, a missed call — has what the server sent as its extras)
        val shown = intent.hasExtra("google.message_id") && intent.getStringExtra("kind") in setOf("msg", "invite", "request", "missedCall")
        val room = intent.getStringExtra(Notices.ROOM) ?: (if (shown) intent.getStringExtra("room") else null) ?: return
        intent.removeExtra(Notices.ROOM)
        intent.removeExtra("room")
        Notices.open(room)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        AppEngine.screenOpened(this, flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "talkbie/call_screen")
        channel = ch
        CallService.onHangUp = { ch.invokeMethod("hangUp", null) }
        // back in a call that went on without a screen: this one does what was asked of the last one
        if (!CallService.on) asked = Asked()
        if (asked.near) setNear(true)
        if (asked.awake) setAwake(true)
        if (asked.pip) setPip(true)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "talkbie/app_lock").setMethodCallHandler { call, result ->
            if (call.method == "secure") {
                secure = call.arguments == true
                if (secure) window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                else window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                return@setMethodCallHandler result.success(null)
            }
            if (call.method != "hideInRecents") return@setMethodCallHandler result.notImplemented()
            hideInRecents = call.arguments == true
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) setRecentsScreenshotEnabled(!hideInRecents)
            result.success(null)
        }
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "pip" -> {
                    asked = asked.copy(pip = call.argument<Boolean>("on") == true)
                    setPip(asked.pip)
                }
                "set" -> {
                    asked = asked.copy(near = call.argument<Boolean>("near") == true, awake = call.argument<Boolean>("awake") == true)
                    setNear(asked.near)
                    setAwake(asked.awake)
                }
                // I'm in a call: it goes on when I leave the app (CallService)
                "callNotice" ->
                    if (call.argument<Boolean>("on") == true) {
                        CallService.show(
                            applicationContext,
                            CallService.Words(
                                name = call.argument<String>("name") ?: "",
                                text = call.argument<String>("text") ?: "",
                                channel = call.argument<String>("channel") ?: "TalkBie",
                                since = call.argument<Number>("since")?.toLong() ?: 0L,
                            ),
                        )
                    } else {
                        CallService.stop(applicationContext)
                    }
                // the notice Android needs while the screen is shared (ScreenShareService)
                "shareNotice" ->
                    if (call.argument<Boolean>("on") == true) {
                        // answered once the notice runs (or after 2 s, so a call never hangs on it)
                        var answered = false
                        val answer = {
                            if (!answered) {
                                answered = true
                                result.success(null)
                            }
                        }
                        android.os.Handler(mainLooper).postDelayed({ answer() }, 2000)
                        ScreenShareService.start(this, call.argument<String>("title") ?: "", call.argument<String>("text") ?: "") { answer() }
                        return@setMethodCallHandler
                    } else {
                        ScreenShareService.stop(this)
                    }
                else -> return@setMethodCallHandler result.notImplemented()
            }
            result.success(null)
        }
    }

    // Before Android 13 the only way is to forbid screenshots; only while leaving, so they still work inside the app.
    // (not for a video call, which goes on in its small window)
    override fun onPause() {
        inFront = false
        if (hideInRecents && !pipAllowed && Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        inFront = true
        CallService.again(applicationContext)
        if (!secure && Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
    }

    private fun setNear(on: Boolean) {
        if (on) {
            if (ear?.isHeld == true) return
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (!pm.isWakeLockLevelSupported(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK)) return
            // (a long call is fine: it is let go when the call ends; the time limit is only a safety net)
            ear = pm.newWakeLock(PowerManager.PROXIMITY_SCREEN_OFF_WAKE_LOCK, "talkbie:call").apply {
                setReferenceCounted(false)
                acquire(4 * 60 * 60 * 1000L)
            }
        } else {
            // the screen lights up again as soon as the phone leaves the ear
            ear?.let { if (it.isHeld) it.release(PowerManager.RELEASE_FLAG_WAIT_FOR_NO_PROXIMITY) }
            ear = null
        }
    }

    private fun pipParams(): PictureInPictureParams? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        val b = PictureInPictureParams.Builder().setAspectRatio(Rational(9, 16))
        // Android 12+: it shrinks by itself when I leave the app (no flash of the home screen)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) b.setAutoEnterEnabled(pipAllowed).setSeamlessResizeEnabled(true)
        return b.build()
    }

    private fun setPip(on: Boolean) {
        pipAllowed = on
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        pipParams()?.let { setPictureInPictureParams(it) }
        // the call ended while small: the window goes away instead of showing the rest of the app
        if (!on && isInPictureInPictureMode) moveTaskToBack(true)
    }

    // older Androids: leaving the app (Home, another app) shrinks the call
    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        if (pipAllowed && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            pipParams()?.let { enterPictureInPictureMode(it) }
        }
    }

    // the call screen shows only the picture while small (lib/services/call_screen.dart `small`)
    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        channel?.invokeMethod("small", isInPictureInPictureMode)
    }

    private fun setAwake(on: Boolean) {
        if (on) window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        else window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
    }

    override fun onDestroy() {
        setNear(false)
        // (Flutter's side has said by now whether a call goes on without the screen: cleanUpFlutterEngine)
        super.onDestroy()
        if (!CallService.on) ScreenShareService.stop(this)
    }

    /// what the call asked of the phone's screen, kept when one screen goes and the next one comes
    private data class Asked(val near: Boolean = false, val awake: Boolean = false, val pip: Boolean = false)

    companion object {
        private var asked = Asked()

        /// FlutterFragment.ARG_DESTROY_ENGINE_WITH_FRAGMENT (hidden from us)
        private const val DESTROY_ENGINE = "destroy_engine_with_fragment"

        /// the app is on screen: it shows new messages itself, no notification
        var inFront = false
            private set
    }
}
