#import "BCLL10n.h"

NSNotificationName const BCLLanguageDidChangeNotification = @"BCLLanguageDidChangeNotification";
static NSString * const kLangKey = @"bcl.language";

@implementation BCLL10n

+ (NSString *)languageSetting {
    NSString *s = [[NSUserDefaults standardUserDefaults] stringForKey:kLangKey];
    return s.length > 0 ? s : @"system";
}

+ (void)setLanguageSetting:(NSString *)code {
    [[NSUserDefaults standardUserDefaults] setObject:code forKey:kLangKey];
    [[NSUserDefaults standardUserDefaults] synchronize];
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter] postNotificationName:BCLLanguageDidChangeNotification object:nil];
    });
}

+ (BOOL)isSpanish {
    NSString *setting = [self languageSetting];
    if ([setting isEqualToString:@"es"]) return YES;
    if ([setting isEqualToString:@"en"]) return NO;
    NSString *preferred = [[NSLocale preferredLanguages].firstObject lowercaseString] ?: @"en";
    return [preferred hasPrefix:@"es"];
}

+ (NSString *)t:(NSString *)en es:(NSString *)es {
    return [self isSpanish] ? es : en;
}

@end
