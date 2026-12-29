#import "BCLTheme.h"
#import "BCLStore.h"

@implementation BCLTheme

+ (BOOL)isDark {
    return [BCLStore sharedStore].darkMode;
}

+ (UIColor *)accentColor {
    // Classic Apple Music iOS 8.4 / 9 pink-red (#FF2D55)
    return [UIColor colorWithRed:1.0 green:0.176 blue:0.333 alpha:1.0];
}

+ (UIColor *)backgroundColor {
    return [self isDark]
        ? [UIColor colorWithRed:0.06 green:0.06 blue:0.07 alpha:1.0]
        : [UIColor whiteColor];
}

+ (UIColor *)surfaceColor {
    return [self isDark]
        ? [UIColor colorWithRed:0.12 green:0.12 blue:0.14 alpha:1.0]
        : [UIColor colorWithRed:0.96 green:0.96 blue:0.97 alpha:1.0];
}

+ (UIColor *)separatorColor {
    return [self isDark]
        ? [UIColor colorWithWhite:1.0 alpha:0.12]
        : [UIColor colorWithWhite:0.0 alpha:0.12];
}

+ (UIColor *)textPrimary {
    return [self isDark] ? [UIColor whiteColor] : [UIColor colorWithWhite:0.08 alpha:1.0];
}

+ (UIColor *)textSecondary {
    return [self isDark] ? [UIColor colorWithWhite:0.65 alpha:1.0] : [UIColor colorWithWhite:0.45 alpha:1.0];
}

+ (void)applyGlobalAppearance {
    BOOL dark = [self isDark];
    [[UINavigationBar appearance] setTintColor:[self accentColor]];
    [[UINavigationBar appearance] setBarStyle:dark ? UIBarStyleBlack : UIBarStyleDefault];
    [[UITabBar appearance] setTintColor:[self accentColor]];
    [[UITabBar appearance] setBarStyle:dark ? UIBarStyleBlack : UIBarStyleDefault];
}

+ (UIImage *)artworkPlaceholder {
    static UIImage *placeholder = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        CGSize sz = CGSizeMake(120, 120);
        UIGraphicsBeginImageContextWithOptions(sz, YES, 2.0);
        [[UIColor colorWithRed:0.92 green:0.92 blue:0.94 alpha:1.0] setFill];
        UIRectFill(CGRectMake(0, 0, sz.width, sz.height));
        UIImage *note = [self icon:BCLIconExplore size:46];
        [[UIColor colorWithWhite:0.75 alpha:1.0] set];
        [note drawInRect:CGRectMake(37, 37, 46, 46)];
        placeholder = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
    });
    return placeholder;
}

+ (UIImage *)icon:(BCLIcon)icon size:(CGFloat)s {
    NSString *assetName = nil;
    switch (icon) {
        case BCLIconForYou:      assetName = @"ios8_tab_foryou"; break;
        case BCLIconExplore:     assetName = @"ios8_tab_explore"; break;
        case BCLIconLibrary:     assetName = @"ios8_tab_library"; break;
        case BCLIconSettings:    assetName = @"ios8_tab_settings"; break;
        case BCLIconPlay:        assetName = @"ios8_play"; break;
        case BCLIconPause:       assetName = @"ios8_pause"; break;
        case BCLIconNext:        assetName = @"ios8_next"; break;
        case BCLIconPrevious:    assetName = @"ios8_prev"; break;
        case BCLIconShuffle:     assetName = @"ios8_shuffle"; break;
        case BCLIconRepeat:      assetName = @"ios8_repeat"; break;
        case BCLIconHeart:       assetName = @"ios8_heart"; break;
        case BCLIconHeartFilled: assetName = @"ios8_heart_filled"; break;
        case BCLIconMore:        assetName = @"ios8_more"; break;
        case BCLIconChevronDown: assetName = @"ios8_chevron"; break;
        case BCLIconQueue:       assetName = @"ios8_queue"; break;
        default: break;
    }
    if (assetName) {
        UIImage *raw = [UIImage imageNamed:assetName];
        if (raw) {
            CGSize src = raw.size;
            if (src.width > 0 && src.height > 0) {
                CGFloat ratio = MIN(s / src.width, s / src.height);
                CGSize dst = CGSizeMake(src.width * ratio, src.height * ratio);
                UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, [UIScreen mainScreen].scale);
                [raw drawInRect:CGRectMake((s - dst.width) * 0.5, (s - dst.height) * 0.5, dst.width, dst.height)];
                UIImage *scaled = UIGraphicsGetImageFromCurrentImageContext();
                UIGraphicsEndImageContext();
                return [scaled imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
            }
        }
    }

    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, [UIScreen mainScreen].scale);
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    [[UIColor blackColor] setFill];
    [[UIColor blackColor] setStroke];
    CGFloat lw = MAX(1.5, s * 0.08);
    CGContextSetLineWidth(ctx, lw);
    CGContextSetLineCap(ctx, kCGLineCapRound);
    CGContextSetLineJoin(ctx, kCGLineJoinRound);

    switch (icon) {
        case BCLIconForYou:
        case BCLIconHeart:
        case BCLIconHeartFilled: {
            UIBezierPath *p = [UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(s * 0.50, s * 0.84)];
            [p addCurveToPoint:CGPointMake(s * 0.14, s * 0.38)
                 controlPoint1:CGPointMake(s * 0.18, s * 0.64)
                 controlPoint2:CGPointMake(s * 0.12, s * 0.50)];
            [p addArcWithCenter:CGPointMake(s * 0.32, s * 0.34) radius:s * 0.18 startAngle:M_PI endAngle:0 clockwise:YES];
            [p addArcWithCenter:CGPointMake(s * 0.68, s * 0.34) radius:s * 0.18 startAngle:M_PI endAngle:0 clockwise:YES];
            [p addCurveToPoint:CGPointMake(s * 0.50, s * 0.84)
                 controlPoint1:CGPointMake(s * 0.88, s * 0.50)
                 controlPoint2:CGPointMake(s * 0.82, s * 0.64)];
            [p closePath];
            if (icon == BCLIconHeart) {
                p.lineWidth = lw;
                [p stroke];
            } else {
                [p fill];
            }
            break;
        }
        case BCLIconExplore: {
            UIBezierPath *p = [UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(s * 0.38, s * 0.72)];
            [p addLineToPoint:CGPointMake(s * 0.38, s * 0.22)];
            [p addLineToPoint:CGPointMake(s * 0.78, s * 0.14)];
            [p addLineToPoint:CGPointMake(s * 0.78, s * 0.64)];
            p.lineWidth = lw * 1.1;
            [p stroke];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.20, s * 0.64, s * 0.22, s * 0.18)] fill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.60, s * 0.56, s * 0.22, s * 0.18)] fill];
            break;
        }
        case BCLIconLibrary: {
            UIBezierPath *top1 = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.26, s * 0.12, s * 0.48, s * 0.08) cornerRadius:s * 0.03];
            UIBezierPath *top2 = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.20, s * 0.24, s * 0.60, s * 0.08) cornerRadius:s * 0.03];
            UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.14, s * 0.36, s * 0.72, s * 0.52) cornerRadius:s * 0.10];
            [top1 fill];
            [top2 fill];
            [box fill];
            break;
        }
        case BCLIconSearch: {
            UIBezierPath *c = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.15, s * 0.15, s * 0.52, s * 0.52)];
            c.lineWidth = lw * 1.1;
            [c stroke];
            UIBezierPath *h = [UIBezierPath bezierPath];
            [h moveToPoint:CGPointMake(s * 0.60, s * 0.60)];
            [h addLineToPoint:CGPointMake(s * 0.85, s * 0.85)];
            h.lineWidth = lw * 1.25;
            [h stroke];
            break;
        }
        case BCLIconSettings: {
            UIBezierPath *outer = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.16, s * 0.16, s * 0.68, s * 0.68)];
            outer.lineWidth = lw * 1.1;
            [outer stroke];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.36, s * 0.26, s * 0.28, s * 0.28)] fill];
            [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.26, s * 0.56, s * 0.48, s * 0.24)] fill];
            break;
        }
        case BCLIconPlay: {
            UIBezierPath *p = [UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(s * 0.24, s * 0.14)];
            [p addLineToPoint:CGPointMake(s * 0.84, s * 0.50)];
            [p addLineToPoint:CGPointMake(s * 0.24, s * 0.86)];
            [p closePath];
            [p fill];
            break;
        }
        case BCLIconPause: {
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.22, s * 0.16, s * 0.19, s * 0.68) cornerRadius:s * 0.04] fill];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.59, s * 0.16, s * 0.19, s * 0.68) cornerRadius:s * 0.04] fill];
            break;
        }
        case BCLIconNext: {
            UIBezierPath *p1 = [UIBezierPath bezierPath];
            [p1 moveToPoint:CGPointMake(s * 0.12, s * 0.22)];
            [p1 addLineToPoint:CGPointMake(s * 0.52, s * 0.50)];
            [p1 addLineToPoint:CGPointMake(s * 0.12, s * 0.78)];
            [p1 closePath];
            [p1 fill];
            UIBezierPath *p2 = [UIBezierPath bezierPath];
            [p2 moveToPoint:CGPointMake(s * 0.50, s * 0.22)];
            [p2 addLineToPoint:CGPointMake(s * 0.90, s * 0.50)];
            [p2 addLineToPoint:CGPointMake(s * 0.50, s * 0.78)];
            [p2 closePath];
            [p2 fill];
            break;
        }
        case BCLIconPrevious: {
            UIBezierPath *p1 = [UIBezierPath bezierPath];
            [p1 moveToPoint:CGPointMake(s * 0.88, s * 0.22)];
            [p1 addLineToPoint:CGPointMake(s * 0.48, s * 0.50)];
            [p1 addLineToPoint:CGPointMake(s * 0.88, s * 0.78)];
            [p1 closePath];
            [p1 fill];
            UIBezierPath *p2 = [UIBezierPath bezierPath];
            [p2 moveToPoint:CGPointMake(s * 0.50, s * 0.22)];
            [p2 addLineToPoint:CGPointMake(s * 0.10, s * 0.50)];
            [p2 addLineToPoint:CGPointMake(s * 0.50, s * 0.78)];
            [p2 closePath];
            [p2 fill];
            break;
        }
        case BCLIconShuffle: {
            UIBezierPath *p = [UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(s * 0.14, s * 0.30)];
            [p addLineToPoint:CGPointMake(s * 0.36, s * 0.30)];
            [p addLineToPoint:CGPointMake(s * 0.64, s * 0.70)];
            [p addLineToPoint:CGPointMake(s * 0.86, s * 0.70)];
            [p moveToPoint:CGPointMake(s * 0.14, s * 0.70)];
            [p addLineToPoint:CGPointMake(s * 0.36, s * 0.70)];
            [p addLineToPoint:CGPointMake(s * 0.64, s * 0.30)];
            [p addLineToPoint:CGPointMake(s * 0.86, s * 0.30)];
            p.lineWidth = lw;
            [p stroke];
            break;
        }
        case BCLIconRepeat: {
            UIBezierPath *r = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.16, s * 0.28, s * 0.68, s * 0.44) cornerRadius:s * 0.14];
            r.lineWidth = lw;
            [r stroke];
            break;
        }
        case BCLIconMore: {
            CGFloat r = s * 0.09;
            CGFloat xs[3] = {0.22, 0.50, 0.78};
            for (int i = 0; i < 3; i++) {
                [[UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * xs[i] - r, s * 0.50 - r, r * 2, r * 2)] fill];
            }
            break;
        }
        case BCLIconChevronDown: {
            UIBezierPath *p = [UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(s * 0.20, s * 0.36)];
            [p addLineToPoint:CGPointMake(s * 0.50, s * 0.64)];
            [p addLineToPoint:CGPointMake(s * 0.80, s * 0.36)];
            p.lineWidth = lw * 1.3;
            [p stroke];
            break;
        }
        case BCLIconLyrics: {
            UIBezierPath *box = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(s * 0.16, s * 0.20, s * 0.68, s * 0.56) cornerRadius:s * 0.12];
            box.lineWidth = lw;
            [box stroke];
            UIBezierPath *lines = [UIBezierPath bezierPath];
            [lines moveToPoint:CGPointMake(s * 0.30, s * 0.40)];
            [lines addLineToPoint:CGPointMake(s * 0.70, s * 0.40)];
            [lines moveToPoint:CGPointMake(s * 0.30, s * 0.56)];
            [lines addLineToPoint:CGPointMake(s * 0.56, s * 0.56)];
            lines.lineWidth = lw * 0.9;
            [lines stroke];
            break;
        }
        case BCLIconQueue: {
            UIBezierPath *p = [UIBezierPath bezierPath];
            CGFloat ys[3] = {0.28, 0.50, 0.72};
            for (int i = 0; i < 3; i++) {
                [p moveToPoint:CGPointMake(s * 0.16, s * ys[i])];
                [p addLineToPoint:CGPointMake(s * 0.84, s * ys[i])];
            }
            p.lineWidth = lw;
            [p stroke];
            break;
        }
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

@end
