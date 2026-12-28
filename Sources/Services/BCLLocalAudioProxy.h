#import <Foundation/Foundation.h>
#import "BCLModels.h"

NS_ASSUME_NONNULL_BEGIN

/// In-process 127.0.0.1 HTTP Range proxy for iOS 8–11 AVPlayer.
/// Fetches upstream YouTube googlevideo audio in fast 512 KB Range chunks so AVPlayer starts immediately
/// and never stalls or hits YouTube's 1-minute continuous-download throttle — 100% serverless.
@interface BCLLocalAudioProxy : NSObject
+ (instancetype)sharedProxy;
- (nullable NSURL *)proxyURLForStream:(BCLResolvedStream *)stream;
@end

NS_ASSUME_NONNULL_END
