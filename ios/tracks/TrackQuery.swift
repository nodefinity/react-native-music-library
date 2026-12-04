import Foundation
import MediaPlayer

internal enum TrackQueryFilter {
  case all
  case album(String)
  case artist(String)
}

internal enum TrackSortPolicy {
  case options([SortOption])
  case albumTrackNumber
}

internal enum TrackQuery {
  static func getPaginatedTracks(filter: TrackQueryFilter = .all, options: TrackOptions) throws -> PaginatedResult<Track> {
    var items = queryItems(filter: filter) ?? []

    applySort(.options(options.sortBy), to: &items)

    let page = try paginateById(
      items,
      first: options.first,
      after: options.after,
      id: { "\($0.persistentID)" }
    )
    let tracks = page.items.map { buildTrack(from: $0) }

    return PaginatedResult<Track>(
      items: tracks,
      hasNextPage: page.hasNextPage,
      endCursor: page.endCursor,
      totalCount: items.count
    )
  }

  static func getTracks(filter: TrackQueryFilter, sortPolicy: TrackSortPolicy = .albumTrackNumber) -> [Track] {
    guard var items = queryItems(filter: filter) else {
      return []
    }

    applySort(sortPolicy, to: &items)

    return items.map { buildTrack(from: $0) }
  }

  private static func queryItems(filter: TrackQueryFilter) -> [MPMediaItem]? {
    guard let predicates = filterPredicates(for: filter) else {
      return []
    }

    let query = MPMediaQuery.songs()
    if !predicates.isEmpty {
      query.filterPredicates = Set(predicates)
    }

    return query.items
  }

  private static func filterPredicates(for filter: TrackQueryFilter) -> [MPMediaPropertyPredicate]? {
    switch filter {
    case .all:
      return []
    case .album(let albumId):
      guard let numericId = UInt64(albumId) else {
        return nil
      }
      return [
        MPMediaPropertyPredicate(
          value: NSNumber(value: numericId),
          forProperty: MPMediaItemPropertyAlbumPersistentID
        ),
        MPMediaPropertyPredicate(
          value: MPMediaType.music.rawValue,
          forProperty: MPMediaItemPropertyMediaType
        )
      ]
    case .artist(let artistId):
      guard let numericId = UInt64(artistId) else {
        return nil
      }
      return [
        MPMediaPropertyPredicate(
          value: NSNumber(value: numericId),
          forProperty: MPMediaItemPropertyArtistPersistentID
        )
      ]
    }
  }

  private static func applySort(_ sortPolicy: TrackSortPolicy, to items: inout [MPMediaItem]) {
    switch sortPolicy {
    case .albumTrackNumber:
      items.sort { lhs, rhs in
        if lhs.discNumber != rhs.discNumber {
          return lhs.discNumber < rhs.discNumber
        }

        if lhs.albumTrackNumber != rhs.albumTrackNumber {
          return lhs.albumTrackNumber < rhs.albumTrackNumber
        }

        if let titleOrder = SortComparison.compareStrings(lhs.title ?? "", rhs.title ?? "", ascending: true) {
          return titleOrder
        }

        return lhs.persistentID < rhs.persistentID
      }
    case .options(let sortBy):
      let options = sortBy.isEmpty ? [SortOption(key: "default", ascending: true)] : sortBy
      let needsFileSize = options.contains { $0.key.lowercased() == "filesize" }
      let fileSizes: [MPMediaEntityPersistentID: Int64] = needsFileSize
        ? Dictionary(uniqueKeysWithValues: items.map { ($0.persistentID, fileSize(for: $0)) })
        : [:]

      items.sort { lhs, rhs in
        compare(lhs, rhs, using: options, fileSizes: fileSizes)
      }
    }
  }

  private static func compare(
    _ lhs: MPMediaItem,
    _ rhs: MPMediaItem,
    using sortBy: [SortOption],
    fileSizes: [MPMediaEntityPersistentID: Int64]
  ) -> Bool {
    for sortOption in sortBy {
      if let result = compare(lhs, rhs, by: sortOption, fileSizes: fileSizes) {
        return result
      }
    }

    return lhs.persistentID < rhs.persistentID
  }

  private static func compare(
    _ lhs: MPMediaItem,
    _ rhs: MPMediaItem,
    by sortOption: SortOption,
    fileSizes: [MPMediaEntityPersistentID: Int64]
  ) -> Bool? {
    let ascending = sortOption.ascending

    switch sortOption.key.lowercased() {
    case "default", "title":
      return SortComparison.compareStrings(lhs.title ?? "", rhs.title ?? "", ascending: ascending)
    case "artist":
      return SortComparison.compareStrings(lhs.artist ?? "", rhs.artist ?? "", ascending: ascending)
    case "album":
      return SortComparison.compareStrings(lhs.albumTitle ?? "", rhs.albumTitle ?? "", ascending: ascending)
    case "duration":
      return SortComparison.compare(lhs.playbackDuration, rhs.playbackDuration, ascending: ascending)
    case "createdat", "creationtime":
      return SortComparison.compare(lhs.dateAdded, rhs.dateAdded, ascending: ascending)
    case "modifiedat", "modificationtime":
      return nil
    case "filesize":
      let lhsSize = fileSizes[lhs.persistentID] ?? 0
      let rhsSize = fileSizes[rhs.persistentID] ?? 0
      return SortComparison.compare(lhsSize, rhsSize, ascending: ascending)
    default:
      return nil
    }
  }

  private static func buildTrack(from item: MPMediaItem) -> Track {
    return Track(
      id: "\(item.persistentID)",
      title: item.title ?? "Unknown Title",
      artist: item.artist,
      artwork: artworkURL(for: item),
      album: item.albumTitle,
      duration: item.playbackDuration,
      url: trackURL(for: item),
      createdAt: item.dateAdded.timeIntervalSince1970,
      modifiedAt: nil,
      fileSize: fileSize(for: item)
    )
  }

  private static func trackURL(for item: MPMediaItem) -> String {
    if let assetURL = item.assetURL {
      return assetURL.absoluteString
    }

    return "ipod-library://item/item.m4a?id=\(item.persistentID)"
  }

  private static func artworkURL(for item: MPMediaItem) -> String? {
    guard MusicLibraryArtworkProvider.hasArtwork(for: item) else {
      return nil
    }

    return "artwork://track/\(item.persistentID)"
  }

  private static func fileSize(for item: MPMediaItem) -> Int64 {
    guard let url = item.assetURL, url.isFileURL else {
      return 0
    }

    return (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int64) ?? 0
  }
}
