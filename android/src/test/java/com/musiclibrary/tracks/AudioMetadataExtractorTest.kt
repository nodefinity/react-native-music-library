package com.musiclibrary.tracks

import com.musiclibrary.models.TrackMetadata
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class AudioMetadataExtractorTest {
  @Test
  fun `temporary metadata resource preserves safe display-name extension`() {
    assertEquals(
      ".flac",
      AudioMetadataExtractor.fileSuffix("Track.FLAC", "audio/mpeg"),
    )
  }

  @Test
  fun `mime type supplies extension when display name has none`() {
    assertEquals(
      ".mp3",
      AudioMetadataExtractor.fileSuffix("Track", "audio/mpeg"),
    )
  }

  @Test
  fun `unknown resource type receives neutral suffix`() {
    assertEquals(
      ".audio",
      AudioMetadataExtractor.fileSuffix(null, null),
    )
  }

  @Test
  fun `blank tag values normalize to null`() {
    assertNull(AudioMetadataExtractor.nonEmpty(null))
    assertNull(AudioMetadataExtractor.nonEmpty(""))
    assertNull(AudioMetadataExtractor.nonEmpty("   "))
    assertEquals("Title", AudioMetadataExtractor.nonEmpty("Title"))
  }

  @Test
  fun `leading integer parser handles track fractions and ISO dates`() {
    assertEquals(3, AudioMetadataExtractor.parseLeadingInt("3/12"))
    assertEquals(1, AudioMetadataExtractor.parseLeadingInt(" 1 / 2 "))
    assertEquals(2023, AudioMetadataExtractor.parseLeadingInt("2023-05-01"))
    assertNull(AudioMetadataExtractor.parseLeadingInt("0"))
    assertNull(AudioMetadataExtractor.parseLeadingInt("unknown"))
  }

  @Test
  fun `channel labels normalize to numeric channel counts`() {
    assertEquals("1", AudioMetadataExtractor.normalizeChannels("Mono"))
    assertEquals("2", AudioMetadataExtractor.normalizeChannels("Stereo"))
    assertEquals("2", AudioMetadataExtractor.normalizeChannels("Joint Stereo"))
    assertEquals("6", AudioMetadataExtractor.normalizeChannels("6"))
    assertNull(AudioMetadataExtractor.normalizeChannels("  "))
  }

  @Test
  fun `merged metadata prefers library catalog baseline and fills gaps from embedded tags`() {
    val library = TrackMetadata(
      id = "42",
      duration = 183.45,
      bitrate = 256L,
      title = "Catalog Title",
      artist = "Catalog Artist",
      album = "Catalog Album",
      year = 2024,
      track = 2,
    )
    val embedded = TrackMetadata(
      id = "42",
      duration = 183.0,
      bitrate = 320L,
      sampleRate = 44100,
      channels = "2",
      format = "MP3",
      title = "Embedded Title",
      genre = "Jazz",
      disc = 1,
      lyrics = "[00:01.00]Hello",
      comment = "Remastered",
    )

    val merged = AudioMetadataExtractor.mergeMetadata(library, embedded)

    assertEquals("42", merged.id)
    assertEquals(183.45, merged.duration!!, 0.0001)
    assertEquals(320L, merged.bitrate)
    assertEquals(44100, merged.sampleRate)
    assertEquals("2", merged.channels)
    assertEquals("MP3", merged.format)
    assertEquals("Catalog Title", merged.title)
    assertEquals("Catalog Artist", merged.artist)
    assertEquals("Catalog Album", merged.album)
    assertEquals(2024, merged.year)
    assertEquals("Jazz", merged.genre)
    assertEquals(2, merged.track)
    assertEquals(1, merged.disc)
    assertEquals("[00:01.00]Hello", merged.lyrics)
    assertEquals("Remastered", merged.comment)
  }
}
