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
    return [self icon:icon size:s selected:NO];
}

+ (UIImage *)icon:(BCLIcon)icon size:(CGFloat)s selected:(BOOL)selected {
    NSString *assetName = nil;
    switch (icon) {
        case BCLIconForYou:      assetName = selected ? @"ios8_tab_foryou_sel" : @"ios8_tab_foryou"; break;
        case BCLIconExplore:     assetName = selected ? @"ios8_tab_explore_sel" : @"ios8_tab_explore"; break;
        case BCLIconLibrary:     assetName = selected ? @"ios8_tab_library_sel" : @"ios8_tab_library"; break;
        case BCLIconPlaylists:   assetName = selected ? @"ios8_tab_playlists_sel" : @"ios8_tab_playlists"; break;
        case BCLIconRadio:       assetName = selected ? @"ios8_tab_radio_sel" : @"ios8_tab_radio"; break;
        case BCLIconSettings:    assetName = selected ? @"ios8_tab_connect_sel" : @"ios8_tab_connect"; break;
        case BCLIconSearch:      assetName = @"ios8_search"; break;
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
        case BCLIconAirPlay:     assetName = @"ios8_airplay"; break;
        case BCLIconShare:       assetName = @"ios8_share"; break;
        default: break;
    }
    if (assetName) {
        UIImage *raw = [UIImage imageNamed:assetName];
        if (raw) {
            if ([assetName hasPrefix:@"ios8_tab_"]) {
                return [raw imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
            }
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
            // Crisp geometric iOS 8.4.1 thin-line speech bubble with sharp corners & tail
            UIBezierPath *p = [UIBezierPath bezierPath];
            [p moveToPoint:CGPointMake(s * 0.14, s * 0.22)];
            [p addLineToPoint:CGPointMake(s * 0.86, s * 0.22)];
            [p addLineToPoint:CGPointMake(s * 0.86, s * 0.70)];
            [p addLineToPoint:CGPointMake(s * 0.38, s * 0.70)];
            [p addLineToPoint:CGPointMake(s * 0.22, s * 0.84)];
            [p addLineToPoint:CGPointMake(s * 0.24, s * 0.70)];
            [p addLineToPoint:CGPointMake(s * 0.14, s * 0.70)];
            [p closePath];
            p.lineWidth = 1.05;
            p.lineJoinStyle = kCGLineJoinMiter;
            [p stroke];
            UIBezierPath *lines = [UIBezierPath bezierPath];
            [lines moveToPoint:CGPointMake(s * 0.28, s * 0.40)];
            [lines addLineToPoint:CGPointMake(s * 0.72, s * 0.40)];
            [lines moveToPoint:CGPointMake(s * 0.28, s * 0.54)];
            [lines addLineToPoint:CGPointMake(s * 0.58, s * 0.54)];
            lines.lineWidth = 1.05;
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
        default:
            break;
    }

    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}

+ (UIImage *)profileIconWithSize:(CGFloat)s {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(s, s), NO, [UIScreen mainScreen].scale);
    [[self accentColor] setStroke];
    [[self accentColor] setFill];
    UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:CGRectInset(CGRectMake(0, 0, s, s), 1.2, 1.2)];
    circle.lineWidth = 1.4;
    [circle stroke];
    [circle addClip];
    UIBezierPath *head = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.34, s * 0.20, s * 0.32, s * 0.34)];
    [head fill];
    UIBezierPath *body = [UIBezierPath bezierPathWithOvalInRect:CGRectMake(s * 0.16, s * 0.58, s * 0.68, s * 0.54)];
    [body fill];
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return [img imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}

+ (void)extractPaletteFromImage:(nullable UIImage *)image
                     background:(UIColor * _Nonnull * _Nonnull)bgOut
                        primary:(UIColor * _Nonnull * _Nonnull)primaryOut
                      secondary:(UIColor * _Nonnull * _Nonnull)secondaryOut
                         isDark:(BOOL * _Nullable)isDarkOut {
    if (!image || !image.CGImage) {
        *bgOut = [self backgroundColor];
        *primaryOut = [self textPrimary];
        *secondaryOut = [self textSecondary];
        if (isDarkOut) *isDarkOut = [self isDark];
        return;
    }
    const int dim = 16;
    uint8_t *rgba = (uint8_t *)calloc(dim * dim * 4, 1);
    if (!rgba) {
        *bgOut = [self backgroundColor];
        *primaryOut = [self textPrimary];
        *secondaryOut = [self textSecondary];
        if (isDarkOut) *isDarkOut = [self isDark];
        return;
    }
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(rgba, dim, dim, 8, dim * 4, cs, kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGColorSpaceRelease(cs);
    if (!ctx) {
        free(rgba);
        *bgOut = [self backgroundColor];
        *primaryOut = [self textPrimary];
        *secondaryOut = [self textSecondary];
        if (isDarkOut) *isDarkOut = [self isDark];
        return;
    }
    CGContextSetInterpolationQuality(ctx, kCGInterpolationLow);
    CGContextDrawImage(ctx, CGRectMake(0, 0, dim, dim), image.CGImage);
    CGContextRelease(ctx);

    // Sample border + overall pixels (weighted toward edges like iTunes / Apple Music iOS 8)
    double sumR = 0, sumG = 0, sumB = 0, weight = 0;
    for (int y = 0; y < dim; y++) {
        for (int x = 0; x < dim; x++) {
            int idx = (y * dim + x) * 4;
            double r = rgba[idx] / 255.0;
            double g = rgba[idx + 1] / 255.0;
            double b = rgba[idx + 2] / 255.0;
            BOOL isBorder = (x <= 1 || y <= 1 || x >= dim - 2 || y >= dim - 2);
            double w = isBorder ? 2.5 : 1.0;
            sumR += r * w;
            sumG += g * w;
            sumB += b * w;
            weight += w;
        }
    }
    double r = (weight > 0) ? (sumR / weight) : 0.95;
    double g = (weight > 0) ? (sumG / weight) : 0.95;
    double b = (weight > 0) ? (sumB / weight) : 0.95;
    free(rgba);

    // Gentle saturation boost so colors feel rich like Apple Music iOS 8.4 (Ray of Light / American Beauty)
    UIColor *rawColor = [UIColor colorWithRed:r green:g blue:b alpha:1.0];
    CGFloat hue = 0, sat = 0, bri = 0, alp = 1;
    [rawColor getHue:&hue saturation:&sat brightness:&bri alpha:&alp];
    if (sat > 0.08) {
        sat = MIN(0.72, sat * 1.15);
    }
    // Avoid near-pure-black or blown-out white
    bri = MAX(0.14, MIN(0.92, bri));
    UIColor *bg = [UIColor colorWithHue:hue saturation:sat brightness:bri alpha:1.0];

    CGFloat br = 0, bgc = 0, bb = 0, ba = 1;
    [bg getRed:&br green:&bgc blue:&bb alpha:&ba];
    double lum = 0.299 * br + 0.587 * bgc + 0.114 * bb;
    BOOL darkBg = (lum < 0.52);

    *bgOut = bg;
    *primaryOut = darkBg ? [UIColor whiteColor] : [UIColor colorWithWhite:0.06 alpha:1.0];
    *secondaryOut = darkBg ? [UIColor colorWithWhite:1.0 alpha:0.72] : [UIColor colorWithWhite:0.0 alpha:0.62];
    if (isDarkOut) *isDarkOut = darkBg;
}

@end
