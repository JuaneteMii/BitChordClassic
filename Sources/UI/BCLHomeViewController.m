#import "BCLHomeViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLInnerTubeClient.h"
#import "BCLAudioPlayer.h"
#import "BCLImageLoader.h"
#import "BCLCollectionViewController.h"

@interface BCLHomeViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, assign) BOOL isExplore;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) NSArray<BCLHomeShelf *> *shelves;
@property (nonatomic, strong, nullable) BCLCollection *heroCollection;
@property (nonatomic, strong, nullable) BCLTrack *heroTrack;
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
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.rowHeight = 166;
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 64, 0);
    self.tableView.tableFooterView = [[UIView alloc] init];
    [self.view addSubview:self.tableView];

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(loadData) forControlEvents:UIControlEventValueChanged];
    [self.tableView addSubview:self.refreshControl];

    [self applyTheme];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitle) name:BCLLanguageDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(loadData) name:BCLLibraryDidChangeNotification object:nil];

    [self loadData];
}

- (void)updateTitle {
    self.navigationItem.title = self.isExplore
        ? [BCLL10n t:@"New" es:@"Nuevo"]
        : [BCLL10n t:@"For You" es:@"Para ti"];
}

- (void)applyTheme {
    self.view.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.backgroundColor = [BCLTheme backgroundColor];
    self.refreshControl.tintColor = [BCLTheme accentColor];
    [self buildHeroHeader];
    [self.tableView reloadData];
}

- (void)loadData {
    __weak typeof(self) weakSelf = self;
    [[BCLInnerTubeClient sharedClient] fetchHomeExplore:self.isExplore completion:^(NSArray<BCLHomeShelf *> *shelves) {
        weakSelf.shelves = shelves ?: @[];
        weakSelf.heroCollection = nil;
        weakSelf.heroTrack = nil;
        for (BCLHomeShelf *sh in weakSelf.shelves) {
            if (sh.collections.count > 0) { weakSelf.heroCollection = sh.collections.firstObject; break; }
            if (sh.tracks.count > 0) { weakSelf.heroTrack = sh.tracks.firstObject; break; }
        }
        [weakSelf.refreshControl endRefreshing];
        [weakSelf buildHeroHeader];
        [weakSelf.tableView reloadData];
    }];
}

- (void)buildHeroHeader {
    if (!self.heroCollection && !self.heroTrack) {
        self.tableView.tableHeaderView = nil;
        return;
    }
    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    UIView *hero = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 198)];
    hero.backgroundColor = [BCLTheme surfaceColor];
    hero.clipsToBounds = YES;

    // Wide blurred backdrop image (Apple Music iOS 8.4 New/For You hero banner!)
    UIImageView *bgImg = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, w, 148)];
    bgImg.contentMode = UIViewContentModeScaleAspectFill;
    bgImg.clipsToBounds = YES;
    [hero addSubview:bgImg];

    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:[BCLTheme isDark] ? UIBlurEffectStyleDark : UIBlurEffectStyleExtraLight];
    UIVisualEffectView *blurV = [[UIVisualEffectView alloc] initWithEffect:blur];
    blurV.frame = bgImg.bounds;
    blurV.alpha = 0.72;
    [bgImg addSubview:blurV];

    CAGradientLayer *fade = [CAGradientLayer layer];
    fade.frame = hero.bounds;
    fade.colors = @[(id)[UIColor clearColor].CGColor, (id)[BCLTheme backgroundColor].CGColor];
    fade.locations = @[@0.42, @0.84];
    [hero.layer addSublayer:fade];

    UIImageView *art = [[UIImageView alloc] initWithFrame:CGRectMake(14, 72, 108, 108)];
    art.contentMode = UIViewContentModeScaleAspectFill;
    art.clipsToBounds = YES;
    art.image = [BCLTheme artworkPlaceholder];
    art.layer.shadowColor = [UIColor blackColor].CGColor;
    art.layer.shadowOpacity = 0.2;
    art.layer.shadowRadius = 4;
    [hero addSubview:art];

    UIView *badge = [[UIView alloc] initWithFrame:CGRectMake(14 + 108 - 32, 72 + 108 - 32, 26, 26)];
    badge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.88];
    badge.layer.cornerRadius = 13;
    UIImageView *playIc = [[UIImageView alloc] initWithFrame:CGRectMake(8, 7, 12, 12)];
    playIc.image = [BCLTheme icon:BCLIconPlay size:12];
    playIc.tintColor = [UIColor colorWithWhite:0.15 alpha:1.0];
    [badge addSubview:playIc];
    [hero addSubview:badge];

    UILabel *tagLbl = [[UILabel alloc] initWithFrame:CGRectMake(134, 76, w - 148, 14)];
    tagLbl.font = [UIFont boldSystemFontOfSize:10];
    tagLbl.textColor = [BCLTheme accentColor];
    tagLbl.text = self.isExplore ? [BCLL10n t:@"FEATURED" es:@"DESTACADO"] : [BCLL10n t:@"FOR YOU" es:@"PARA TI"];
    [hero addSubview:tagLbl];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(134, 92, w - 148, 44)];
    titleLbl.font = [UIFont boldSystemFontOfSize:17];
    titleLbl.numberOfLines = 2;
    titleLbl.textColor = [BCLTheme textPrimary];
    titleLbl.text = self.heroCollection ? self.heroCollection.title : self.heroTrack.title;
    [hero addSubview:titleLbl];

    UILabel *subLbl = [[UILabel alloc] initWithFrame:CGRectMake(134, 138, w - 148, 34)];
    subLbl.font = [UIFont systemFontOfSize:13];
    subLbl.numberOfLines = 2;
    subLbl.textColor = [BCLTheme textSecondary];
    subLbl.text = self.heroCollection ? self.heroCollection.subtitle : self.heroTrack.artist;
    [hero addSubview:subLbl];

    NSURL *artURL = self.heroCollection ? self.heroCollection.artworkURL : self.heroTrack.highResArtworkURL;
    if (artURL) {
        [[BCLImageLoader sharedLoader] loadURL:artURL completion:^(UIImage *img) {
            if (img) {
                art.image = img;
                bgImg.image = img;
            }
        }];
    }

    UIButton *tapBtn = [UIButton buttonWithType:UIButtonTypeCustom];
    tapBtn.frame = hero.bounds;
    [tapBtn addTarget:self action:@selector(handleHeroTap) forControlEvents:UIControlEventTouchUpInside];
    [hero addSubview:tapBtn];

    self.tableView.tableHeaderView = hero;
}

- (void)handleHeroTap {
    if (self.heroCollection) {
        BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:self.heroCollection];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (self.heroTrack) {
        [[BCLAudioPlayer sharedPlayer] playTrack:self.heroTrack queue:@[self.heroTrack] startIndex:0];
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)self.shelves.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return 1;
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section {
    return 32;
}

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    CGFloat w = tableView.bounds.size.width;
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 32)];
    hdr.backgroundColor = [BCLTheme backgroundColor];
    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(14, 8, w - 28, 20)];
    lbl.font = [UIFont boldSystemFontOfSize:12];
    lbl.textColor = [BCLTheme textPrimary];
    lbl.text = [[self.shelves[section].title uppercaseString] stringByAppendingString:@"  >"];
    [hdr addSubview:lbl];
    return hdr;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.backgroundColor = [BCLTheme backgroundColor];

    BCLHomeShelf *shelf = self.shelves[indexPath.section];
    CGFloat w = tableView.bounds.size.width;
    UIScrollView *scroll = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 0, w, 162)];
    scroll.showsHorizontalScrollIndicator = NO;
    [cell.contentView addSubview:scroll];

    BOOL useTracks = (shelf.tracks.count > 0);
    NSInteger count = useTracks ? MIN((NSInteger)shelf.tracks.count, 12) : MIN((NSInteger)shelf.collections.count, 12);
    CGFloat x = 14;
    for (NSInteger i = 0; i < count; i++) {
        NSString *title = nil;
        NSString *sub = nil;
        NSURL *artURL = nil;
        if (useTracks) {
            BCLTrack *t = shelf.tracks[i];
            title = t.title;
            sub = t.artist;
            artURL = t.artworkURL;
        } else {
            BCLCollection *c = shelf.collections[i];
            title = c.title;
            sub = c.subtitle;
            artURL = c.artworkURL;
        }

        UIButton *card = [UIButton buttonWithType:UIButtonTypeCustom];
        card.frame = CGRectMake(x, 4, 104, 152);
        card.tag = indexPath.section * 1000 + i;
        [card addTarget:self action:@selector(handleCardTap:) forControlEvents:UIControlEventTouchUpInside];

        UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 104, 104)];
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.clipsToBounds = YES;
        iv.backgroundColor = [BCLTheme surfaceColor];
        iv.image = [BCLTheme artworkPlaceholder];
        if (artURL) {
            [[BCLImageLoader sharedLoader] loadURL:artURL completion:^(UIImage *img) {
                if (img) iv.image = img;
            }];
        }
        [card addSubview:iv];

        UIView *badge = [[UIView alloc] initWithFrame:CGRectMake(104 - 28, 104 - 28, 22, 22)];
        badge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.86];
        badge.layer.cornerRadius = 11;
        badge.userInteractionEnabled = NO;
        UIImageView *playIc = [[UIImageView alloc] initWithFrame:CGRectMake(6, 5, 11, 11)];
        playIc.image = [BCLTheme icon:BCLIconPlay size:11];
        playIc.tintColor = [UIColor colorWithWhite:0.15 alpha:1.0];
        [badge addSubview:playIc];
        [card addSubview:badge];

        UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(0, 108, 104, 24)];
        tl.font = [UIFont systemFontOfSize:12];
        tl.textColor = [BCLTheme textPrimary];
        tl.numberOfLines = 1;
        tl.text = title;
        [card addSubview:tl];

        UILabel *sl = [[UILabel alloc] initWithFrame:CGRectMake(0, 128, 104, 18)];
        sl.font = [UIFont systemFontOfSize:11];
        sl.textColor = [BCLTheme textSecondary];
        sl.numberOfLines = 1;
        sl.text = sub;
        [card addSubview:sl];

        [scroll addSubview:card];
        x += 114;
    }
    scroll.contentSize = CGSizeMake(MAX(w, x + 8), 162);
    return cell;
}

- (void)handleCardTap:(UIButton *)btn {
    NSInteger sec = btn.tag / 1000;
    NSInteger idx = btn.tag % 1000;
    if (sec < 0 || sec >= (NSInteger)self.shelves.count) return;
    BCLHomeShelf *shelf = self.shelves[sec];
    if (shelf.tracks.count > 0 && idx < (NSInteger)shelf.tracks.count) {
        [[BCLAudioPlayer sharedPlayer] playTrack:shelf.tracks[idx] queue:shelf.tracks startIndex:idx];
    } else if (idx < (NSInteger)shelf.collections.count) {
        BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:shelf.collections[idx]];
        [self.navigationController pushViewController:vc animated:YES];
    }
}

@end
