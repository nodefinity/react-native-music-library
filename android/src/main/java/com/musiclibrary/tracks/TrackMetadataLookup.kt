package com.musiclibrary.tracks

import android.content.ContentResolver
import android.content.ContentUris
import android.database.Cursor
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import com.musiclibrary.models.TrackMetadata

internal data class TrackMetadataSource(
  val trackId: String,
  val contentUri: Uri,
  val filePath: String?,
  val displayName: String?,
  val mimeType: String?,
  val libraryMetadata: TrackMetadata,
)

internal object TrackMetadataLookup {
  fun findTrack(
    contentResolver: ContentResolver,
    trackId: String,
  ): TrackMetadataSource? {
    val id = trackId.toLongOrNull() ?: return null
    val contentUri = ContentUris.withAppendedId(
      MediaStore.Audio.Media.EXTERNAL_CONTENT_URI,
      id,
    )

    val projection = buildProjection()
    val cursor = contentResolver.query(
      contentUri,
      projection,
      null,
      null,
      null
    )

    cursor?.use { c ->
      if (c.moveToFirst()) {
        val displayName = c.getNullableString(MediaStore.Audio.Media.DISPLAY_NAME)
        val mimeType = c.getNullableString(MediaStore.Audio.Media.MIME_TYPE)
        val filePath = c.getNullableString(MediaStore.Audio.Media.DATA)
        val rawTrack = c.getPositiveInt(MediaStore.Audio.Media.TRACK)
        val parsedTrack = rawTrack?.let { if (it >= 1000) (it % 1000).takeIf { n -> n > 0 } else it }
        val parsedDiscFromTrack = rawTrack?.let { if (it >= 1000) it / 1000 else null }

        val durationMs = c.getPositiveLong(MediaStore.Audio.Media.DURATION)
        val libraryBitrateBps = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
          c.getPositiveLong(MediaStore.Audio.Media.BITRATE)
        } else {
          null
        }
        val libraryDisc = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
          c.getNullableString(MediaStore.Audio.Media.DISC_NUMBER)
            ?.let(AudioMetadataExtractor::parseLeadingInt)
            ?: parsedDiscFromTrack
        } else {
          parsedDiscFromTrack
        }

        val libraryMetadata = TrackMetadata(
          id = trackId,
          duration = durationMs?.let { it / 1000.0 },
          bitrate = libraryBitrateBps?.let { it / 1000L }?.takeIf { it > 0 },
          title = c.getNullableString(MediaStore.Audio.Media.TITLE),
          artist = c.getNullableString(MediaStore.Audio.Media.ARTIST),
          album = c.getNullableString(MediaStore.Audio.Media.ALBUM),
          year = c.getPositiveInt(MediaStore.Audio.Media.YEAR),
          genre = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            c.getNullableString(MediaStore.Audio.Media.GENRE)
          } else {
            null
          },
          track = parsedTrack,
          disc = libraryDisc,
          composer = c.getNullableString(MediaStore.Audio.Media.COMPOSER),
          albumArtist = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            c.getNullableString(MediaStore.Audio.Media.ALBUM_ARTIST)
          } else {
            null
          },
        )

        return TrackMetadataSource(
          trackId = trackId,
          contentUri = contentUri,
          filePath = filePath,
          displayName = displayName,
          mimeType = mimeType,
          libraryMetadata = libraryMetadata,
        )
      }
    }

    return null
  }

  private fun buildProjection(): Array<String> {
    val columns = mutableListOf(
      MediaStore.Audio.Media.DISPLAY_NAME,
      MediaStore.Audio.Media.MIME_TYPE,
      MediaStore.Audio.Media.DATA,
      MediaStore.Audio.Media.TITLE,
      MediaStore.Audio.Media.ARTIST,
      MediaStore.Audio.Media.ALBUM,
      MediaStore.Audio.Media.DURATION,
      MediaStore.Audio.Media.YEAR,
      MediaStore.Audio.Media.TRACK,
      MediaStore.Audio.Media.COMPOSER,
    )

    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
      columns.add(MediaStore.Audio.Media.ALBUM_ARTIST)
      columns.add(MediaStore.Audio.Media.GENRE)
      columns.add(MediaStore.Audio.Media.BITRATE)
      columns.add(MediaStore.Audio.Media.DISC_NUMBER)
    }

    return columns.toTypedArray()
  }

  private fun Cursor.getNullableString(columnName: String): String? {
    val index = getColumnIndex(columnName)
    if (index < 0 || isNull(index)) {
      return null
    }
    return AudioMetadataExtractor.nonEmpty(getString(index))
  }

  private fun Cursor.getPositiveInt(columnName: String): Int? {
    val index = getColumnIndex(columnName)
    if (index < 0 || isNull(index)) {
      return null
    }
    return getInt(index).takeIf { it > 0 }
  }

  private fun Cursor.getPositiveLong(columnName: String): Long? {
    val index = getColumnIndex(columnName)
    if (index < 0 || isNull(index)) {
      return null
    }
    return getLong(index).takeIf { it > 0L }
  }
}
