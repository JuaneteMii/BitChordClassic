#import <Foundation/Foundation.h>
#import "BCLModels.h"

NS_ASSUME_NONNULL_BEGIN

extern NSString * const BCLLibraryDidChangeNotification;
extern NSString * const BCLThemeDidChangeNotification;

@interface BCLStore : NSObject
+ (instancetype)sharedStore;

@property (nonatomic, readonly) NSArray<BCLTrack *> *favorites;
@property (nonatomic, readonly) NSArray<BCLTrack *> *recentlyPlayed;
@property (nonatomic, readonly) NSArray<BCLTrack *> *lastQueue;
@property (nonatomic, readonly) NSInteger lastQueueIndex;

@property (nonatomic, assign) BOOL darkMode;
@property (nonatomic, assign) BOOL jioSaavnEnabled;
@property (nonatomic, assign) BOOL preferMusicOnlyVersion;
@property (nonatomic, assign) BOOL autoplayEnabled;
@property (nonatomic, copy, nullable) NSString *youtubeCookie;

- (BOOL)isFavorite:(BCLTrack *)track;
- (void)toggleFavorite:(BCLTrack *)track;
- (void)recordPlayed:(BCLTrack *)track;
- (void)saveLastQueue:(NSArray<BCLTrack *> *)queue currentIndex:(NSInteger)index;

- (BOOL)prefersOriginalAudioForTrackId:(NSString *)trackId;
- (void)setPrefersOriginalAudio:(BOOL)prefer forTrackId:(NSString *)trackId;
@end

NS_ASSUME_NONNULL_END
