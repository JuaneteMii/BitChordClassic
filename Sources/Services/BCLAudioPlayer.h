#import <Foundation/Foundation.h>
#import "BCLModels.h"

NS_ASSUME_NONNULL_BEGIN

extern NSString * const BCLPlayerStateDidChangeNotification;
extern NSString * const BCLPlayerTimeDidUpdateNotification;
extern NSString * const BCLPlayerErrorNotification;

typedef NS_ENUM(NSInteger, BCLRepeatMode) {
    BCLRepeatModeOff = 0,
    BCLRepeatModeAll = 1,
    BCLRepeatModeOne = 2
};

@interface BCLAudioPlayer : NSObject
+ (instancetype)sharedPlayer;

@property (nonatomic, readonly, nullable) BCLTrack *currentTrack;
@property (nonatomic, readonly) NSArray<BCLTrack *> *queue;
@property (nonatomic, readonly) NSInteger currentIndex;
@property (nonatomic, readonly) BOOL isPlaying;
@property (nonatomic, readonly) BOOL isLoading;
@property (nonatomic, readonly) BOOL isShuffleEnabled;
@property (nonatomic, readonly) BCLRepeatMode repeatMode;
@property (nonatomic, readonly) NSTimeInterval currentTime;
@property (nonatomic, readonly) NSTimeInterval duration;
@property (nonatomic, readonly) NSString *activeQualityLabel;

- (void)playTrack:(BCLTrack *)track queue:(nullable NSArray<BCLTrack *> *)queue startIndex:(NSInteger)index;
- (void)jumpToIndex:(NSInteger)index;
- (void)removeTrackAtIndex:(NSInteger)index;
- (void)moveTrackFromIndex:(NSInteger)fromIndex toIndex:(NSInteger)toIndex;
- (void)clearUpNext;
- (void)togglePlayPause;
- (void)play;
- (void)pause;
- (void)nextTrack;
- (void)previousTrack;
- (void)seekToSeconds:(NSTimeInterval)seconds;
- (void)toggleShuffle;
- (void)cycleRepeatMode;
- (void)reloadWithOriginalAudio:(BOOL)forceOriginal;
@end

NS_ASSUME_NONNULL_END
