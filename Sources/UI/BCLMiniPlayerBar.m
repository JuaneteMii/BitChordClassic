#import "BCLMiniPlayerBar.h"
#import "BCLTheme.h"
#import "BCLAudioPlayer.h"
#import "BCLImageLoader.h"
#import "BCLStore.h"

@interface BCLMiniPlayerBar ()
@property (nonatomic, strong) UIVisualEffectView *blurView;
@property (nonatomic, strong) UIView *topHairline;
@property (nonatomic, strong) UIImageView *artworkView;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, copy, nullable) NSString *lastTrackId;
@end

@implementation BCLMiniPlayerBar

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        [self setupUI];
        [self applyTheme];
        [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:BCLPlayerStateDidChangeNotification object:nil];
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

    self.artworkView = [[UIImageView alloc] initWithImage:[BCLTheme artworkPlaceholder]];
    self.artworkView.translatesAutoresizingMaskIntoConstraints = NO;
    self.artworkView.contentMode = UIViewContentModeScaleAspectFill;
    self.artworkView.layer.cornerRadius = 5;
    self.artworkView.clipsToBounds = YES;

    self.titleLabel = [[UILabel alloc] init];
    self.titleLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.titleLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];

    self.artistLabel = [[UILabel alloc] init];
    self.artistLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.artistLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightRegular];

    self.playPauseButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playPauseButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.playPauseButton setImage:[BCLTheme icon:BCLIconPlay size:22] forState:UIControlStateNormal];
    [self.playPauseButton addTarget:self action:@selector(handlePlayPause) forControlEvents:UIControlEventTouchUpInside];

    self.nextButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.nextButton.translatesAutoresizingMaskIntoConstraints = NO;
    [self.nextButton setImage:[BCLTheme icon:BCLIconNext size:20] forState:UIControlStateNormal];
    [self.nextButton addTarget:self action:@selector(handleNext) forControlEvents:UIControlEventTouchUpInside];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.spinner.translatesAutoresizingMaskIntoConstraints = NO;
    self.spinner.hidesWhenStopped = YES;

    [self addSubview:self.blurView];
    [self addSubview:self.topHairline];
    [self addSubview:self.artworkView];
    [self addSubview:self.titleLabel];
    [self addSubview:self.artistLabel];
    [self addSubview:self.playPauseButton];
    [self addSubview:self.spinner];
    [self addSubview:self.nextButton];

    NSDictionary *v = @{
        @"blur": self.blurView, @"line": self.topHairline, @"art": self.artworkView,
        @"title": self.titleLabel, @"artist": self.artistLabel,
        @"play": self.playPauseButton, @"next": self.nextButton
    };
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|[blur]|" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|[blur]|" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|[line]|" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|[line(0.5)]" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-10-[art(40)]-10-[title]-8-[play(36)]-2-[next(34)]-8-|" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|-8-[art(40)]" options:0 metrics:nil views:v]];
    [self addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|-10-[title]-2-[artist]" options:0 metrics:nil views:v]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.artistLabel attribute:NSLayoutAttributeLeading relatedBy:NSLayoutRelationEqual toItem:self.titleLabel attribute:NSLayoutAttributeLeading multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.artistLabel attribute:NSLayoutAttributeTrailing relatedBy:NSLayoutRelationEqual toItem:self.titleLabel attribute:NSLayoutAttributeTrailing multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.playPauseButton attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.playPauseButton attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:36]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.nextButton attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.nextButton attribute:NSLayoutAttributeHeight relatedBy:NSLayoutRelationEqual toItem:nil attribute:NSLayoutAttributeNotAnAttribute multiplier:1 constant:34]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.spinner attribute:NSLayoutAttributeCenterX relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeCenterX multiplier:1 constant:0]];
    [self addConstraint:[NSLayoutConstraint constraintWithItem:self.spinner attribute:NSLayoutAttributeCenterY relatedBy:NSLayoutRelationEqual toItem:self.playPauseButton attribute:NSLayoutAttributeCenterY multiplier:1 constant:0]];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(handleBarTap)];
    [self addGestureRecognizer:tap];
}

- (void)applyTheme {
    BOOL dark = [BCLTheme isDark];
    self.blurView.effect = [UIBlurEffect effectWithStyle:dark ? UIBlurEffectStyleDark : UIBlurEffectStyleExtraLight];
    self.topHairline.backgroundColor = [BCLTheme separatorColor];
    self.titleLabel.textColor = [BCLTheme textPrimary];
    self.artistLabel.textColor = [BCLTheme textSecondary];
    self.playPauseButton.tintColor = [BCLTheme textPrimary];
    self.nextButton.tintColor = [BCLTheme textPrimary];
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
    self.artistLabel.text = pm.activeQualityLabel.length > 0
        ? [NSString stringWithFormat:@"%@ • %@", track.artist, pm.activeQualityLabel]
        : track.artist;

    if (pm.isLoading) {
        self.playPauseButton.hidden = YES;
        [self.spinner startAnimating];
    } else {
        [self.spinner stopAnimating];
        self.playPauseButton.hidden = NO;
        [self.playPauseButton setImage:[BCLTheme icon:(pm.isPlaying ? BCLIconPause : BCLIconPlay) size:22] forState:UIControlStateNormal];
    }

    if (![self.lastTrackId isEqualToString:track.trackId]) {
        self.lastTrackId = track.trackId;
        self.artworkView.image = [BCLTheme artworkPlaceholder];
        [[BCLImageLoader sharedLoader] loadURL:track.artworkURL completion:^(UIImage *image) {
            if (image && [self.lastTrackId isEqualToString:track.trackId]) {
                self.artworkView.image = image;
            }
        }];
    }
}

- (void)handlePlayPause { [[BCLAudioPlayer sharedPlayer] togglePlayPause]; }
- (void)handleNext { [[BCLAudioPlayer sharedPlayer] nextTrack]; }
- (void)handleBarTap { if (self.onTap) self.onTap(); }

@end
