#import "BCLLibraryViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLAudioPlayer.h"
#import "BCLImageLoader.h"
#import "BCLInnerTubeClient.h"
#import "BCLCollectionViewController.h"
#import "BCLTrackCell.h"

typedef NS_ENUM(NSInteger, BCLMyMusicFilter) {
    BCLMyMusicFilterArtists = 0,
    BCLMyMusicFilterAlbums = 1,
    BCLMyMusicFilterSongs = 2,
    BCLMyMusicFilterHistory = 3
};

@interface BCLLibraryViewController () <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, assign) BOOL playlistsMode;
@property (nonatomic, assign) BCLMyMusicFilter filter;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIRefreshControl *refreshControl;
@property (nonatomic, strong) NSArray<BCLTrack *> *syncedSongs;
@property (nonatomic, strong) NSArray<BCLCollection *> *syncedPlaylists;
@property (nonatomic, strong) NSArray<BCLCollection *> *syncedAlbums;
@property (nonatomic, strong) NSArray<NSString *> *artistNames;
@property (nonatomic, strong) NSDictionary<NSString *, NSArray<BCLTrack *> *> *tracksByArtist;
@property (nonatomic, strong) NSArray<NSString *> *localAlbumNames;
@property (nonatomic, strong) NSDictionary<NSString *, NSArray<BCLTrack *> *> *tracksByAlbum;
@end

@implementation BCLLibraryViewController

- (instancetype)initWithPlaylistsMode:(BOOL)playlistsMode {
    self = [super init];
    if (self) {
        _playlistsMode = playlistsMode;
        _filter = BCLMyMusicFilterArtists;
        _syncedSongs = @[];
        _syncedPlaylists = @[];
        _syncedAlbums = @[];
        _artistNames = @[];
        _tracksByArtist = @{};
        _localAlbumNames = @[];
        _tracksByAlbum = @{};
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

    self.refreshControl = [[UIRefreshControl alloc] init];
    [self.refreshControl addTarget:self action:@selector(syncAccountLibrary) forControlEvents:UIControlEventValueChanged];
    [self.tableView addSubview:self.refreshControl];

    [self applyTheme];
    [self reload];
    [self syncAccountLibrary];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(onLibraryOrAccountChange) name:BCLLibraryDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:BCLPlayerStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateTitle) name:BCLLanguageDidChangeNotification object:nil];
}

- (void)onLibraryOrAccountChange {
    [self reload];
    [self syncAccountLibrary];
}

- (void)syncAccountLibrary {
    __weak typeof(self) weakSelf = self;
    if (self.playlistsMode) {
        [[BCLInnerTubeClient sharedClient] fetchLibraryPlaylists:^(NSArray<BCLCollection *> *playlists) {
            weakSelf.syncedPlaylists = playlists ?: @[];
            [weakSelf.refreshControl endRefreshing];
            [weakSelf reload];
        }];
    } else {
        [[BCLInnerTubeClient sharedClient] fetchLibrarySongs:^(NSArray<BCLTrack *> *songs) {
            weakSelf.syncedSongs = songs ?: @[];
            [weakSelf.refreshControl endRefreshing];
            [weakSelf reload];
        }];
        [[BCLInnerTubeClient sharedClient] fetchLibraryAlbums:^(NSArray<BCLCollection *> *albums) {
            weakSelf.syncedAlbums = albums ?: @[];
            [weakSelf reload];
        }];
    }
}

// Library tracks ONLY (explicitly saved favorites + synced YouTube Music liked songs — NEVER listening history!)
- (NSArray<BCLTrack *> *)libraryTracks {
    NSMutableArray<BCLTrack *> *out = [NSMutableArray arrayWithArray:[BCLStore sharedStore].favorites];
    for (BCLTrack *t in self.syncedSongs) {
        BOOL exists = NO;
        for (BCLTrack *e in out) {
            if ([e.trackId isEqualToString:t.trackId]) { exists = YES; break; }
        }
        if (!exists) [out addObject:t];
    }
    return out;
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
    self.refreshControl.tintColor = [BCLTheme accentColor];
    [self rebuildHeader];
    [self.tableView reloadData];
}

- (void)rebuildArtistIndex {
    NSMutableDictionary<NSString *, NSMutableArray<BCLTrack *> *> *map = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSString *, NSMutableArray<BCLTrack *> *> *albumMap = [NSMutableDictionary dictionary];
    for (BCLTrack *t in [self libraryTracks]) {
        NSString *artist = t.artist.length > 0 ? t.artist : @"Unknown Artist";
        NSMutableArray *arr = map[artist];
        if (!arr) { arr = [NSMutableArray array]; map[artist] = arr; }
        [arr addObject:t];

        NSString *alb = (t.album.length > 0) ? t.album : t.title;
        if (alb.length > 0) {
            NSMutableArray *aArr = albumMap[alb];
            if (!aArr) { aArr = [NSMutableArray array]; albumMap[alb] = aArr; }
            [aArr addObject:t];
        }
    }
    self.tracksByArtist = map;
    self.artistNames = [map.allKeys sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    self.tracksByAlbum = albumMap;
    self.localAlbumNames = [albumMap.allKeys sortedArrayUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
}

- (void)reload {
    [self rebuildArtistIndex];
    [self rebuildHeader];
    [self.tableView reloadData];
}

- (void)rebuildHeader {
    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    NSArray<BCLTrack *> *libTracks = [self libraryTracks];
    BOOL hasTopStrip = self.playlistsMode ? (self.syncedPlaylists.count > 0 || libTracks.count > 0) : (libTracks.count > 0);
    CGFloat headerH = hasTopStrip ? 232 : 52;

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, headerH)];
    header.backgroundColor = [BCLTheme backgroundColor];

    if (hasTopStrip) {
        UILabel *secLbl = [[UILabel alloc] initWithFrame:CGRectMake(15, 12, w - 30, 18)];
        secLbl.font = [UIFont boldSystemFontOfSize:11];
        secLbl.textColor = [BCLTheme textPrimary];
        secLbl.text = [BCLL10n t:@"RECENTLY ADDED  >" es:@"AÑADIDO RECIENTEMENTE  >"];
        [header addSubview:secLbl];

        UIScrollView *strip = [[UIScrollView alloc] initWithFrame:CGRectMake(0, 36, w, 146)];
        strip.showsHorizontalScrollIndicator = NO;
        [header addSubview:strip];

        CGFloat x = 15;
        if (self.playlistsMode) {
            NSInteger count = MIN((NSInteger)self.syncedPlaylists.count, 10);
            for (NSInteger i = 0; i < count; i++) {
                BCLCollection *pl = self.syncedPlaylists[i];
                UIButton *btn = [UIButton buttonWithType:UIButtonTypeCustom];
                btn.frame = CGRectMake(x, 0, 102, 142);
                btn.tag = 700 + i;
                [btn addTarget:self action:@selector(handleSyncedPlaylistCardTap:) forControlEvents:UIControlEventTouchUpInside];

                UIImageView *iv = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 102, 102)];
                iv.contentMode = UIViewContentModeScaleAspectFill;
                iv.clipsToBounds = YES;
                iv.image = [BCLTheme artworkPlaceholder];
                if (pl.artworkURL) {
                    [[BCLImageLoader sharedLoader] loadURL:pl.artworkURL completion:^(UIImage *img) {
                        if (img) iv.image = img;
                    }];
                }
                [btn addSubview:iv];

                UILabel *tl = [[UILabel alloc] initWithFrame:CGRectMake(0, 106, 102, 32)];
                tl.font = [UIFont systemFontOfSize:12];
                tl.textColor = [BCLTheme textPrimary];
                tl.textAlignment = NSTextAlignmentCenter;
                tl.numberOfLines = 2;
                tl.text = pl.title;
                [btn addSubview:tl];

                [strip addSubview:btn];
                x += 112;
            }
        } else {
            NSInteger maxCards = MIN((NSInteger)libTracks.count, 10);
            for (NSInteger i = 0; i < maxCards; i++) {
                BCLTrack *t = libTracks[i];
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

                UIView *badge = [[UIView alloc] initWithFrame:CGRectMake(102 - 28, 102 - 28, 22, 22)];
                badge.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.86];
                badge.layer.cornerRadius = 11;
                badge.userInteractionEnabled = NO;
                UIImageView *playIc = [[UIImageView alloc] initWithFrame:CGRectMake(6, 5, 11, 11)];
                playIc.image = [BCLTheme icon:BCLIconPlay size:11];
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
        }
        strip.contentSize = CGSizeMake(MAX(w, x + 10), 146);
    }

    CGFloat barY = headerH - 40;
    UIView *leftRule = [[UIView alloc] initWithFrame:CGRectMake(15, barY + 15, w * 0.24, 0.5)];
    leftRule.backgroundColor = [BCLTheme separatorColor];
    [header addSubview:leftRule];

    UIView *rightRule = [[UIView alloc] initWithFrame:CGRectMake(w - 15 - w * 0.24, barY + 15, w * 0.24, 0.5)];
    rightRule.backgroundColor = [BCLTheme separatorColor];
    [header addSubview:rightRule];

    UIButton *catBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    catBtn.frame = CGRectMake(w * 0.24 + 18, barY, w * 0.52 - 36, 32);
    catBtn.titleLabel.font = [UIFont systemFontOfSize:18];
    [catBtn setTitleColor:[BCLTheme accentColor] forState:UIControlStateNormal];
    if (self.playlistsMode) {
        [catBtn setTitle:[BCLL10n t:@"All Playlists ⌄" es:@"Todas las listas ⌄"] forState:UIControlStateNormal];
    } else {
        NSString *label = nil;
        if (self.filter == BCLMyMusicFilterArtists) label = [BCLL10n t:@"Artists ⌄" es:@"Artistas ⌄"];
        else if (self.filter == BCLMyMusicFilterAlbums) label = [BCLL10n t:@"Albums ⌄" es:@"Álbumes ⌄"];
        else if (self.filter == BCLMyMusicFilterSongs) label = [BCLL10n t:@"Songs ⌄" es:@"Canciones ⌄"];
        else label = [BCLL10n t:@"History ⌄" es:@"Historial ⌄"];
        [catBtn setTitle:label forState:UIControlStateNormal];
        [catBtn addTarget:self action:@selector(chooseFilter) forControlEvents:UIControlEventTouchUpInside];
    }
    [header addSubview:catBtn];

    self.tableView.tableHeaderView = header;
}

- (void)handleRecentCardTap:(UIButton *)btn {
    NSArray<BCLTrack *> *lib = [self libraryTracks];
    if (btn.tag >= 0 && btn.tag < (NSInteger)lib.count) {
        [[BCLAudioPlayer sharedPlayer] playTrack:lib[btn.tag] queue:lib startIndex:btn.tag];
    }
}

- (void)handleSyncedPlaylistCardTap:(UIButton *)btn {
    NSInteger idx = btn.tag - 700;
    if (idx >= 0 && idx < (NSInteger)self.syncedPlaylists.count) {
        BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:self.syncedPlaylists[idx]];
        [self.navigationController pushViewController:vc animated:YES];
    }
}

- (void)chooseFilter {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:nil message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Artists" es:@"Artistas"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.filter = BCLMyMusicFilterArtists; [self reload];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Albums" es:@"Álbumes"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.filter = BCLMyMusicFilterAlbums; [self reload];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Songs" es:@"Canciones"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.filter = BCLMyMusicFilterSongs; [self reload];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"History" es:@"Historial"] style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
        self.filter = BCLMyMusicFilterHistory; [self reload];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Cancel" es:@"Cancelar"] style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:sheet animated:YES completion:nil];
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (self.playlistsMode) return 2 + (NSInteger)self.syncedPlaylists.count;
    if (self.filter == BCLMyMusicFilterArtists) return (NSInteger)self.artistNames.count;
    if (self.filter == BCLMyMusicFilterAlbums) return (NSInteger)(self.syncedAlbums.count + self.localAlbumNames.count);
    if (self.filter == BCLMyMusicFilterSongs) return (NSInteger)[self libraryTracks].count;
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
            NSInteger c = (NSInteger)[self libraryTracks].count;
            cell.textLabel.text = [BCLL10n t:@"Liked Music" es:@"Mis preferidas"];
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld %@", (long)c, [BCLL10n t:@"songs" es:@"canciones"]];
            cell.imageView.image = [BCLTheme icon:BCLIconHeartFilled size:26];
            cell.imageView.tintColor = [BCLTheme accentColor];
        } else if (indexPath.row == 1) {
            NSInteger c = (NSInteger)[BCLStore sharedStore].recentlyPlayed.count;
            cell.textLabel.text = [BCLL10n t:@"Recently Played" es:@"Reproducido recientemente"];
            cell.detailTextLabel.text = [NSString stringWithFormat:@"%ld %@", (long)c, [BCLL10n t:@"songs" es:@"canciones"]];
            cell.imageView.image = [BCLTheme icon:BCLIconPlaylists size:26 selected:YES];
            cell.imageView.tintColor = [BCLTheme accentColor];
        } else {
            BCLCollection *pl = self.syncedPlaylists[indexPath.row - 2];
            cell.textLabel.text = pl.title;
            cell.detailTextLabel.text = pl.subtitle.length > 0 ? pl.subtitle : @"YouTube Music";
            cell.imageView.image = [BCLTheme artworkPlaceholder];
            if (pl.artworkURL) {
                [[BCLImageLoader sharedLoader] loadURL:pl.artworkURL completion:^(UIImage *img) {
                    if (img) { cell.imageView.image = img; [cell setNeedsLayout]; }
                }];
            }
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
                if (img) { cell.imageView.image = img; [cell setNeedsLayout]; }
            }];
        }
        return cell;
    }

    if (self.filter == BCLMyMusicFilterAlbums) {
        UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"AlbumRow"];
        if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"AlbumRow"];
        cell.backgroundColor = [UIColor clearColor];
        cell.textLabel.font = [UIFont systemFontOfSize:17];
        cell.textLabel.textColor = [BCLTheme textPrimary];
        cell.detailTextLabel.textColor = [BCLTheme textSecondary];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.imageView.image = [BCLTheme artworkPlaceholder];
        if (indexPath.row < (NSInteger)self.syncedAlbums.count) {
            BCLCollection *alb = self.syncedAlbums[indexPath.row];
            cell.textLabel.text = alb.title;
            cell.detailTextLabel.text = alb.subtitle.length > 0 ? alb.subtitle : [BCLL10n t:@"Album" es:@"Álbum"];
            if (alb.artworkURL) {
                [[BCLImageLoader sharedLoader] loadURL:alb.artworkURL completion:^(UIImage *img) {
                    if (img) { cell.imageView.image = img; [cell setNeedsLayout]; }
                }];
            }
        } else {
            NSString *albName = self.localAlbumNames[indexPath.row - self.syncedAlbums.count];
            NSArray<BCLTrack *> *tracks = self.tracksByAlbum[albName] ?: @[];
            cell.textLabel.text = albName;
            cell.detailTextLabel.text = tracks.firstObject.artist ?: @"";
            if (tracks.firstObject.artworkURL) {
                [[BCLImageLoader sharedLoader] loadURL:tracks.firstObject.artworkURL completion:^(UIImage *img) {
                    if (img) { cell.imageView.image = img; [cell setNeedsLayout]; }
                }];
            }
        }
        return cell;
    }

    BCLTrackCell *cell = [tableView dequeueReusableCellWithIdentifier:@"TrackCell" forIndexPath:indexPath];
    if (self.filter == BCLMyMusicFilterAlbums) {
        if (indexPath.row < (NSInteger)self.syncedAlbums.count) {
            BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:self.syncedAlbums[indexPath.row]];
            [self.navigationController pushViewController:vc animated:YES];
        } else {
            NSString *albName = self.localAlbumNames[indexPath.row - self.syncedAlbums.count];
            NSArray<BCLTrack *> *tracks = self.tracksByAlbum[albName] ?: @[];
            BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithTitle:albName
                                                                                        subtitle:tracks.firstObject.artist
                                                                                          tracks:tracks];
            [self.navigationController pushViewController:vc animated:YES];
        }
        return;
    }
    NSArray<BCLTrack *> *list = (self.filter == BCLMyMusicFilterSongs) ? [self libraryTracks] : [BCLStore sharedStore].recentlyPlayed;
    BCLTrack *t = list[indexPath.row];
    BOOL active = [[BCLAudioPlayer sharedPlayer].currentTrack.trackId isEqualToString:t.trackId];
    [cell configureWithTrack:t isActive:active];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (self.playlistsMode) {
        if (indexPath.row == 0) {
            NSArray<BCLTrack *> *list = [self libraryTracks];
            BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithTitle:[BCLL10n t:@"Liked Music" es:@"Mis preferidas"]
                                                                                        subtitle:[NSString stringWithFormat:@"%ld %@", (long)list.count, [BCLL10n t:@"songs" es:@"canciones"]]
                                                                                          tracks:list];
            [self.navigationController pushViewController:vc animated:YES];
        } else if (indexPath.row == 1) {
            NSArray<BCLTrack *> *list = [BCLStore sharedStore].recentlyPlayed;
            BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithTitle:[BCLL10n t:@"Recently Played" es:@"Reproducido recientemente"]
                                                                                        subtitle:[NSString stringWithFormat:@"%ld %@", (long)list.count, [BCLL10n t:@"songs" es:@"canciones"]]
                                                                                          tracks:list];
            [self.navigationController pushViewController:vc animated:YES];
        } else {
            BCLCollection *pl = self.syncedPlaylists[indexPath.row - 2];
            BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:pl];
            [self.navigationController pushViewController:vc animated:YES];
        }
        return;
    }
    if (self.filter == BCLMyMusicFilterArtists) {
        NSString *artist = self.artistNames[indexPath.row];
        NSArray<BCLTrack *> *tracks = self.tracksByArtist[artist] ?: @[];
        BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithTitle:artist
                                                                                    subtitle:[NSString stringWithFormat:@"%ld %@", (long)tracks.count, [BCLL10n t:@"songs" es:@"canciones"]]
                                                                                      tracks:tracks];
        [self.navigationController pushViewController:vc animated:YES];
        return;
    }
    if (self.filter == BCLMyMusicFilterAlbums) {
        if (indexPath.row < (NSInteger)self.syncedAlbums.count) {
            BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithCollection:self.syncedAlbums[indexPath.row]];
            [self.navigationController pushViewController:vc animated:YES];
        } else {
            NSString *albName = self.localAlbumNames[indexPath.row - self.syncedAlbums.count];
            NSArray<BCLTrack *> *tracks = self.tracksByAlbum[albName] ?: @[];
            BCLCollectionViewController *vc = [[BCLCollectionViewController alloc] initWithTitle:albName
                                                                                        subtitle:tracks.firstObject.artist
                                                                                          tracks:tracks];
            [self.navigationController pushViewController:vc animated:YES];
        }
        return;
    }
    NSArray<BCLTrack *> *list = (self.filter == BCLMyMusicFilterSongs) ? [self libraryTracks] : [BCLStore sharedStore].recentlyPlayed;
    [[BCLAudioPlayer sharedPlayer] playTrack:list[indexPath.row] queue:list startIndex:indexPath.row];
}

@end
