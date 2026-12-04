package com.musiclibrary.albums

import android.content.ContentResolver
import android.database.Cursor
import android.provider.MediaStore
import com.musiclibrary.models.Album
import com.musiclibrary.models.AlbumOptions
import com.musiclibrary.models.PaginatedResult
import com.musiclibrary.models.SortOption
import com.musiclibrary.utils.moveToPageStart
import com.musiclibrary.utils.readCursorPage
import com.musiclibrary.utils.validatePageSize

object GetAlbumsQuery {
  fun getAlbums(
    contentResolver: ContentResolver,
    options: AlbumOptions,
  ): PaginatedResult<Album> {
    validatePageSize(options.first)

    val cursor = queryAlbums(
      contentResolver = contentResolver,
      selection = "${MediaStore.Audio.Albums.NUMBER_OF_SONGS} > 0",
      selectionArgs = null,
      sortOrder = buildAlbumSortOrder(options.sortBy),
    )

    val totalCount = cursor.count

    return cursor.use { c ->
      val columns = AlbumColumns.from(c)
      val foundAfter = moveToPageStart(
        after = options.after,
        moveToFirst = c::moveToFirst,
        currentId = { c.getLong(columns.id).toString() },
        moveToNext = c::moveToNext,
      )

      val page = readCursorPage(
        canReadFirst = foundAfter,
        maxItems = options.first,
        readItem = { readAlbum(c, columns) },
        moveToNext = c::moveToNext,
        isAfterLast = { c.isAfterLast },
      )

      PaginatedResult(
        items = page.items,
        hasNextPage = page.hasNextPage,
        endCursor = page.items.lastOrNull()?.id,
        totalCount = totalCount
      )
    }
  }

  fun getAlbumsByArtist(
    contentResolver: ContentResolver,
    artistId: String,
  ): List<Album> {
    val cursor = queryAlbums(
      contentResolver = contentResolver,
      selection = "${MediaStore.Audio.Albums.ARTIST_ID} = ? AND ${MediaStore.Audio.Albums.NUMBER_OF_SONGS} > 0",
      selectionArgs = arrayOf(artistId),
      sortOrder = "${MediaStore.Audio.Albums.ALBUM} ASC, ${MediaStore.Audio.Albums._ID} ASC",
    )

    return cursor.use { c ->
      val columns = AlbumColumns.from(c)
      val albums = mutableListOf<Album>()
      while (c.moveToNext()) {
        readAlbum(c, columns)?.let(albums::add)
      }
      albums
    }
  }

  internal fun buildAlbumSortOrder(sortBy: List<SortOption>): String {
    val options = sortBy.ifEmpty { listOf(SortOption("default", true)) }
    val descriptors = options.map { sortOption ->
      val column = when (sortOption.key.lowercase()) {
        "default" -> MediaStore.Audio.Albums.ALBUM
        "title" -> MediaStore.Audio.Albums.ALBUM
        "artist" -> MediaStore.Audio.Albums.ARTIST
        "trackcount" -> MediaStore.Audio.Albums.NUMBER_OF_SONGS
        "year" -> MediaStore.Audio.Albums.FIRST_YEAR
        else -> throw IllegalArgumentException("Unsupported SortKey for albums: ${sortOption.key}")
      }

      val order = if (sortOption.ascending) "ASC" else "DESC"
      "$column $order"
    }

    return (descriptors + "${MediaStore.Audio.Albums._ID} ASC").joinToString(", ")
  }

  private fun queryAlbums(
    contentResolver: ContentResolver,
    selection: String,
    selectionArgs: Array<String>?,
    sortOrder: String,
  ): Cursor {
    return contentResolver.query(
      MediaStore.Audio.Albums.EXTERNAL_CONTENT_URI,
      ALBUM_PROJECTION,
      selection,
      selectionArgs,
      sortOrder
    ) ?: throw RuntimeException("Failed to query MediaStore: cursor is null")
  }

  private fun readAlbum(cursor: Cursor, columns: AlbumColumns): Album? {
    return try {
      val id = cursor.getLong(columns.id)
      val albumTitle = cursor.getString(columns.album) ?: ""
      val artist = cursor.getString(columns.artist) ?: ""
      val trackCount = cursor.getInt(columns.trackCount)
      val firstYear = cursor.getInt(columns.firstYear)

      if (albumTitle.isEmpty() || trackCount == 0) {
        null
      } else {
        Album(
          id = id.toString(),
          title = albumTitle,
          artist = artist,
          artwork = "content://media/external/audio/albumart/$id",
          trackCount = trackCount,
          year = if (firstYear > 0) firstYear else null
        )
      }
    } catch (_: Exception) {
      null
    }
  }

  private data class AlbumColumns(
    val id: Int,
    val album: Int,
    val artist: Int,
    val trackCount: Int,
    val firstYear: Int,
  ) {
    companion object {
      fun from(cursor: Cursor): AlbumColumns {
        return AlbumColumns(
          id = cursor.getColumnIndexOrThrow(MediaStore.Audio.Albums._ID),
          album = cursor.getColumnIndexOrThrow(MediaStore.Audio.Albums.ALBUM),
          artist = cursor.getColumnIndexOrThrow(MediaStore.Audio.Albums.ARTIST),
          trackCount = cursor.getColumnIndexOrThrow(MediaStore.Audio.Albums.NUMBER_OF_SONGS),
          firstYear = cursor.getColumnIndexOrThrow(MediaStore.Audio.Albums.FIRST_YEAR),
        )
      }
    }
  }

  private val ALBUM_PROJECTION = arrayOf(
    MediaStore.Audio.Albums._ID,
    MediaStore.Audio.Albums.ALBUM,
    MediaStore.Audio.Albums.ARTIST,
    MediaStore.Audio.Albums.NUMBER_OF_SONGS,
    MediaStore.Audio.Albums.FIRST_YEAR,
  )
}
