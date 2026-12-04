import Foundation

internal struct CursorPage<T> {
  let items: [T]
  let hasNextPage: Bool
  let endCursor: String?
}

internal func paginateById<T>(
  _ items: [T],
  first: Int,
  after: String?,
  id: (T) -> String
) throws -> CursorPage<T> {
  guard (1...1000).contains(first) else {
    throw MusicLibraryError.invalidPageSize(first)
  }

  var startIndex = 0
  if let after {
    let validRange = after.range(
      of: "^[1-9][0-9]*$",
      options: .regularExpression
    )
    guard validRange != nil, UInt64(after) != nil else {
      throw MusicLibraryError.invalidCursor(after)
    }
    guard let foundIndex = items.firstIndex(where: { id($0) == after }) else {
      throw MusicLibraryError.cursorNotFound(after)
    }
    startIndex = foundIndex + 1
  }

  let endIndex = min(startIndex + first, items.count)
  let page = startIndex < items.count ? Array(items[startIndex..<endIndex]) : []

  return CursorPage(
    items: page,
    hasNextPage: endIndex < items.count,
    endCursor: page.last.map(id)
  )
}

internal struct PaginatedResult<T: DictionaryConvertible>: DictionaryConvertible {
  let items: [T]
  let hasNextPage: Bool
  let endCursor: String?
  let totalCount: Int?

  init(items: [T], hasNextPage: Bool, endCursor: String? = nil, totalCount: Int? = nil) {
    self.items = items
    self.hasNextPage = hasNextPage
    self.endCursor = endCursor
    self.totalCount = totalCount
  }

  func toDictionary() -> [String: Any] {
    var dictionary: [String: Any] = [
      "items": items.map { $0.toDictionary() },
      "hasNextPage": hasNextPage
    ]

    if let endCursor {
      dictionary["endCursor"] = endCursor
    }
    if let totalCount {
      dictionary["totalCount"] = totalCount
    }

    return dictionary
  }
}
