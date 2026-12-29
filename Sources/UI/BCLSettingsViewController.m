#import "BCLSettingsViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLImageLoader.h"

@interface BCLBrowserLoginViewController : UIViewController <UIWebViewDelegate>
@property (nonatomic, strong) UIWebView *webView;
@property (nonatomic, copy) void (^onComplete)(BOOL saved);
@end

@implementation BCLBrowserLoginViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.title = [BCLL10n t:@"Sign in to YouTube" es:@"Iniciar sesión"];
    self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
                                                                                          target:self
                                                                                          action:@selector(handleCancel)];
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:[BCLL10n t:@"Save Session" es:@"Guardar"]
                                                                              style:UIBarButtonItemStyleDone
                                                                             target:self
                                                                             action:@selector(captureCookies)];

    self.webView = [[UIWebView alloc] initWithFrame:self.view.bounds];
    self.webView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.webView.delegate = self;
    self.webView.scalesPageToFit = YES;
    [self.view addSubview:self.webView];

    // Classic nojavascript=1 Google ServiceLogin flow that works on iOS 8–11 WebKit!
    NSURL *url = [NSURL URLWithString:@"https://accounts.google.com/ServiceLogin?nojavascript=1&continue=https%3A%2F%2Fmusic.youtube.com%2F"];
    [self.webView loadRequest:[NSURLRequest requestWithURL:url]];
}

- (void)webViewDidFinishLoad:(UIWebView *)webView {
    NSString *currentURL = webView.request.URL.absoluteString ?: @"";
    if ([currentURL containsString:@"music.youtube.com"] || [currentURL containsString:@"www.youtube.com"]) {
        [self captureCookiesIfPresent:YES];
    }
}

- (void)captureCookies {
    [self captureCookiesIfPresent:NO];
}

- (void)captureCookiesIfPresent:(BOOL)silentIfMissing {
    NSArray<NSHTTPCookie *> *cookies = [[NSHTTPCookieStorage sharedHTTPCookieStorage] cookies];
    NSMutableDictionary<NSString *, NSString *> *ytMap = [NSMutableDictionary dictionary];
    for (NSHTTPCookie *c in cookies) {
        if ([c.domain containsString:@"youtube.com"]) {
            ytMap[c.name] = c.value;
        }
    }
    BOOL hasSapisid = (ytMap[@"SAPISID"].length > 0 || ytMap[@"__Secure-3PAPISID"].length > 0 || ytMap[@"__Secure-1PAPISID"].length > 0);
    if (hasSapisid && ytMap.count > 0) {
        NSMutableArray<NSString *> *pairs = [NSMutableArray arrayWithCapacity:ytMap.count];
        for (NSString *k in ytMap) {
            [pairs addObject:[NSString stringWithFormat:@"%@=%@", k, ytMap[k]]];
        }
        [BCLStore sharedStore].youtubeCookie = [pairs componentsJoinedByString:@"; "];
        [self dismissViewControllerAnimated:YES completion:^{
            if (self.onComplete) self.onComplete(YES);
        }];
    } else if (!silentIfMissing) {
        UIAlertController *a = [UIAlertController alertControllerWithTitle:[BCLL10n t:@"Not Signed In Yet" es:@"Sesión no detectada aún"]
                                                                 message:[BCLL10n t:@"Finish signing in until YouTube Music loads, then tap Save." es:@"Termina de iniciar sesión hasta que cargue YouTube Music y pulsa Guardar."]
                                                          preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:a animated:YES completion:nil];
    }
}

- (void)handleCancel {
    [self dismissViewControllerAnimated:YES completion:^{
        if (self.onComplete) self.onComplete(NO);
    }];
}

@end

@interface BCLSettingsViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@end

@implementation BCLSettingsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    [self updateTitle];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 64, 0);
    [self.view addSubview:self.tableView];

    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitle) name:BCLLanguageDidChangeNotification object:nil];
}

- (void)updateTitle {
    self.navigationItem.title = @"BitChord";
    [self.tableView reloadData];
}

- (void)applyTheme {
    self.view.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.separatorColor = [BCLTheme separatorColor];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 4; }

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    switch (section) {
        case 0: return [BCLL10n t:@"YouTube Music Account" es:@"Cuenta de YouTube Music"];
        case 1: return [BCLL10n t:@"Playback & Appearance" es:@"Reproducción y apariencia"];
        case 2: return [BCLL10n t:@"Language" es:@"Idioma"];
        default: return [BCLL10n t:@"About" es:@"Acerca de"];
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    switch (section) {
        case 0: return 2;
        case 1: return 4;
        case 2: return 3;
        default: return 2;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"AccountCell"];
        cell.backgroundColor = [BCLTheme surfaceColor];
        BOOL hasCookie = [BCLStore sharedStore].youtubeCookie.length > 0;
        if (indexPath.row == 0) {
            cell.textLabel.text = hasCookie
                ? [BCLL10n t:@"Signed In to YouTube ✓" es:@"Sesión iniciada en YouTube ✓"]
                : [BCLL10n t:@"Sign In with Browser (Classic)" es:@"Iniciar sesión en navegador (Clásico)"];
            cell.textLabel.textColor = hasCookie ? [BCLTheme textPrimary] : [BCLTheme accentColor];
            cell.detailTextLabel.text = [BCLL10n t:@"Uses nojavascript=1 login for iOS 8–11 WebKit" es:@"Usa enlace nojavascript=1 compatible con iOS 8–11"];
            cell.detailTextLabel.textColor = [BCLTheme textSecondary];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = [BCLL10n t:@"Paste Cookie Manually" es:@"Pegar Cookie manualmente"];
            cell.textLabel.textColor = [BCLTheme accentColor];
            cell.detailTextLabel.text = hasCookie
                ? [BCLL10n t:@"Cookie saved — tap to edit or clear" es:@"Cookie guardada — toca para editar o borrar"]
                : [BCLL10n t:@"Fallback: paste SAPISID cookie header" es:@"Alternativa: pegar cabecera Cookie con SAPISID"];
            cell.detailTextLabel.textColor = [BCLTheme textSecondary];
        }
        return cell;
    }
    if (indexPath.section == 1) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"ToggleCell"];
        cell.backgroundColor = [BCLTheme surfaceColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.textColor = [BCLTheme textPrimary];
        UISwitch *sw = [[UISwitch alloc] init];
        sw.onTintColor = [BCLTheme accentColor];
        if (indexPath.row == 0) {
            cell.textLabel.text = [BCLL10n t:@"Dark Mode" es:@"Modo oscuro"];
            sw.on = [BCLStore sharedStore].darkMode;
            [sw addTarget:self action:@selector(toggleDark:) forControlEvents:UIControlEventValueChanged];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"JioSaavn (320 kbps AAC)";
            sw.on = [BCLStore sharedStore].jioSaavnEnabled;
            [sw addTarget:self action:@selector(toggleJioSaavn:) forControlEvents:UIControlEventValueChanged];
        } else if (indexPath.row == 2) {
            cell.textLabel.text = [BCLL10n t:@"Prefer music-only version" es:@"Preferir versión solo audio"];
            sw.on = [BCLStore sharedStore].preferMusicOnlyVersion;
            [sw addTarget:self action:@selector(toggleMusicOnly:) forControlEvents:UIControlEventValueChanged];
        } else {
            cell.textLabel.text = [BCLL10n t:@"Infinite Autoplay" es:@"Reproducción infinita"];
            sw.on = [BCLStore sharedStore].autoplayEnabled;
            [sw addTarget:self action:@selector(toggleAutoplay:) forControlEvents:UIControlEventValueChanged];
        }
        cell.accessoryView = sw;
        return cell;
    }
    if (indexPath.section == 2) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"LangCell"];
        cell.backgroundColor = [BCLTheme surfaceColor];
        cell.textLabel.textColor = [BCLTheme textPrimary];
        cell.tintColor = [BCLTheme accentColor];
        NSArray *codes = @[@"system", @"en", @"es"];
        NSArray *names = @[[BCLL10n t:@"Automatic (System)" es:@"Automático (Sistema)"], @"English", @"Español"];
        cell.textLabel.text = names[indexPath.row];
        cell.accessoryType = [[BCLL10n languageSetting] isEqualToString:codes[indexPath.row]] ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
        return cell;
    }

    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"AboutCell"];
    cell.backgroundColor = [BCLTheme surfaceColor];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.textLabel.textColor = [BCLTheme textPrimary];
    cell.detailTextLabel.textColor = [BCLTheme textSecondary];
    if (indexPath.row == 0) {
        cell.textLabel.text = @"BitChord Classic";
        cell.detailTextLabel.text = @"v1.8.1 (iOS 8–11)";
    } else {
        cell.textLabel.text = [BCLL10n t:@"System Version" es:@"Versión del sistema"];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"iOS %@", [UIDevice currentDevice].systemVersion];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0 && indexPath.row == 0) {
        BCLBrowserLoginViewController *login = [[BCLBrowserLoginViewController alloc] init];
        __weak typeof(self) weakSelf = self;
        login.onComplete = ^(BOOL saved) {
            if (saved) [weakSelf.tableView reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone];
        };
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:login];
        nav.navigationBar.tintColor = [BCLTheme accentColor];
        [self presentViewController:nav animated:YES completion:nil];
    } else if (indexPath.section == 0 && indexPath.row == 1) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:[BCLL10n t:@"YouTube Music Cookie" es:@"Cookie de YouTube Music"]
                                                                       message:[BCLL10n t:@"Paste your Cookie header from music.youtube.com (with SAPISID=...)." es:@"Pega tu cabecera Cookie de music.youtube.com (con SAPISID=...)."]
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.placeholder = @"SAPISID=...; SID=...;";
            tf.text = [BCLStore sharedStore].youtubeCookie;
        }];
        [alert addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Cancel" es:@"Cancelar"] style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Save" es:@"Guardar"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            NSString *val = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
            [BCLStore sharedStore].youtubeCookie = val.length > 0 ? val : nil;
            [tableView reloadSections:[NSIndexSet indexSetWithIndex:0] withRowAnimation:UITableViewRowAnimationNone];
        }]];
        [self presentViewController:alert animated:YES completion:nil];
    } else if (indexPath.section == 2) {
        NSArray *codes = @[@"system", @"en", @"es"];
        [BCLL10n setLanguageSetting:codes[indexPath.row]];
    }
}

- (void)toggleDark:(UISwitch *)sw { [BCLStore sharedStore].darkMode = sw.on; }
- (void)toggleJioSaavn:(UISwitch *)sw { [BCLStore sharedStore].jioSaavnEnabled = sw.on; }
- (void)toggleMusicOnly:(UISwitch *)sw { [BCLStore sharedStore].preferMusicOnlyVersion = sw.on; }
- (void)toggleAutoplay:(UISwitch *)sw { [BCLStore sharedStore].autoplayEnabled = sw.on; }

@end
