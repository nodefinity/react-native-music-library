import Foundation

internal protocol DictionaryConvertible {
  func toDictionary() -> [String: Any]
}

internal struct Track: DictionaryConvertible {
  let id: String
  let title: String
  let artist: String?
  let artwork: String?
  let album: String?
  let duration: Double
  let url: String
  let createdAt: Double?
  let modifiedAt: Double?
  let fileSize: Int64

  func toDictionary() -> [String: Any] {
    return [
      "id": id,
      "title": title,
      "artist": artist ?? NSNull(),
      "artwork": artwork ?? NSNull(),
      "album": album ?? NSNull(),
      "duration": duration,
      "url": url,
      "createdAt": createdAt ?? NSNull(),
      "modifiedAt": modifiedAt ?? NSNull(),
      "fileSize": fileSize
    ]
  }
}

internal struct TrackMetadata: DictionaryConvertible {
  let id: String

  // AudioHeader
  let duration: Double?
  let bitrate: Int64?
  let sampleRate: Int?
  let channels: String?
  let format: String?

  // Tag
  let title: String?
  let artist: String?
  let album: String?
  let year: Int?
  let genre: String?
  let track: Int?
  let disc: Int?
  let composer: String?
  let lyricist: String?
  let lyrics: String?
  let albumArtist: String?
  let comment: String?

  func toDictionary() -> [String: Any] {
    return [
      "id": id,
      "duration": duration ?? NSNull(),
      "bitrate": bitrate ?? NSNull(),
      "sampleRate": sampleRate ?? NSNull(),
      "channels": channels ?? NSNull(),
      "format": format ?? NSNull(),
      "title": title ?? NSNull(),
      "artist": artist ?? NSNull(),
      "album": album ?? NSNull(),
      "year": year ?? NSNull(),
      "genre": genre ?? NSNull(),
      "track": track ?? NSNull(),
      "disc": disc ?? NSNull(),
      "composer": composer ?? NSNull(),
      "lyricist": lyricist ?? NSNull(),
      "lyrics": lyrics ?? NSNull(),
      "albumArtist": albumArtist ?? NSNull(),
      "comment": comment ?? NSNull()
    ]
  }
}

internal struct Album: DictionaryConvertible {
  let id: String
  let title: String
  let artist: String
  let artwork: String?
  let trackCount: Int
  let year: Int?

  func toDictionary() -> [String: Any] {
    return [
      "id": id,
      "title": title,
      "artist": artist,
      "artwork": artwork ?? NSNull(),
      "trackCount": trackCount,
      "year": year ?? NSNull()
    ]
  }
}

internal struct Artist: DictionaryConvertible {
  let id: String
  let title: String
  let albumCount: Int
  let trackCount: Int

  func toDictionary() -> [String: Any] {
    return [
      "id": id,
      "title": title,
      "albumCount": albumCount,
      "trackCount": trackCount
    ]
  }
}
