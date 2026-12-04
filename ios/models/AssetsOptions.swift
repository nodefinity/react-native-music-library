import Foundation

internal struct SortOption {
  let key: String
  let ascending: Bool

  static func fromBridgeArray(_ array: NSArray) -> [SortOption] {
    guard array.count > 0 else {
      return [SortOption(key: "default", ascending: true)]
    }

    let parsed: [SortOption] = array.compactMap { item in
      guard let dict = item as? [String: Any] else {
        return nil
      }

      return SortOption(
        key: dict["key"] as? String ?? "default",
        ascending: dict["ascending"] as? Bool ?? true
      )
    }

    return parsed.isEmpty ? [SortOption(key: "default", ascending: true)] : parsed
  }
}

internal enum SortComparison {
  static func compare<T: Comparable>(_ lhs: T, _ rhs: T, ascending: Bool) -> Bool? {
    if lhs == rhs {
      return nil
    }
    return ascending ? lhs < rhs : lhs > rhs
  }

  static func compareStrings(_ lhs: String, _ rhs: String, ascending: Bool) -> Bool? {
    let order = lhs.localizedStandardCompare(rhs)
    if order == .orderedSame {
      return nil
    }
    return ascending ? (order == .orderedAscending) : (order == .orderedDescending)
  }
}

internal struct TrackOptions {
  let after: String?
  let first: Int
  let sortBy: [SortOption]
  let directory: String?

  init(after: String? = nil, first: Int = 20, sortBy: NSArray = [], directory: String? = nil) {
    self.after = after
    self.first = first
    self.sortBy = SortOption.fromBridgeArray(sortBy)
    self.directory = directory
  }
}

internal struct AlbumOptions {
  let after: String?
  let first: Int
  let sortBy: [SortOption]

  init(after: String? = nil, first: Int = 20, sortBy: NSArray = []) {
    self.after = after
    self.first = first
    self.sortBy = SortOption.fromBridgeArray(sortBy)
  }
}

internal struct ArtistOptions {
  let after: String?
  let first: Int
  let sortBy: [SortOption]

  init(after: String? = nil, first: Int = 20, sortBy: NSArray = []) {
    self.after = after
    self.first = first
    self.sortBy = SortOption.fromBridgeArray(sortBy)
  }
}
