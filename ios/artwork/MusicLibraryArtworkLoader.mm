#import <React/RCTBridgeModule.h>
#import <React/RCTImageURLLoader.h>

#import "MusicLibrary-Swift.h"

@interface MusicLibraryArtworkURLProtocol : NSURLProtocol

@property(nonatomic, strong, nullable) MusicLibraryArtworkLoadTask *loadTask;
@property(nonatomic, assign) BOOL stopped;

@end


@implementation MusicLibraryArtworkURLProtocol

+ (BOOL)canInitWithRequest:(NSURLRequest *)request
{
  return [request.URL.scheme.lowercaseString isEqualToString:@"artwork"];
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


__attribute__((constructor))
static void MusicLibraryRegisterArtworkURLProtocol(void)
{
  [NSURLProtocol registerClass:MusicLibraryArtworkURLProtocol.class];
}


@interface MusicLibraryArtworkLoader : NSObject <RCTImageURLLoader>
@end

@implementation MusicLibraryArtworkLoader

RCT_EXPORT_MODULE()

- (BOOL)canLoadImageURL:(NSURL *)requestURL
{
  return [requestURL.scheme.lowercaseString isEqualToString:@"artwork"];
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
