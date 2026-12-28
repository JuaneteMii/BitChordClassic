#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface BCLImageLoader : NSObject
+ (instancetype)sharedLoader;
- (nullable NSURLSessionDataTask *)loadURL:(nullable NSURL *)url completion:(void (^)(UIImage * _Nullable image))completion;
- (void)clearMemoryCache;
@end

NS_ASSUME_NONNULL_END
