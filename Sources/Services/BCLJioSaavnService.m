#import "BCLJioSaavnService.h"
#import "BCLStore.h"

@interface BCLJioSaavnService ()
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation BCLJioSaavnService

+ (instancetype)sharedService {
    static BCLJioSaavnService *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[BCLJioSaavnService alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration defaultSessionConfiguration];
        cfg.timeoutIntervalForRequest = 8;
        _session = [NSURLSession sessionWithConfiguration:cfg];
    }
    return self;
}

- (void)resolveStreamForTrack:(BCLTrack *)track completion:(void (^)(BCLResolvedStream * _Nullable))completion {
    if (![BCLStore sharedStore].jioSaavnEnabled || [[BCLStore sharedStore] prefersOriginalAudioForTrackId:track.trackId]) {
        completion(nil);
        return;
    }

    NSString *q = [NSString stringWithFormat:@"%@ %@", track.title ?: @"", track.artist ?: @""];
    NSString *encoded = [q stringByAddingPercentEncodingWithAllowedCharacters:[NSCharacterSet URLQueryAllowedCharacterSet]] ?: @"";
    NSString *urlStr = [NSString stringWithFormat:@"https://saavn.dev/api/search/songs?query=%@&limit=5", encoded];
    NSURL *url = [NSURL URLWithString:urlStr];
    if (!url) {
        completion(nil);
        return;
    }

    [[self.session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        BCLResolvedStream *resolved = nil;
        if (data.length > 0) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
            NSArray *results = [json isKindOfClass:[NSDictionary class]] ? json[@"data"][@"results"] : nil;
            if ([results isKindOfClass:[NSArray class]]) {
                NSString *normTitle = [[track.title lowercaseString] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlinesCharacterSet]];
                for (NSDictionary *item in results) {
                    if (![item isKindOfClass:[NSDictionary class]]) continue;
                    NSString *name = [[item[@"name"] description] lowercaseString] ?: @"";
                    if (![name containsString:normTitle] && ![normTitle containsString:name]) continue;

                    NSArray *dlUrls = item[@"downloadUrl"];
                    if (![dlUrls isKindOfClass:[NSArray class]] || dlUrls.count == 0) continue;
                    NSDictionary *best = dlUrls.lastObject;
                    NSString *bestURL = best[@"url"] ?: best[@"link"];
                    if ([bestURL isKindOfClass:[NSString class]] && bestURL.length > 0) {
                        resolved = [[BCLResolvedStream alloc] init];
                        resolved.url = [NSURL URLWithString:bestURL];
                        resolved.qualityLabel = @"320 kbps AAC";
                        resolved.sourceName = @"JioSaavn";
                        resolved.isExternal = YES;
                        resolved.durationSeconds = [item[@"duration"] doubleValue] ?: track.durationSeconds;
                        resolved.headers = @{};
                        break;
                    }
                }
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(resolved);
        });
    }] resume];
}

@end
