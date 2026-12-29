#import <UIKit/UIKit.h>
#import "BCLModels.h"

NS_ASSUME_NONNULL_BEGIN

@interface BCLCollectionViewController : UIViewController
- (instancetype)initWithCollection:(BCLCollection *)collection;
- (instancetype)initWithTitle:(NSString *)title subtitle:(nullable NSString *)subtitle tracks:(NSArray<BCLTrack *> *)tracks;
- (instancetype)initWithLocalArtist:(NSString *)artistName tracks:(NSArray<BCLTrack *> *)tracks;
@end

NS_ASSUME_NONNULL_END
