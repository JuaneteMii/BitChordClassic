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

- (UITabBarItem *)tabItemWithTitle:(NSString *)title icon:(BCLIcon)icon tag:(NSInteger)tag {
    UIImage *thin = [BCLTheme icon:icon size:25 selected:NO];
    UIImage *filled = [BCLTheme icon:icon size:25 selected:YES];
    UITabBarItem *item = [[UITabBarItem alloc] initWithTitle:title image:thin selectedImage:filled];
    item.tag = tag;
    return item;
}

- (void)attachChromeToVC:(UIViewController *)vc includeSearch:(BOOL)includeSearch {
    vc.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithImage:[BCLTheme profileIconWithSize:26]
                                                                           style:UIBarButtonItemStylePlain
                                                                          target:self
                                                                          action:@selector(openSettingsModal)];
    if (includeSearch) {
        vc.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemSearch
                                                                                             target:self
                                                                                             action:@selector(openSearchTab)];
    }
}

- (void)setupTabs {
    // Late iOS 8.4.1 Apple Music layout (no Connect):
    // 1. My Music | 2. Playlists | 3. For You | 4. New | 5. Search (plus top-left Profile -> Settings)
    BCLLibraryViewController *myMusicVC = [[BCLLibraryViewController alloc] init];
    [self attachChromeToVC:myMusicVC includeSearch:YES];
    UINavigationController *myMusic = [[UINavigationController alloc] initWithRootViewController:myMusicVC];
    myMusic.tabBarItem = [self tabItemWithTitle:[BCLL10n t:@"My Music" es:@"Mi música"] icon:BCLIconLibrary tag:0];

    BCLLibraryViewController *playlistsVC = [[BCLLibraryViewController alloc] init];
    playlistsVC.navigationItem.title = [BCLL10n t:@"Playlists" es:@"Listas"];
    [self attachChromeToVC:playlistsVC includeSearch:YES];
    UINavigationController *playlists = [[UINavigationController alloc] initWithRootViewController:playlistsVC];
    playlists.tabBarItem = [self tabItemWithTitle:[BCLL10n t:@"Playlists" es:@"Listas"] icon:BCLIconPlaylists tag:1];

    BCLHomeViewController *forYouVC = [[BCLHomeViewController alloc] initWithExplore:NO];
    [self attachChromeToVC:forYouVC includeSearch:YES];
    UINavigationController *forYou = [[UINavigationController alloc] initWithRootViewController:forYouVC];
    forYou.tabBarItem = [self tabItemWithTitle:[BCLL10n t:@"For You" es:@"Para ti"] icon:BCLIconForYou tag:2];

    BCLHomeViewController *newVC = [[BCLHomeViewController alloc] initWithExplore:YES];
    [self attachChromeToVC:newVC includeSearch:YES];
    UINavigationController *newTab = [[UINavigationController alloc] initWithRootViewController:newVC];
    newTab.tabBarItem = [self tabItemWithTitle:[BCLL10n t:@"New" es:@"Nuevo"] icon:BCLIconExplore tag:3];

    BCLSearchViewController *searchVC = [[BCLSearchViewController alloc] init];
    [self attachChromeToVC:searchVC includeSearch:NO];
    UINavigationController *search = [[UINavigationController alloc] initWithRootViewController:searchVC];
    search.tabBarItem = [self tabItemWithTitle:[BCLL10n t:@"Search" es:@"Buscar"] icon:BCLIconSearch tag:4];

    self.viewControllers = @[myMusic, playlists, forYou, newTab, search];
    self.selectedIndex = 2; // Open on "For You"
}

- (void)openSettingsModal {
    BCLSettingsViewController *settings = [[BCLSettingsViewController alloc] init];
    settings.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                               target:self
                                                                                               action:@selector(dismissSettingsModal)];
    UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:settings];
    nav.navigationBar.barStyle = [BCLTheme isDark] ? UIBarStyleBlack : UIBarStyleDefault;
    nav.navigationBar.tintColor = [BCLTheme accentColor];
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)dismissSettingsModal {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)openSearchTab {
    self.selectedIndex = 4;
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
    self.viewControllers[0].tabBarItem.title = [BCLL10n t:@"My Music" es:@"Mi música"];
    self.viewControllers[1].tabBarItem.title = [BCLL10n t:@"Playlists" es:@"Listas"];
    self.viewControllers[2].tabBarItem.title = [BCLL10n t:@"For You" es:@"Para ti"];
    self.viewControllers[3].tabBarItem.title = [BCLL10n t:@"New" es:@"Nuevo"];
    self.viewControllers[4].tabBarItem.title = [BCLL10n t:@"Search" es:@"Buscar"];
}

- (void)handlePlayerError:(NSNotification *)note {
    NSString *msg = [note.object isKindOfClass:[NSString class]] ? note.object : @"Playback error";
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:[BCLL10n t:@"Playback Error" es:@"Error de reproducción"] message:msg preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
