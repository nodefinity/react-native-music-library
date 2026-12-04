import AVFoundation
import Foundation
import ImageIO
import MediaPlayer
import UIKit

@objc(MusicLibraryArtworkLoadTask)
public final class MusicLibraryArtworkLoadTask: NSObject {
  private let lock = NSLock()
  private var workItem: DispatchWorkItem?
  private var task: Task<Void, Never>?
  private var cancelled = false

  fileprivate var isCancelled: Bool {
    lock.lock()
    defer { lock.unlock() }
    return cancelled
  }

  fileprivate func setWorkItem(_ workItem: DispatchWorkItem) {
    lock.lock()
    let shouldCancel = cancelled
    if !shouldCancel {
      self.workItem = workItem
    }
    lock.unlock()

    if shouldCancel {
      workItem.cancel()
    }
  }

  fileprivate func clearWorkItem() {
    lock.lock()
    self.workItem = nil
    lock.unlock()
  }

  fileprivate func setTask(_ task: Task<Void, Never>) {
    lock.lock()
    let shouldCancel = cancelled
    if !shouldCancel {
      self.task = task
    }
    lock.unlock()

    if shouldCancel {
      task.cancel()
    }
  }

  fileprivate func clearTask() {
    lock.lock()
    self.task = nil
    lock.unlock()
  }

  @objc public func cancel() {
    lock.lock()
    cancelled = true
    let currentWorkItem = workItem
    let currentTask = task
    workItem = nil
    task = nil
    lock.unlock()

    currentWorkItem?.cancel()
    currentTask?.cancel()
  }
}

@objc(MusicLibraryArtworkProvider)
public final class MusicLibraryArtworkProvider: NSObject {
  private static let defaultMaxDimension: CGFloat = 1200
  private static let embeddedArtworkIdentifiers: [AVMetadataIdentifier] = [
    .commonIdentifierArtwork,
    .id3MetadataAttachedPicture,
    .iTunesMetadataCoverArt
  ]
  private static let imageCache: NSCache<NSString, UIImage> = {
    let cache = NSCache<NSString, UIImage>()
    cache.countLimit = 100
    cache.totalCostLimit = 50 * 1024 * 1024
    return cache
  }()
  private static let availabilityCache: NSCache<NSNumber, NSNumber> = {
    let cache = NSCache<NSNumber, NSNumber>()
    cache.countLimit = 2000
    return cache
  }()

  internal static func hasArtwork(for item: MPMediaItem) -> Bool {
    if let artwork = item.artwork,
       artwork.bounds.width > 0,
       artwork.bounds.height > 0 {
      return true
    }

    let key = NSNumber(value: item.persistentID)
    if let cached = availabilityCache.object(forKey: key) {
      return cached.boolValue
    }

    let hasEmbedded: Bool
    if let assetURL = item.assetURL {
      hasEmbedded = hasEmbeddedArtwork(at: assetURL)
    } else {
      hasEmbedded = false
    }

    availabilityCache.setObject(NSNumber(value: hasEmbedded), forKey: key)
    return hasEmbedded
  }

  @objc(loadImageForReference:targetSize:completion:)
  public static func loadImage(
    forReference reference: String,
    targetSize: CGSize,
    completion: @escaping (UIImage?, NSError?) -> Void
  ) -> MusicLibraryArtworkLoadTask {
    let loadTask = MusicLibraryArtworkLoadTask()
    let resolvedSize = normalizedTargetSize(targetSize)
    let cacheKey = "\(reference)#\(Int(resolvedSize.width))x\(Int(resolvedSize.height))" as NSString

    if let cachedImage = imageCache.object(forKey: cacheKey) {
      DispatchQueue.global(qos: .userInitiated).async {
        if !loadTask.isCancelled {
          completion(cachedImage, nil)
        }
      }
      return loadTask
    }

    let workItem = DispatchWorkItem { [weak loadTask] in
      defer { loadTask?.clearWorkItem() }

      if loadTask?.isCancelled == true {
        return
      }

      guard let item = mediaItem(for: reference) else {
        completion(nil, ArtworkError.itemNotFound as NSError)
        return
      }

      if loadTask?.isCancelled == true {
        return
      }

      if let image = item.artwork?.image(at: resolvedSize) {
        if loadTask?.isCancelled == true {
          return
        }
        imageCache.setObject(image, forKey: cacheKey, cost: imageMemoryCost(image))
        completion(image, nil)
        return
      }

      guard let assetURL = item.assetURL else {
        completion(nil, ArtworkError.artworkNotFound as NSError)
        return
      }

      let task = Task.detached(priority: .userInitiated) { [weak loadTask] in
        defer { loadTask?.clearTask() }
        do {
          try Task.checkCancellation()
          guard let imageData = try await loadEmbeddedArtworkData(from: assetURL) else {
            throw ArtworkError.artworkNotFound
          }
          try Task.checkCancellation()

          guard let image = decodeImage(
            from: imageData,
            maxPixelSize: max(resolvedSize.width, resolvedSize.height)
          ) else {
            throw ArtworkError.artworkNotFound
          }

          imageCache.setObject(image, forKey: cacheKey, cost: imageMemoryCost(image))
          completion(image, nil)
        } catch is CancellationError {
          return
        } catch {
          completion(nil, error as NSError)
        }
      }

      loadTask?.setTask(task)
    }

    loadTask.setWorkItem(workItem)
    MediaPlayerQueue.shared.async(execute: workItem)
    return loadTask
  }

  @objc(loadImageDataForReference:completion:)
  public static func loadImageData(
    forReference reference: String,
    completion: @escaping (Data?, String?, NSError?) -> Void
  ) -> MusicLibraryArtworkLoadTask {
    let loadTask = MusicLibraryArtworkLoadTask()
    let resolvedSize = CGSize(width: defaultMaxDimension, height: defaultMaxDimension)

    let workItem = DispatchWorkItem { [weak loadTask] in
      defer { loadTask?.clearWorkItem() }

      if loadTask?.isCancelled == true {
        return
      }

      guard let item = mediaItem(for: reference) else {
        completion(nil, nil, ArtworkError.itemNotFound as NSError)
        return
      }

      if loadTask?.isCancelled == true {
        return
      }

      if let artwork = item.artwork,
         let image = artwork.image(at: resolvedSize) {
        if loadTask?.isCancelled == true {
          return
        }
        if let jpegData = image.jpegData(compressionQuality: 0.9) {
          completion(jpegData, "image/jpeg", nil)
          return
        }
        if let pngData = image.pngData() {
          completion(pngData, "image/png", nil)
          return
        }
      }

      guard let assetURL = item.assetURL else {
        completion(nil, nil, ArtworkError.artworkNotFound as NSError)
        return
      }

      let task = Task.detached(priority: .userInitiated) { [weak loadTask] in
        defer { loadTask?.clearTask() }
        do {
          try Task.checkCancellation()
          guard let embeddedData = try await loadEmbeddedArtworkData(from: assetURL) else {
            throw ArtworkError.artworkNotFound
          }
          try Task.checkCancellation()
          completion(embeddedData, detectMimeType(for: embeddedData), nil)
        } catch is CancellationError {
          return
        } catch {
          completion(nil, nil, error as NSError)
        }
      }

      loadTask?.setTask(task)
    }

    loadTask.setWorkItem(workItem)
    MediaPlayerQueue.shared.async(execute: workItem)
    return loadTask
  }

  private static func normalizedTargetSize(_ size: CGSize) -> CGSize {
    guard size.width > 0, size.height > 0 else {
      return CGSize(width: defaultMaxDimension, height: defaultMaxDimension)
    }

    let clampedWidth = min(ceil(size.width), defaultMaxDimension)
    let clampedHeight = min(ceil(size.height), defaultMaxDimension)
    return CGSize(width: clampedWidth, height: clampedHeight)
  }

  private static func imageMemoryCost(_ image: UIImage) -> Int {
    guard let cgImage = image.cgImage else {
      return Int(image.size.width * image.size.height * 4)
    }
    return cgImage.bytesPerRow * cgImage.height
  }

  private static func mediaItem(for reference: String) -> MPMediaItem? {
    guard let url = URL(string: reference), url.scheme?.lowercased() == "artwork" else {
      return nil
    }

    let pathId = url.pathComponents.last.flatMap { $0 == "/" ? nil : $0 }

    if url.host == "album", let albumId = pathId, let numericId = UInt64(albumId) {
      let query = MPMediaQuery.albums()
      query.filterPredicates = Set([
        MPMediaPropertyPredicate(
          value: NSNumber(value: numericId),
          forProperty: MPMediaItemPropertyAlbumPersistentID
        )
      ])
      return query.collections?.first?.representativeItem
    }

    let trackId: String?
    if url.host == "track" {
      trackId = pathId
    } else {
      trackId = url.host
    }

    guard let trackId else {
      return nil
    }

    return TrackLibraryItemLookup.findTrack(trackId: trackId)
  }

  private static func hasEmbeddedArtwork(at assetURL: URL) -> Bool {
    let asset = AVURLAsset(url: assetURL)
    let commonArtwork = AVMetadataItem.metadataItems(
      from: asset.commonMetadata,
      filteredByIdentifier: .commonIdentifierArtwork
    )
    if commonArtwork.contains(where: { $0.dataValue?.isEmpty == false }) {
      return true
    }

    let metadataItems = asset.metadata
    for identifier in embeddedArtworkIdentifiers {
      let artworkItems = AVMetadataItem.metadataItems(
        from: metadataItems,
        filteredByIdentifier: identifier
      )
      if artworkItems.contains(where: { $0.dataValue?.isEmpty == false }) {
        return true
      }
    }

    return false
  }

  private static func loadEmbeddedArtworkData(from assetURL: URL) async throws -> Data? {
    let asset = AVURLAsset(url: assetURL)
    let metadataItems = try await asset.load(.metadata)

    for identifier in embeddedArtworkIdentifiers {
      let artworkItems = AVMetadataItem.metadataItems(
        from: metadataItems,
        filteredByIdentifier: identifier
      )

      for artworkItem in artworkItems {
        try Task.checkCancellation()
        if let imageData = try await artworkItem.load(.dataValue), !imageData.isEmpty {
          return imageData
        }
      }
    }

    return nil
  }

  private static func decodeImage(from data: Data, maxPixelSize: CGFloat) -> UIImage? {
    let sourceOptions: [CFString: Any] = [
      kCGImageSourceShouldCache: false
    ]
    guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) else {
      return UIImage(data: data)
    }

    let thumbnailOptions: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceShouldCacheImmediately: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: Int(maxPixelSize)
    ]
    guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions as CFDictionary) else {
      return UIImage(data: data)
    }

    return UIImage(cgImage: cgImage)
  }

  private static func detectMimeType(for data: Data) -> String {
    guard data.count >= 4 else {
      return "image/jpeg"
    }

    let bytes = [UInt8](data.prefix(4))
    if bytes[0] == 0x89 && bytes[1] == 0x50 && bytes[2] == 0x4E && bytes[3] == 0x47 {
      return "image/png"
    }
    return "image/jpeg"
  }

  private enum ArtworkError: LocalizedError {
    case itemNotFound
    case artworkNotFound

    var errorDescription: String? {
      switch self {
      case .itemNotFound:
        return "The music library item for this artwork reference was not found."
      case .artworkNotFound:
        return "The music library item does not contain artwork."
      }
    }
  }
}
