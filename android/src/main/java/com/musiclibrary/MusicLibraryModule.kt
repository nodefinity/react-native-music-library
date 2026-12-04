package com.musiclibrary

import com.facebook.react.bridge.Promise
import com.facebook.react.bridge.ReactApplicationContext
import com.facebook.react.bridge.ReadableMap
import com.facebook.react.module.annotations.ReactModule
import com.musiclibrary.albums.GetAlbumsQuery
import com.musiclibrary.artists.GetArtistsQuery
import com.musiclibrary.tracks.AudioMetadataExtractor
import com.musiclibrary.tracks.TrackMetadataLookup
import com.musiclibrary.tracks.TrackQuery
import com.musiclibrary.tracks.TrackQueryFilter
import com.musiclibrary.tracks.TrackSortPolicy
import com.musiclibrary.utils.DataConverter
import com.musiclibrary.utils.ModuleUtils
import com.musiclibrary.utils.ReadableMapMapper.toAlbumOptions
import com.musiclibrary.utils.ReadableMapMapper.toArtistOptions
import com.musiclibrary.utils.ReadableMapMapper.toTrackOptions
import com.musiclibrary.utils.TrackNotFoundException
import com.musiclibrary.utils.rejectQueryError
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

@ReactModule(name = MusicLibraryModule.NAME)
class MusicLibraryModule(reactContext: ReactApplicationContext) :
  NativeMusicLibrarySpec(reactContext) {

  private val ioExecutor: ExecutorService = Executors.newCachedThreadPool { runnable ->
    Thread(runnable, "MusicLibrary-IO").apply { isDaemon = true }
  }

  override fun getName(): String {
    return NAME
  }

  override fun invalidate() {
    super.invalidate()
    ioExecutor.shutdownNow()
  }

  override fun getTracksAsync(options: ReadableMap, promise: Promise) {
    val parsedOptions = try {
      options.toTrackOptions()
    } catch (e: Exception) {
      promise.rejectQueryError(e, "Failed to parse track options")
      return
    }

    runAuthorizedQuery(promise, "Failed to query tracks") {
      val result = TrackQuery.getPaginatedTracks(
        contentResolver = reactApplicationContext.contentResolver,
        options = parsedOptions,
      )
      DataConverter.paginatedResultToWritableMap(result, DataConverter::trackToWritableMap)
    }
  }

  override fun getTrackMetadataAsync(trackId: String, promise: Promise) {
    runAuthorizedQuery(promise, "Failed to get track metadata") {
      val source = TrackMetadataLookup.findTrack(reactApplicationContext.contentResolver, trackId)
        ?: throw TrackNotFoundException(trackId)
      val metadata = AudioMetadataExtractor.extract(reactApplicationContext, source)
      DataConverter.trackMetadataToWritableMap(metadata)
    }
  }

  override fun getTracksByAlbumAsync(albumId: String, promise: Promise) {
    runAuthorizedQuery(promise, "Failed to query tracks by album") {
      val tracks = TrackQuery.getTracks(
        contentResolver = reactApplicationContext.contentResolver,
        filter = TrackQueryFilter.Album(albumId),
        sortPolicy = TrackSortPolicy.AlbumTrackNumber,
      )
      DataConverter.listToWritableArray(tracks, DataConverter::trackToWritableMap)
    }
  }

  override fun getTracksByArtistAsync(artistId: String, options: ReadableMap, promise: Promise) {
    val parsedOptions = try {
      options.toTrackOptions()
    } catch (e: Exception) {
      promise.rejectQueryError(e, "Failed to parse track options")
      return
    }

    runAuthorizedQuery(promise, "Failed to query tracks by artist") {
      val result = TrackQuery.getPaginatedTracks(
        contentResolver = reactApplicationContext.contentResolver,
        filter = TrackQueryFilter.Artist(artistId),
        options = parsedOptions,
      )
      DataConverter.paginatedResultToWritableMap(result, DataConverter::trackToWritableMap)
    }
  }

  override fun getAlbumsAsync(options: ReadableMap, promise: Promise) {
    val parsedOptions = try {
      options.toAlbumOptions()
    } catch (e: Exception) {
      promise.rejectQueryError(e, "Failed to parse album options")
      return
    }

    runAuthorizedQuery(promise, "Failed to query albums") {
      val result = GetAlbumsQuery.getAlbums(
        contentResolver = reactApplicationContext.contentResolver,
        options = parsedOptions,
      )
      DataConverter.paginatedResultToWritableMap(result, DataConverter::albumToWritableMap)
    }
  }

  override fun getAlbumsByArtistAsync(artistId: String, promise: Promise) {
    runAuthorizedQuery(promise, "Failed to query albums by artist") {
      val albums = GetAlbumsQuery.getAlbumsByArtist(
        contentResolver = reactApplicationContext.contentResolver,
        artistId = artistId,
      )
      DataConverter.listToWritableArray(albums, DataConverter::albumToWritableMap)
    }
  }

  override fun getArtistsAsync(options: ReadableMap, promise: Promise) {
    val parsedOptions = try {
      options.toArtistOptions()
    } catch (e: Exception) {
      promise.rejectQueryError(e, "Failed to parse artist options")
      return
    }

    runAuthorizedQuery(promise, "Failed to query artists") {
      val result = GetArtistsQuery.getArtists(
        contentResolver = reactApplicationContext.contentResolver,
        options = parsedOptions,
      )
      DataConverter.paginatedResultToWritableMap(result, DataConverter::artistToWritableMap)
    }
  }

  private fun runAuthorizedQuery(
    promise: Promise,
    fallbackMessage: String,
    work: () -> Any?,
  ) {
    try {
      ioExecutor.execute {
        try {
          ModuleUtils.ensureAudioPermission(reactApplicationContext)
          promise.resolve(work())
        } catch (e: Throwable) {
          promise.rejectQueryError(e, fallbackMessage)
        }
      }
    } catch (e: RejectedExecutionException) {
      promise.rejectQueryError(e, fallbackMessage)
    }
  }

  companion object {
    const val NAME = "MusicLibrary"
  }
}
