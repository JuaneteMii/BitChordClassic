#import "BCLMiniPlayerBar.h"
#import "BCLTheme.h"
#import "BCLAudioPlayer.h"
#import "BCLStore.h"

@interface BCLMiniPlayerBar ()
@property (nonatomic, strong) UIVisualEffectView *blurView;
@property (nonatomic, strong) UIView *topHairline;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIButton *moreButton;
@property (nonatomic, strong) UIView *progressTrack;
@property (nonatomic, strong) UIView *progressFill;
@end

@implementation BCLMiniPlayerBar

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self setupUI];
        [self applyTheme];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:BCLPlayerStateDidChangeNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTime) name:BCLPlayerTimeDidUpdateNotification object:nil];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(applyTheme) name:BCLThemeDidChangeNotification object:nil];
        [self refreshState];
    }
    return self;
}

- (void)setupUI {
    self.blurView = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleExtraLight]];
    self.blurView.translatesAutoresizingMaskIntoConstraints = NO;

    self.topHairline = [[UIView alloc] init];
    self.topHairline.translatesAutoresizingMaskIntoConstraints = NO;

    // Authentic iOS 8.4.1 MiniPlayer: Pink Play/Pause on LEFT, centered Title/Subtitle, Pink "..." on RIGHT, pink progress line at bottom!
    self.playPauseButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playPauseButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.playPauseButton setImage:[BCLTheme icon:BCLIconPlay size:18] forState:UIControlStateNormal];
    [self.playPauseButton addTarget:self action:@selector(handlePlayPause) forControlEvents:UIControlEventTouchUpInside];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.spinner.translatesAutoresizingMaskIntoConstraints = NO;
    self.spinner.hidesWhenStopped = YES;

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.titleLabel.font = [UIFont systemFontOfSize:14];
    self.titleLabel.textAlignment = NSTextAlignmentCenter;

    self.artistLabel = [[UILabel alloc] init];
    self.artistLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.artistLabel.font = [UIFont systemFontOfSize:12];
    self.artistLabel.textAlignment = NSTextAlignmentCenter;

    self.moreButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.moreButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.moreButton setImage:[BCLTheme icon:BCLIconMore size:18] forState:UIControlStateNormal];
    [self.moreButton addTarget:self action:@selector(handleBarTap) forControlEvents:UIControlEventTouchUpInside];

    self.progressTrack = [[UIView alloc] init];
    self.progressTrack.backgroundColor = [UIColor colorWithWhite:0.5 alpha:0.15];
    self.progressFill = [[UIView alloc] init];
    self.progressFill.backgroundColor = [BCLTheme accentColor];

    [self addSubview:self.blurView];
    [self addSubview:self.topHairline];
    [self addSubview:self.playPauseButton];
    [self addSubview:self.spinner];
    [self addSubview:self.titleLabel];
    [self addSubview:self.artistLabel];
    [self addSubview:self.moreButton];
    [self addSubview:self.progressTrack];
    [self addSubview:self.progressFill];

    NSDictionary *v = @{
        @"blur": self.blurView, @"line": self.topHairline,
        @"play": self.playPauseButton, @"title": self.titleLabel,
        @"artist": self.artistLabel, @"more": self.moreButton
    };
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|[blur]|" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|[blur]|" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|[line]|" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|[line(0.5)]" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-6-[play(38)]-4-[title]-4-[more(38)]-6-|" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|-10-[title]-1-[artist]" options:0 metrics:nil views:v]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.artistLabel attribute:NSLayoutAttributeLeading relatedBy:NSLayoutRelationEqual toItem:self.titleLabel attribute:NSLayoutAttributeLeading multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.artistLabel attribute:NSLayoutAttributeTrailing relatedBy:NSLayoutRelationEqual toItem:self.titleLabel attribute:NSLayoutAttributeTrailing multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.playPauseButton attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.playPauseButton attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:38]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.moreButton attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.moreButton attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:38]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.spinner attribute:NSLayoutAttributeCenterX relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeCenterX multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.spinner attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleBarTap)];
    [self addGestureRecognizer:tap];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    self.progressTrack.frame = CGRectMake(0, h - 1.5, w, 1.5);
    [self refreshTime];
}

- (void)applyTheme {
    BOOL dark = [BCLTheme isDark];
    self.blurView.effect = [UIBlurEffect effectWithStyle:dark ? UIBlurEffectStyleDark : UIBlurEffectStyleExtraLight];
    self.topHairline.backgroundColor = [BCLTheme separatorColor];
    self.titleLabel.textColor = [BCLTheme textPrimary];
    self.artistLabel.textColor = [BCLTheme textSecondary];
    self.playPauseButton.tintColor = [BCLTheme accentColor];
    self.moreButton.tintColor = [BCLTheme accentColor];
    self.spinner.activityIndicatorViewStyle = dark ? UIActivityIndicatorViewStyleWhite : UIActivityIndicatorViewStyleGray;
}

- (void)refreshState {
    BCLAudioPlayer *pm = [BCLAudioPlayer sharedPlayer];
    BCLTrack *track = pm.currentTrack;
    if (!track) {
        self.hidden = YES;
        return;
    }
    self.hidden = NO;
    self.titleLabel.text = track.title;
    self.artistLabel.text = (track.album.length > 0)
        ? [NSString stringWithFormat:@"%@ — %@", track.artist, track.album]
        : track.artist;

    if (pm.isLoading) {
        self.playPauseButton.hidden = YES;
        [self.spinner startAnimating];
    } else {
        [self.spinner stopAnimating];
        self.playPauseButton.hidden = NO;
        [self.playPauseButton setImage:[BCLTheme icon:(pm.isPlaying ? BCLIconPause : BCLIconPlay) size:18] forState:UIControlStateNormal];
    }
    [self refreshTime];
}

- (void)refreshTime {
    BCLAudioPlayer *pm = [BCLAudioPlayer sharedPlayer];
    double ratio = (pm.duration > 0) ? MIN(MAX(pm.currentTime / pm.duration, 0.0), 1.0) : 0.0;
    CGFloat w = self.bounds.size.width;
    CGFloat h = self.bounds.size.height;
    self.progressFill.frame = CGRectMake(0, h - 1.5, w * ratio, 1.5);
}

- (void)handlePlayPause { [[BCLAudioPlayer sharedPlayer] togglePlayPause]; }
- (void)handleBarTap { if (self.onTap) self.onTap(); }

@end
