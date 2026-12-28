#import "BCLSearchViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLInnerTubeClient.h"
#import "BCLAudioPlayer.h"
#import "BCLTrackCell.h"
#import "BCLCollectionViewController.h"

@interface BCLSearchViewController () <UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray<BCLTrack *> *tracks;
@property (nonatomic, strong) NSArray<BCLCollection *> *collections;
@end

@implementation BCLSearchViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tracks = @[];
    self.collections = @[];
    [self updateTitle];

    self.searchBar = [[UISearchBar alloc] initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 44)];
    self.searchBar.delegate = self;
    self.searchBar.placeholder = [BCLL10n t:@"Songs, artists, albums..." es:@"Canciones, artistas, álbumes..."];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 60;
    self.tableView.tableHeaderView = self.searchBar;
    self.tableView.tableFooterView = [[UIView alloc] init];
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 64, 0);
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.tableView registerClass:[BCLTrackCell class] forCellReuseIdentifier:@"TrackCell"];
    [self.view addSubview:self.tableView];

    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitle) name:BCLLanguageDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadTable) name:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)updateTitle {
    self.navigationItem.title = [BCLL10n t:@"Search" es:@"Buscar"];
    self.searchBar.placeholder = [BCLL10n t:@"Songs, artists, albums..." es:@"Canciones, artistas, álbumes..."];
}

- (void)applyTheme {
    BOOL dark = [BCLTheme isDark];
    self.view.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.separatorColor = [BCLTheme separatorColor];
    self.searchBar.barStyle = dark ? UIBarStyleBlack : UIBarStyleDefault;
    [self.tableView reloadData];
}

- (void)reloadTable { [self.tableView reloadData]; }

- (void)searchBarSearchButtonClicked:(UISearchBar *)searchBar {
    [searchBar resignFirstResponder];
    NSString *q = [searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlinesCharacterSet]];
    if (q.length == 0) return;

    [[BCLInnerTubeClient sharedClient] search:q completion:^(NSArray<BCLTrack *> *tracks, NSArray<BCLCollection *> *collections) {
        self.tracks = tracks ?: @[];
        self.collections = collections ?: @[];
        [self.tableView reloadData];
    }];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0 && self.tracks.count > 0) return [BCLL10n t:@"Songs" es:@"Canciones"];
    if (section == 1 && self.collections.count > 0) return [BCLL10n t:@"Albums & Playlists" es:@"Álbumes y Playlists"];
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? (NSInteger)self.tracks.count : (NSInteger)self.collections.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        BCLTrackCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TrackCell" forIndexPath:indexPath];
        BCLTrack *t = self.tracks[indexPath.row];
        BOOL active = [[BCLAudioPlayer sharedPlayer].currentTrack.trackId isEqualToString:t.trackId];
        [cell configureWithTrack:t isActive:active];
        return cell;
    }
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ColCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ColCell"];
    BCLCollection *col = self.collections[indexPath.row];
    cell.backgroundColor = [UIColor clearColor];
    cell.textLabel.text = col.title;
    cell.textLabel.textColor = [BCLTheme textPrimary];
    cell.detailTextLabel.text = col.subtitle;
    cell.detailTextLabel.textColor = [BCLTheme textSecondary];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        [[BCLAudioPlayer sharedPlayer] playTrack:self.tracks[indexPath.row] queue:self.tracks startIndex:indexPath.row];
    } else {
        BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:self.collections[indexPath.row]];
        [self.navigationController pushViewController:vc animated:YES];
    }
}

@end
