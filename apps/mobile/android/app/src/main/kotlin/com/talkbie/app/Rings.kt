package com.talkbie.app

import android.app.Activity
import android.app.Notification
import android.app.NotificationManager
import android.content.Context
import android.content.ContextWrapper
import android.graphics.drawable.Drawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.AttributeSet
import android.view.View
import android.widget.TextView
import de.hdodenhof.circleimageview.CircleImageView

/// Who calls, on what the ringing plugin shows (flutter_callkit_incoming; lib/services/oc_ring.dart): it has the name, but
/// shows no picture at all when there is no photo, or until it has downloaded it. Here: the photo the phone has, else the
/// initials on their colours.
object Rings {
    /// the plugin's names for what its page gets
    private const val DATA = "EXTRA_CALLKIT_INCOMING_DATA"
    private const val NAME = "EXTRA_CALLKIT_NAME_CALLER"
    private const val PHOTO = "EXTRA_CALLKIT_AVATAR"
    private const val MORE = "EXTRA_CALLKIT_EXTRA"

    /// [said]: "Incoming voice call"
    class Caller(val name: String, val photo: String?, val tint: String?, val said: String?)

    /// the call the ringing page [c] belongs to is about
    fun on(c: Context): Caller? {
        var x: Context? = c
        while (x is ContextWrapper && x !is Activity) x = x.baseContext
        val d = (x as? Activity)?.intent?.getBundleExtra(DATA) ?: return null
        @Suppress("DEPRECATION")
        val more = d.getSerializable(MORE) as? Map<*, *>
        return Caller(d.getString(NAME).orEmpty(), d.getString(PHOTO)?.ifEmpty { null }, more?.get("tint") as? String, more?.get("said") as? String)
    }

    /// The small notice of a call (the phone is in use) gets the same picture, as soon as the plugin has put it up.
    fun picture(c: Context, d: Bundle) {
        val call = d.getString("id") ?: return
        val name = d.getString("name") ?: d.getString("title") ?: return
        val photo = d.getString("pic")
        val id = uuidOf(call).hashCode()   // (the plugin's number for it)
        val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val main = Handler(Looper.getMainLooper())
        Faces.fetch(c, listOf(photo)) {
            var looks = 60   // (15 s: a phone fast asleep starts the ringing code slowly)
            fun look() {
                val n = nm.activeNotifications.firstOrNull { it.id == id }?.notification
                if (n != null) {
                    runCatching { nm.notify(id, with(c, n, Faces.of(c, photo, d.getString("tint"), name))) }
                    return
                }
                if (--looks == 0) return
                main.postDelayed(::look, 250)
            }
            look()
        }
    }

    private fun with(c: Context, n: Notification, face: android.graphics.Bitmap): Notification {
        // (Android 14 and later draw a call's notice themselves; before, the plugin draws its own)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) return Notification.Builder.recoverBuilder(c, n).setLargeIcon(face).build()
        val at = c.resources.getIdentifier("ivAvatar", "id", c.packageName)
        @Suppress("DEPRECATION")
        for (v in listOfNotNull(n.contentView, n.bigContentView, n.headsUpContentView)) {
            v.setImageViewBitmap(at, face)
            v.setViewVisibility(at, View.VISIBLE)
        }
        return n
    }

    /// a call's id as the plugin has it (OcRing.uuidOf)
    fun uuidOf(call: String): String {
        val h = call.lowercase().padEnd(32, '0').take(32)
        return "${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-${h.substring(16, 20)}-${h.substring(20)}"
    }
}

/// The caller's picture on the ringing page: always there. The plugin's own tries (its grey drawing, hiding it) are passed
/// over.
class RingFace @JvmOverloads constructor(context: Context, attrs: AttributeSet? = null) : CircleImageView(context, attrs) {
    private var mine = false

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        val who = Rings.on(context) ?: return
        draw(who)
        Faces.fetch(context.applicationContext, listOf(who.photo), Faces.BIG) { if (isAttachedToWindow) draw(who) }
    }

    private fun draw(who: Rings.Caller) {
        mine = true
        setImageBitmap(Faces.of(context, who.photo, who.tint, who.name, Faces.BIG))
        mine = false
        contentDescription = who.name
    }

    override fun setImageDrawable(drawable: Drawable?) {
        if (mine) super.setImageDrawable(drawable)
    }

    override fun setVisibility(visibility: Int) = super.setVisibility(VISIBLE)
}

/// "Incoming voice call", under the name
class RingLine @JvmOverloads constructor(context: Context, attrs: AttributeSet? = null) : TextView(context, attrs) {
    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        text = Rings.on(context)?.said
    }
}
