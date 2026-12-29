#import "BCLStore.h"

NSString * const BCLLibraryDidChangeNotification = @"BCLLibraryDidChangeNotification";
NSString * const BCLThemeDidChangeNotification = @"BCLThemeDidChangeNotification";

@interface BCLStore ()
@property (nonatomic, strong) NSMutableArray<BCLTrack *> *favsMut;
@property (nonatomic, strong) NSMutableArray<BCLTrack *> *recentMut;
@property (nonatomic, strong) NSMutableArray<BCLTrack *> *lastQueueMut;
@property (nonatomic, assign) NSInteger lastIdx;
@property (nonatomic, strong) NSMutableSet<NSString *> *origAudioIDs;
@property (nonatomic, strong) NSURL *stateURL;
@end

@implementation BCLStore

+ (instancetype)sharedStore {
    static BCLStore *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[BCLStore alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _favsMut = [NSMutableArray array];
        _recentMut = [NSMutableArray array];
        _lastQueueMut = [NSMutableArray array];
        _lastIdx = -1;
        _origAudioIDs = [NSMutableSet set];
        _darkMode = NO; // Classic Apple Music iOS 8.4/9 is crisp white by default!
        _jioSaavnEnabled = YES;
        _preferMusicOnlyVersion = YES;
        _autoplayEnabled = YES;

        NSURL *docs = [[NSFileManager defaultManager] URLsForDirectory:NSDocumentDirectory inDomains:NSUserDomainMask].firstObject;
        _stateURL = [docs URLByAppendingPathComponent:@"bitchord_classic_state.json"];
        [self load];
    }
    return self;
}

- (NSArray<BCLTrack *> *)favorites { return [self.favsMut copy]; }
- (NSArray<BCLTrack *> *)recentlyPlayed { return [self.recentMut copy]; }
- (NSArray<BCLTrack *> *)lastQueue { return [self.lastQueueMut copy]; }
- (NSInteger)lastQueueIndex { return self.lastIdx; }

- (void)setDarkMode:(BOOL)darkMode {
    _darkMode = darkMode;
    [self save];
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:BCLThemeDidChangeNotification object:nil];
    });
}

- (void)setJioSaavnEnabled:(BOOL)jioSaavnEnabled {
    _jioSaavnEnabled = jioSaavnEnabled;
    [self save];
}

- (void)setPreferMusicOnlyVersion:(BOOL)preferMusicOnlyVersion {
    _preferMusicOnlyVersion = preferMusicOnlyVersion;
    [self save];
}

- (void)setAutoplayEnabled:(BOOL)autoplayEnabled {
    _autoplayEnabled = autoplayEnabled;
    [self save];
}

- (void)setYoutubeCookie:(NSString *)youtubeCookie {
    _youtubeCookie = [youtubeCookie copy];
    [self save];
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:BCLLibraryDidChangeNotification object:nil];
    });
}

- (BOOL)isFavorite:(BCLTrack *)track {
    for (BCLTrack *t in self.favsMut) {
        if ([t.trackId isEqualToString:track.trackId]) return YES;
    }
    return NO;
}

- (void)toggleFavorite:(BCLTrack *)track {
    NSUInteger found = NSNotFound;
    for (NSUInteger i = 0; i < self.favsMut.count; i++) {
        if ([self.favsMut[i].trackId isEqualToString:track.trackId]) {
            found = i;
            break;
        }
    }
    if (found != NSNotFound) {
        [self.favsMut removeObjectAtIndex:found];
    } else {
        [self.favsMut insertObject:[track copy] atIndex:0];
    }
    [self save];
}

- (void)recordPlayed:(BCLTrack *)track {
    NSMutableIndexSet *toRemove = [NSMutableIndexSet indexSet];
    for (NSUInteger i = 0; i < self.recentMut.count; i++) {
        if ([self.recentMut[i].trackId isEqualToString:track.trackId]) [toRemove addIndex:i];
    }
    [self.recentMut removeObjectsAtIndexes:toRemove];
    [self.recentMut insertObject:[track copy] atIndex:0];
    if (self.recentMut.count > 40) {
        [self.recentMut removeObjectsInRange:NSMakeRange(40, self.recentMut.count - 40)];
    }
    [self save];
}

- (void)saveLastQueue:(NSArray<BCLTrack *> *)queue currentIndex:(NSInteger)index {
    NSUInteger count = MIN(queue.count, 25);
    [self.lastQueueMut removeAllObjects];
    for (NSUInteger i = 0; i < count; i++) {
        [self.lastQueueMut addObject:[queue[i] copy]];
    }
    self.lastIdx = (index >= 0 && index < (NSInteger)count) ? index : (count > 0 ? 0 : -1);
    [self save];
}

- (BOOL)prefersOriginalAudioForTrackId:(NSString *)trackId {
    return [self.origAudioIDs containsObject:trackId];
}

- (void)setPrefersOriginalAudio:(BOOL)prefer forTrackId:(NSString *)trackId {
    if (prefer) [self.origAudioIDs addObject:trackId];
    else [self.origAudioIDs removeObject:trackId];
    [self save];
}

- (void)load {
    NSData *data = [NSData dataWithContentsOfURL:self.stateURL];
    if (!data) return;
    NSDictionary *dict = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if (![dict isKindOfClass:[NSDictionary class]]) return;

    if (dict[@"darkMode"]) _darkMode = [dict[@"darkMode"] boolValue];
    if (dict[@"jioSaavnEnabled"]) _jioSaavnEnabled = [dict[@"jioSaavnEnabled"] boolValue];
    if (dict[@"preferMusicOnlyVersion"]) _preferMusicOnlyVersion = [dict[@"preferMusicOnlyVersion"] boolValue];
    if (dict[@"autoplayEnabled"]) _autoplayEnabled = [dict[@"autoplayEnabled"] boolValue];
    if ([dict[@"youtubeCookie"] isKindOfClass:[NSString class]]) _youtubeCookie = dict[@"youtubeCookie"];

    for (NSDictionary *d in dict[@"favorites"]) {
        if ([d isKindOfClass:[NSDictionary class]]) [self.favsMut addObject:[[BCLTrack alloc] initWithDictionary:d]];
    }
    for (NSDictionary *d in dict[@"recentlyPlayed"]) {
        if ([d isKindOfClass:[NSDictionary class]]) [self.recentMut addObject:[[BCLTrack alloc] initWithDictionary:d]];
    }
    for (NSDictionary *d in dict[@"lastQueue"]) {
        if ([d isKindOfClass:[NSDictionary class]]) [self.lastQueueMut addObject:[[BCLTrack alloc] initWithDictionary:d]];
    }
    if (dict[@"lastQueueIndex"]) _lastIdx = [dict[@"lastQueueIndex"] integerValue];
    for (NSString *tid in dict[@"origAudioIDs"]) {
        if ([tid isKindOfClass:[NSString class]]) [self.origAudioIDs addObject:tid];
    }
}

- (void)save {
    NSMutableArray *favs = [NSMutableArray array];
    for (BCLTrack *t in self.favsMut) [favs addObject:[t toDictionary]];
    NSMutableArray *rec = [NSMutableArray array];
    for (BCLTrack *t in self.recentMut) [rec addObject:[t toDictionary]];
    NSMutableArray *lq = [NSMutableArray array];
    for (BCLTrack *t in self.lastQueueMut) [lq addObject:[t toDictionary]];

    NSMutableDictionary *dict = [NSMutableDictionary dictionary];
    dict[@"darkMode"] = @(self.darkMode);
    dict[@"jioSaavnEnabled"] = @(self.jioSaavnEnabled);
    dict[@"preferMusicOnlyVersion"] = @(self.preferMusicOnlyVersion);
    dict[@"autoplayEnabled"] = @(self.autoplayEnabled);
    if (self.youtubeCookie) dict[@"youtubeCookie"] = self.youtubeCookie;
    dict[@"favorites"] = favs;
    dict[@"recentlyPlayed"] = rec;
    dict[@"lastQueue"] = lq;
    dict[@"lastQueueIndex"] = @(self.lastIdx);
    dict[@"origAudioIDs"] = self.origAudioIDs.allObjects;

    NSData *data = [NSJSONSerialization dataWithJSONObject:dict options:0 error:nil];
    if (data) {
        [data writeToURL:self.stateURL atomically:YES];
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:BCLLibraryDidChangeNotification object:nil];
    });
}

@end
