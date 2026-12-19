package com.talkbie.app

import android.app.PictureInPictureParams
import android.content.Context
import android.content.res.Configuration
import android.os.Build
import android.os.PowerManager
import android.util.Rational
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /// held during a voice call: the screen goes dark when the phone is at the ear (lib/services/call_screen.dart)
    private var ear: PowerManager.WakeLock? = null

    /// a video call is on: leaving the app shrinks it into a small window over other apps (picture in picture)
    private var pipAllowed = false
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val ch = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "talkbie/call_screen")
        channel = ch
        ch.setMethodCallHandler { call, result ->
            when (call.method) {
                "pip" -> setPip(call.argument<Boolean>("on") == true)
                "set" -> {
                    setNear(call.argument<Boolean>("near") == true)
                    setAwake(call.argument<Boolean>("awake") == true)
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
        ScreenShareService.stop(this)
        super.onDestroy()
    }
}
