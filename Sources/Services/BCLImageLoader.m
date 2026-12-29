#import "BCLImageLoader.h"

@interface BCLImageLoader ()
@property (nonatomic, strong) NSCache<NSString *, UIImage *> *memoryCache;
@property (nonatomic, strong) NSURLSession *session;
@end

@implementation BCLImageLoader

+ (instancetype)sharedLoader {
    static BCLImageLoader *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[BCLImageLoader alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        // Bounded RAM-only cache tuned for 512 MB / 1 GB devices (iPhone 4S, iPhone 5)
        _memoryCache = [[NSCache alloc] init];
        _memoryCache.countLimit = 80;
        _memoryCache.totalCostLimit = 14 * 1024 * 1024;

        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.URLCache = nil;
        cfg.timeoutIntervalForRequest = 12;
        _session = [NSURLSession sessionWithConfiguration:cfg];
    }
    return self;
}

- (nullable NSURLSessionDataTask *)loadURL:(nullable NSURL *)url completion:(void (^)(UIImage * _Nullable))completion {
    if (!url) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(nil); });
        return nil;
    }
    NSString *key = url.absoluteString;
    UIImage *cached = [self.memoryCache objectForKey:key];
    if (cached) {
        dispatch_async(dispatch_get_main_queue(), ^{ completion(cached); });
        return nil;
    }

    NSURLSessionDataTask *task = [self.session dataTaskWithURL:url completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        UIImage *img = (data.length > 0) ? [UIImage imageWithData:data] : nil;
        if (img) {
            [self.memoryCache setObject:img forKey:key cost:data.length];
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            completion(img);
        });
    }];
    [task resume];
    return task;
}

- (void)clearMemoryCache {
    [self.memoryCache removeAllObjects];
}

@end
