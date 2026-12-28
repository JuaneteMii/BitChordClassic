#import "BCLMainTabBarController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLAudioPlayer.h"
#import "BCLMiniPlayerBar.h"
#import "BCLHomeViewController.h"
#import "BCLSearchViewController.h"
#import "BCLLibraryViewController.h"
#import "BCLSettingsViewController.h"
#import "BCLNowPlayingViewController.h"

@interface BCLMainTabBarController ()
@property (nonatomic, strong) BCLMiniPlayerBar *miniPlayer;
@end

@implementation BCLMainTabBarController

- (UIStatusBarStyle)preferredStatusBarStyle {
    return [BCLTheme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self setupTabs];
    [self setupMiniPlayer];
    [self applyTheme];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitles) name:BCLLanguageDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(handlePlayerError:) name:BCLPlayerErrorNotification object:nil];
}

- (void)setupTabs {
    UINavigationController *forYou = [[UINavigationController alloc] initWithRootViewController:[[BCLHomeViewController alloc] initWithExplore:NO]];
    forYou.tabBarItem = [[UITabBarItem alloc] initWithTitle:[BCLL10n t:@"For You" es:@"Para ti"] image:[BCLTheme icon:BCLIconForYou size:24] tag:0];

    UINavigationController *explore = [[UINavigationController alloc] initWithRootViewController:[[BCLHomeViewController alloc] initWithExplore:YES]];
    explore.tabBarItem = [[UITabBarItem alloc] initWithTitle:[BCLL10n t:@"Explore" es:@"Explorar"] image:[BCLTheme icon:BCLIconExplore size:24] tag:1];

    UINavigationController *library = [[UINavigationController alloc] initWithRootViewController:[[BCLLibraryViewController alloc] init]];
    library.tabBarItem = [[UITabBarItem alloc] initWithTitle:[BCLL10n t:@"Library" es:@"Biblioteca"] image:[BCLTheme icon:BCLIconLibrary size:24] tag:2];

    UINavigationController *search = [[UINavigationController alloc] initWithRootViewController:[[BCLSearchViewController alloc] init]];
    search.tabBarItem = [[UITabBarItem alloc] initWithTitle:[BCLL10n t:@"Search" es:@"Buscar"] image:[BCLTheme icon:BCLIconSearch size:24] tag:3];

    UINavigationController *settings = [[UINavigationController alloc] initWithRootViewController:[[BCLSettingsViewController alloc] init]];
    settings.tabBarItem = [[UITabBarItem alloc] initWithTitle:@"BitChord" image:[BCLTheme icon:BCLIconSettings size:24] tag:4];

    self.viewControllers = @[forYou, explore, library, search, settings];
}

- (void)setupMiniPlayer {
    self.miniPlayer = [[BCLMiniPlayerBar alloc] init];
    self.miniPlayer.translatesAutoresizingMaskIntoConstraints = NO;
    __weak typeof(self) weakSelf = self;
    self.miniPlayer.onTap = ^{
        BCLNowPlayingViewController *np = [[BCLNowPlayingViewController alloc] init];
        [weakSelf presentViewController:np animated:YES completion:nil];
    };
    [self.view addSubview:self.miniPlayer];

    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.miniPlayer attribute:NSLayoutAttributeLeading relatedBy:NSLayoutRelationEqual toItem:self.view attribute:NSLayoutAttributeLeading multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.miniPlayer attribute:NSLayoutAttributeTrailing relatedBy:NSLayoutRelationEqual toItem:self.view attribute:NSLayoutAttributeTrailing multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.miniPlayer attribute:NSLayoutAttributeBottom relatedBy:NSLayoutRelationEqual toItem:self.tabBar attribute:NSLayoutAttributeTop multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.miniPlayer attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:56]];
}

- (void)applyTheme {
    BOOL dark = [BCLTheme isDark];
    self.view.backgroundColor = [BCLTheme backgroundColor];
    self.tabBar.barStyle = dark ? UIBarStyleBlack : UIBarStyleDefault;
    self.tabBar.tintColor = [BCLTheme accentColor];
    for (UINavigationController *nav in self.viewControllers) {
        nav.navigationBar.barStyle = dark ? UIBarStyleBlack : UIBarStyleDefault;
        nav.navigationBar.tintColor = [BCLTheme accentColor];
    }
    [self setNeedsStatusBarAppearanceUpdate];
}

- (void)updateTitles {
    if (self.viewControllers.count < 5) return;
    self.viewControllers[0].tabBarItem.title = [BCLL10n t:@"For You" es:@"Para ti"];
    self.viewControllers[1].tabBarItem.title = [BCLL10n t:@"Explore" es:@"Explorar"];
    self.viewControllers[2].tabBarItem.title = [BCLL10n t:@"Library" es:@"Biblioteca"];
    self.viewControllers[3].tabBarItem.title = [BCLL10n t:@"Search" es:@"Buscar"];
    self.viewControllers[4].tabBarItem.title = @"BitChord";
}

- (void)handlePlayerError:(NSNotification *)note {
    NSString *msg = [note.object isKindOfClass:[NSString class]] ? note.object : @"Playback error";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[BCLL10n t:@"Playback Error" es:@"Error de reproducción"] message:msg preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
