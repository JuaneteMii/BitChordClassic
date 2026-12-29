#import "BCLLyricsService.h"
#import "BCLInnerTubeClient.h"

@interface BCLLyricsService () <NSURLSessionDelegate>
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation BCLLyricsService

+ (instancetype)sharedService {
    static BCLLyricsService *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[BCLLyricsService alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.timeoutIntervalForRequest = 12;
        _session = [NSURLSession sessionWithConfiguration:cfg delegate:self delegateQueue:nil];
    }
    return self;
}

// Trust Let's Encrypt ISRG Root X1 on iOS 8–10 (2015 trust store lacks ISRG Root X1 for lrclib.net)
- (void)URLSession:(NSURLSession *)session
didReceiveChallenge:(NSURLAuthenticationChallenge *)challenge
 completionHandler:(void (^)(NSURLSessionAuthChallengeDisposition, NSURLCredential * _Nullable))completionHandler {
    if ([challenge.protectionSpace.authenticationMethod isEqualToString:NSURLAuthenticationMethodServerTrust] &&
        challenge.protectionSpace.serverTrust != NULL &&
        [challenge.protectionSpace.host hasSuffix:@"lrclib.net"]) {
        NSURLCredential *cred = [NSURLCredential credentialForTrust:challenge.protectionSpace.serverTrust];
        completionHandler(NSURLSessionAuthChallengeUseCredential, cred);
    } else {
        completionHandler(NSURLSessionAuthChallengePerformDefaultHandling, nil);
    }
}

- (NSString *)cleanTitle:(NSString *)raw {
    if (raw.length == 0) return @"";
    NSString *s = raw;
    NSArray *patterns = @[@"\\s*\\((?i:official|lyric|audio|video|visualizer|explicit|feat\\.?|ft\\.?).*?\\)",
                          @"\\s*\\[(?i:official|lyric|audio|video|visualizer|explicit|feat\\.?|ft\\.?).*?\\]"];
    for (NSString *pat in patterns) {
        NSRegularExpression *rx = [NSRegularExpression regularExpressionWithPattern:pat options:0 error:nil];
        if (rx) s = [rx stringByReplacingMatchesInString:s options:0 range:NSMakeRange(0, s.length) withTemplate:@""];
    }
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

- (NSString *)cleanArtist:(NSString *)raw {
    if (raw.length == 0) return @"";
    NSString *s = raw;
    s = [s stringByReplacingOccurrencesOfString:@" - Topic" withString:@""];
    for (NSString *sep in @[@" • ", @", ", @" & ", @" feat. ", @" ft. "]) {
        NSRange r = [s rangeOfString:sep options:NSCaseInsensitiveSearch];
        if (r.location != NSNotFound && r.location > 0) {
            s = [s substringToIndex:r.location];
        }
    }
    return [s stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
}

- (NSArray<BCLLyricLine *> *)parseLRCLIBDict:(NSDictionary *)json isSynced:(BOOL *)syncedOut {
    NSMutableArray<BCLLyricLine *> *lines = [NSMutableArray array];
    BOOL synced = NO;
    NSString *syncedLRC = [json[@"syncedLyrics"] isKindOfClass:[NSString class]] ? json[@"syncedLyrics"] : nil;
    NSString *plain = [json[@"plainLyrics"] isKindOfClass:[NSString class]] ? json[@"plainLyrics"] : nil;
    if (syncedLRC.length > 0) {
        synced = YES;
        for (NSString *raw in [syncedLRC componentsSeparatedByString:@"\n"]) {
            if ([raw hasPrefix:@"["]) {
                NSRange close = [raw rangeOfString:@"]"];
                if (close.location != NSNotFound) {
                    NSString *ts = [raw substringWithRange:NSMakeRange(1, close.location - 1)];
                    NSString *txt = [[raw substringFromIndex:close.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                    NSArray *parts = [ts componentsSeparatedByString:@":"];
                    if (parts.count == 2 && txt.length > 0) {
                        BCLLyricLine *l = [[BCLLyricLine alloc] init];
                        l.time = [parts[0] doubleValue] * 60.0 + [parts[1] doubleValue];
                        l.text = txt;
                        [lines addObject:l];
                    }
                }
            }
        }
    } else if (plain.length > 0) {
        for (NSString *raw in [plain componentsSeparatedByString:@"\n"]) {
            BCLLyricLine *l = [[BCLLyricLine alloc] init];
            l.time = 0;
            l.text = raw;
            [lines addObject:l];
        }
    }
    if (syncedOut) *syncedOut = synced;
    return lines;
}

- (void)fetchLyricsForTrack:(BCLTrack *)track completion:(void (^)(NSArray<BCLLyricLine *> *, BOOL))completion {
    __weak typeof(self) weakSelf = self;
    // 1. Try YouTube Music's own native lyrics endpoint first (100% compatible with iOS 8.4.1 TLS!)
    [[BCLInnerTubeClient sharedClient] fetchLyricsForVideoId:track.trackId completion:^(NSArray<BCLLyricLine *> *ytLines, BOOL ytSynced) {
        if (ytLines.count > 0) {
            completion(ytLines, ytSynced);
            return;
        }
        // 2. Fallback to LRCLIB (works on iOS 10–11+)
        [weakSelf fetchFromLRCLIBForTrack:track completion:completion];
    }];
}

- (void)fetchFromLRCLIBForTrack:(BCLTrack *)track completion:(void (^)(NSArray<BCLLyricLine *> *, BOOL))completion {
    NSString *title = [self cleanTitle:track.title ?: @""];
    NSString *artist = [self cleanArtist:track.artist ?: @""];

    NSURLComponents *comps = [NSURLComponents componentsWithString:@"https://lrclib.net/api/get"];
    comps.queryItems = @[
        [NSURLQueryItem queryItemWithName:@"track_name" value:title],
        [NSURLQueryItem queryItemWithName:@"artist_name" value:artist]
    ];
    NSURL *url = comps.URL;
    if (!url) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(@[], NO); });
        return;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setValue:@"BitChordClassic/1.2 (iOS 8+)" forHTTPHeaderField:@"User-Agent"];

    __weak typeof(self) weakSelf = self;
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        BOOL synced = NO;
        NSArray<BCLLyricLine *> *lines = @[];
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]] && !json[@"statusCode"]) {
                lines = [weakSelf parseLRCLIBDict:json isSynced:&synced];
            }
        }
        if (lines.count > 0) {
            dispatch_async(dispatch_get_main_queue(), ^{ completion(lines, synced); });
        } else {
            // Fallback to /api/search?q=artist+title
            [weakSelf searchLyricsWithTitle:title artist:artist completion:completion];
        }
    }] resume];
}

- (void)searchLyricsWithTitle:(NSString *)title artist:(NSString *)artist completion:(void (^)(NSArray<BCLLyricLine *> *, BOOL))completion {
    NSString *q = [[NSString stringWithFormat:@"%@ %@", artist, title] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
    NSURLComponents *comps = [NSURLComponents componentsWithString:@"https://lrclib.net/api/search"];
    comps.queryItems = @[[NSURLQueryItem queryItemWithName:@"q" value:q]];
    NSURL *url = comps.URL;
    if (!url) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(@[], NO); });
        return;
    }
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setValue:@"BitChordClassic/1.2 (iOS 8+)" forHTTPHeaderField:@"User-Agent"];

    __weak typeof(self) weakSelf = self;
    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        BOOL synced = NO;
        NSArray<BCLLyricLine *> *best = @[];
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSArray class]]) {
                for (NSDictionary *item in (NSArray *)json) {
                    if (![item isKindOfClass:[NSDictionary class]]) continue;
                    BOOL itemSynced = NO;
                    NSArray *parsed = [weakSelf parseLRCLIBDict:item isSynced:&itemSynced];
                    if (parsed.count > 0) {
                        best = parsed;
                        synced = itemSynced;
                        if (itemSynced) break;
                    }
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{ completion(best, synced); });
    }] resume];
}

@end
