#import <UIKit/UIKit.h>
#import "BCLModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface BCLTrackCell : UITableViewCell
- (void)configureWithTrack:(BCLTrack *)track isActive:(BOOL)active;
@end

NS_ASSUME_NONNULL_END
