#import "BCLInnerTubeClient.h"
#import "BCLStore.h"
#import "BCLL10n.h"
#import <CommonCrypto/CommonDigest.h>

@interface BCLInnerTubeClient ()
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation BCLInnerTubeClient

+ (instancetype)sharedClient {
    static BCLInnerTubeClient *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[BCLInnerTubeClient alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.timeoutIntervalForRequest = 15;
        cfg.HTTPShouldSetCookies = NO;
        cfg.HTTPCookieAcceptPolicy = NSHTTPCookieAcceptPolicyNever;
        _session = [NSURLSession sessionWithConfiguration:cfg];
    }
    return self;
}

#pragma mark - Auth Helper (SAPISIDHASH)

- (NSString *)sha1Hex:(NSString *)input {
    NSData *data = [input dataUsingEncoding:NSUTF8StringEncoding];
    unsigned char digest[CC_SHA1_DIGEST_LENGTH];
    CC_SHA1(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:CC_SHA1_DIGEST_LENGTH * 2];
    for (int i = 0; i < CC_SHA1_DIGEST_LENGTH; i++) {
        [hex appendFormat:@"%02x", digest[i]];
    }
    return [hex copy];
}

- (NSDictionary<NSString *, NSString *> *)deduplicatedCookieMap:(NSString *)cookie {
    NSMutableDictionary<NSString *, NSString *> *map = [NSMutableDictionary dictionary];
    for (NSString *part in [cookie componentsSeparatedByString:@";"]) {
        NSString *trimmed = [part stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        NSRange eq = [trimmed rangeOfString:@"="];
        if (eq.location != NSNotFound && eq.location > 0) {
            NSString *k = [trimmed substringToIndex:eq.location];
            NSString *v = [trimmed substringFromIndex:eq.location + 1];
            map[k] = v; // Keeps latest value (youtube.com overrides earlier google.com if duplicated)
        }
    }
    return map;
}

- (nullable NSString *)sapisidHashFromCookieMap:(NSDictionary<NSString *, NSString *> *)map {
    NSString *sapisid = map[@"SAPISID"];
    NSString *sapisid1p = map[@"__Secure-1PAPISID"];
    NSString *sapisid3p = map[@"__Secure-3PAPISID"];
    NSString *base = sapisid.length > 0 ? sapisid : (sapisid3p.length > 0 ? sapisid3p : sapisid1p);
    if (base.length == 0) return nil;

    long ts = (long)[[NSDate date] timeIntervalSince1970];
    NSString *origin = @"https://music.youtube.com";
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    [parts addObject:[NSString stringWithFormat:@"SAPISIDHASH %ld_%@", ts, [self sha1Hex:[NSString stringWithFormat:@"%ld %@ %@", ts, base, origin]]]];
    if (sapisid1p.length > 0) {
        [parts addObject:[NSString stringWithFormat:@"SAPISID1PHASH %ld_%@", ts, [self sha1Hex:[NSString stringWithFormat:@"%ld %@ %@", ts, sapisid1p, origin]]]];
    }
    if (sapisid3p.length > 0) {
        [parts addObject:[NSString stringWithFormat:@"SAPISID3PHASH %ld_%@", ts, [self sha1Hex:[NSString stringWithFormat:@"%ld %@ %@", ts, sapisid3p, origin]]]];
    }
    return [parts componentsJoinedByString:@" "];
}

- (NSMutableURLRequest *)webRemixRequest:(NSString *)endpoint body:(NSDictionary *)extraBody authenticated:(BOOL)authenticated {
    NSURL *url = [NSURL URLWithString:[NSString stringWithFormat:@"https://music.youtube.com/youtubei/v1/%@?prettyPrint=false", endpoint]];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"POST";
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [req setValue:@"https://music.youtube.com" forHTTPHeaderField:@"Origin"];
    [req setValue:@"https://music.youtube.com" forHTTPHeaderField:@"X-Origin"];
    [req setValue:@"https://music.youtube.com/" forHTTPHeaderField:@"Referer"];
    [req setValue:@"67" forHTTPHeaderField:@"X-YouTube-Client-Name"];
    [req setValue:@"1.20241218.01.00" forHTTPHeaderField:@"X-YouTube-Client-Version"];
    [req setValue:@"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36" forHTTPHeaderField:@"User-Agent"];

    if (authenticated) {
        NSString *cookie = [BCLStore sharedStore].youtubeCookie;
        if (cookie.length > 0) {
            NSDictionary<NSString *, NSString *> *map = [self deduplicatedCookieMap:cookie];
            NSMutableArray<NSString *> *cleanPairs = [NSMutableArray arrayWithCapacity:map.count];
            for (NSString *k in map) [cleanPairs addObject:[NSString stringWithFormat:@"%@=%@", k, map[k]]];
            [req setValue:[cleanPairs componentsJoinedByString:@"; "] forHTTPHeaderField:@"Cookie"];
            [req setValue:@"0" forHTTPHeaderField:@"X-Goog-AuthUser"];
            NSString *auth = [self sapisidHashFromCookieMap:map];
            if (auth) [req setValue:auth forHTTPHeaderField:@"Authorization"];
        }
    }

    NSMutableDictionary *payload = [NSMutableDictionary dictionaryWithDictionary:extraBody ?: @{}];
    payload[@"context"] = @{
        @"client": @{
            @"clientName": @"WEB_REMIX",
            @"clientVersion": @"1.20241218.01.00",
            @"hl": [BCLL10n isSpanish] ? @"es" : @"en",
            @"gl": [BCLL10n isSpanish] ? @"ES" : @"US"
        }
    };
    req.HTTPBody = [NSJSONSerialization dataWithJSONObject:payload options:0 error:nil];
    return req;
}

#pragma mark - Search

- (void)search:(NSString *)query completion:(void (^)(NSArray<BCLTrack *> *, NSArray<BCLCollection *> *))completion {
    NSMutableURLRequest *req = [self webRemixRequest:@"search" body:@{@"query": query ?: @""} authenticated:NO];
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray<BCLTrack *> *tracks = [NSMutableArray array];
        NSMutableArray<BCLCollection *> *collections = [NSMutableArray array];
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                [self collectItemsFromNode:json tracks:tracks collections:collections];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(tracks, collections);
        });
    }] resume];
}

#pragma mark - Home / Explore

- (void)fetchHomeExplore:(BOOL)isExplore completion:(void (^)(NSArray<BCLHomeShelf *> *))completion {
    NSString *browseId = isExplore ? @"FEmusic_explore" : @"FEmusic_home";
    NSMutableURLRequest *req = [self webRemixRequest:@"browse" body:@{@"browseId": browseId} authenticated:!isExplore];
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray<BCLHomeShelf *> *shelves = [NSMutableArray array];
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                [self extractShelvesFromNode:json outShelves:shelves];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(shelves);
        });
    }] resume];
}

#pragma mark - Signed-In Library Sync

- (void)fetchLibraryPlaylists:(void (^)(NSArray<BCLCollection *> *))completion {
    if ([BCLStore sharedStore].youtubeCookie.length == 0) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(@[]); });
        return;
    }
    NSMutableURLRequest *req = [self webRemixRequest:@"browse" body:@{@"browseId": @"FEmusic_liked_playlists"} authenticated:YES];
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray<BCLTrack *> *unused = [NSMutableArray array];
        NSMutableArray<BCLCollection *> *cols = [NSMutableArray array];
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                [self collectItemsFromNode:json tracks:unused collections:cols];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(cols); });
    }] resume];
}

- (void)fetchLibraryAlbums:(void (^)(NSArray<BCLCollection *> *))completion {
    if ([BCLStore sharedStore].youtubeCookie.length == 0) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(@[]); });
        return;
    }
    NSMutableURLRequest *req = [self webRemixRequest:@"browse" body:@{@"browseId": @"FEmusic_liked_albums"} authenticated:YES];
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray<BCLTrack *> *unused = [NSMutableArray array];
        NSMutableArray<BCLCollection *> *cols = [NSMutableArray array];
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                [self collectItemsFromNode:json tracks:unused collections:cols];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(cols); });
    }] resume];
}

- (void)fetchLibrarySongs:(void (^)(NSArray<BCLTrack *> *))completion {
    if ([BCLStore sharedStore].youtubeCookie.length == 0) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(@[]); });
        return;
    }
    NSMutableURLRequest *req = [self webRemixRequest:@"browse" body:@{@"browseId": @"FEmusic_liked_videos"} authenticated:YES];
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray<BCLTrack *> *tracks = [NSMutableArray array];
        NSMutableArray<BCLCollection *> *unused = [NSMutableArray array];
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                [self collectItemsFromNode:json tracks:tracks collections:unused];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(tracks); });
    }] resume];
}

#pragma mark - Collection / Album / Playlist Detail

- (void)fetchCollection:(NSString *)browseId completion:(void (^)(NSString * _Nullable, NSString * _Nullable, NSString * _Nullable, NSArray<BCLTrack *> *))completion {
    [self fetchCollectionDetail:browseId completion:^(NSString *title, NSString *subtitle, NSString *artwork, NSArray<BCLTrack *> *tracks, NSArray<BCLCollection *> *collections) {
        completion(title, subtitle, artwork, tracks);
    }];
}

- (void)fetchCollectionDetail:(NSString *)browseId completion:(void (^)(NSString * _Nullable, NSString * _Nullable, NSString * _Nullable, NSArray<BCLTrack *> *, NSArray<BCLCollection *> *))completion {
    NSMutableURLRequest *req = [self webRemixRequest:@"browse" body:@{@"browseId": browseId ?: @""} authenticated:YES];
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray<BCLTrack *> *tracks = [NSMutableArray array];
        NSMutableArray<BCLCollection *> *cols = [NSMutableArray array];
        NSString *title = nil;
        NSString *subtitle = nil;
        NSString *artwork = nil;
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *header = json[@"header"][@"musicDetailHeaderRenderer"]
                    ?: json[@"header"][@"musicImmersiveHeaderRenderer"]
                    ?: json[@"header"][@"musicResponsiveHeaderRenderer"];
                if ([header isKindOfClass:[NSDictionary class]]) {
                    title = [self joinedRuns:header[@"title"][@"runs"]];
                    subtitle = [self joinedRuns:header[@"subtitle"][@"runs"]];
                    artwork = [self bestThumbnailURL:header[@"thumbnail"]];
                }
                [self collectItemsFromNode:json tracks:tracks collections:cols];
                for (BCLTrack *t in tracks) {
                    if (t.artworkURLString.length == 0 && artwork.length > 0) {
                        t.artworkURLString = artwork;
                    }
                    if (t.album.length == 0 && title.length > 0 && ![browseId hasPrefix:@"UC"]) {
                        t.album = title;
                    }
                }
                // Filter out self-links and keep albums/singles/playlists cleanly deduplicated
                NSMutableArray<BCLCollection *> *filtered = [NSMutableArray array];
                NSMutableSet<NSString *> *seenIds = [NSMutableSet set];
                if (browseId.length > 0) [seenIds addObject:browseId];
                for (BCLCollection *c in cols) {
                    if (c.browseId.length == 0 || [seenIds containsObject:c.browseId]) continue;
                    if ([browseId hasPrefix:@"UC"] && [c.kind isEqualToString:@"artist"]) continue;
                    [seenIds addObject:c.browseId];
                    [filtered addObject:c];
                }
                cols = filtered;
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(title, subtitle, artwork, tracks, cols);
        });
    }] resume];
}

- (void)findOfficialAudioVideoIdForTrack:(BCLTrack *)track completion:(void (^)(NSString * _Nullable))completion {
    NSString *rawTitle = track.title ?: @"";
    NSString *artist = track.artist ?: @"";
    // Strip common music-video suffixes to get the clean studio track title
    NSString *cleanTitle = rawTitle;
    NSArray<NSString *> *patterns = @[
        @"\\([^)]*(official|music\\s*video|video\\s*oficial|lyric|audio|mv|hd|4k|live)[^)]*\\)",
        @"\\[[^\\]]*(official|music\\s*video|video\\s*oficial|lyric|audio|mv|hd|4k|live)[^\\]]*\\]"
    ];
    for (NSString *pat in patterns) {
        NSRegularExpression *rx = [NSRegularExpression regularExpressionWithPattern:pat options:NSRegularExpressionCaseInsensitive error:nil];
        cleanTitle = [rx stringByReplacingMatchesInString:cleanTitle options:0 range:NSMakeRange(0, cleanTitle.length) withTemplate:@""];
    }
    cleanTitle = [cleanTitle stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (cleanTitle.length == 0) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(nil); });
        return;
    }

    NSString *query = (artist.length > 0) ? [NSString stringWithFormat:@"%@ %@", cleanTitle, artist] : cleanTitle;
    // Official YouTube Music Songs-only (ATV studio audio) search filter
    NSMutableURLRequest *req = [self webRemixRequest:@"search" body:@{
        @"query": query,
        @"params": @"EgWKAQIIAWoKEAkQBRAKEAMQBA%3D%3D"
    } authenticated:NO];

    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSString *matchedId = nil;
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSMutableArray<BCLTrack *> *tracks = [NSMutableArray array];
                NSMutableArray<BCLCollection *> *unused = [NSMutableArray array];
                [self collectItemsFromNode:json tracks:tracks collections:unused];
                NSString *wantTitle = [cleanTitle lowercaseString];
                for (BCLTrack *cand in tracks) {
                    if (cand.trackId.length == 0) continue;
                    NSString *ct = [cand.title lowercaseString] ?: @"";
                    if ([ct containsString:wantTitle] || [wantTitle containsString:ct]) {
                        matchedId = cand.trackId;
                        break;
                    }
                }
                if (!matchedId && tracks.firstObject.trackId.length > 0) {
                    matchedId = tracks.firstObject.trackId;
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(matchedId);
        });
    }] resume];
}

#pragma mark - Up Next Recommendations

- (void)fetchUpNext:(NSString *)videoId completion:(void (^)(NSArray<BCLTrack *> *))completion {
    NSMutableURLRequest *req = [self webRemixRequest:@"next" body:@{@"videoId": videoId ?: @"", @"enablePersistentPlaylistPanel": @YES, @"isAudioOnly": @YES} authenticated:NO];
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray<BCLTrack *> *tracks = [NSMutableArray array];
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                [self collectPlaylistPanelTracks:json outTracks:tracks];
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(tracks);
        });
    }] resume];
}

#pragma mark - Native YouTube Music Lyrics (iOS 8 TLS compatible!)

- (nullable NSString *)findLyricsBrowseIdInNode:(id)node {
    if ([node isKindOfClass:[NSArray class]]) {
        for (id child in node) {
            NSString *found = [self findLyricsBrowseIdInNode:child];
            if (found.length > 0) return found;
        }
    } else if ([node isKindOfClass:[NSDictionary class]]) {
        NSDictionary *d = (NSDictionary *)node;
        NSString *bid = d[@"browseEndpoint"][@"browseId"];
        if ([bid isKindOfClass:[NSString class]] && [bid hasPrefix:@"MPLYt"]) {
            return bid;
        }
        for (id val in d.allValues) {
            NSString *found = [self findLyricsBrowseIdInNode:val];
            if (found.length > 0) return found;
        }
    }
    return nil;
}

- (void)extractYTLyricsFromNode:(id)node outLines:(NSMutableArray<BCLLyricLine *> *)outLines isSynced:(BOOL *)syncedOut {
    if ([node isKindOfClass:[NSArray class]]) {
        for (id child in node) {
            [self extractYTLyricsFromNode:child outLines:outLines isSynced:syncedOut];
        }
        return;
    }
    if (![node isKindOfClass:[NSDictionary class]]) return;
    NSDictionary *d = (NSDictionary *)node;

    // 1. Synced timed lyrics (timedLyricsData)
    NSArray *timed = d[@"timedLyricsData"];
    if ([timed isKindOfClass:[NSArray class]] && timed.count > 0) {
        for (NSDictionary *item in timed) {
            if (![item isKindOfClass:[NSDictionary class]]) continue;
            NSString *txt = item[@"lyricLine"];
            NSDictionary *cue = item[@"cueRange"];
            if ([txt isKindOfClass:[NSString class]] && txt.length > 0) {
                BCLLyricLine *line = [[BCLLyricLine alloc] init];
                line.text = txt;
                line.time = [cue[@"startTimeMilliseconds"] doubleValue] / 1000.0;
                [outLines addObject:line];
            }
        }
        if (outLines.count > 0 && syncedOut) *syncedOut = YES;
        return;
    }

    // 2. Plain lyrics (musicDescriptionShelfRenderer)
    NSDictionary *desc = d[@"musicDescriptionShelfRenderer"];
    if ([desc isKindOfClass:[NSDictionary class]] && outLines.count == 0) {
        NSString *full = [self joinedRuns:desc[@"description"][@"runs"]];
        if (full.length > 0) {
            for (NSString *raw in [full componentsSeparatedByString:@"\n"]) {
                BCLLyricLine *line = [[BCLLyricLine alloc] init];
                line.text = raw;
                line.time = 0;
                [outLines addObject:line];
            }
            return;
        }
    }

    for (id val in d.allValues) {
        [self extractYTLyricsFromNode:val outLines:outLines isSynced:syncedOut];
    }
}

- (NSMutableURLRequest *)androidMusicBrowseRequest:(NSString *)browseId {
    NSURL *url = [NSURL URLWithString:@"https://music.youtube.com/youtubei/v1/browse?prettyPrint=false"];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"POST";
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [req setValue:@"com.google.android.apps.youtube.music/7.27.52 (Linux; U; Android 14) gzip" forHTTPHeaderField:@"User-Agent"];
    NSDictionary *body = @{
        @"browseId": browseId ?: @"",
        @"context": @{
            @"client": @{
                @"clientName": @"ANDROID_MUSIC",
                @"clientVersion": @"7.27.52",
                @"osName": @"Android",
                @"osVersion": @"14",
                @"hl": [BCLL10n isSpanish] ? @"es" : @"en",
                @"gl": [BCLL10n isSpanish] ? @"ES" : @"US"
            }
        }
    };
    req.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];
    return req;
}

- (void)fetchLyricsForVideoId:(NSString *)videoId completion:(void (^)(NSArray<BCLLyricLine *> *, BOOL))completion {
    if (videoId.length == 0) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(@[], NO); });
        return;
    }
    NSMutableURLRequest *nextReq = [self webRemixRequest:@"next" body:@{@"videoId": videoId, @"enablePersistentPlaylistPanel": @YES, @"isAudioOnly": @YES} authenticated:NO];
    __weak typeof(self) weakSelf = self;
    [[self.session dataTaskWithRequest:nextReq completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSString *lyricsId = nil;
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            lyricsId = [weakSelf findLyricsBrowseIdInNode:json];
        }
        if (lyricsId.length == 0) {
            dispatch_async(dispatch_get_main_queue(), ^{ completion(@[], NO); });
            return;
        }
        // Try ANDROID_MUSIC first — returns millisecond-synced timedLyricsData!
        NSMutableURLRequest *amReq = [weakSelf androidMusicBrowseRequest:lyricsId];
        [[weakSelf.session dataTaskWithRequest:amReq completionHandler:^(NSData *amData, NSURLResponse *amResp, NSError *amErr) {
            NSMutableArray<BCLLyricLine *> *lines = [NSMutableArray array];
            BOOL synced = NO;
            if (amData.length > 0) {
                id amJson = [NSJSONSerialization JSONObjectWithData:amData options:0 error:nil];
                [weakSelf extractYTLyricsFromNode:amJson outLines:lines isSynced:&synced];
            }
            if (lines.count > 0 && synced) {
                dispatch_async(dispatch_get_main_queue(), ^{ completion(lines, YES); });
                return;
            }
            // Fallback to WEB_REMIX browse if ANDROID_MUSIC didn't return synced lines
            NSMutableURLRequest *browseReq = [weakSelf webRemixRequest:@"browse" body:@{@"browseId": lyricsId} authenticated:NO];
            [[weakSelf.session dataTaskWithRequest:browseReq completionHandler:^(NSData *bData, NSURLResponse *bResp, NSError *bErr) {
                NSMutableArray<BCLLyricLine *> *fallbackLines = [NSMutableArray array];
                BOOL fbSynced = NO;
                if (bData.length > 0) {
                    id bJson = [NSJSONSerialization JSONObjectWithData:bData options:0 error:nil];
                    [weakSelf extractYTLyricsFromNode:bJson outLines:fallbackLines isSynced:&fbSynced];
                }
                NSArray *finalLines = (lines.count > 0) ? lines : fallbackLines;
                BOOL finalSynced = (lines.count > 0) ? synced : fbSynced;
                dispatch_async(dispatch_get_main_queue(), ^{ completion(finalLines, finalSynced); });
            }] resume];
        }] resume];
    }] resume];
}

#pragma mark - Stream Resolution (ANDROID_VR -> IOS fallback)

- (void)resolveStreamForVideoId:(NSString *)videoId completion:(void (^)(BCLResolvedStream * _Nullable, NSString * _Nullable))completion {
    NSArray<NSDictionary *> *profiles = @[
        @{
            @"clientName": @"ANDROID_VR",
            @"clientVersion": @"1.60.19",
            @"deviceMake": @"Oculus",
            @"deviceModel": @"Quest 3",
            @"osName": @"Android",
            @"osVersion": @"12L",
            @"ua": @"com.google.android.apps.youtube.vr.oculus/1.60.19 (Linux; U; Android 12L; eureka-user Build/SQ3A.220605.009.A1) gzip"
        },
        @{
            @"clientName": @"IOS",
            @"clientVersion": @"20.03.02",
            @"deviceMake": @"Apple",
            @"deviceModel": @"iPhone16,2",
            @"osName": @"iPhone",
            @"osVersion": @"18.2.1.22C161",
            @"ua": @"com.google.ios.youtube/20.03.02 (iPhone16,2; U; CPU iOS 18_2_1 like Mac OS X)"
        }
    ];
    [self tryResolveVideoId:videoId profiles:profiles index:0 completion:completion];
}

- (void)tryResolveVideoId:(NSString *)videoId profiles:(NSArray<NSDictionary *> *)profiles index:(NSUInteger)idx completion:(void (^)(BCLResolvedStream * _Nullable, NSString * _Nullable))completion {
    if (idx >= profiles.count) {
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(nil, [BCLL10n t:@"Could not load YouTube audio stream." es:@"No se pudo cargar el audio de YouTube."]);
        });
        return;
    }

    NSDictionary *p = profiles[idx];
    NSURL *url = [NSURL URLWithString:@"https://www.youtube.com/youtubei/v1/player?prettyPrint=false"];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.HTTPMethod = @"POST";
    [req setValue:@"application/json" forHTTPHeaderField:@"Content-Type"];
    [req setValue:p[@"ua"] forHTTPHeaderField:@"User-Agent"];

    NSDictionary *body = @{
        @"videoId": videoId,
        @"contentCheckOk": @YES,
        @"racyCheckOk": @YES,
        @"context": @{
            @"client": @{
                @"clientName": p[@"clientName"],
                @"clientVersion": p[@"clientVersion"],
                @"deviceMake": p[@"deviceMake"],
                @"deviceModel": p[@"deviceModel"],
                @"osName": p[@"osName"],
                @"osVersion": p[@"osVersion"],
                @"hl": @"en",
                @"gl": @"US"
            }
        }
    };
    req.HTTPBody = [NSJSONSerialization dataWithJSONObject:body options:0 error:nil];

    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        BCLResolvedStream *resolved = nil;
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
                resolved = [self extractBestAudioFromPlayerJSON:json userAgent:p[@"ua"]];
            }
        }
        if (resolved) {
            dispatch_async(dispatch_get_main_queue(), ^{
                completion(resolved, nil);
            });
        } else {
            [self tryResolveVideoId:videoId profiles:profiles index:idx + 1 completion:completion];
        }
    }] resume];
}

- (nullable BCLResolvedStream *)extractBestAudioFromPlayerJSON:(NSDictionary *)json userAgent:(NSString *)ua {
    NSDictionary *streaming = json[@"streamingData"];
    if (![streaming isKindOfClass:[NSDictionary class]]) return nil;

    NSArray *adaptive = streaming[@"adaptiveFormats"];
    if (![adaptive isKindOfClass:[NSArray class]]) return nil;

    NSDictionary *best = nil;
    NSInteger bestBitrate = 0;
    for (NSDictionary *fmt in adaptive) {
        if (![fmt isKindOfClass:[NSDictionary class]]) continue;
        NSString *mime = fmt[@"mimeType"];
        NSString *urlStr = fmt[@"url"];
        if (![mime isKindOfClass:[NSString class]] || ![urlStr isKindOfClass:[NSString class]]) continue;
        // Prefer audio/mp4 (AAC M4A) — hardware-decoded natively on iOS 8–11!
        if (![mime hasPrefix:@"audio/mp4"]) continue;
        NSInteger br = [fmt[@"bitrate"] integerValue];
        if (br > bestBitrate) {
            bestBitrate = br;
            best = fmt;
        }
    }

    if (!best) return nil;
    NSURL *streamURL = [NSURL URLWithString:best[@"url"]];
    if (!streamURL) return nil;

    BCLResolvedStream *rs = [[BCLResolvedStream alloc] init];
    rs.url = streamURL;
    rs.sourceName = @"YouTube Music";
    rs.isExternal = NO;
    rs.qualityLabel = [NSString stringWithFormat:@"AAC %ld kbps", (long)MAX(64, bestBitrate / 1000)];
    rs.contentLength = [best[@"contentLength"] longLongValue];
    NSDictionary *initRange = best[@"initRange"];
    if ([initRange isKindOfClass:[NSDictionary class]]) {
        rs.initRangeStart = [initRange[@"start"] longLongValue];
        rs.initRangeEnd = [initRange[@"end"] longLongValue];
    }
    NSDictionary *indexRange = best[@"indexRange"];
    if ([indexRange isKindOfClass:[NSDictionary class]]) {
        rs.indexRangeStart = [indexRange[@"start"] longLongValue];
        rs.indexRangeEnd = [indexRange[@"end"] longLongValue];
    }
    rs.audioSampleRate = [best[@"audioSampleRate"] integerValue];
    rs.audioChannels = [best[@"audioChannels"] integerValue];
    double ms = [best[@"approxDurationMs"] doubleValue];
    if (ms > 0) {
        rs.durationSeconds = ms / 1000.0;
    } else {
        rs.durationSeconds = [json[@"videoDetails"][@"lengthSeconds"] doubleValue];
    }
    rs.headers = @{@"User-Agent": ua ?: @"Mozilla/5.0"};
    return rs;
}

#pragma mark - JSON Tree Parsers

- (NSString *)joinedRuns:(id)runs {
    if (![runs isKindOfClass:[NSArray class]]) return @"";
    NSMutableString *out = [NSMutableString string];
    for (NSDictionary *r in runs) {
        if ([r isKindOfClass:[NSDictionary class]] && [r[@"text"] isKindOfClass:[NSString class]]) {
            [out appendString:r[@"text"]];
        }
    }
    return [out copy];
}

- (nullable NSString *)bestThumbnailURL:(id)thumbNode {
    if (![thumbNode isKindOfClass:[NSDictionary class]]) return nil;
    NSArray *arr = thumbNode[@"musicThumbnailRenderer"][@"thumbnail"][@"thumbnails"]
        ?: thumbNode[@"thumbnails"];
    if (![arr isKindOfClass:[NSArray class]] || arr.count == 0) return nil;
    NSDictionary *last = arr.lastObject;
    return [last isKindOfClass:[NSDictionary class]] ? last[@"url"] : nil;
}

- (NSTimeInterval)parseDurationText:(NSString *)text {
    NSArray<NSString *> *parts = [text componentsSeparatedByString:@":"];
    if (parts.count == 2) {
        return [parts[0] doubleValue] * 60.0 + [parts[1] doubleValue];
    } else if (parts.count == 3) {
        return [parts[0] doubleValue] * 3600.0 + [parts[1] doubleValue] * 60.0 + [parts[2] doubleValue];
    }
    return 0;
}

- (void)extractShelvesFromNode:(id)node outShelves:(NSMutableArray<BCLHomeShelf *> *)shelves {
    if ([node isKindOfClass:[NSArray class]]) {
        for (id child in node) {
            [self extractShelvesFromNode:child outShelves:shelves];
        }
        return;
    }
    if (![node isKindOfClass:[NSDictionary class]]) return;

    NSDictionary *dict = (NSDictionary *)node;
    NSDictionary *carousel = dict[@"musicCarouselShelfRenderer"];
    if ([carousel isKindOfClass:[NSDictionary class]]) {
        NSString *title = [self joinedRuns:carousel[@"header"][@"musicCarouselShelfBasicHeaderRenderer"][@"title"][@"runs"]];
        NSMutableArray<BCLTrack *> *tracks = [NSMutableArray array];
        NSMutableArray<BCLCollection *> *cols = [NSMutableArray array];
        [self collectItemsFromNode:carousel[@"contents"] tracks:tracks collections:cols];
        if (title.length > 0 && (tracks.count > 0 || cols.count > 0)) {
            BCLHomeShelf *shelf = [[BCLHomeShelf alloc] init];
            shelf.title = title;
            shelf.tracks = tracks;
            shelf.collections = cols;
            [shelves addObject:shelf];
        }
        return;
    }

    for (id val in dict.allValues) {
        [self extractShelvesFromNode:val outShelves:shelves];
    }
}

- (void)collectItemsFromNode:(id)node tracks:(NSMutableArray<BCLTrack *> *)tracks collections:(NSMutableArray<BCLCollection *> *)collections {
    if ([node isKindOfClass:[NSArray class]]) {
        for (id child in node) {
            [self collectItemsFromNode:child tracks:tracks collections:collections];
        }
        return;
    }
    if (![node isKindOfClass:[NSDictionary class]]) return;

    NSDictionary *dict = (NSDictionary *)node;

    // Top Result card (musicCardShelfRenderer — often an Artist, Album, or top Song!)
    NSDictionary *cardShelf = dict[@"musicCardShelfRenderer"];
    if ([cardShelf isKindOfClass:[NSDictionary class]]) {
        NSString *title = [self joinedRuns:cardShelf[@"title"][@"runs"]];
        NSString *subtitle = [self joinedRuns:cardShelf[@"subtitle"][@"runs"]];
        NSString *art = [self bestThumbnailURL:cardShelf[@"thumbnail"]];
        NSString *browseId = cardShelf[@"title"][@"runs"][0][@"navigationEndpoint"][@"browseEndpoint"][@"browseId"]
            ?: cardShelf[@"onTap"][@"browseEndpoint"][@"browseId"];
        NSString *videoId = cardShelf[@"title"][@"runs"][0][@"navigationEndpoint"][@"watchEndpoint"][@"videoId"]
            ?: cardShelf[@"onTap"][@"watchEndpoint"][@"videoId"];
        if (browseId.length > 0 && title.length > 0) {
            BCLCollection *c = [[BCLCollection alloc] init];
            c.browseId = browseId;
            c.title = title;
            c.subtitle = subtitle;
            c.artworkURLString = art;
            c.kind = [browseId hasPrefix:@"UC"] ? @"artist" : ([browseId hasPrefix:@"MPRE"] ? @"album" : @"playlist");
            [collections addObject:c];
        } else if (videoId.length > 0 && title.length > 0) {
            BCLTrack *t = [[BCLTrack alloc] init];
            t.trackId = videoId;
            t.title = title;
            t.artist = subtitle;
            t.artworkURLString = art;
            t.sourceName = @"YouTube Music";
            [tracks addObject:t];
        }
        [self collectItemsFromNode:cardShelf[@"contents"] tracks:tracks collections:collections];
        return;
    }

    // Song / list item
    NSDictionary *listItem = dict[@"musicResponsiveListItemRenderer"];
    if ([listItem isKindOfClass:[NSDictionary class]]) {
        NSString *videoId = listItem[@"playlistItemData"][@"videoId"]
            ?: listItem[@"overlay"][@"musicItemThumbnailOverlayRenderer"][@"content"][@"musicPlayButtonRenderer"][@"playNavigationEndpoint"][@"watchEndpoint"][@"videoId"];
        NSString *browseId = listItem[@"navigationEndpoint"][@"browseEndpoint"][@"browseId"];
        NSArray *flex = listItem[@"flexColumns"];
        NSString *title = @"";
        NSString *subtitle = @"";
        NSTimeInterval dur = 0;
        if ([flex isKindOfClass:[NSArray class]]) {
            if (flex.count > 0) {
                title = [self joinedRuns:flex[0][@"musicResponsiveListItemFlexColumnRenderer"][@"text"][@"runs"]];
            }
            if (flex.count > 1) {
                NSArray *runs = flex[1][@"musicResponsiveListItemFlexColumnRenderer"][@"text"][@"runs"];
                subtitle = [self joinedRuns:runs];
                if ([runs isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *r in runs) {
                        NSString *t = r[@"text"];
                        if ([t isKindOfClass:[NSString class]] && [t containsString:@":"]) {
                            NSTimeInterval d = [self parseDurationText:t];
                            if (d > 0) dur = d;
                        }
                    }
                }
            }
        }
        NSArray *fixedCols = listItem[@"fixedColumns"];
        if (dur == 0 && [fixedCols isKindOfClass:[NSArray class]] && fixedCols.count > 0) {
            NSString *ft = [self joinedRuns:fixedCols[0][@"musicResponsiveListItemFixedColumnRenderer"][@"text"][@"runs"]];
            dur = [self parseDurationText:ft];
        }
        NSString *art = [self bestThumbnailURL:listItem[@"thumbnail"]];

        if (videoId.length > 0 && title.length > 0) {
            BCLTrack *t = [[BCLTrack alloc] init];
            t.trackId = videoId;
            t.title = title;
            t.artist = [[subtitle componentsSeparatedByString:@" • "].firstObject ?: subtitle stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
            t.durationSeconds = dur;
            t.artworkURLString = art;
            t.sourceName = @"YouTube Music";
            [tracks addObject:t];
        } else if (browseId.length > 0 && title.length > 0) {
            BCLCollection *c = [[BCLCollection alloc] init];
            c.browseId = browseId;
            c.title = title;
            c.subtitle = subtitle;
            c.artworkURLString = art;
            c.kind = [browseId hasPrefix:@"UC"] ? @"artist" : ([browseId hasPrefix:@"MPRE"] ? @"album" : @"playlist");
            [collections addObject:c];
        }
        return;
    }

    // Two-row card (Album / Playlist / Song card in Home/Explore)
    NSDictionary *twoRow = dict[@"musicTwoRowItemRenderer"];
    if ([twoRow isKindOfClass:[NSDictionary class]]) {
        NSString *title = [self joinedRuns:twoRow[@"title"][@"runs"]];
        NSString *subtitle = [self joinedRuns:twoRow[@"subtitle"][@"runs"]];
        NSString *art = [self bestThumbnailURL:twoRow[@"thumbnailRenderer"]];
        NSString *videoId = twoRow[@"navigationEndpoint"][@"watchEndpoint"][@"videoId"];
        NSString *browseId = twoRow[@"navigationEndpoint"][@"browseEndpoint"][@"browseId"];
        if (videoId.length > 0 && title.length > 0) {
            BCLTrack *t = [[BCLTrack alloc] init];
            t.trackId = videoId;
            t.title = title;
            t.artist = subtitle;
            t.artworkURLString = art;
            t.sourceName = @"YouTube Music";
            [tracks addObject:t];
        } else if (browseId.length > 0 && title.length > 0) {
            BCLCollection *c = [[BCLCollection alloc] init];
            c.browseId = browseId;
            c.title = title;
            c.subtitle = subtitle;
            c.artworkURLString = art;
            c.kind = [browseId hasPrefix:@"UC"] ? @"artist" : ([browseId hasPrefix:@"MPRE"] ? @"album" : @"playlist");
            [collections addObject:c];
        }
        return;
    }

    for (id val in dict.allValues) {
        [self collectItemsFromNode:val tracks:tracks collections:collections];
    }
}

- (void)collectPlaylistPanelTracks:(id)node outTracks:(NSMutableArray<BCLTrack *> *)tracks {
    if ([node isKindOfClass:[NSArray class]]) {
        for (id child in node) {
            [self collectPlaylistPanelTracks:child outTracks:tracks];
        }
        return;
    }
    if (![node isKindOfClass:[NSDictionary class]]) return;

    NSDictionary *dict = (NSDictionary *)node;
    NSDictionary *item = dict[@"playlistPanelVideoRenderer"];
    if ([item isKindOfClass:[NSDictionary class]]) {
        NSString *videoId = item[@"videoId"];
        NSString *title = [self joinedRuns:item[@"title"][@"runs"]];
        NSString *artist = [self joinedRuns:item[@"shortBylineText"][@"runs"]];
        NSString *lenText = [self joinedRuns:item[@"lengthText"][@"runs"]];
        NSString *art = [self bestThumbnailURL:item[@"thumbnail"]];
        if (videoId.length > 0 && title.length > 0) {
            BCLTrack *t = [[BCLTrack alloc] init];
            t.trackId = videoId;
            t.title = title;
            t.artist = artist;
            t.durationSeconds = [self parseDurationText:lenText];
            t.artworkURLString = art;
            t.sourceName = @"YouTube Music";
            [tracks addObject:t];
        }
        return;
    }

    for (id val in dict.allValues) {
        [self collectPlaylistPanelTracks:val outTracks:tracks];
    }
}

@end
