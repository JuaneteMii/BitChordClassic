#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

@interface BCLMiniPlayerBar : UIView
@property (nonatomic, copy, nullable) void (^onTap)(void);
- (void)applyTheme;
@end

NS_ASSUME_NONNULL_END
