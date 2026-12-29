#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

typedef NS_ENUM(NSInteger, BCLIcon) {
    BCLIconForYou,
    BCLIconExplore,
    BCLIconLibrary,
    BCLIconPlaylists,
    BCLIconRadio,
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
    BCLIconQueue,
    BCLIconAirPlay,
    BCLIconShare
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
+ (UIImage *)icon:(BCLIcon)icon size:(CGFloat)size selected:(BOOL)selected;
+ (UIImage *)profileIconWithSize:(CGFloat)size;
+ (UIImage *)artworkPlaceholder;
+ (void)extractPaletteFromImage:(nullable UIImage *)image
                     background:(UIColor * _Nonnull * _Nonnull)bgOut
                        primary:(UIColor * _Nonnull * _Nonnull)primaryOut
                      secondary:(UIColor * _Nonnull * _Nonnull)secondaryOut
                         isDark:(BOOL * _Nullable)isDarkOut;
@end

NS_ASSUME_NONNULL_END
