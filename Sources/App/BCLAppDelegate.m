#import "BCLAppDelegate.h"
#import "BCLTheme.h"
#import "BCLMainTabBarController.h"

@implementation BCLAppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    [BCLTheme applyGlobalAppearance];
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.backgroundColor = [UIColor blackColor];
    self.window.rootViewController = [[BCLMainTabBarController alloc] init];
    [self.window makeKeyAndVisible];
    return YES;
}

@end
