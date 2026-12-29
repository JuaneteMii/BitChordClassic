#import "BCLCollectionViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLInnerTubeClient.h"
#import "BCLAudioPlayer.h"
#import "BCLImageLoader.h"

@interface BCLCollectionViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) BCLCollection *collection;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray<BCLTrack *> *tracks;
@property (nonatomic, strong) NSArray<BCLCollection *> *albums;
@property (nonatomic, strong) NSDictionary<NSString *, NSArray<BCLTrack *> *> *localAlbumTracks;
@property (nonatomic, assign) BOOL forceArtistLayout;
@property (nonatomic, strong) UIView *headerView;
@property (nonatomic, strong) UIImageView *coverView;
@property (nonatomic, strong) UILabel *headerTitle;
@property (nonatomic, strong) UILabel *headerSubtitle;
@property (nonatomic, strong) UIButton *shuffleRowButton;
@property (nonatomic, strong) UIColor *pageBgColor;
@property (nonatomic, strong) UIColor *pagePrimaryText;
@property (nonatomic, strong) UIColor *pageSecondaryText;
@property (nonatomic, assign) BOOL pageIsDark;
@end

@implementation BCLCollectionViewController

- (instancetype)initWithCollection:(BCLCollection *)collection {
    self = [super init];
    if (self) {
        _collection = collection;
        _tracks = @[];
        _albums = @[];
        _localAlbumTracks = @{};
        _pageBgColor = [BCLTheme backgroundColor];
        _pagePrimaryText = [BCLTheme textPrimary];
        _pageSecondaryText = [BCLTheme textSecondary];
        _pageIsDark = [BCLTheme isDark];
    }
    return self;
}

- (instancetype)initWithTitle:(NSString *)title subtitle:(nullable NSString *)subtitle tracks:(NSArray<BCLTrack *> *)tracks {
    BCLCollection *col = [[BCLCollection alloc] init];
    col.browseId = @"";
    col.title = title ?: @"";
    col.subtitle = subtitle ?: @"";
    col.artworkURLString = tracks.firstObject.artworkURLString;
    col.kind = @"playlist";
    self = [self initWithCollection:col];
    if (self) {
        _tracks = tracks ?: @[];
    }
    return self;
}

- (instancetype)initWithLocalArtist:(NSString *)artistName tracks:(NSArray<BCLTrack *> *)tracks {
    BCLCollection *col = [[BCLCollection alloc] init];
    col.browseId = @"";
    col.title = artistName ?: @"";
    col.subtitle = [NSString stringWithFormat:@"%ld %@", (long)tracks.count, [BCLL10n t:@"songs" es:@"canciones"]];
    col.artworkURLString = tracks.firstObject.artworkURLString;
    col.kind = @"artist";
    self = [self initWithCollection:col];
    if (self) {
        _forceArtistLayout = YES;
        _tracks = tracks ?: @[];
        NSMutableDictionary<NSString *, NSMutableArray<BCLTrack *> *> *byAlbum = [NSMutableDictionary dictionary];
        NSMutableArray<NSString *> *albumOrder = [NSMutableArray array];
        for (BCLTrack *t in _tracks) {
            NSString *alb = (t.album.length > 0) ? t.album : [BCLL10n t:@"Singles" es:@"Sencillos"];
            if (!byAlbum[alb]) {
                byAlbum[alb] = [NSMutableArray array];
                [albumOrder addObject:alb];
            }
            [byAlbum[alb] addObject:t];
        }
        NSMutableArray<BCLCollection *> *albCols = [NSMutableArray array];
        for (NSString *albName in albumOrder) {
            NSArray<BCLTrack *> *list = byAlbum[albName];
            BCLCollection *ac = [[BCLCollection alloc] init];
            ac.browseId = @"";
            ac.title = albName;
            ac.subtitle = [NSString stringWithFormat:@"%ld %@", (long)list.count, [BCLL10n t:@"songs" es:@"canciones"]];
            ac.artworkURLString = list.firstObject.artworkURLString;
            ac.kind = @"album";
            [albCols addObject:ac];
        }
        _albums = albCols;
        _localAlbumTracks = byAlbum;
    }
    return self;
}

- (UIStatusBarStyle)preferredStatusBarStyle {
    return self.pageIsDark ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault;
}

- (BOOL)isArtistPage {
    return self.forceArtistLayout || [self.collection.browseId hasPrefix:@"UC"] || [self.collection.kind isEqualToString:@"artist"];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.title = @"";
    self.view.backgroundColor = self.pageBgColor;

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = self.pageBgColor;
    self.tableView.separatorColor = [self.pagePrimaryText colorWithAlphaComponent:0.15];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 52;
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 64, 0);
    self.tableView.tableFooterView = [[UIView alloc] init];
    [self.view addSubview:self.tableView];

    [self buildHeader];
    [self loadArtworkFromURLString:self.collection.artworkURLString];

    if (self.collection.browseId.length > 0) {
        __weak typeof(self) weakSelf = self;
        [[BCLInnerTubeClient sharedClient] fetchCollectionDetail:self.collection.browseId completion:^(NSString *title, NSString *subtitle, NSString *artwork, NSArray<BCLTrack *> *tracks, NSArray<BCLCollection *> *collections) {
            if (title.length > 0) weakSelf.headerTitle.text = title;
            if (subtitle.length > 0) weakSelf.headerSubtitle.text = subtitle;
            if (artwork.length > 0) [weakSelf loadArtworkFromURLString:artwork];
            weakSelf.tracks = tracks ?: @[];
            weakSelf.albums = collections ?: @[];
            [weakSelf.tableView reloadData];
        }];
    }
}

- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    // Restore global nav bar style when popping back
    BOOL dark = [BCLTheme isDark];
    self.navigationController.navigationBar.barTintColor = nil;
    self.navigationController.navigationBar.tintColor = [BCLTheme accentColor];
    self.navigationController.navigationBar.barStyle = dark ? UIBarStyleBlack : UIBarStyleDefault;
}

- (void)buildHeader {
    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    BOOL artist = [self isArtistPage];
    CGFloat headerH = artist ? 240 : 186;

    self.headerView = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, headerH)];
    self.headerView.backgroundColor = [UIColor clearColor];

    if (artist) {
        // Full-bleed faded artist banner like Apple Music iOS 8.4
        self.coverView = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, w, 188)];
        self.coverView.contentMode = UIViewContentModeScaleAspectFill;
        self.coverView.clipsToBounds = YES;
        self.coverView.image = [BCLTheme artworkPlaceholder];
        [self.headerView addSubview:self.coverView];

        CAGradientLayer *fade = [CAGradientLayer layer];
        fade.frame = self.coverView.bounds;
        fade.colors = @[(id)[UIColor clearColor].CGColor, (id)[UIColor colorWithWhite:0.08 alpha:0.95].CGColor];
        fade.locations = @[@0.45, @1.0];
        [self.coverView.layer addSublayer:fade];

        self.headerTitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 138, w - 32, 34)];
        self.headerTitle.font = [UIFont systemFontOfSize:26];
        self.headerTitle.textColor = [UIColor whiteColor];
        self.headerTitle.text = self.collection.title;
        [self.headerView addSubview:self.headerTitle];

        self.headerSubtitle = [[UILabel alloc] initWithFrame:CGRectMake(16, 172, w - 32, 18)];
        self.headerSubtitle.font = [UIFont systemFontOfSize:13];
        self.headerSubtitle.textColor = [UIColor colorWithWhite:1.0 alpha:0.75];
        self.headerSubtitle.text = self.collection.subtitle;
        [self.headerView addSubview:self.headerSubtitle];
    } else {
        // Authentic iOS 8.4 Apple Music Album/Playlist header: cover left + play circle + title/subtitle right
        self.coverView = [[UIImageView alloc] initWithFrame:CGRectMake(16, 12, 108, 108)];
        self.coverView.contentMode = UIViewContentModeScaleAspectFill;
        self.coverView.clipsToBounds = YES;
        self.coverView.image = [BCLTheme artworkPlaceholder];
        [self.headerView addSubview:self.coverView];

        UIButton *playBadge = [UIButton buttonWithType:UIButtonTypeSystem];
        playBadge.frame = CGRectMake(16 + 108 - 34, 12 + 108 - 34, 28, 28);
        playBadge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.86];
        playBadge.layer.cornerRadius = 14;
        playBadge.tintColor = [UIColor colorWithWhite:0.15 alpha:1.0];
        [playBadge setImage:[BCLTheme icon:BCLIconPlay size:12] forState:UIControlStateNormal];
        [playBadge addTarget:self action:@selector(playAll) forControlEvents:UIControlEventTouchUpInside];
        [self.headerView addSubview:playBadge];

        self.headerTitle = [[UILabel alloc] initWithFrame:CGRectMake(138, 16, w - 154, 48)];
        self.headerTitle.font = [UIFont systemFontOfSize:20];
        self.headerTitle.numberOfLines = 2;
        self.headerTitle.textColor = self.pagePrimaryText;
        self.headerTitle.text = self.collection.title;
        [self.headerView addSubview:self.headerTitle];

        self.headerSubtitle = [[UILabel alloc] initWithFrame:CGRectMake(138, 66, w - 154, 36)];
        self.headerSubtitle.font = [UIFont systemFontOfSize:14];
        self.headerSubtitle.numberOfLines = 2;
        self.headerSubtitle.textColor = self.pageSecondaryText;
        self.headerSubtitle.text = self.collection.subtitle;
        [self.headerView addSubview:self.headerSubtitle];
    }

    // Shuffle row (matching iOS 8.4 Apple Music "Aleatorio / Shuffle" row)
    CGFloat shufY = headerH - 46;
    UIView *topLine = [[UIView alloc] initWithFrame:CGRectMake(16, shufY, w - 16, 0.5)];
    topLine.backgroundColor = [self.pagePrimaryText colorWithAlphaComponent:0.18];
    topLine.tag = 901;
    [self.headerView addSubview:topLine];

    self.shuffleRowButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.shuffleRowButton.frame = CGRectMake(16, shufY + 1, w - 32, 44);
    self.shuffleRowButton.contentHorizontalAlignment = UIControlContentHorizontalAlignmentLeft;
    self.shuffleRowButton.titleLabel.font = [UIFont systemFontOfSize:17];
    [self.shuffleRowButton setTitle:[BCLL10n t:@"Shuffle" es:@"Aleatorio"] forState:UIControlStateNormal];
    [self.shuffleRowButton setTitleColor:self.pagePrimaryText forState:UIControlStateNormal];
    [self.shuffleRowButton addTarget:self action:@selector(shuffleAll) forControlEvents:UIControlEventTouchUpInside];
    [self.headerView addSubview:self.shuffleRowButton];

    UIImageView *shufIcon = [[UIImageView alloc] initWithFrame:CGRectMake(w - 38, shufY + 12, 20, 20)];
    shufIcon.image = [BCLTheme icon:BCLIconShuffle size:18];
    shufIcon.tintColor = self.pagePrimaryText;
    shufIcon.tag = 902;
    [self.headerView addSubview:shufIcon];

    self.tableView.tableHeaderView = self.headerView;
}

- (void)loadArtworkFromURLString:(NSString *)urlStr {
    if (urlStr.length == 0) return;
    NSString *s = urlStr;
    if ([s containsString:@"googleusercontent.com"] || [s containsString:@"ggpht.com"]) {
        NSRange eq = [s rangeOfString:@"=" options:NSBackwardsSearch];
        if (eq.location != NSNotFound) s = [[s substringToIndex:eq.location] stringByAppendingString:@"=w1080-h1080-l90-rj"];
    }
    NSURL *url = [NSURL URLWithString:s];
    if (!url) return;
    __weak typeof(self) weakSelf = self;
    [[BCLImageLoader sharedLoader] loadURL:url completion:^(UIImage *image) {
        if (!image) return;
        weakSelf.coverView.image = image;
        [weakSelf applyCoverArtColors:image];
    }];
}

- (void)applyCoverArtColors:(UIImage *)image {
    UIColor *bg = nil, *primary = nil, *secondary = nil;
    BOOL isDark = NO;
    [BCLTheme extractPaletteFromImage:image background:&bg primary:&primary secondary:&secondary isDark:&isDark];
    if ([self isArtistPage]) {
        // Artist pages stay sleek dark-tinted like iOS 8.4 Ariana Grande screenshot
        CGFloat h = 0, s = 0, b = 0, a = 1;
        [bg getHue:&h saturation:&s brightness:&b alpha:&a];
        bg = [UIColor colorWithHue:h saturation:MIN(s, 0.35) brightness:0.12 alpha:1.0];
        primary = [UIColor whiteColor];
        secondary = [UIColor colorWithWhite:1.0 alpha:0.65];
        isDark = YES;
    }

    self.pageBgColor = bg;
    self.pagePrimaryText = primary;
    self.pageSecondaryText = secondary;
    self.pageIsDark = isDark;

    [UIView animateWithDuration:0.25 animations:^{
        self.view.backgroundColor = bg;
        self.tableView.backgroundColor = bg;
        self.tableView.separatorColor = [primary colorWithAlphaComponent:0.16];
        self.headerTitle.textColor = [self isArtistPage] ? [UIColor whiteColor] : primary;
        self.headerSubtitle.textColor = [self isArtistPage] ? [UIColor colorWithWhite:1.0 alpha:0.75] : secondary;
        [self.shuffleRowButton setTitleColor:primary forState:UIControlStateNormal];
        UIView *line = [self.headerView viewWithTag:901];
        line.backgroundColor = [primary colorWithAlphaComponent:0.18];
        UIImageView *icon = (UIImageView *)[self.headerView viewWithTag:902];
        icon.tintColor = primary;
        self.navigationController.navigationBar.barTintColor = bg;
        self.navigationController.navigationBar.tintColor = primary;
        self.navigationController.navigationBar.barStyle = isDark ? UIBarStyleBlack : UIBarStyleDefault;
    }];
    [self setNeedsStatusBarAppearanceUpdate];
    [self.tableView reloadData];
}

- (void)playAll {
    if (self.tracks.count > 0) {
        [[BCLAudioPlayer sharedPlayer] playTrack:self.tracks.firstObject queue:self.tracks startIndex:0];
    }
}

- (void)shuffleAll {
    if (self.tracks.count == 0) return;
    NSMutableArray *shuffled = [self.tracks mutableCopy];
    for (NSUInteger i = shuffled.count - 1; i > 0; i--) {
        NSUInteger j = arc4random_uniform((uint32_t)(i + 1));
        [shuffled exchangeObjectAtIndex:i withObjectAtIndex:j];
    }
    [[BCLAudioPlayer sharedPlayer] playTrack:shuffled.firstObject queue:shuffled startIndex:0];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (self.albums.count > 0) ? 2 : 1;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (self.albums.count == 0) return nil;
    if (section == 0) return [BCLL10n t:@"ALBUMS" es:@"ÁLBUMES"];
    return [BCLL10n t:@"TOP SONGS" es:@"TOP CANCIONES"];
}

- (void)tableView:(UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(NSInteger)section {
    if ([view isKindOfClass:[UITableViewHeaderFooterView class]]) {
        UITableViewHeaderFooterView *hf = (UITableViewHeaderFooterView *)view;
        hf.contentView.backgroundColor = self.pageBgColor;
        hf.textLabel.font = [UIFont boldSystemFontOfSize:12];
        hf.textLabel.textColor = self.pageSecondaryText;
    }
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.albums.count > 0 && indexPath.section == 0) return 64;
    return 52;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.albums.count > 0) {
        return (section == 0) ? (NSInteger)self.albums.count : (NSInteger)self.tracks.count;
    }
    return (NSInteger)self.tracks.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.albums.count > 0 && indexPath.section == 0) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ArtistAlbumCell"];
        if (!cell) {
            cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ArtistAlbumCell"];
            UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(16, 8, 48, 48)];
            iv.tag = 501;
            iv.contentMode = UIViewContentModeScaleAspectFill;
            iv.clipsToBounds = YES;
            iv.layer.cornerRadius = 3;
            [cell.contentView addSubview:iv];

            UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(76, 12, tableView.bounds.size.width - 112, 20)];
            tl.tag = 502;
            tl.font = [UIFont systemFontOfSize:16];
            tl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
            [cell.contentView addSubview:tl];

            UILabel *sl = [[UILabel alloc] initWithFrame:CGRectMake(76, 34, tableView.bounds.size.width - 112, 16)];
            sl.tag = 503;
            sl.font = [UIFont systemFontOfSize:13];
            sl.autoresizingMask = UIViewAutoresizingFlexibleWidth;
            [cell.contentView addSubview:sl];
        }
        BCLCollection *alb = self.albums[indexPath.row];
        cell.backgroundColor = [UIColor clearColor];
        cell.contentView.backgroundColor = [UIColor clearColor];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;

        UIImageView *iv = (UIImageView *)[cell.contentView viewWithTag:501];
        UILabel *tl = (UILabel *)[cell.contentView viewWithTag:502];
        UILabel *sl = (UILabel *)[cell.contentView viewWithTag:503];
        tl.text = alb.title;
        tl.textColor = self.pagePrimaryText;
        sl.text = alb.subtitle;
        sl.textColor = self.pageSecondaryText;
        iv.image = [BCLTheme artworkPlaceholder];
        NSURL *u = [alb artworkURL];
        if (u) {
            [[BCLImageLoader sharedLoader] loadURL:u completion:^(UIImage *image) {
                if (image) iv.image = image;
            }];
        }
        return cell;
    }

    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"AlbumTrackCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:@"AlbumTrackCell"];
    }
    BCLTrack *t = self.tracks[indexPath.row];
    BOOL active = [[BCLAudioPlayer sharedPlayer].currentTrack.trackId isEqualToString:t.trackId];
    cell.backgroundColor = [UIColor clearColor];
    cell.contentView.backgroundColor = [UIColor clearColor];
    cell.textLabel.text = [NSString stringWithFormat:@"%ld   %@", (long)(indexPath.row + 1), t.title];
    cell.textLabel.font = active ? [UIFont boldSystemFontOfSize:16] : [UIFont systemFontOfSize:16];
    cell.textLabel.textColor = active ? [BCLTheme accentColor] : self.pagePrimaryText;
    NSInteger dur = (NSInteger)llround(t.durationSeconds);
    cell.detailTextLabel.text = (dur > 0) ? [NSString stringWithFormat:@"%ld:%02ld", (long)(dur / 60), (long)(dur % 60)] : @"";
    cell.detailTextLabel.font = [UIFont systemFontOfSize:13];
    cell.detailTextLabel.textColor = self.pageSecondaryText;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.albums.count > 0 && indexPath.section == 0) {
        BCLCollection *alb = self.albums[indexPath.row];
        BCLCollectionViewController *vc;
        if (alb.browseId.length > 0) {
            vc = [[BCLCollectionViewController alloc] initWithCollection:alb];
        } else {
            NSArray<BCLTrack *> *albTracks = self.localAlbumTracks[alb.title] ?: @[];
            vc = [[BCLCollectionViewController alloc] initWithTitle:alb.title subtitle:self.collection.title tracks:albTracks];
        }
        [self.navigationController pushViewController:vc animated:YES];
        return;
    }
    [[BCLAudioPlayer sharedPlayer] playTrack:self.tracks[indexPath.row] queue:self.tracks startIndex:indexPath.row];
    [tableView reloadData];
}

@end
