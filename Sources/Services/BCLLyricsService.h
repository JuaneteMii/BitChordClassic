#import <Foundation/Foundation.h>
#import "BCLModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface BCLLyricsService : NSObject
+ (instancetype)sharedService;
- (void)fetchLyricsForTrack:(BCLTrack *)track completion:(void (^)(NSArray<BCLLyricLine *> *lines, BOOL isSynced))completion;
@end

NS_ASSUME_NONNULL_END
