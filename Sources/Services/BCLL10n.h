#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

extern NSNotificationName const BCLLanguageDidChangeNotification;

@interface BCLL10n : NSObject
+ (BOOL)isSpanish;
+ (NSString *)languageSetting; // "system", "en", "es"
+ (void)setLanguageSetting:(NSString *)code;
+ (NSString *)t:(NSString *)en es:(NSString *)es;
@end

NS_ASSUME_NONNULL_END
