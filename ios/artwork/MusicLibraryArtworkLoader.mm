#import <React/RCTBridgeModule.h>
#import <React/RCTImageURLLoader.h>
#import <objc/message.h>
#import <objc/runtime.h>

#import "MusicLibrary-Swift.h"

static BOOL MusicLibraryIsArtworkURL(NSURL * _Nullable url)
{
  return [url.scheme.lowercaseString isEqualToString:@"artwork"];
}

static CGSize MusicLibraryTargetSizeFromSDWebImageContext(NSDictionary<NSString *, id> * _Nullable context)
{
  if (!context) {
    return CGSizeZero;
  }

  // Only honor explicit thumbnail requests so full-size SDImageCache entries
  // keyed by URL are not poisoned by small thumbnail frame sizes.
  id thumbnailValue = context[@"imageThumbnailPixelSize"];
  if ([thumbnailValue isKindOfClass:NSValue.class]) {
    CGSize thumbnailSize = [(NSValue *)thumbnailValue CGSizeValue];
    if (thumbnailSize.width > 0 && thumbnailSize.height > 0) {
      return thumbnailSize;
    }
  }

  return CGSizeZero;
}

@interface MusicLibraryArtworkURLProtocol : NSURLProtocol

@property(nonatomic, strong, nullable) MusicLibraryArtworkLoadTask *loadTask;
@property(nonatomic, assign) BOOL stopped;

@end


@implementation MusicLibraryArtworkURLProtocol

+ (BOOL)canInitWithRequest:(NSURLRequest *)request
{
  return MusicLibraryIsArtworkURL(request.URL);
}

+ (NSURLRequest *)canonicalRequestForRequest:(NSURLRequest *)request
{
  return request;
}

- (void)startLoading
{
  __weak MusicLibraryArtworkURLProtocol *weakSelf = self;
  MusicLibraryArtworkLoadTask *task =
      [MusicLibraryArtworkProvider loadImageDataForReference:self.request.URL.absoluteString
                                                  completion:^(NSData *imageData, NSString *mimeType, NSError *error) {
    __strong MusicLibraryArtworkURLProtocol *strongSelf = weakSelf;
    if (!strongSelf) {
      return;
    }

    @synchronized(strongSelf) {
      if (strongSelf.stopped) {
        return;
      }
    }

    if (error || !imageData) {
      NSError *loadError = error ?: [NSError errorWithDomain:@"MusicLibraryArtwork"
                                                         code:1
                                                     userInfo:@{
                                                       NSLocalizedDescriptionKey: @"Artwork could not be loaded."
                                                     }];
      [strongSelf.client URLProtocol:strongSelf didFailWithError:loadError];
      return;
    }

    NSURLResponse *response = [[NSURLResponse alloc] initWithURL:strongSelf.request.URL
                                                       MIMEType:mimeType ?: @"image/jpeg"
                                          expectedContentLength:imageData.length
                                               textEncodingName:nil];
    [strongSelf.client URLProtocol:strongSelf
                didReceiveResponse:response
                cacheStoragePolicy:NSURLCacheStorageNotAllowed];
    [strongSelf.client URLProtocol:strongSelf didLoadData:imageData];
    [strongSelf.client URLProtocolDidFinishLoading:strongSelf];
  }];

  @synchronized(self) {
    if (self.stopped) {
      [task cancel];
    } else {
      self.loadTask = task;
    }
  }
}

- (void)stopLoading
{
  MusicLibraryArtworkLoadTask *task = nil;
  @synchronized(self) {
    self.stopped = YES;
    task = self.loadTask;
    self.loadTask = nil;
  }
  [task cancel];
}

@end


@interface MusicLibrarySDWebImageArtworkOperation : NSObject

@property(nonatomic, assign, readonly, getter=isCancelled) BOOL cancelled;

- (void)setLoadTask:(MusicLibraryArtworkLoadTask *)loadTask;
- (void)cancel;

@end

@implementation MusicLibrarySDWebImageArtworkOperation {
  BOOL _cancelled;
  MusicLibraryArtworkLoadTask * _Nullable _loadTask;
}

- (BOOL)isCancelled
{
  @synchronized(self) {
    return _cancelled;
  }
}

- (void)setLoadTask:(MusicLibraryArtworkLoadTask *)loadTask
{
  BOOL shouldCancel = NO;
  @synchronized(self) {
    if (_cancelled) {
      shouldCancel = YES;
    } else {
      _loadTask = loadTask;
    }
  }

  if (shouldCancel) {
    [loadTask cancel];
  }
}

- (void)cancel
{
  MusicLibraryArtworkLoadTask *task = nil;
  @synchronized(self) {
    _cancelled = YES;
    task = _loadTask;
    _loadTask = nil;
  }
  [task cancel];
}

@end


typedef void (^MusicLibrarySDImageLoaderProgressBlock)(NSInteger receivedSize, NSInteger expectedSize, NSURL * _Nullable targetURL);
typedef void (^MusicLibrarySDImageLoaderCompletedBlock)(UIImage * _Nullable image, NSData * _Nullable data, NSError * _Nullable error, BOOL finished);

@interface MusicLibrarySDWebImageArtworkLoader : NSObject
@end

@implementation MusicLibrarySDWebImageArtworkLoader

- (BOOL)canRequestImageForURL:(nullable NSURL *)url
{
  return MusicLibraryIsArtworkURL(url);
}

- (BOOL)canRequestImageForURL:(nullable NSURL *)url
                      options:(NSUInteger)options
                      context:(nullable NSDictionary<NSString *, id> *)context
{
  return MusicLibraryIsArtworkURL(url);
}

- (nullable id)requestImageWithURL:(nullable NSURL *)url
                           options:(NSUInteger)options
                           context:(nullable NSDictionary<NSString *, id> *)context
                          progress:(nullable MusicLibrarySDImageLoaderProgressBlock)progressBlock
                         completed:(nullable MusicLibrarySDImageLoaderCompletedBlock)completedBlock
{
  if (!url || !MusicLibraryIsArtworkURL(url)) {
    if (completedBlock) {
      NSError *error = [NSError errorWithDomain:@"MusicLibraryArtwork"
                                           code:1
                                       userInfo:@{
                                         NSLocalizedDescriptionKey: @"Unsupported artwork URL."
                                       }];
      completedBlock(nil, nil, error, YES);
    }
    return nil;
  }

  MusicLibrarySDWebImageArtworkOperation *operation = [MusicLibrarySDWebImageArtworkOperation new];
  CGSize targetSize = MusicLibraryTargetSizeFromSDWebImageContext(context);

  MusicLibraryArtworkLoadTask *loadTask =
      [MusicLibraryArtworkProvider loadImageForReference:url.absoluteString
                                              targetSize:targetSize
                                              completion:^(UIImage *image, NSError *error) {
    if (operation.isCancelled) {
      return;
    }
    if (image && progressBlock) {
      progressBlock(1, 1, url);
    }
    if (completedBlock) {
      completedBlock(image, nil, error, YES);
    }
  }];

  [operation setLoadTask:loadTask];
  return operation;
}

- (BOOL)shouldBlockFailedURLWithURL:(nonnull NSURL *)url
                              error:(nonnull NSError *)error
{
  return NO;
}

- (BOOL)shouldBlockFailedURLWithURL:(nonnull NSURL *)url
                              error:(nonnull NSError *)error
                            options:(NSUInteger)options
                            context:(nullable NSDictionary<NSString *, id> *)context
{
  return NO;
}

@end


extern "C" void MusicLibraryRegisterSDWebImageArtworkLoaderIfAvailable(void)
{
  static dispatch_once_t onceToken;
  dispatch_once(&onceToken, ^{
    Class managerClass = NSClassFromString(@"SDImageLoadersManager");
    if (!managerClass) {
      return;
    }

    SEL sharedManagerSelector = NSSelectorFromString(@"sharedManager");
    SEL addLoaderSelector = NSSelectorFromString(@"addLoader:");
    if (![managerClass respondsToSelector:sharedManagerSelector]) {
      return;
    }

    Protocol *loaderProtocol = objc_getProtocol("SDImageLoader");
    if (loaderProtocol) {
      class_addProtocol(MusicLibrarySDWebImageArtworkLoader.class, loaderProtocol);
    }

    Protocol *operationProtocol = objc_getProtocol("SDWebImageOperation");
    if (operationProtocol) {
      class_addProtocol(MusicLibrarySDWebImageArtworkOperation.class, operationProtocol);
    }

    id sharedManager = ((id (*)(Class, SEL))objc_msgSend)(managerClass, sharedManagerSelector);
    if (!sharedManager || ![sharedManager respondsToSelector:addLoaderSelector]) {
      return;
    }

    MusicLibrarySDWebImageArtworkLoader *loader = [MusicLibrarySDWebImageArtworkLoader new];
    ((void (*)(id, SEL, id))objc_msgSend)(sharedManager, addLoaderSelector, loader);
  });
}


__attribute__((constructor))
static void MusicLibraryRegisterArtworkURLProtocol(void)
{
  [NSURLProtocol registerClass:MusicLibraryArtworkURLProtocol.class];
  dispatch_async(dispatch_get_main_queue(), ^{
    MusicLibraryRegisterSDWebImageArtworkLoaderIfAvailable();
  });
}


@interface MusicLibraryArtworkLoader : NSObject <RCTImageURLLoader>
@end

@implementation MusicLibraryArtworkLoader

RCT_EXPORT_MODULE()

- (BOOL)canLoadImageURL:(NSURL *)requestURL
{
  return MusicLibraryIsArtworkURL(requestURL);
}

- (BOOL)requiresScheduling
{
  return NO;
}

- (BOOL)shouldCacheLoadedImages
{
  return NO;
}

- (float)loaderPriority
{
  return 2;
}

- (nullable RCTImageLoaderCancellationBlock)loadImageForURL:(NSURL *)imageURL
                                                       size:(CGSize)size
                                                      scale:(CGFloat)scale
                                                 resizeMode:(RCTResizeMode)resizeMode
                                            progressHandler:(RCTImageLoaderProgressBlock)progressHandler
                                         partialLoadHandler:(RCTImageLoaderPartialLoadBlock)partialLoadHandler
                                          completionHandler:(RCTImageLoaderCompletionBlock)completionHandler
{
  CGFloat effectiveScale = scale > 0 ? scale : 1.0;
  CGSize targetSize = (size.width > 0 && size.height > 0)
      ? CGSizeMake(size.width * effectiveScale, size.height * effectiveScale)
      : CGSizeZero;

  MusicLibraryArtworkLoadTask *loadTask =
      [MusicLibraryArtworkProvider loadImageForReference:imageURL.absoluteString
                                              targetSize:targetSize
                                              completion:^(UIImage *image, NSError *error) {
    if (image && progressHandler) {
      progressHandler(1, 1);
    }
    completionHandler(error, image);
  }];

  return ^{
    [loadTask cancel];
  };
}

@end
