import Foundation
import MediaPlayer

internal enum TrackLibraryItemLookup {
  static func findTrack(trackId: String) -> MPMediaItem? {
    guard let numericId = UInt64(trackId) else {
      return nil
    }

    let query = MPMediaQuery.songs()
    let idPredicate = MPMediaPropertyPredicate(
      value: NSNumber(value: numericId),
      forProperty: MPMediaItemPropertyPersistentID
    )

    query.filterPredicates = Set([idPredicate])

    return query.items?.first
  }
}
