#import "BCLNowPlayingViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLAudioPlayer.h"
#import "BCLImageLoader.h"
#import "BCLLyricsService.h"
#import <MediaPlayer/MediaPlayer.h>

@interface BCLNowPlayingViewController ()
@property (nonatomic, strong) UIButton *dismissButton;
@property (nonatomic, strong) UIImageView *artworkView;
@property (nonatomic, strong) UISlider *scrubber;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *remainingLabel;
@property (nonatomic, strong) UILabel *qualityLabel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIButton *prevButton;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) MPVolumeView *volumeView;
@property (nonatomic, strong) UIButton *favButton;
@property (nonatomic, strong) UIButton *lyricsButton;
@property (nonatomic, strong) UIButton *shuffleButton;
@property (nonatomic, strong) UIButton *repeatButton;
@property (nonatomic, strong) UIButton *moreButton;
@property (nonatomic, assign) BOOL isScrubbing;
@property (nonatomic, copy, nullable) NSString *lastTrackId;
@end

@implementation BCLNowPlayingViewController

- (UIStatusBarStyle)preferredStatusBarStyle {
    return [BCLTheme isDark] ? UIStatusBarStyleLightContent : UIStatusBarStyleDefault;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    [self setupUI];
    [self applyTheme];
    [self refreshState];
    [self refreshTime];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:BCLPlayerStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTime) name:BCLPlayerTimeDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:BCLLibraryDidChangeNotification object:nil];
}

- (void)setupUI {
    self.dismissButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.dismissButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.dismissButton setImage:[BCLTheme icon:BCLIconChevronDown size:28] forState:UIControlStateNormal];
    [self.dismissButton addTarget:self action:@selector(handleDismiss) forControlEvents:UIControlEventTouchUpInside];

    self.artworkView = [[UIImageView alloc] initWithImage:[BCLTheme artworkPlaceholder]];
    self.artworkView.translatesAutoresizingMaskIntoConstraints = NO;
    self.artworkView.contentMode = UIViewContentModeScaleAspectFill;
    self.artworkView.layer.cornerRadius = 8;
    self.artworkView.clipsToBounds = YES;

    self.scrubber = [[UISlider alloc] init];
    self.scrubber.translatesAutoresizingMaskIntoConstraints = NO;
    self.scrubber.minimumTrackTintColor = [BCLTheme accentColor];
    [self.scrubber addTarget:self action:@selector(scrubDown) forControlEvents:UIControlEventTouchDown];
    [self.scrubber addTarget:self action:@selector(scrubChanged) forControlEvents:UIControlEventValueChanged];
    [self.scrubber addTarget:self action:@selector(scrubUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];

    self.elapsedLabel = [[UILabel alloc] init];
    self.elapsedLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.elapsedLabel.font = [UIFont systemFontOfSize:11];
    self.elapsedLabel.text = @"0:00";

    self.qualityLabel = [[UILabel alloc] init];
    self.qualityLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.qualityLabel.font = [UIFont systemFontOfSize:10 weight:UIFontWeightBold];
    self.qualityLabel.textAlignment = NSTextAlignmentCenter;

    self.remainingLabel = [[UILabel alloc] init];
    self.remainingLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.remainingLabel.font = [UIFont systemFontOfSize:11];
    self.remainingLabel.textAlignment = NSTextAlignmentRight;
    self.remainingLabel.text = @"-0:00";

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.titleLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightBold];
    self.titleLabel.textAlignment = NSTextAlignmentCenter;

    self.artistLabel = [[UILabel alloc] init];
    self.artistLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.artistLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightRegular];
    self.artistLabel.textColor = [BCLTheme accentColor];
    self.artistLabel.textAlignment = NSTextAlignmentCenter;

    self.prevButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.prevButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.prevButton setImage:[BCLTheme icon:BCLIconPrevious size:30] forState:UIControlStateNormal];
    [self.prevButton addTarget:self action:@selector(handlePrev) forControlEvents:UIControlEventTouchUpInside];

    self.playPauseButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playPauseButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.playPauseButton setImage:[BCLTheme icon:BCLIconPlay size:40] forState:UIControlStateNormal];
    [self.playPauseButton addTarget:self action:@selector(handlePlayPause) forControlEvents:UIControlEventTouchUpInside];

    self.nextButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.nextButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.nextButton setImage:[BCLTheme icon:BCLIconNext size:30] forState:UIControlStateNormal];
    [self.nextButton addTarget:self action:@selector(handleNext) forControlEvents:UIControlEventTouchUpInside];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.spinner.translatesAutoresizingMaskIntoConstraints = NO;
    self.spinner.hidesWhenStopped = YES;

    self.volumeView = [[MPVolumeView alloc] init];
    self.volumeView.translatesAutoresizingMaskIntoConstraints = NO;
    self.volumeView.tintColor = [BCLTheme accentColor];

    self.favButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.favButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.favButton addTarget:self action:@selector(handleFavorite) forControlEvents:UIControlEventTouchUpInside];

    self.shuffleButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.shuffleButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.shuffleButton setImage:[BCLTheme icon:BCLIconShuffle size:22] forState:UIControlStateNormal];
    [self.shuffleButton addTarget:self action:@selector(handleShuffle) forControlEvents:UIControlEventTouchUpInside];

    self.lyricsButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.lyricsButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.lyricsButton setImage:[BCLTheme icon:BCLIconLyrics size:22] forState:UIControlStateNormal];
    [self.lyricsButton addTarget:self action:@selector(handleLyrics) forControlEvents:UIControlEventTouchUpInside];

    self.repeatButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.repeatButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.repeatButton setImage:[BCLTheme icon:BCLIconRepeat size:22] forState:UIControlStateNormal];
    [self.repeatButton addTarget:self action:@selector(handleRepeat) forControlEvents:UIControlEventTouchUpInside];

    self.moreButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.moreButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.moreButton setImage:[BCLTheme icon:BCLIconMore size:22] forState:UIControlStateNormal];
    [self.moreButton addTarget:self action:@selector(handleMore) forControlEvents:UIControlEventTouchUpInside];

    NSArray *allViews = @[self.dismissButton, self.artworkView, self.scrubber, self.elapsedLabel, self.qualityLabel,
                          self.remainingLabel, self.titleLabel, self.artistLabel, self.prevButton, self.playPauseButton,
                          self.nextButton, self.spinner, self.volumeView, self.favButton, self.shuffleButton,
                          self.lyricsButton, self.repeatButton, self.moreButton];
    for (UIView *sub in allViews) [self.view addSubview:sub];

    CGFloat h = [UIScreen mainScreen].bounds.size.height;
    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    CGFloat artSide = MIN(w - 56, MAX(170, h * 0.38));

    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.dismissButton attribute:NSLayoutAttributeTop relatedBy:NSLayoutRelationEqual toItem:self.view attribute:NSLayoutAttributeTop multiplier:1 constant:24]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.dismissButton attribute:NSLayoutAttributeCenterX relatedBy:NSLayoutRelationEqual toItem:self.view attribute:NSLayoutAttributeCenterX multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.dismissButton attribute:NSLayoutAttributeWidth relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:44]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.dismissButton attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:28]];

    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.artworkView attribute:NSLayoutAttributeTop relatedBy:NSLayoutRelationEqual toItem:self.dismissButton attribute:NSLayoutAttributeBottom multiplier:1 constant:8]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.artworkView attribute:NSLayoutAttributeCenterX relatedBy:NSLayoutRelationEqual toItem:self.view attribute:NSLayoutAttributeCenterX multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.artworkView attribute:NSLayoutAttributeWidth relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:artSide]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.artworkView attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:artSide]];

    NSDictionary *v = @{
        @"art": self.artworkView, @"scrub": self.scrubber, @"el": self.elapsedLabel, @"q": self.qualityLabel, @"rem": self.remainingLabel,
        @"t": self.titleLabel, @"a": self.artistLabel, @"prev": self.prevButton, @"play": self.playPauseButton, @"next": self.nextButton,
        @"vol": self.volumeView, @"fav": self.favButton, @"shuf": self.shuffleButton, @"lyr": self.lyricsButton, @"rep": self.repeatButton, @"more": self.moreButton
    };

    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-24-[scrub]-24-|" options:0 metrics:nil views:v]];
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:[art]-14-[scrub]-2-[el]" options:0 metrics:nil views:v]];
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-24-[el(44)]-[q]-[rem(44)]-24-|" options:NSLayoutFormatAlignAllCenterY metrics:nil views:v]];

    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-20-[t]-20-|" options:0 metrics:nil views:v]];
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-20-[a]-20-|" options:0 metrics:nil views:v]];
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:[el]-12-[t]-2-[a]" options:0 metrics:nil views:v]];

    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.playPauseButton attribute:NSLayoutAttributeCenterX relatedBy:NSLayoutRelationEqual toItem:self.view attribute:NSLayoutAttributeCenterX multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.playPauseButton attribute:NSLayoutAttributeTop relatedBy:NSLayoutRelationEqual toItem:self.artistLabel attribute:NSLayoutAttributeBottom multiplier:1 constant:(h < 520 ? 12 : 22)]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.playPauseButton attribute:NSLayoutAttributeWidth relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:54]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.playPauseButton attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:54]];

    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.prevButton attribute:NSLayoutAttributeTrailing relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeLeading multiplier:1 constant:-34]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.prevButton attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.prevButton attribute:NSLayoutAttributeWidth relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:44]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.prevButton attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:44]];

    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.nextButton attribute:NSLayoutAttributeLeading relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeTrailing multiplier:1 constant:34]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.nextButton attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.nextButton attribute:NSLayoutAttributeWidth relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:44]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.nextButton attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:44]];

    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.spinner attribute:NSLayoutAttributeCenterX relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeCenterX multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.spinner attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];

    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-24-[vol]-24-|" options:0 metrics:nil views:v]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.volumeView attribute:NSLayoutAttributeTop relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeBottom multiplier:1 constant:(h < 520 ? 10 : 18)]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.volumeView attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:28]];

    // Bottom 5-icon bar
    [self.view addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-20-[fav(36)]-(>=8)-[shuf(36)]-(>=8)-[lyr(36)]-(>=8)-[rep(36)]-(>=8)-[more(36)]-20-|" options:NSLayoutFormatAlignAllCenterY metrics:nil views:v]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.lyricsButton attribute:NSLayoutAttributeCenterX relatedBy:NSLayoutRelationEqual toItem:self.view attribute:NSLayoutAttributeCenterX multiplier:1 constant:0]];
    [self.view addConstraint:[NSLayoutConstraint constraintWithItem:self.lyricsButton attribute:NSLayoutAttributeBottom relatedBy:NSLayoutRelationEqual toItem:self.view attribute:NSLayoutAttributeBottom multiplier:1 constant:-18]];
    for (UIButton *b in @[self.favButton, self.shuffleButton, self.lyricsButton, self.repeatButton, self.moreButton]) {
        [self.view addConstraint:[NSLayoutConstraint constraintWithItem:b attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:36]];
    }
}

- (void)applyTheme {
    self.view.backgroundColor = [BCLTheme backgroundColor];
    self.dismissButton.tintColor = [BCLTheme textSecondary];
    self.titleLabel.textColor = [BCLTheme textPrimary];
    self.elapsedLabel.textColor = [BCLTheme textSecondary];
    self.remainingLabel.textColor = [BCLTheme textSecondary];
    self.qualityLabel.textColor = [BCLTheme textSecondary];
    self.prevButton.tintColor = [BCLTheme textPrimary];
    self.playPauseButton.tintColor = [BCLTheme textPrimary];
    self.nextButton.tintColor = [BCLTheme textPrimary];
    self.lyricsButton.tintColor = [BCLTheme accentColor];
    self.moreButton.tintColor = [BCLTheme accentColor];
    self.spinner.activityIndicatorViewStyle = [BCLTheme isDark] ? UIActivityIndicatorViewStyleWhite : UIActivityIndicatorViewStyleGray;
}

- (void)refreshState {
    BCLAudioPlayer *pm = [BCLAudioPlayer sharedPlayer];
    BCLTrack *track = pm.currentTrack;
    if (!track) return;

    self.titleLabel.text = track.title;
    self.artistLabel.text = track.artist;
    self.qualityLabel.text = pm.activeQualityLabel;

    if (pm.isLoading) {
        self.playPauseButton.hidden = YES;
        [self.spinner startAnimating];
    } else {
        [self.spinner stopAnimating];
        self.playPauseButton.hidden = NO;
        [self.playPauseButton setImage:[BCLTheme icon:(pm.isPlaying ? BCLIconPause : BCLIconPlay) size:40] forState:UIControlStateNormal];
    }

    BOOL liked = [[BCLStore sharedStore] isFavorite:track];
    [self.favButton setImage:[BCLTheme icon:(liked ? BCLIconHeartFilled : BCLIconHeart) size:22] forState:UIControlStateNormal];
    self.favButton.tintColor = [BCLTheme accentColor];

    self.shuffleButton.tintColor = pm.isShuffleEnabled ? [BCLTheme accentColor] : [BCLTheme textSecondary];
    self.repeatButton.tintColor = (pm.repeatMode != BCLRepeatModeOff) ? [BCLTheme accentColor] : [BCLTheme textSecondary];

    if (![self.lastTrackId isEqualToString:track.trackId]) {
        self.lastTrackId = track.trackId;
        self.artworkView.image = [BCLTheme artworkPlaceholder];
        [[BCLImageLoader sharedLoader] loadURL:track.highResArtworkURL completion:^(UIImage *image) {
            if (image && [self.lastTrackId isEqualToString:track.trackId]) {
                self.artworkView.image = image;
            }
        }];
    }
}

- (void)refreshTime {
    if (self.isScrubbing) return;
    BCLAudioPlayer *pm = [BCLAudioPlayer sharedPlayer];
    double dur = MAX(pm.duration, 1.0);
    self.scrubber.value = (float)MIN(MAX(pm.currentTime / dur, 0.0), 1.0);
    self.elapsedLabel.text = [self formatSeconds:pm.currentTime];
    self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0, pm.duration - pm.currentTime)]];
}

- (NSString *)formatSeconds:(NSTimeInterval)sec {
    NSInteger s = MAX(0, (NSInteger)llround(sec));
    return [NSString stringWithFormat:@"%ld:%02ld", (long)(s / 60), (long)(s % 60)];
}

- (void)handleDismiss { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)handlePrev { [[BCLAudioPlayer sharedPlayer] previousTrack]; }
- (void)handlePlayPause { [[BCLAudioPlayer sharedPlayer] togglePlayPause]; }
- (void)handleNext { [[BCLAudioPlayer sharedPlayer] nextTrack]; }
- (void)handleShuffle { [[BCLAudioPlayer sharedPlayer] toggleShuffle]; }
- (void)handleRepeat { [[BCLAudioPlayer sharedPlayer] cycleRepeatMode]; }

- (void)handleFavorite {
    BCLTrack *t = [BCLAudioPlayer sharedPlayer].currentTrack;
    if (t) [[BCLStore sharedStore] toggleFavorite:t];
}

- (void)scrubDown { self.isScrubbing = YES; }
- (void)scrubChanged {
    double target = self.scrubber.value * [BCLAudioPlayer sharedPlayer].duration;
    self.elapsedLabel.text = [self formatSeconds:target];
    self.remainingLabel.text = [NSString stringWithFormat:@"-%@", [self formatSeconds:MAX(0, [BCLAudioPlayer sharedPlayer].duration - target)]];
}
- (void)scrubUp {
    self.isScrubbing = NO;
    [[BCLAudioPlayer sharedPlayer] seekToSeconds:self.scrubber.value * [BCLAudioPlayer sharedPlayer].duration];
}

- (void)handleLyrics {
    BCLTrack *track = [BCLAudioPlayer sharedPlayer].currentTrack;
    if (!track) return;
    [[BCLLyricsService sharedService] fetchLyricsForTrack:track completion:^(NSArray<BCLLyricLine *> *lines, BOOL isSynced) {
        NSMutableString *text = [NSMutableString string];
        for (BCLLyricLine *l in lines) {
            [text appendFormat:@"%@\n", l.text];
        }
        NSString *body = text.length > 0 ? text : [BCLL10n t:@"No lyrics found for this song." es:@"No se encontraron letras para esta canción."];
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:track.title message:body preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Done" es:@"Listo"] style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
    }];
}

- (void)handleMore {
    BCLTrack *track = [BCLAudioPlayer sharedPlayer].currentTrack;
    if (!track) return;
    BOOL orig = [[BCLStore sharedStore] prefersOriginalAudioForTrackId:track.trackId];
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:track.title message:track.artist preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:(orig ? [BCLL10n t:@"Use JioSaavn Again" es:@"Volver a usar JioSaavn"] : [BCLL10n t:@"Use Original YouTube Audio" es:@"Usar audio original de YouTube"])
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction *a) {
        [[BCLAudioPlayer sharedPlayer] reloadWithOriginalAudio:!orig];
    }]];
    [sheet addAction:[UIAlertAction actionWithTitle:[BCLL10n t:@"Cancel" es:@"Cancelar"] style:UIAlertActionStyleCancel handler:nil]];
    if (sheet.popoverPresentationController) {
        sheet.popoverPresentationController.sourceView = self.moreButton;
        sheet.popoverPresentationController.sourceRect = self.moreButton.bounds;
    }
    [self presentViewController:sheet animated:YES completion:nil];
}

@end
