#import "BCLCollectionViewController.h"
#import "BCLTheme.h"
#import "BCLInnerTubeClient.h"
#import "BCLAudioPlayer.h"
#import "BCLTrackCell.h"

@interface BCLCollectionViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) BCLCollection *collection;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray<BCLTrack *> *tracks;
@end

@implementation BCLCollectionViewController

- (instancetype)initWithCollection:(BCLCollection *)collection {
    self = [super init];
    if (self) {
        _collection = collection;
        _tracks = @[];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.title = self.collection.title;
    self.view.backgroundColor = [BCLTheme backgroundColor];

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.separatorColor = [BCLTheme separatorColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 60;
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 64, 0);
    self.tableView.tableFooterView = [[UIView alloc] init];
    [self.tableView registerClass:[BCLTrackCell class] forCellReuseIdentifier:@"TrackCell"];
    [self.view addSubview:self.tableView];

    [[BCLInnerTubeClient sharedClient] fetchCollection:self.collection.browseId completion:^(NSString *title, NSString *subtitle, NSString *artwork, NSArray<BCLTrack *> *tracks) {
        if (title.length > 0) self.navigationItem.title = title;
        self.tracks = tracks ?: @[];
        [self.tableView reloadData];
    }];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.tracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    BCLTrackCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TrackCell" forIndexPath:indexPath];
    BCLTrack *t = self.tracks[indexPath.row];
    BOOL active = [[BCLAudioPlayer sharedPlayer].currentTrack.trackId isEqualToString:t.trackId];
    [cell configureWithTrack:t isActive:active];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    [[BCLAudioPlayer sharedPlayer] playTrack:self.tracks[indexPath.row] queue:self.tracks startIndex:indexPath.row];
}

@end
