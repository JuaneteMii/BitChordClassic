#import <Foundation/Foundation.h>
#import "BCLModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface BCLInnerTubeClient : NSObject
+ (instancetype)sharedClient;

- (void)search:(NSString *)query completion:(void (^)(NSArray<BCLTrack *> *tracks, NSArray<BCLCollection *> *collections))completion;
- (void)fetchHomeExplore:(BOOL)isExplore completion:(void (^)(NSArray<BCLHomeShelf *> *shelves))completion;
- (void)fetchLibraryPlaylists:(void (^)(NSArray<BCLCollection *> *playlists))completion;
- (void)fetchLibraryAlbums:(void (^)(NSArray<BCLCollection *> *albums))completion;
- (void)fetchLibrarySongs:(void (^)(NSArray<BCLTrack *> *songs))completion;
- (void)fetchCollection:(NSString *)browseId completion:(void (^)(NSString * _Nullable title, NSString * _Nullable subtitle, NSString * _Nullable artwork, NSArray<BCLTrack *> *tracks))completion;
- (void)fetchCollectionDetail:(NSString *)browseId completion:(void (^)(NSString * _Nullable title, NSString * _Nullable subtitle, NSString * _Nullable artwork, NSArray<BCLTrack *> *tracks, NSArray<BCLCollection *> *collections))completion;
- (void)findOfficialAudioVideoIdForTrack:(BCLTrack *)track completion:(void (^)(NSString * _Nullable videoId))completion;
- (void)fetchUpNext:(NSString *)videoId completion:(void (^)(NSArray<BCLTrack *> *tracks))completion;
- (void)fetchLyricsForVideoId:(NSString *)videoId completion:(void (^)(NSArray<BCLLyricLine *> *lines, BOOL isSynced))completion;
- (void)resolveStreamForVideoId:(NSString *)videoId completion:(void (^)(BCLResolvedStream * _Nullable stream, NSString * _Nullable errorMessage))completion;
@end

NS_ASSUME_NONNULL_END
