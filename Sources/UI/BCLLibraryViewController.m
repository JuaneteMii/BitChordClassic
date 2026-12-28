#import "BCLLibraryViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLAudioPlayer.h"
#import "BCLTrackCell.h"

@interface BCLLibraryViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) UITableView *tableView;
@end

@implementation BCLLibraryViewController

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

    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:BCLLibraryDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:BCLPlayerStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitle) name:BCLLanguageDidChangeNotification object:nil];
}

- (void)updateTitle {
    self.navigationItem.title = [BCLL10n t:@"Library" es:@"Biblioteca"];
    [self.tableView reloadData];
}

- (void)applyTheme {
    self.view.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.separatorColor = [BCLTheme separatorColor];
    [self.tableView reloadData];
}

- (void)reload { [self.tableView reloadData]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return section == 0
        ? [BCLL10n t:@"Favorites" es:@"Favoritos"]
        : [BCLL10n t:@"Recently Played" es:@"Escuchado recientemente"];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return section == 0
        ? (NSInteger)[BCLStore sharedStore].favorites.count
        : (NSInteger)[BCLStore sharedStore].recentlyPlayed.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    BCLTrackCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TrackCell" forIndexPath:indexPath];
    NSArray<BCLTrack *> *list = indexPath.section == 0 ? [BCLStore sharedStore].favorites : [BCLStore sharedStore].recentlyPlayed;
    BCLTrack *t = list[indexPath.row];
    BOOL active = [[BCLAudioPlayer sharedPlayer].currentTrack.trackId isEqualToString:t.trackId];
    [cell configureWithTrack:t isActive:active];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSArray<BCLTrack *> *list = indexPath.section == 0 ? [BCLStore sharedStore].favorites : [BCLStore sharedStore].recentlyPlayed;
    [[BCLAudioPlayer sharedPlayer] playTrack:list[indexPath.row] queue:list startIndex:indexPath.row];
}

@end
