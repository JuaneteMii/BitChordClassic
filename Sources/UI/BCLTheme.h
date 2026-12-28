#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, BCLIcon) {
    BCLIconForYou,
    BCLIconExplore,
    BCLIconLibrary,
    BCLIconSearch,
    BCLIconSettings,
    BCLIconPlay,
    BCLIconPause,
    BCLIconNext,
    BCLIconPrevious,
    BCLIconShuffle,
    BCLIconRepeat,
    BCLIconHeart,
    BCLIconHeartFilled,
    BCLIconMore,
    BCLIconChevronDown,
    BCLIconLyrics,
    BCLIconQueue
};

@interface BCLTheme : NSObject
+ (BOOL)isDark;
+ (UIColor *)accentColor;
+ (UIColor *)backgroundColor;
+ (UIColor *)surfaceColor;
+ (UIColor *)separatorColor;
+ (UIColor *)textPrimary;
+ (UIColor *)textSecondary;
+ (void)applyGlobalAppearance;
+ (UIImage *)icon:(BCLIcon)icon size:(CGFloat)size;
+ (UIImage *)artworkPlaceholder;
@end

NS_ASSUME_NONNULL_END
