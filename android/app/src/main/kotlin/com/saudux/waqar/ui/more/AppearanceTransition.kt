package com.saudux.waqar.ui.more

import android.animation.Keyframe
import android.animation.ObjectAnimator
import android.animation.PropertyValuesHolder
import android.app.Activity
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.view.PixelCopy
import android.view.View
import android.view.ViewGroup
import android.view.animation.PathInterpolator
import android.widget.ImageView
import androidx.core.animation.doOnEnd

/**
 * «عمق» (D174): a picture of the app as it was is laid over everything and the new look is applied
 * under it; then the picture steps back and fades out early, while the app in its new colours settles
 * from a little closer. The two looks never show together as a double image.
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
            root.postOnAnimation { root.postOnAnimation { animate(picture, root.findViewById<ViewGroup>(android.R.id.content).getChildAt(0)) } }
        }
    }
    // Throws when the window has nothing on screen to copy.
    runCatching { PixelCopy.request(activity.window, bitmap, copied, Handler(Looper.getMainLooper())) }.onFailure { apply() }
}

private fun animate(picture: View, app: View) {
    ObjectAnimator.ofPropertyValuesHolder(
        app, PropertyValuesHolder.ofFloat(View.SCALE_X, 1.04f, 1f), PropertyValuesHolder.ofFloat(View.SCALE_Y, 1.04f, 1f),
    ).apply { duration = 560; interpolator = PathInterpolator(0f, 0f, 0.58f, 1f) }.start()

    // Nearly gone by 40% of the way.
    fun steps(middle: Float, end: Float) = arrayOf(Keyframe.ofFloat(0f, 1f), Keyframe.ofFloat(0.4f, middle), Keyframe.ofFloat(1f, end))
    ObjectAnimator.ofPropertyValuesHolder(
        picture, PropertyValuesHolder.ofKeyframe(View.ALPHA, *steps(0.12f, 0f)),
        PropertyValuesHolder.ofKeyframe(View.SCALE_X, *steps(0.955f, 0.92f)), PropertyValuesHolder.ofKeyframe(View.SCALE_Y, *steps(0.955f, 0.92f)),
    ).apply { duration = 420; doOnEnd { (picture.parent as? ViewGroup)?.removeView(picture) } }.start()
}
