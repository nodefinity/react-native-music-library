import Foundation
import MediaPlayer

internal enum GetAlbumsQuery {
  private struct AlbumRecord {
    let id: String
    let numericId: MPMediaEntityPersistentID
    let title: String
    let artist: String
    let trackCount: Int
    let year: Int?
    let representative: MPMediaItem
  }

  static func getAlbums(options: AlbumOptions) throws -> PaginatedResult<Album> {
    let query = MPMediaQuery.albums()
    var records = (query.collections ?? []).compactMap { buildRecord($0) }

    applySortBy(options.sortBy, to: &records)

    let page = try paginateById(
      records,
      first: options.first,
      after: options.after,
      id: { $0.id }
    )
    let albums = page.items.map { buildAlbum(from: $0) }

    return PaginatedResult<Album>(
      items: albums,
      hasNextPage: page.hasNextPage,
      endCursor: page.endCursor,
      totalCount: records.count
    )
  }

  static func getAlbumsByArtist(artistId: String) -> [Album] {
    guard let numericId = UInt64(artistId) else {
      return []
    }

    let query = MPMediaQuery.albums()
    let artistPredicate = MPMediaPropertyPredicate(
      value: NSNumber(value: numericId),
      forProperty: MPMediaItemPropertyArtistPersistentID
    )
    query.filterPredicates = Set([artistPredicate])

    guard let collections = query.collections else {
      return []
    }

    var records = collections.compactMap { buildRecord($0) }
    records.sort { lhs, rhs in
      if let titleOrder = SortComparison.compareStrings(lhs.title, rhs.title, ascending: true) {
        return titleOrder
      }
      return lhs.numericId < rhs.numericId
    }

    return records.map { buildAlbum(from: $0) }
  }

  // MARK: - Helpers

  private static func buildRecord(_ collection: MPMediaItemCollection) -> AlbumRecord? {
    guard let representative = collection.representativeItem else { return nil }
    let albumId = representative.albumPersistentID
    let title = representative.albumTitle ?? ""
    guard !title.isEmpty else { return nil }

    let artist = representative.albumArtist ?? representative.artist ?? ""
    let trackCount = collection.count
    let year = representative.releaseDate.map { Calendar.current.component(.year, from: $0) }

    return AlbumRecord(
      id: "\(albumId)",
      numericId: albumId,
      title: title,
      artist: artist,
      trackCount: trackCount,
      year: year,
      representative: representative
    )
  }

  private static func buildAlbum(from record: AlbumRecord) -> Album {
    let artwork: String? = MusicLibraryArtworkProvider.hasArtwork(for: record.representative)
      ? "artwork://album/\(record.numericId)"
      : nil

    return Album(
      id: record.id,
      title: record.title,
      artist: record.artist,
      artwork: artwork,
      trackCount: record.trackCount,
      year: record.year
    )
  }

  private static func applySortBy(_ sortBy: [SortOption], to records: inout [AlbumRecord]) {
    let options = sortBy.isEmpty ? [SortOption(key: "default", ascending: true)] : sortBy
    records.sort { lhs, rhs in
      for option in options {
        if let result = compare(lhs, rhs, by: option) {
          return result
        }
      }

      return lhs.numericId < rhs.numericId
    }
  }

  private static func compare(_ lhs: AlbumRecord, _ rhs: AlbumRecord, by option: SortOption) -> Bool? {
    switch option.key.lowercased() {
    case "default", "title":
      return SortComparison.compareStrings(lhs.title, rhs.title, ascending: option.ascending)
    case "artist":
      return SortComparison.compareStrings(lhs.artist, rhs.artist, ascending: option.ascending)
    case "trackcount":
      return SortComparison.compare(lhs.trackCount, rhs.trackCount, ascending: option.ascending)
    case "year":
      return SortComparison.compare(lhs.year ?? 0, rhs.year ?? 0, ascending: option.ascending)
    default:
      return nil
    }
  }
}
