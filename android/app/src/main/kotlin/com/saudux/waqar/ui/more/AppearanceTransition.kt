package com.saudux.waqar.ui.more

import android.app.Activity
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.view.PixelCopy
import android.view.View
import android.view.ViewGroup
import android.view.animation.PathInterpolator
import android.widget.ImageView

/**
 * «تلاشي هادئ» (D231, replaces D174): a picture of the app as it was is laid over everything and the new
 * look is applied under it; then the picture simply fades away (about 380 ms, eased). Nothing moves or
 * scales, so the two looks cross softly without weight.
 */
internal fun changeLook(activity: Activity?, apply: () -> Unit) {
    val root = activity?.window?.decorView as? ViewGroup
    if (root == null || !motionAllowed || !root.isLaidOut) return apply()
    val bitmap = Bitmap.createBitmap(root.width, root.height, Bitmap.Config.ARGB_8888)
    val copied = PixelCopy.OnPixelCopyFinishedListener { result ->
        if (result != PixelCopy.SUCCESS) apply()
        else {
            val picture = ImageView(activity).apply { setImageBitmap(bitmap); importantForAccessibility = View.IMPORTANT_FOR_ACCESSIBILITY_NO }
            root.addView(picture, ViewGroup.LayoutParams(ViewGroup.LayoutParams.MATCH_PARENT, ViewGroup.LayoutParams.MATCH_PARENT))
            apply()
            // The new look is drawn on the next frame; the motion starts only after it.
            root.postOnAnimation { root.postOnAnimation { animate(picture) } }
        }
    }
    // Throws when the window has nothing on screen to copy.
    runCatching { PixelCopy.request(activity.window, bitmap, copied, Handler(Looper.getMainLooper())) }.onFailure { apply() }
}

private fun animate(picture: View) {
    picture.animate().alpha(0f).setDuration(380).setInterpolator(PathInterpolator(0.25f, 0.1f, 0.25f, 1f))
        .withEndAction { (picture.parent as? ViewGroup)?.removeView(picture) }.start()
}
