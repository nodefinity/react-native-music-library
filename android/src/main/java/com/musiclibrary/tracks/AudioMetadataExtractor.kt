package com.musiclibrary.tracks

import android.content.Context
import com.musiclibrary.models.TrackMetadata
import java.io.File
import org.jaudiotagger.audio.AudioFileIO
import org.jaudiotagger.tag.FieldKey

internal object AudioMetadataExtractor {
  fun extract(context: Context, source: TrackMetadataSource): TrackMetadata {
    var temporaryFile: File? = null
    return try {
      val audioFileHandle = resolveReadableFile(context, source) { created ->
        temporaryFile = created
      } ?: return source.libraryMetadata

      val audioFile = AudioFileIO.read(audioFileHandle)
      val header = audioFile.audioHeader
      val tag = audioFile.tag

      val embedded = TrackMetadata(
        id = source.trackId,
        duration = header.trackLength.takeIf { it > 0 }?.toDouble(),
        bitrate = header.bitRateAsNumber.takeIf { it > 0L },
        sampleRate = header.sampleRateAsNumber.takeIf { it > 0 },
        channels = normalizeChannels(header.channels),
        format = nonEmpty(header.format),
        title = nonEmpty(tag?.getFirst(FieldKey.TITLE)),
        artist = nonEmpty(tag?.getFirst(FieldKey.ARTIST)),
        album = nonEmpty(tag?.getFirst(FieldKey.ALBUM)),
        year = parseLeadingInt(tag?.getFirst(FieldKey.YEAR)),
        genre = nonEmpty(tag?.getFirst(FieldKey.GENRE)),
        track = parseLeadingInt(tag?.getFirst(FieldKey.TRACK)),
        disc = parseLeadingInt(tag?.getFirst(FieldKey.DISC_NO)),
        composer = nonEmpty(tag?.getFirst(FieldKey.COMPOSER)),
        lyricist = nonEmpty(tag?.getFirst(FieldKey.LYRICIST)),
        lyrics = nonEmpty(tag?.getFirst(FieldKey.LYRICS)),
        albumArtist = nonEmpty(tag?.getFirst(FieldKey.ALBUM_ARTIST)),
        comment = nonEmpty(tag?.getFirst(FieldKey.COMMENT)),
      )

      mergeMetadata(source.libraryMetadata, embedded)
    } catch (_: Exception) {
      source.libraryMetadata
    } finally {
      temporaryFile?.delete()
    }
  }

  private fun resolveReadableFile(
    context: Context,
    source: TrackMetadataSource,
    onTemporaryFile: (File) -> Unit,
  ): File? {
    val directPath = source.filePath
    if (!directPath.isNullOrEmpty()) {
      val directFile = File(directPath)
      if (directFile.isFile && directFile.canRead()) {
        return directFile
      }
    }

    val input = context.contentResolver.openInputStream(source.contentUri) ?: return null
    val tempFile = File.createTempFile(
      "music-library-metadata-",
      fileSuffix(source.displayName, source.mimeType),
      context.cacheDir,
    )
    onTemporaryFile(tempFile)
    input.use { stream ->
      tempFile.outputStream().use { output -> stream.copyTo(output) }
    }
    return tempFile
  }

  internal fun mergeMetadata(
    library: TrackMetadata,
    embedded: TrackMetadata,
  ): TrackMetadata {
    return TrackMetadata(
      id = library.id,
      duration = library.duration ?: embedded.duration,
      bitrate = embedded.bitrate ?: library.bitrate,
      sampleRate = embedded.sampleRate ?: library.sampleRate,
      channels = embedded.channels ?: library.channels,
      format = embedded.format ?: library.format,
      title = library.title ?: embedded.title,
      artist = library.artist ?: embedded.artist,
      album = library.album ?: embedded.album,
      year = library.year ?: embedded.year,
      genre = library.genre ?: embedded.genre,
      track = library.track ?: embedded.track,
      disc = library.disc ?: embedded.disc,
      composer = library.composer ?: embedded.composer,
      lyricist = library.lyricist ?: embedded.lyricist,
      lyrics = library.lyrics ?: embedded.lyrics,
      albumArtist = library.albumArtist ?: embedded.albumArtist,
      comment = library.comment ?: embedded.comment,
    )
  }

  internal fun nonEmpty(value: String?): String? {
    if (value == null || value.isBlank()) {
      return null
    }
    return value
  }

  internal fun parseLeadingInt(value: String?): Int? {
    val leadingDigits = value
      ?.substringBefore('/')
      ?.trim()
      ?.takeWhile { it.isDigit() }
      ?.takeIf { it.isNotEmpty() }
      ?: return null

    return leadingDigits.toIntOrNull()?.takeIf { it > 0 }
  }

  internal fun normalizeChannels(value: String?): String? {
    val trimmed = value?.trim()?.takeIf { it.isNotEmpty() } ?: return null
    return when (trimmed.lowercase()) {
      "mono", "single channel" -> "1"
      "stereo", "joint stereo", "dual mono", "dual channel" -> "2"
      else -> trimmed
    }
  }

  internal fun fileSuffix(displayName: String?, mimeType: String?): String {
    val extension = displayName
      ?.substringAfterLast('.', missingDelimiterValue = "")
      ?.lowercase()
      ?.takeIf { it.matches(Regex("[a-z0-9]{1,10}")) }

    if (extension != null) {
      return ".$extension"
    }

    return when (mimeType?.lowercase()) {
      "audio/aac", "audio/aacp" -> ".aac"
      "audio/flac" -> ".flac"
      "audio/mp4", "audio/m4a", "audio/x-m4a" -> ".m4a"
      "audio/mpeg" -> ".mp3"
      "audio/ogg" -> ".ogg"
      "audio/wav", "audio/x-wav" -> ".wav"
      else -> ".audio"
    }
  }
}
