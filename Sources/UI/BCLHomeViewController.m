#import "BCLHomeViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLInnerTubeClient.h"
#import "BCLAudioPlayer.h"
#import "BCLTrackCell.h"
#import "BCLCollectionViewController.h"

@interface BCLHomeViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, assign) BOOL isExplore;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) NSArray<BCLHomeShelf *> *shelves;
@end

@implementation BCLHomeViewController

- (instancetype)initWithExplore:(BOOL)isExplore {
    self = [super init];
    if (self) {
        _isExplore = isExplore;
        _shelves = @[];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self updateTitle];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 60;
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 64, 0);
    self.tableView.tableFooterView = [[UIView alloc] init];
    [self.tableView registerClass:[BCLTrackCell class] forCellReuseIdentifier:@"TrackCell"];
    [self.view addSubview:self.tableView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(loadData) forControlEvents:UIControlEventValueChanged];
    [self.tableView addSubview:self.refreshControl];

    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitle) name:BCLLanguageDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reloadTable) name:BCLPlayerStateDidChangeNotification object:nil];

    [self loadData];
}

- (void)updateTitle {
    self.navigationItem.title = self.isExplore
        ? [BCLL10n t:@"Explore" es:@"Explorar"]
        : [BCLL10n t:@"For You" es:@"Para ti"];
}

- (void)applyTheme {
    self.view.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.separatorColor = [BCLTheme separatorColor];
    self.refreshControl.tintColor = [BCLTheme accentColor];
    [self.tableView reloadData];
}

- (void)reloadTable { [self.tableView reloadData]; }

- (void)loadData {
    [[BCLInnerTubeClient sharedClient] fetchHomeExplore:self.isExplore completion:^(NSArray<BCLHomeShelf *> *shelves) {
        self.shelves = shelves ?: @[];
        [self.refreshControl endRefreshing];
        [self.tableView reloadData];
    }];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)self.shelves.count;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.shelves[section].title;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    BCLHomeShelf *shelf = self.shelves[section];
    return shelf.tracks.count > 0 ? MIN((NSInteger)shelf.tracks.count, 8) : MIN((NSInteger)shelf.collections.count, 8);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    BCLHomeShelf *shelf = self.shelves[indexPath.section];
    if (shelf.tracks.count > 0) {
        BCLTrackCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TrackCell" forIndexPath:indexPath];
        BCLTrack *t = shelf.tracks[indexPath.row];
        BOOL active = [[BCLAudioPlayer sharedPlayer].currentTrack.trackId isEqualToString:t.trackId];
        [cell configureWithTrack:t isActive:active];
        return cell;
    }
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ColCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ColCell"];
    BCLCollection *col = shelf.collections[indexPath.row];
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
    BCLHomeShelf *shelf = self.shelves[indexPath.section];
    if (shelf.tracks.count > 0) {
        [[BCLAudioPlayer sharedPlayer] playTrack:shelf.tracks[indexPath.row] queue:shelf.tracks startIndex:indexPath.row];
    } else if (indexPath.row < (NSInteger)shelf.collections.count) {
        BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:shelf.collections[indexPath.row]];
        [self.navigationController pushViewController:vc animated:YES];
    }
}

@end
