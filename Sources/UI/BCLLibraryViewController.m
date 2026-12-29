#import "BCLLibraryViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLAudioPlayer.h"
#import "BCLImageLoader.h"
#import "BCLTrackCell.h"

typedef NS_ENUM(NSInteger, BCLMyMusicFilter) {
    BCLMyMusicFilterArtists = 0,
    BCLMyMusicFilterSongs = 1,
    BCLMyMusicFilterHistory = 2
};

@interface BCLLibraryViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, assign) BOOL playlistsMode;
@property (nonatomic, assign) BCLMyMusicFilter filter;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) NSArray<NSString *> *artistNames;
@property (nonatomic, strong) NSDictionary<NSString *, NSArray<BCLTrack *> *> *tracksByArtist;
@end

@implementation BCLLibraryViewController

- (instancetype)initWithPlaylistsMode:(BOOL)playlistsMode {
    self = [super init];
    if (self) {
        _playlistsMode = playlistsMode;
        _filter = BCLMyMusicFilterArtists;
        _artistNames = @[];
        _tracksByArtist = @{};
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
    self.tableView.rowHeight = 62;
    self.tableView.contentInset = UIEdgeInsetsMake(0, 0, 64, 0);
    self.tableView.tableFooterView = [[UIView alloc] init];
    [self.tableView registerClass:[BCLTrackCell class] forCellReuseIdentifier:@"TrackCell"];
    [self.view addSubview:self.tableView];

    [self applyTheme];
    [self reload];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:BCLLibraryDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:BCLPlayerStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitle) name:BCLLanguageDidChangeNotification object:nil];
}

- (void)updateTitle {
    self.navigationItem.title = self.playlistsMode
        ? [BCLL10n t:@"Playlists" es:@"Listas"]
        : [BCLL10n t:@"My Music" es:@"Mi música"];
    [self rebuildHeader];
    [self.tableView reloadData];
}

- (void)applyTheme {
    self.view.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.backgroundColor = [BCLTheme backgroundColor];
    self.tableView.separatorColor = [BCLTheme separatorColor];
    [self rebuildHeader];
    [self.tableView reloadData];
}

- (void)rebuildArtistIndex {
    NSMutableDictionary<NSString *, NSMutableArray<BCLTrack *> *> *map = [NSMutableDictionary dictionary];
    NSMutableArray<BCLTrack *> *all = [NSMutableArray array];
    [all addObjectsFromArray:[BCLStore sharedStore].favorites];
    for (BCLTrack *t in [BCLStore sharedStore].recentlyPlayed) {
        BOOL exists = NO;
        for (BCLTrack *e in all) {
            if ([e.trackId isEqualToString:t.trackId]) { exists = YES; break; }
        }
        if (!exists) [all addObject:t];
    }
    for (BCLTrack *t in all) {
        NSString *artist = t.artist.length > 0 ? t.artist : @"Unknown Artist";
        NSMutableArray *arr = map[artist];
        if (!arr) { arr = [NSMutableArray array]; map[artist] = arr; }
        [arr addObject:t];
    }
    self.tracksByArtist = map;
    self.artistNames = [map.allKeys sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}

- (void)reload {
    [self rebuildArtistIndex];
    [self rebuildHeader];
    [self.tableView reloadData];
}

- (void)rebuildHeader {
    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 232)];
    header.backgroundColor = [BCLTheme backgroundColor];

    // Section title: "AÑADIDO RECIENTEMENTE" (exact iOS 8.4.1 spaced uppercase style)
    UILabel *secLbl = [[UILabel alloc] initWithFrame:CGRectMake(15, 12, w - 30, 18)];
    secLbl.font = [UIFont boldSystemFontOfSize:11];
    secLbl.textColor = [BCLTheme textPrimary];
    secLbl.text = self.playlistsMode
        ? [BCLL10n t:@"RECENTLY ADDED  >" es:@"AÑADIDO RECIENTEMENTE  >"]
        : [BCLL10n t:@"RECENTLY ADDED" es:@"AÑADIDO RECIENTEMENTE"];
    [header addSubview:secLbl];

    // Horizontal strip of square cover cards with circular play button (images 6 & 7!)
    UIScrollView *strip = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 36, w, 146)];
    strip.showsHorizontalScrollIndicator = NO;
    [header addSubview:strip];

    NSArray<BCLTrack *> *recent = [BCLStore sharedStore].favorites.count > 0
        ? [BCLStore sharedStore].favorites
        : [BCLStore sharedStore].recentlyPlayed;

    if (self.playlistsMode) {
        // Playlists top strip: Favorites card, Recently Played card
        NSArray *cards = @[
            @{@"title": [BCLL10n t:@"Favorites" es:@"Favoritos"], @"tracks": [BCLStore sharedStore].favorites ?: @[]},
            @{@"title": [BCLL10n t:@"Recently Played" es:@"Reproducido recientemente"], @"tracks": [BCLStore sharedStore].recentlyPlayed ?: @[]}
        ];
        CGFloat x = 15;
        for (NSInteger i = 0; i < (NSInteger)cards.count; i++) {
            NSDictionary *card = cards[i];
            NSArray<BCLTrack *> *tr = card[@"tracks"];
            UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
            btn.frame = CGRectMake(x, 0, 102, 142);
            btn.tag = 500 + i;
            [btn addTarget:self action:@selector(handlePlaylistCardTap:) forControlEvents:UIControlEventTouchUpInside];

            UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 102, 102)];
            iv.contentMode = UIViewContentModeScaleAspectFill;
            iv.clipsToBounds = YES;
            iv.backgroundColor = [BCLTheme surfaceColor];
            iv.image = [BCLTheme artworkPlaceholder];
            if (tr.firstObject.artworkURL) {
                [[BCLImageLoader sharedLoader] loadURL:tr.firstObject.artworkURL completion:^(UIImage *img) {
                    if (img) iv.image = img;
                }];
            }
            [btn addSubview:iv];

            UIView *badge = [[UIView alloc] initWithFrame:CGRectMake(102 - 30, 102 - 30, 24, 24)];
            badge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.85];
            badge.layer.cornerRadius = 12;
            badge.userInteractionEnabled = NO;
            UIImageView *playIc = [[UIImageView alloc] initWithFrame:CGRectMake(7, 6, 12, 12)];
            playIc.image = [BCLTheme icon:BCLIconPlay size:12];
            playIc.tintColor = [UIColor colorWithWhite:0.15 alpha:1.0];
            [badge addSubview:playIc];
            [btn addSubview:badge];

            UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(0, 106, 102, 32)];
            tl.font = [UIFont systemFontOfSize:12];
            tl.textColor = [BCLTheme textPrimary];
            tl.textAlignment = NSTextAlignmentCenter;
            tl.numberOfLines = 2;
            tl.text = card[@"title"];
            [btn addSubview:tl];

            [strip addSubview:btn];
            x += 112;
        }
        strip.contentSize = CGSizeMake(MAX(w, x + 10), 146);
    } else {
        CGFloat x = 15;
        NSInteger maxCards = MIN((NSInteger)recent.count, 10);
        for (NSInteger i = 0; i < maxCards; i++) {
            BCLTrack *t = recent[i];
            UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
            btn.frame = CGRectMake(x, 0, 102, 144);
            btn.tag = i;
            [btn addTarget:self action:@selector(handleRecentCardTap:) forControlEvents:UIControlEventTouchUpInside];

            UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 102, 102)];
            iv.contentMode = UIViewContentModeScaleAspectFill;
            iv.clipsToBounds = YES;
            iv.image = [BCLTheme artworkPlaceholder];
            if (t.artworkURL) {
                [[BCLImageLoader sharedLoader] loadURL:t.artworkURL completion:^(UIImage *img) {
                    if (img) iv.image = img;
                }];
            }
            [btn addSubview:iv];

            UIView *badge = [[UIView alloc] initWithFrame:CGRectMake(102 - 30, 102 - 30, 24, 24)];
            badge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.85];
            badge.layer.cornerRadius = 12;
            badge.userInteractionEnabled = NO;
            UIImageView *playIc = [[UIImageView alloc] initWithFrame:CGRectMake(7, 6, 12, 12)];
            playIc.image = [BCLTheme icon:BCLIconPlay size:12];
            playIc.tintColor = [UIColor colorWithWhite:0.15 alpha:1.0];
            [badge addSubview:playIc];
            [btn addSubview:badge];

            UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(0, 106, 102, 18)];
            tl.font = [UIFont systemFontOfSize:12];
            tl.textColor = [BCLTheme textPrimary];
            tl.textAlignment = NSTextAlignmentCenter;
            tl.text = t.title;
            [btn addSubview:tl];

            UILabel *al = [[UILabel alloc] initWithFrame:CGRectMake(0, 124, 102, 16)];
            al.font = [UIFont systemFontOfSize:11];
            al.textColor = [BCLTheme textSecondary];
            al.textAlignment = NSTextAlignmentCenter;
            al.text = t.artist;
            [btn addSubview:al];

            [strip addSubview:btn];
            x += 112;
        }
        strip.contentSize = CGSizeMake(MAX(w, x + 10), 146);
    }

    // Centered pink-red category selector row with flanking hairline rules (exact iOS 8.4.1!)
    CGFloat barY = 192;
    UIView *leftRule = [[UIView alloc] initWithFrame:CGRectMake(15, barY + 15, w * 0.25, 0.5)];
    leftRule.backgroundColor = [BCLTheme separatorColor];
    [header addSubview:leftRule];

    UIView *rightRule = [[UIView alloc] initWithFrame:CGRectMake(w - 15 - w * 0.25, barY + 15, w * 0.25, 0.5)];
    rightRule.backgroundColor = [BCLTheme separatorColor];
    [header addSubview:rightRule];

    UIButton *catBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    catBtn.frame = CGRectMake(w * 0.25 + 18, barY, w * 0.5 - 36, 32);
    catBtn.titleLabel.font = [UIFont systemFontOfSize:18];
    [catBtn setTitleColor:[BCLTheme accentColor] forState:UIControlStateNormal];
    if (self.playlistsMode) {
        [catBtn setTitle:[BCLL10n t:@"All Playlists ⌄" es:@"Todas las listas ⌄"] forState:UIControlStateNormal];
    } else {
        NSString *label = nil;
        if (self.filter == BCLMyMusicFilterArtists) label = [BCLL10n t:@"Artists ⌄" es:@"Artistas ⌄"];
        else if (self.filter == BCLMyMusicFilterSongs) label = [BCLL10n t:@"Songs ⌄" es:@"Canciones ⌄"];
        else label = [BCLL10n t:@"History ⌄" es:@"Historial ⌄"];
        [catBtn setTitle:label forState:UIControlStateNormal];
        [catBtn addTarget:self action:@selector(chooseFilter) forControlEvents:UIControlEventTouchUpInside];
    }
    [header addSubview:catBtn];

    self.tableView.tableHeaderView = header;
}

- (void)handleRecentCardTap:(UIButton *)btn {
    NSArray<BCLTrack *> *recent = [BCLStore sharedStore].favorites.count > 0
        ? [BCLStore sharedStore].favorites
        : [BCLStore sharedStore].recentlyPlayed;
    if (btn.tag >= 0 && btn.tag < (NSInteger)recent.count) {
        [[BCLAudioPlayer sharedPlayer] playTrack:recent[btn.tag] queue:recent startIndex:btn.tag];
    }
}

- (void)handlePlaylistCardTap:(UIButton *)btn {
    NSArray<BCLTrack *> *list = (btn.tag == 500) ? [BCLStore sharedStore].favorites : [BCLStore sharedStore].recentlyPlayed;
    if (list.count > 0) {
        [[BCLAudioPlayer sharedPlayer] playTrack:list.firstObject queue:list startIndex:0];
    }
}

- (void)chooseFilter {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Artists" es:@"Artistas"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.filter = BCLMyMusicFilterArtists; [self reload];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Songs (Favorites)" es:@"Canciones (Favoritos)"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.filter = BCLMyMusicFilterSongs; [self reload];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Recently Played" es:@"Historial"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.filter = BCLMyMusicFilterHistory; [self reload];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Cancel" es:@"Cancelar"] style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.playlistsMode) return 2;
    if (self.filter == BCLMyMusicFilterArtists) return (NSInteger)self.artistNames.count;
    if (self.filter == BCLMyMusicFilterSongs) return (NSInteger)[BCLStore sharedStore].favorites.count;
    return (NSInteger)[BCLStore sharedStore].recentlyPlayed.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.playlistsMode) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"PlaylistRow"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"PlaylistRow"];
        cell.backgroundColor = [UIColor clearColor];
        cell.textLabel.textColor = [BCLTheme textPrimary];
        cell.textLabel.font = [UIFont systemFontOfSize:17];
        cell.detailTextLabel.textColor = [BCLTheme textSecondary];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (indexPath.row == 0) {
            NSInteger c = (NSInteger)[BCLStore sharedStore].favorites.count;
            cell.textLabel.text = [BCLL10n t:@"My Favorites" es:@"Mis preferidas"];
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld %@", (long)c, [BCLL10n t:@"songs" es:@"canciones"]];
            cell.imageView.image = [BCLTheme icon:BCLIconHeartFilled size:26];
            cell.imageView.tintColor = [BCLTheme accentColor];
        } else {
            NSInteger c = (NSInteger)[BCLStore sharedStore].recentlyPlayed.count;
            cell.textLabel.text = [BCLL10n t:@"Recently Played" es:@"Reproducido recientemente"];
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld %@", (long)c, [BCLL10n t:@"songs" es:@"canciones"]];
            cell.imageView.image = [BCLTheme icon:BCLIconPlaylists size:26 selected:YES];
            cell.imageView.tintColor = [BCLTheme accentColor];
        }
        return cell;
    }

    if (self.filter == BCLMyMusicFilterArtists) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"ArtistRow"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"ArtistRow"];
        NSString *artist = self.artistNames[indexPath.row];
        NSArray<BCLTrack *> *tracks = self.tracksByArtist[artist] ?: @[];
        cell.backgroundColor = [UIColor clearColor];
        cell.textLabel.text = artist;
        cell.textLabel.font = [UIFont systemFontOfSize:17];
        cell.textLabel.textColor = [BCLTheme textPrimary];
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld %@", (long)tracks.count, (tracks.count == 1 ? [BCLL10n t:@"song" es:@"canción"] : [BCLL10n t:@"songs" es:@"canciones"])];
        cell.detailTextLabel.textColor = [BCLTheme textSecondary];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.imageView.image = [BCLTheme artworkPlaceholder];
        if (tracks.firstObject.artworkURL) {
            [[BCLImageLoader sharedLoader] loadURL:tracks.firstObject.artworkURL completion:^(UIImage *img) {
                if (img) {
                    cell.imageView.image = img;
                    [cell setNeedsLayout];
                }
            }];
        }
        return cell;
    }

    BCLTrackCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TrackCell" forIndexPath:indexPath];
    NSArray<BCLTrack *> *list = (self.filter == BCLMyMusicFilterSongs) ? [BCLStore sharedStore].favorites : [BCLStore sharedStore].recentlyPlayed;
    BCLTrack *t = list[indexPath.row];
    BOOL active = [[BCLAudioPlayer sharedPlayer].currentTrack.trackId isEqualToString:t.trackId];
    [cell configureWithTrack:t isActive:active];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.playlistsMode) {
        NSArray<BCLTrack *> *list = (indexPath.row == 0) ? [BCLStore sharedStore].favorites : [BCLStore sharedStore].recentlyPlayed;
        if (list.count > 0) [[BCLAudioPlayer sharedPlayer] playTrack:list.firstObject queue:list startIndex:0];
        return;
    }
    if (self.filter == BCLMyMusicFilterArtists) {
        NSString *artist = self.artistNames[indexPath.row];
        NSArray<BCLTrack *> *tracks = self.tracksByArtist[artist] ?: @[];
        if (tracks.count > 0) [[BCLAudioPlayer sharedPlayer] playTrack:tracks.firstObject queue:tracks startIndex:0];
        return;
    }
    NSArray<BCLTrack *> *list = (self.filter == BCLMyMusicFilterSongs) ? [BCLStore sharedStore].favorites : [BCLStore sharedStore].recentlyPlayed;
    [[BCLAudioPlayer sharedPlayer] playTrack:list[indexPath.row] queue:list startIndex:indexPath.row];
}

@end
