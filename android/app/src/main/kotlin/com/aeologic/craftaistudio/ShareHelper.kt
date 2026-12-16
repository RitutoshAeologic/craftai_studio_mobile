package com.aeologic.craftaistudio

import android.app.Activity
import android.content.ClipData
import android.content.Intent
import android.content.pm.PackageManager
import androidx.core.content.FileProvider
import java.io.File

/**
 * Hands a creation to another app: straight to WhatsApp, Instagram or
 * Facebook, or Android's share sheet ("more").
 */
object ShareHelper {
    private val apps = mapOf(
        "whatsapp" to listOf("com.whatsapp", "com.whatsapp.w4b"),
        "instagram" to listOf("com.instagram.android", "com.instagram.lite"),
        "facebook" to listOf("com.facebook.katana", "com.facebook.lite"),
    )

    /** Returns "ok", or "missing" if the chosen app isn't installed. */
    fun share(activity: Activity, path: String, mime: String, target: String?): String {
        val pkg = apps[target]?.firstOrNull { installed(activity, it) }
        if (target != null && target in apps && pkg == null) return "missing"
        val src = File(path)
        val dir = File(activity.cacheDir, "share").apply { mkdirs() }
        dir.listFiles()?.forEach { it.delete() }
        val copy = File(dir, src.name)
        src.copyTo(copy, overwrite = true)
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.share", copy)
        val send = Intent(Intent.ACTION_SEND).apply {
            type = mime
            putExtra(Intent.EXTRA_STREAM, uri)
            clipData = ClipData.newRawUri("", uri)
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        }
        if (pkg != null) {
            send.setPackage(pkg)
            activity.startActivity(send)
        } else {
            activity.startActivity(Intent.createChooser(send, null))
        }
        return "ok"
    }

    private fun installed(activity: Activity, pkg: String) = try {
        activity.packageManager.getPackageInfo(pkg, 0)
        true
    } catch (_: PackageManager.NameNotFoundException) {
        false
    }
}
