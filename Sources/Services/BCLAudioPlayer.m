#import "BCLAudioPlayer.h"
#import "BCLInnerTubeClient.h"
#import "BCLJioSaavnService.h"
#import "BCLLocalAudioProxy.h"
#import "BCLImageLoader.h"
#import "BCLStore.h"
#import "BCLL10n.h"
#import <AVFoundation/AVFoundation.h>
#import <MediaPlayer/MediaPlayer.h>

NSString * const BCLPlayerStateDidChangeNotification = @"BCLPlayerStateDidChangeNotification";
NSString * const BCLPlayerTimeDidUpdateNotification = @"BCLPlayerTimeDidUpdateNotification";
NSString * const BCLPlayerErrorNotification = @"BCLPlayerErrorNotification";

@interface BCLAudioPlayer ()
@property (nonatomic, strong) AVPlayer *player;
@property (nonatomic, strong) id timeObserver;
@property (nonatomic, strong) NSMutableArray<BCLTrack *> *queueMut;
@property (nonatomic, assign) NSInteger currentIndex;
@property (nonatomic, assign) BOOL isPlaying;
@property (nonatomic, assign) BOOL isLoading;
@property (nonatomic, assign) BOOL isShuffleEnabled;
@property (nonatomic, assign) BCLRepeatMode repeatMode;
@property (nonatomic, assign) NSTimeInterval currentTime;
@property (nonatomic, assign) NSTimeInterval duration;
@property (nonatomic, copy) NSString *activeQualityLabel;
@property (nonatomic, copy) NSString *resolutionToken;
@property (nonatomic, strong, nullable) UIImage *currentArtwork;
@end

@implementation BCLAudioPlayer

+ (instancetype)sharedPlayer {
    static BCLAudioPlayer *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[BCLAudioPlayer alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _player = [[AVPlayer alloc] init];
        _queueMut = [NSMutableArray array];
        _currentIndex = -1;
        _activeQualityLabel = @"";

        // Restore last played song so MiniPlayer appears on cold launch
        NSArray<BCLTrack *> *saved = [BCLStore sharedStore].lastQueue;
        if (saved.count > 0) {
            [_queueMut addObjectsFromArray:saved];
            NSInteger idx = [BCLStore sharedStore].lastQueueIndex;
            _currentIndex = (idx >= 0 && idx < (NSInteger)saved.count) ? idx : 0;
            _duration = self.currentTrack.durationSeconds;
        }

        [self configureAudioSession];
        [self configureRemoteCommands];
        [self observeTime];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleItemFinished:) name:AVPlayerItemDidPlayToEndTimeNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handleItemStalled:) name:AVPlayerItemPlaybackStalledNotification object:nil];
    }
    return self;
}

- (void)handleItemStalled:(NSNotification *)note {
    if (note.object != self.player.currentItem) return;
    if (self.isPlaying) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (self.isPlaying) {
                [self.player play];
            }
        });
    }
}

- (NSArray<BCLTrack *> *)queue { return [self.queueMut copy]; }

- (void)removeTrackAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)self.queueMut.count) return;
    if (index == self.currentIndex) return;
    [self.queueMut removeObjectAtIndex:index];
    if (index < self.currentIndex) self.currentIndex--;
    [[BCLStore sharedStore] saveLastQueue:self.queueMut currentIndex:self.currentIndex];
    [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)moveTrackFromIndex:(NSInteger)fromIndex toIndex:(NSInteger)toIndex {
    if (fromIndex < 0 || fromIndex >= (NSInteger)self.queueMut.count) return;
    if (toIndex < 0 || toIndex >= (NSInteger)self.queueMut.count || fromIndex == toIndex) return;
    BCLTrack *t = self.queueMut[fromIndex];
    [self.queueMut removeObjectAtIndex:fromIndex];
    [self.queueMut insertObject:t atIndex:toIndex];
    if (self.currentIndex == fromIndex) {
        self.currentIndex = toIndex;
    } else if (fromIndex < self.currentIndex && toIndex >= self.currentIndex) {
        self.currentIndex--;
    } else if (fromIndex > self.currentIndex && toIndex <= self.currentIndex) {
        self.currentIndex++;
    }
    [[BCLStore sharedStore] saveLastQueue:self.queueMut currentIndex:self.currentIndex];
    [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)clearUpNext {
    if (self.currentIndex >= 0 && self.currentIndex + 1 < (NSInteger)self.queueMut.count) {
        NSRange range = NSMakeRange(self.currentIndex + 1, self.queueMut.count - (self.currentIndex + 1));
        [self.queueMut removeObjectsInRange:range];
        [[BCLStore sharedStore] saveLastQueue:self.queueMut currentIndex:self.currentIndex];
        [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
    }
}

- (nullable BCLTrack *)currentTrack {
    if (self.currentIndex >= 0 && self.currentIndex < (NSInteger)self.queueMut.count) {
        return self.queueMut[self.currentIndex];
    }
    return nil;
}

- (void)configureAudioSession {
    AVAudioSession *session = [AVAudioSession sharedInstance];
    [session setCategory:AVAudioSessionCategoryPlayback error:nil];
    [session setActive:YES error:nil];
}

- (void)configureRemoteCommands {
    MPRemoteCommandCenter *cc = [MPRemoteCommandCenter sharedCommandCenter];
    __weak typeof(self) weakSelf = self;
    [cc.playCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [weakSelf play];
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [cc.pauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [weakSelf pause];
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [cc.togglePlayPauseCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [weakSelf togglePlayPause];
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [cc.nextTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [weakSelf nextTrack];
        return MPRemoteCommandHandlerStatusSuccess;
    }];
    [cc.previousTrackCommand addTargetWithHandler:^MPRemoteCommandHandlerStatus(MPRemoteCommandEvent *event) {
        [weakSelf previousTrack];
        return MPRemoteCommandHandlerStatusSuccess;
    }];
}

- (void)observeTime {
    __weak typeof(self) weakSelf = self;
    self.timeObserver = [self.player addPeriodicTimeObserverForInterval:CMTimeMakeWithSeconds(0.5, 600) queue:dispatch_get_main_queue() usingBlock:^(CMTime time) {
        __strong typeof(weakSelf) self = weakSelf;
        if (!self) return;
        double sec = CMTimeGetSeconds(time);
        if (isfinite(sec) && sec >= 0) self.currentTime = sec;
        if (self.player.currentItem) {
            double dur = CMTimeGetSeconds(self.player.currentItem.duration);
            if (isfinite(dur) && dur > 0) {
                if (self.duration <= 1.0 || dur >= self.duration * 0.92) {
                    self.duration = dur;
                }
            }
        }
        [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerTimeDidUpdateNotification object:nil];
    }];
}

- (void)handleItemFinished:(NSNotification *)note {
    if (note.object != self.player.currentItem) return;
    if (self.repeatMode == BCLRepeatModeOne) {
        [self seekToSeconds:0];
        [self play];
    } else {
        [self nextTrack];
    }
}

- (void)playTrack:(BCLTrack *)track queue:(nullable NSArray<BCLTrack *> *)queue startIndex:(NSInteger)index {
    [self.queueMut removeAllObjects];
    if (queue.count > 0) {
        [self.queueMut addObjectsFromArray:queue];
        self.currentIndex = (index >= 0 && index < (NSInteger)queue.count) ? index : 0;
    } else {
        [self.queueMut addObject:track];
        self.currentIndex = 0;
        [[BCLInnerTubeClient sharedClient] fetchUpNext:track.trackId completion:^(NSArray<BCLTrack *> *related) {
            if (![self.currentTrack.trackId isEqualToString:track.trackId]) return;
            NSMutableSet *existing = [NSMutableSet set];
            for (BCLTrack *t in self.queueMut) [existing addObject:t.trackId];
            for (BCLTrack *r in related) {
                if (![existing containsObject:r.trackId]) {
                    [self.queueMut addObject:r];
                    [existing addObject:r.trackId];
                }
            }
            [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
        }];
    }
    [self startCurrentTrackForceOriginal:NO];
}

- (void)jumpToIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)self.queueMut.count) return;
    self.currentIndex = index;
    [self startCurrentTrackForceOriginal:NO];
}

- (void)reloadWithOriginalAudio:(BOOL)forceOriginal {
    BCLTrack *track = self.currentTrack;
    if (!track) return;
    [[BCLStore sharedStore] setPrefersOriginalAudio:forceOriginal forTrackId:track.trackId];
    [self startCurrentTrackForceOriginal:forceOriginal];
}

- (void)startCurrentTrackForceOriginal:(BOOL)forceOriginal {
    BCLTrack *track = self.currentTrack;
    if (!track) return;

    NSString *token = [[NSUUID UUID] UUIDString];
    self.resolutionToken = token;
    self.isLoading = YES;
    self.isPlaying = NO;
    self.currentTime = 0;
    self.duration = track.durationSeconds;
    self.activeQualityLabel = [BCLL10n t:@"Loading..." es:@"Cargando..."];
    self.currentArtwork = nil;

    [self.player pause];
    [[BCLStore sharedStore] recordPlayed:track];
    [[BCLStore sharedStore] saveLastQueue:self.queueMut currentIndex:self.currentIndex];
    [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];

    [[BCLImageLoader sharedLoader] loadURL:track.highResArtworkURL completion:^(UIImage *image) {
        if (![self.resolutionToken isEqualToString:token]) return;
        self.currentArtwork = image;
        [self updateNowPlayingInfo];
    }];

    BOOL useOrig = forceOriginal || [[BCLStore sharedStore] prefersOriginalAudioForTrackId:track.trackId];
    if (!useOrig && [BCLStore sharedStore].jioSaavnEnabled) {
        [[BCLJioSaavnService sharedService] resolveStreamForTrack:track completion:^(BCLResolvedStream *stream) {
            if (![self.resolutionToken isEqualToString:token]) return;
            if (stream) {
                [self playResolvedStream:stream token:token];
            } else {
                [self resolveYouTubeForTrack:track token:token];
            }
        }];
    } else {
        [self resolveYouTubeForTrack:track token:token];
    }
}

- (BOOL)trackLooksLikeMusicVideo:(BCLTrack *)track {
    NSString *titleLow = [track.title lowercaseString] ?: @"";
    NSArray<NSString *> *markers = @[@"official video", @"music video", @"video oficial", @"lyric video", @"(mv)", @"[mv]", @"official mv"];
    for (NSString *m in markers) {
        if ([titleLow containsString:m]) return YES;
    }
    NSString *art = [track.artworkURLString lowercaseString] ?: @"";
    // YouTube music videos use 16:9 i.ytimg.com thumbnails, whereas official Art Tracks (ATV) use lh3.googleusercontent.com square covers
    if ([art containsString:@"i.ytimg.com"] || [art containsString:@"ytimg.com/vi/"]) {
        return YES;
    }
    return NO;
}

- (void)resolveYouTubeForTrack:(BCLTrack *)track token:(NSString *)token {
    void (^resolveById)(NSString *) = ^(NSString *vid) {
        [[BCLInnerTubeClient sharedClient] resolveStreamForVideoId:vid completion:^(BCLResolvedStream *stream, NSString *errMsg) {
            if (![self.resolutionToken isEqualToString:token]) return;
            if (stream) {
                [self playResolvedStream:stream token:token];
            } else if (![vid isEqualToString:track.trackId]) {
                // Fallback to original trackId if ATV swap failed
                [[BCLInnerTubeClient sharedClient] resolveStreamForVideoId:track.trackId completion:^(BCLResolvedStream *fbStream, NSString *fbErr) {
                    if (![self.resolutionToken isEqualToString:token]) return;
                    if (fbStream) {
                        [self playResolvedStream:fbStream token:token];
                    } else {
                        self.isLoading = NO;
                        self.activeQualityLabel = @"";
                        [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
                        [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerErrorNotification object:(fbErr ?: @"Playback error")];
                    }
                }];
            } else {
                self.isLoading = NO;
                self.activeQualityLabel = @"";
                [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
                [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerErrorNotification object:(errMsg ?: @"Playback error")];
            }
        }];
    };

    if ([BCLStore sharedStore].preferMusicOnlyVersion && [self trackLooksLikeMusicVideo:track]) {
        [[BCLInnerTubeClient sharedClient] findOfficialAudioVideoIdForTrack:track completion:^(NSString * _Nullable atvId) {
            if (![self.resolutionToken isEqualToString:token]) return;
            resolveById(atvId.length > 0 ? atvId : track.trackId);
        }];
    } else {
        resolveById(track.trackId);
    }
}

- (void)playResolvedStream:(BCLResolvedStream *)stream token:(NSString *)token {
    if (![self.resolutionToken isEqualToString:token]) return;
    [self configureAudioSession];

    NSURL *playURL = stream.isExternal ? stream.url : [[BCLLocalAudioProxy sharedProxy] proxyURLForStream:stream];
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:playURL options:nil];
    AVPlayerItem *item = [AVPlayerItem playerItemWithAsset:asset];
    [self.player replaceCurrentItemWithPlayerItem:item];
    [self.player play];

    self.isLoading = NO;
    self.isPlaying = YES;
    if (stream.durationSeconds > 0) self.duration = stream.durationSeconds;
    self.activeQualityLabel = stream.qualityLabel ?: @"AAC";
    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)togglePlayPause {
    if (self.isPlaying) [self pause];
    else [self play];
}

- (void)play {
    if (!self.currentTrack) return;
    if (!self.player.currentItem && !self.isLoading) {
        [self startCurrentTrackForceOriginal:NO];
        return;
    }
    [self configureAudioSession];
    [self.player play];
    self.isPlaying = YES;
    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)pause {
    [self.player pause];
    self.isPlaying = NO;
    [self updateNowPlayingInfo];
    [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)nextTrack {
    if (self.queueMut.count == 0) return;
    if (self.isShuffleEnabled && self.queueMut.count > 1) {
        NSInteger next = arc4random_uniform((uint32_t)self.queueMut.count);
        while (next == self.currentIndex) next = arc4random_uniform((uint32_t)self.queueMut.count);
        self.currentIndex = next;
        [self startCurrentTrackForceOriginal:NO];
        return;
    }
    if (self.currentIndex + 1 < (NSInteger)self.queueMut.count) {
        self.currentIndex += 1;
        [self startCurrentTrackForceOriginal:NO];
    } else if (self.repeatMode == BCLRepeatModeAll) {
        self.currentIndex = 0;
        [self startCurrentTrackForceOriginal:NO];
    } else {
        [self pause];
    }
}

- (void)previousTrack {
    if (self.currentTime > 3.0) {
        [self seekToSeconds:0];
        return;
    }
    if (self.currentIndex > 0) {
        self.currentIndex -= 1;
        [self startCurrentTrackForceOriginal:NO];
    } else {
        [self seekToSeconds:0];
    }
}

- (void)seekToSeconds:(NSTimeInterval)seconds {
    NSTimeInterval clamped = MAX(0, MIN(seconds, MAX(self.duration, 1)));
    CMTime cm = CMTimeMakeWithSeconds(clamped, 600);
    __weak typeof(self) weakSelf = self;
    [self.player seekToTime:cm completionHandler:^(BOOL finished) {
        weakSelf.currentTime = clamped;
        [weakSelf updateNowPlayingInfo];
        [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerTimeDidUpdateNotification object:nil];
    }];
}

- (void)toggleShuffle {
    self.isShuffleEnabled = !self.isShuffleEnabled;
    [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)cycleRepeatMode {
    self.repeatMode = (BCLRepeatMode)((self.repeatMode + 1) % 3);
    [[NSNotificationCenter defaultCenter] postNotificationName:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)updateNowPlayingInfo {
    BCLTrack *track = self.currentTrack;
    if (!track) return;
    NSMutableDictionary *info = [NSMutableDictionary dictionary];
    info[MPMediaItemPropertyTitle] = track.title ?: @"";
    info[MPMediaItemPropertyArtist] = track.artist ?: @"";
    if (track.album) info[MPMediaItemPropertyAlbumTitle] = track.album;
    info[MPMediaItemPropertyPlaybackDuration] = @(self.duration);
    info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = @(self.currentTime);
    info[MPNowPlayingInfoPropertyPlaybackRate] = @(self.isPlaying ? 1.0 : 0.0);
    if (self.currentArtwork) {
        info[MPMediaItemPropertyArtwork] = [[MPMediaItemArtwork alloc] initWithImage:self.currentArtwork];
    }
    [MPNowPlayingInfoCenter defaultCenter].nowPlayingInfo = info;
}

@end
