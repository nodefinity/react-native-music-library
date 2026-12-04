import Foundation
import React
import MediaPlayer

internal enum MediaPlayerQueue {
  static let shared = DispatchQueue(
    label: "com.nodefinity.musiclibrary.mediaplayer",
    qos: .userInitiated
  )
}

internal enum MusicLibraryError: LocalizedError {
  case permissionDenied
  case trackNotFound(String)
  case invalidCursor(String)
  case cursorNotFound(String)
  case invalidPageSize(Int)

  var code: String {
    switch self {
    case .permissionDenied:
      return "PERMISSION_DENIED"
    case .trackNotFound:
      return "TRACK_NOT_FOUND"
    case .invalidCursor:
      return "INVALID_CURSOR"
    case .cursorNotFound:
      return "CURSOR_NOT_FOUND"
    case .invalidPageSize:
      return "INVALID_PAGE_SIZE"
    }
  }

  var errorDescription: String? {
    switch self {
    case .permissionDenied:
      return "Audio permission is required. Please grant media library permission first."
    case .trackNotFound(let trackId):
      return "Track with id \(trackId) not found"
    case .invalidCursor(let cursor):
      return "Cursor must be a positive decimal ID: \(cursor)"
    case .cursorNotFound(let cursor):
      return "Cursor is not present in the current query result: \(cursor)"
    case .invalidPageSize(let first):
      return "Page size must be between 1 and 1000: \(first)"
    }
  }
}

@objc(MusicLibraryImpl)
public class MusicLibraryImpl: NSObject {

  @objc
  public func getTracksAsync(
    first: Int,
    after: String?,
    sortBy: NSArray,
    directory: String?,
    resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    let options = TrackOptions(after: after, first: first, sortBy: sortBy, directory: directory)
    MediaPlayerQueue.shared.async {
      do {
        try Self.ensureAuthorized()
        let result = try TrackQuery.getPaginatedTracks(options: options)
        resolve(result.toDictionary())
      } catch {
        Self.rejectError(error, fallbackCode: "QUERY_ERROR", fallbackMessage: "Failed to query tracks", reject: reject)
      }
    }
  }

  @objc
  public func getTrackMetadataAsync(
    _ trackId: String,
    resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    MediaPlayerQueue.shared.async {
      let snapshot: TrackMetadataSnapshot
      do {
        try Self.ensureAuthorized()
        guard let item = TrackLibraryItemLookup.findTrack(trackId: trackId) else {
          throw MusicLibraryError.trackNotFound(trackId)
        }
        snapshot = TrackMetadataExtractor.snapshot(trackId: trackId, from: item)
      } catch {
        Self.rejectError(error, fallbackCode: "QUERY_ERROR", fallbackMessage: "Failed to get track metadata", reject: reject)
        return
      }

      Task.detached(priority: .userInitiated) {
        let metadata = await TrackMetadataExtractor.enrich(snapshot: snapshot)
        resolve(metadata.toDictionary())
      }
    }
  }

  @objc
  public func getTracksByAlbumAsync(
    _ albumId: String,
    resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    MediaPlayerQueue.shared.async {
      do {
        try Self.ensureAuthorized()
        let tracks = TrackQuery.getTracks(filter: .album(albumId), sortPolicy: .albumTrackNumber)
        resolve(tracks.map { $0.toDictionary() })
      } catch {
        Self.rejectError(error, fallbackCode: "QUERY_ERROR", fallbackMessage: "Failed to query tracks by album", reject: reject)
      }
    }
  }

  @objc
  public func getTracksByArtistAsync(
    _ artistId: String,
    first: Int,
    after: String?,
    sortBy: NSArray,
    directory: String?,
    resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    let options = TrackOptions(after: after, first: first, sortBy: sortBy, directory: directory)
    MediaPlayerQueue.shared.async {
      do {
        try Self.ensureAuthorized()
        let result = try TrackQuery.getPaginatedTracks(filter: .artist(artistId), options: options)
        resolve(result.toDictionary())
      } catch {
        Self.rejectError(error, fallbackCode: "QUERY_ERROR", fallbackMessage: "Failed to query tracks by artist", reject: reject)
      }
    }
  }

  @objc
  public func getAlbumsAsync(
    first: Int,
    after: String?,
    sortBy: NSArray,
    resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    let options = AlbumOptions(after: after, first: first, sortBy: sortBy)
    MediaPlayerQueue.shared.async {
      do {
        try Self.ensureAuthorized()
        let result = try GetAlbumsQuery.getAlbums(options: options)
        resolve(result.toDictionary())
      } catch {
        Self.rejectError(error, fallbackCode: "QUERY_ERROR", fallbackMessage: "Failed to query albums", reject: reject)
      }
    }
  }

  @objc
  public func getAlbumsByArtistAsync(
    _ artistId: String,
    resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    MediaPlayerQueue.shared.async {
      do {
        try Self.ensureAuthorized()
        let albums = GetAlbumsQuery.getAlbumsByArtist(artistId: artistId)
        resolve(albums.map { $0.toDictionary() })
      } catch {
        Self.rejectError(error, fallbackCode: "QUERY_ERROR", fallbackMessage: "Failed to query albums by artist", reject: reject)
      }
    }
  }

  @objc
  public func getArtistsAsync(
    first: Int,
    after: String?,
    sortBy: NSArray,
    resolve: @escaping RCTPromiseResolveBlock,
    reject: @escaping RCTPromiseRejectBlock
  ) {
    let options = ArtistOptions(after: after, first: first, sortBy: sortBy)
    MediaPlayerQueue.shared.async {
      do {
        try Self.ensureAuthorized()
        let result = try GetArtistsQuery.getArtists(options: options)
        resolve(result.toDictionary())
      } catch {
        Self.rejectError(error, fallbackCode: "QUERY_ERROR", fallbackMessage: "Failed to query artists", reject: reject)
      }
    }
  }

  private static func ensureAuthorized() throws {
    guard MPMediaLibrary.authorizationStatus() == .authorized else {
      throw MusicLibraryError.permissionDenied
    }
  }

  private static func rejectError(_ error: Error, fallbackCode: String, fallbackMessage: String, reject: RCTPromiseRejectBlock) {
    if let musicLibraryError = error as? MusicLibraryError {
      reject(musicLibraryError.code, musicLibraryError.localizedDescription, musicLibraryError)
      return
    }

    reject(fallbackCode, "\(fallbackMessage): \(error.localizedDescription)", error)
  }
}
