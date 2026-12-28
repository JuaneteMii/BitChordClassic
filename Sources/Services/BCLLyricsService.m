#import "BCLLyricsService.h"

@interface BCLLyricsService ()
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
        cfg.timeoutIntervalForRequest = 10;
        _session = [NSURLSession sessionWithConfiguration:cfg];
    }
    return self;
}

- (void)fetchLyricsForTrack:(BCLTrack *)track completion:(void (^)(NSArray<BCLLyricLine *> *, BOOL))completion {
    NSURLComponents *comps = [NSURLComponents componentsWithString:@"https://lrclib.net/api/get"];
    comps.queryItems = @[
        [NSURLQueryItem queryItemWithName:@"track_name" value:track.title ?: @""],
        [NSURLQueryItem queryItemWithName:@"artist_name" value:track.artist ?: @""]
    ];
    NSURL *url = comps.URL;
    if (!url) {
        completion(@[], NO);
        return;
    }

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    [req setValue:@"BitChordClassic/1.0 (iOS 8+)" forHTTPHeaderField:@"User-Agent"];

    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSMutableArray<BCLLyricLine *> *lines = [NSMutableArray array];
        BOOL synced = NO;
        if (data.length > 0) {
            NSDictionary *json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            if ([json isKindOfClass:[NSDictionary class]]) {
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
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(lines, synced);
        });
    }] resume];
}

@end
