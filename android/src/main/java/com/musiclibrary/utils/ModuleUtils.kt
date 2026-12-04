package com.musiclibrary.utils

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.content.ContextCompat
import com.facebook.react.bridge.ReactApplicationContext

internal object ModuleUtils {
  fun ensureAudioPermission(context: ReactApplicationContext) {
    if (!hasAudioPermission(context)) {
      throw SecurityException(
        "Audio permission is required. Please grant audio/storage permission first."
      )
    }
  }

  private fun hasAudioPermission(context: ReactApplicationContext): Boolean {
    return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
      ContextCompat.checkSelfPermission(
        context, Manifest.permission.READ_MEDIA_AUDIO
      ) == PackageManager.PERMISSION_GRANTED
    } else {
      ContextCompat.checkSelfPermission(
        context, Manifest.permission.READ_EXTERNAL_STORAGE
      ) == PackageManager.PERMISSION_GRANTED
    }
  }
}
