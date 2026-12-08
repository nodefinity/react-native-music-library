#import "MusicLibrary.h"
#import "MusicLibrary-Swift.h"

extern "C" void MusicLibraryRegisterSDWebImageArtworkLoaderIfAvailable(void);

static NSArray *NSArrayFromSortByVector(facebook::react::LazyVector<JS::NativeMusicLibrary::InternalSortByValue> sortByVector) {
  NSMutableArray *sortBy = [NSMutableArray array];

  for (auto sortOption : sortByVector) {
    NSString *key = sortOption.key() ?: @"default";
    [sortBy addObject:@{
      @"key": key,
      @"ascending": @(sortOption.ascending())
    }];
  }

  return sortBy;
}

@implementation MusicLibrary {
  MusicLibraryImpl *musicLibrary;
}

- (instancetype)init {
  if (self = [super init]) {
    musicLibrary = [MusicLibraryImpl new];
    MusicLibraryRegisterSDWebImageArtworkLoaderIfAvailable();
  }
  return self;
}

- (std::shared_ptr<facebook::react::TurboModule>)getTurboModule:
    (const facebook::react::ObjCTurboModule::InitParams &)params
{
  return std::make_shared<facebook::react::NativeMusicLibrarySpecJSI>(params);
}

- (void)getTracksAsync:(JS::NativeMusicLibrary::InternalTrackOptions &)options
               resolve:(nonnull RCTPromiseResolveBlock)resolve
                reject:(nonnull RCTPromiseRejectBlock)reject {
  int first = (int)options.first();
  NSString *after = options.after();
  NSString *directory = options.directory();
  NSArray *sortBy = NSArrayFromSortByVector(options.sortBy());

  [musicLibrary getTracksAsyncWithFirst:first
                                  after:after
                                 sortBy:sortBy
                              directory:directory
                                resolve:resolve
                                 reject:reject];
}

- (void)getTrackMetadataAsync:(nonnull NSString *)trackId
                      resolve:(nonnull RCTPromiseResolveBlock)resolve
                       reject:(nonnull RCTPromiseRejectBlock)reject {
  [musicLibrary getTrackMetadataAsync:trackId resolve:resolve reject:reject];
}

- (void)getTracksByAlbumAsync:(nonnull NSString *)albumId
                      resolve:(nonnull RCTPromiseResolveBlock)resolve
                       reject:(nonnull RCTPromiseRejectBlock)reject {
  [musicLibrary getTracksByAlbumAsync:albumId resolve:resolve reject:reject];
}

- (void)getTracksByArtistAsync:(nonnull NSString *)artistId
                       options:(JS::NativeMusicLibrary::InternalTrackOptions &)options
                       resolve:(nonnull RCTPromiseResolveBlock)resolve
                        reject:(nonnull RCTPromiseRejectBlock)reject {
  int first = (int)options.first();
  NSString *after = options.after();
  NSString *directory = options.directory();
  NSArray *sortBy = NSArrayFromSortByVector(options.sortBy());

  [musicLibrary getTracksByArtistAsync:artistId
                                 first:first
                                 after:after
                                sortBy:sortBy
                             directory:directory
                               resolve:resolve
                                reject:reject];
}

- (void)getAlbumsAsync:(JS::NativeMusicLibrary::InternalAlbumOptions &)options
               resolve:(nonnull RCTPromiseResolveBlock)resolve
                reject:(nonnull RCTPromiseRejectBlock)reject {
  int first = (int)options.first();
  NSString *after = options.after();
  NSArray *sortBy = NSArrayFromSortByVector(options.sortBy());

  [musicLibrary getAlbumsAsyncWithFirst:first
                                  after:after
                                 sortBy:sortBy
                                resolve:resolve
                                 reject:reject];
}

- (void)getAlbumsByArtistAsync:(nonnull NSString *)artistId
                       resolve:(nonnull RCTPromiseResolveBlock)resolve
                        reject:(nonnull RCTPromiseRejectBlock)reject {
  [musicLibrary getAlbumsByArtistAsync:artistId resolve:resolve reject:reject];
}

- (void)getArtistsAsync:(JS::NativeMusicLibrary::InternalArtistOptions &)options
                resolve:(nonnull RCTPromiseResolveBlock)resolve
                 reject:(nonnull RCTPromiseRejectBlock)reject {
  int first = (int)options.first();
  NSString *after = options.after();
  NSArray *sortBy = NSArrayFromSortByVector(options.sortBy());

  [musicLibrary getArtistsAsyncWithFirst:first
                                   after:after
                                  sortBy:sortBy
                                 resolve:resolve
                                  reject:reject];
}

+ (NSString *)moduleName {
  return @"MusicLibrary";
}

@end
