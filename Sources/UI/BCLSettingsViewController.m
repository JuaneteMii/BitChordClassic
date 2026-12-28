#import "BCLSettingsViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLImageLoader.h"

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
    self.navigationItem.title = [BCLL10n t:@"Settings" es:@"Ajustes"];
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
        case 0: return 1;
        case 1: return 3;
        case 2: return 3;
        default: return 2;
    }
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"CookieCell"];
        cell.backgroundColor = [BCLTheme surfaceColor];
        BOOL hasCookie = [BCLStore sharedStore].youtubeCookie.length > 0;
        cell.textLabel.text = hasCookie
            ? [BCLL10n t:@"YouTube Cookie Saved ✓" es:@"Cookie de YouTube guardada ✓"]
            : [BCLL10n t:@"Import YouTube Music Cookie" es:@"Importar Cookie de YouTube Music"];
        cell.textLabel.textColor = hasCookie ? [BCLTheme textPrimary] : [BCLTheme accentColor];
        cell.detailTextLabel.text = [BCLL10n t:@"Tap to paste SAPISID cookie for personalized Home" es:@"Toca para pegar cookie SAPISID para tu Inicio"];
        cell.detailTextLabel.textColor = [BCLTheme textSecondary];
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
        cell.detailTextLabel.text = @"v1.0.0 (iOS 8–11)";
    } else {
        cell.textLabel.text = [BCLL10n t:@"System Version" es:@"Versión del sistema"];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"iOS %@", [UIDevice currentDevice].systemVersion];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:[BCLL10n t:@"YouTube Music Cookie" es:@"Cookie de YouTube Music"]
                                                                       message:[BCLL10n t:@"Paste your Cookie header from music.youtube.com (with SAPISID=...)." es:@"Pega tu cabecera Cookie de music.youtube.com (con SAPISID=...)."]
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addTextFieldWithConfigurationHandler:^(UITextField *tf) {
            tf.placeholder = @"SAPISID=...; SID=...;";
            tf.text = [BCLStore sharedStore].youtubeCookie;
        }];
        [alert addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Cancel" es:@"Cancelar"] style:UIAlertActionStyleCancel handler:nil]];
        [alert addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Save" es:@"Guardar"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *action) {
            NSString *val = [alert.textFields.firstObject.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlinesCharacterSet]];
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
- (void)toggleAutoplay:(UISwitch *)sw { [BCLStore sharedStore].autoplayEnabled = sw.on; }

@end
