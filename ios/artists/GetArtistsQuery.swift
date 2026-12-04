import Foundation
import MediaPlayer

internal enum GetArtistsQuery {
  static func getArtists(options: ArtistOptions) throws -> PaginatedResult<Artist> {
    let artistQuery = MPMediaQuery.artists()
    var artists = (artistQuery.collections ?? []).compactMap { buildArtist($0) }

    applySortBy(options.sortBy, to: &artists)

    let page = try paginateById(
      artists,
      first: options.first,
      after: options.after,
      id: { $0.id }
    )

    return PaginatedResult<Artist>(
      items: page.items,
      hasNextPage: page.hasNextPage,
      endCursor: page.endCursor,
      totalCount: artists.count
    )
  }

  // MARK: - Helpers

  private static func buildArtist(_ collection: MPMediaItemCollection) -> Artist? {
    guard let representative = collection.representativeItem else { return nil }
    let artistName = representative.artist ?? ""
    guard !artistName.isEmpty else { return nil }

    let artistId = representative.artistPersistentID
    let trackCount = collection.count
    let albumIds = Set(
      collection.items.compactMap { item -> MPMediaEntityPersistentID? in
        guard let albumTitle = item.albumTitle, !albumTitle.isEmpty else {
          return nil
        }
        return item.albumPersistentID
      }
    )

    return Artist(
      id: "\(artistId)",
      title: artistName,
      albumCount: albumIds.count,
      trackCount: trackCount
    )
  }

  private static func applySortBy(_ sortBy: [SortOption], to artists: inout [Artist]) {
    let options = sortBy.isEmpty ? [SortOption(key: "default", ascending: true)] : sortBy
    artists.sort { lhs, rhs in
      for option in options {
        if let result = compare(lhs, rhs, by: option) {
          return result
        }
      }

      return (UInt64(lhs.id) ?? 0) < (UInt64(rhs.id) ?? 0)
    }
  }

  private static func compare(_ lhs: Artist, _ rhs: Artist, by option: SortOption) -> Bool? {
    switch option.key.lowercased() {
    case "default", "title":
      return SortComparison.compareStrings(lhs.title, rhs.title, ascending: option.ascending)
    case "trackcount":
      return SortComparison.compare(lhs.trackCount, rhs.trackCount, ascending: option.ascending)
    case "albumcount":
      return SortComparison.compare(lhs.albumCount, rhs.albumCount, ascending: option.ascending)
    default:
      return nil
    }
  }
}
