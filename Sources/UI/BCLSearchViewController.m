#import "BCLSearchViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLInnerTubeClient.h"
#import "BCLAudioPlayer.h"
#import "BCLImageLoader.h"
#import "BCLTrackCell.h"
#import "BCLCollectionViewController.h"

@interface BCLSearchViewController () <UISearchBarDelegate, UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UISearchBar *searchBar;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray<BCLCollection *> *artists;
@property (nonatomic, strong) NSArray<BCLTrack *> *tracks;
@property (nonatomic, strong) NSArray<BCLCollection *> *collections;
@end

@implementation BCLSearchViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.artists = @[];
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

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    if (self.tracks.count == 0 && self.artists.count == 0 && self.collections.count == 0) {
        [self.searchBar becomeFirstResponder];
    }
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
    NSString *q = [searchBar.text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    if (q.length == 0) return;

    __weak typeof(self) weakSelf = self;
    [[BCLInnerTubeClient sharedClient] search:q completion:^(NSArray<BCLTrack *> *tracks, NSArray<BCLCollection *> *collections) {
        NSMutableArray<BCLCollection *> *arts = [NSMutableArray array];
        NSMutableArray<BCLCollection *> *cols = [NSMutableArray array];
        for (BCLCollection *c in (collections ?: @[])) {
            if ([c.kind isEqualToString:@"artist"] || [c.browseId hasPrefix:@"UC"]) {
                [arts addObject:c];
            } else {
                [cols addObject:c];
            }
        }
        weakSelf.artists = arts;
        weakSelf.tracks = tracks ?: @[];
        weakSelf.collections = cols;
        [weakSelf.tableView reloadData];
    }];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0 && self.artists.count > 0) return [BCLL10n t:@"Artists" es:@"Artistas"];
    if (section == 1 && self.tracks.count > 0) return [BCLL10n t:@"Songs" es:@"Canciones"];
    if (section == 2 && self.collections.count > 0) return [BCLL10n t:@"Albums & Playlists" es:@"Álbumes y Playlists"];
    return nil;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return (NSInteger)self.artists.count;
    if (section == 1) return (NSInteger)self.tracks.count;
    return (NSInteger)self.collections.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 1) {
        BCLTrackCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TrackCell" forIndexPath:indexPath];
        BCLTrack *t = self.tracks[indexPath.row];
        BOOL active = [[BCLAudioPlayer sharedPlayer].currentTrack.trackId isEqualToString:t.trackId];
        [cell configureWithTrack:t isActive:active];
        return cell;
    }
    BOOL isArtist = (indexPath.section == 0);
    BCLCollection *col = isArtist ? self.artists[indexPath.row] : self.collections[indexPath.row];
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ColCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ColCell"];
    cell.backgroundColor = [UIColor clearColor];
    cell.textLabel.text = col.title;
    cell.textLabel.textColor = [BCLTheme textPrimary];
    cell.detailTextLabel.text = col.subtitle.length > 0 ? col.subtitle : (isArtist ? [BCLL10n t:@"Artist" es:@"Artista"] : @"");
    cell.detailTextLabel.textColor = [BCLTheme textSecondary];
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.imageView.image = [BCLTheme artworkPlaceholder];
    cell.imageView.clipsToBounds = YES;
    cell.imageView.layer.cornerRadius = isArtist ? 22 : 4;
    if (col.artworkURL) {
        [[BCLImageLoader sharedLoader] loadURL:col.artworkURL completion:^(UIImage *img) {
            if (img) {
                cell.imageView.image = img;
                [cell setNeedsLayout];
            }
        }];
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1) {
        [[BCLAudioPlayer sharedPlayer] playTrack:self.tracks[indexPath.row] queue:self.tracks startIndex:indexPath.row];
    } else {
        BCLCollection *col = (indexPath.section == 0) ? self.artists[indexPath.row] : self.collections[indexPath.row];
        BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:col];
        [self.navigationController pushViewController:vc animated:YES];
    }
}

@end
