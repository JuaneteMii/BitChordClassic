#import <Foundation/Foundation.h>
#import "BCLModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface BCLJioSaavnService : NSObject
+ (instancetype)sharedService;
- (void)resolveStreamForTrack:(BCLTrack *)track completion:(void (^)(BCLResolvedStream * _Nullable stream))completion;
@end

NS_ASSUME_NONNULL_END
