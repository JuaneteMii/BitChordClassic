#import "BCLNowPlayingViewController.h"
#import "BCLTheme.h"
#import "BCLL10n.h"
#import "BCLStore.h"
#import "BCLAudioPlayer.h"
#import "BCLImageLoader.h"
#import "BCLLyricsService.h"
#import <MediaPlayer/MediaPlayer.h>

// Custom spring transition: MiniPlayer rises to Full Player while TabBar slides down (and vice versa!)
@interface BCLNowPlayingAnimator : NSObject <UIViewControllerAnimatedTransitioning>
@property (nonatomic, assign) BOOL presenting;
@property (nonatomic, assign) CGRect miniRect;
@property (nonatomic, weak, nullable) UIView *tabBarView;
@property (nonatomic, weak, nullable) UIView *miniPlayerView;
@end

@implementation BCLNowPlayingAnimator

- (NSTimeInterval)transitionDuration:(id<UIViewControllerContextTransitioning>)ctx {
    return self.presenting ? 0.48 : 0.42;
}

- (void)animateTransition:(id<UIViewControllerContextTransitioning>)ctx {
    UIView *container = [ctx containerView];
    UIViewController *fromVC = [ctx viewControllerForKey:UITransitionContextFromViewControllerKey];
    UIViewController *toVC = [ctx viewControllerForKey:UITransitionContextToViewControllerKey];
    CGRect fullBounds = container.bounds;
    CGFloat miniY = (self.miniRect.size.height > 0) ? self.miniRect.origin.y : (fullBounds.size.height - 105);

    if (self.presenting) {
        UIView *dim = [[UIView alloc] initWithFrame:fullBounds];
        dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.35];
        dim.alpha = 0;
        dim.tag = 9901;
        [container addSubview:dim];

        toVC.view.frame = CGRectMake(0, miniY, fullBounds.size.width, fullBounds.size.height);
        toVC.view.layer.cornerRadius = 10;
        toVC.view.clipsToBounds = YES;
        [container addSubview:toVC.view];

        [UIView animateWithDuration:[self transitionDuration:ctx]
                              delay:0
             usingSpringWithDamping:0.86
              initialSpringVelocity:0.6
                            options:UIViewAnimationOptionCurveEaseOut
                         animations:^{
            dim.alpha = 1.0;
            fromVC.view.transform = CGAffineTransformMakeScale(0.95, 0.95);
            self.tabBarView.transform = CGAffineTransformMakeTranslation(0, 120);
            self.miniPlayerView.transform = CGAffineTransformMakeTranslation(0, 120);
            self.miniPlayerView.alpha = 0.0;
            toVC.view.frame = fullBounds;
            toVC.view.layer.cornerRadius = 0;
        } completion:^(BOOL finished) {
            [ctx completeTransition:![ctx transitionWasCancelled]];
        }];
    } else {
        UIView *dim = [container viewWithTag:9901];
        [UIView animateWithDuration:[self transitionDuration:ctx]
                              delay:0
             usingSpringWithDamping:0.88
              initialSpringVelocity:0.5
                            options:UIViewAnimationOptionCurveEaseInOut
                         animations:^{
            dim.alpha = 0.0;
            toVC.view.transform = CGAffineTransformIdentity;
            self.tabBarView.transform = CGAffineTransformIdentity;
            self.miniPlayerView.transform = CGAffineTransformIdentity;
            self.miniPlayerView.alpha = 1.0;
            fromVC.view.frame = CGRectMake(0, miniY, fullBounds.size.width, fullBounds.size.height);
            fromVC.view.alpha = 0.0;
        } completion:^(BOOL finished) {
            BOOL cancelled = [ctx transitionWasCancelled];
            if (cancelled) {
                fromVC.view.frame = fullBounds;
                fromVC.view.alpha = 1.0;
                dim.alpha = 1.0;
                toVC.view.transform = CGAffineTransformMakeScale(0.95, 0.95);
                self.tabBarView.transform = CGAffineTransformMakeTranslation(0, 120);
                self.miniPlayerView.transform = CGAffineTransformMakeTranslation(0, 120);
                self.miniPlayerView.alpha = 0.0;
            } else {
                [dim removeFromSuperview];
                fromVC.view.alpha = 1.0;
            }
            [ctx completeTransition:!cancelled];
        }];
    }
}

@end

// Custom artwork-morph transition: Full artwork shrinks smoothly into Up Next's 58x58 Now Playing thumbnail!
@interface BCLUpNextAnimator : NSObject <UIViewControllerAnimatedTransitioning>
@property (nonatomic, assign) BOOL presenting;
@property (nonatomic, assign) CGRect sourceArtFrame;
@property (nonatomic, strong, nullable) UIImage *artImage;
@end

@implementation BCLUpNextAnimator

- (NSTimeInterval)transitionDuration:(id<UIViewControllerContextTransitioning>)ctx {
    return 0.42;
}

- (void)animateTransition:(id<UIViewControllerContextTransitioning>)ctx {
    UIView *container = [ctx containerView];
    UIViewController *fromVC = [ctx viewControllerForKey:UITransitionContextFromViewControllerKey];
    UIViewController *toVC = [ctx viewControllerForKey:UITransitionContextToViewControllerKey];
    CGRect targetThumbFrame = CGRectMake(0, 64, 58, 58);

    UIImageView *morph = [[UIImageView alloc] initWithImage:self.artImage ?: [BCLTheme artworkPlaceholder]];
    morph.contentMode = UIViewContentModeScaleAspectFill;
    morph.clipsToBounds = YES;

    if (self.presenting) {
        toVC.view.frame = container.bounds;
        toVC.view.alpha = 0.0;
        [container addSubview:toVC.view];

        morph.frame = self.sourceArtFrame;
        [container addSubview:morph];

        [UIView animateWithDuration:[self transitionDuration:ctx]
                              delay:0
             usingSpringWithDamping:0.86
              initialSpringVelocity:0.5
                            options:UIViewAnimationOptionCurveEaseInOut
                         animations:^{
            toVC.view.alpha = 1.0;
            morph.frame = targetThumbFrame;
        } completion:^(BOOL finished) {
            [morph removeFromSuperview];
            [ctx completeTransition:![ctx transitionWasCancelled]];
        }];
    } else {
        morph.frame = targetThumbFrame;
        [container addSubview:morph];

        [UIView animateWithDuration:[self transitionDuration:ctx]
                              delay:0
             usingSpringWithDamping:0.86
              initialSpringVelocity:0.5
                            options:UIViewAnimationOptionCurveEaseInOut
                         animations:^{
            fromVC.view.alpha = 0.0;
            morph.frame = self.sourceArtFrame;
        } completion:^(BOOL finished) {
            [morph removeFromSuperview];
            [ctx completeTransition:![ctx transitionWasCancelled]];
        }];
    }
}

@end

// Authentic iOS 8.4.1 Apple Music "Up Next / A continuación" sheet (editable, reorderable, swipe-to-remove)
@interface BCLUpNextViewController : UIViewController <UITableViewDataSource, UITableViewDelegate, UIViewControllerTransitioningDelegate>
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, assign) CGRect sourceArtFrame;
@property (nonatomic, strong, nullable) UIImage *sourceArtImage;
@end

@implementation BCLUpNextViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];

    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:[BCLTheme isDark] ? UIBlurEffectStyleDark : UIBlurEffectStyleLight];
    UIVisualEffectView *bg = [[UIVisualEffectView alloc] initWithEffect:blur];
    bg.frame = self.view.bounds;
    bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    [self.view addSubview:bg];

    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    UIView *topBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 64)];
    topBar.backgroundColor = [UIColor clearColor];
    [self.view addSubview:topBar];

    UILabel *titleLbl = [[UILabel alloc] initWithFrame:CGRectMake(60, 26, w - 120, 30)];
    titleLbl.font = [UIFont boldSystemFontOfSize:17];
    titleLbl.textAlignment = NSTextAlignmentCenter;
    titleLbl.textColor = [BCLTheme textPrimary];
    titleLbl.text = [BCLL10n t:@"Up Next" es:@"A continuación"];
    [topBar addSubview:titleLbl];

    UIButton *okBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    okBtn.frame = CGRectMake(w - 58, 24, 48, 34);
    okBtn.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    [okBtn setTitle:@"OK" forState:UIControlStateNormal];
    [okBtn setTitleColor:[BCLTheme accentColor] forState:UIControlStateNormal];
    [okBtn addTarget:self action:@selector(handleClose) forControlEvents:UIControlEventTouchUpInside];
    [topBar addSubview:okBtn];

    // Currently playing strip (matching image 1)
    UIView *nowStrip = [[UIView alloc] initWithFrame:CGRectMake(0, 64, w, 58)];
    nowStrip.backgroundColor = [UIColor colorWithWhite:[BCLTheme isDark] ? 1.0 : 0.0 alpha:0.06];
    [self.view addSubview:nowStrip];

    BCLTrack *cur = [BCLAudioPlayer sharedPlayer].currentTrack;
    UIImageView *curArt = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, 58, 58)];
    curArt.contentMode = UIViewContentModeScaleAspectFill;
    curArt.clipsToBounds = YES;
    curArt.image = [BCLTheme artworkPlaceholder];
    if (cur.artworkURL) {
        [[BCLImageLoader sharedLoader] loadURL:cur.artworkURL completion:^(UIImage *img) {
            if (img) curArt.image = img;
        }];
    }
    [nowStrip addSubview:curArt];

    UILabel *curTitle = [[UILabel alloc] initWithFrame:CGRectMake(68, 10, w - 80, 20)];
    curTitle.font = [UIFont systemFontOfSize:16];
    curTitle.textColor = [BCLTheme textPrimary];
    curTitle.text = cur.title ?: @"";
    [nowStrip addSubview:curTitle];

    UILabel *curSub = [[UILabel alloc] initWithFrame:CGRectMake(68, 32, w - 80, 17)];
    curSub.font = [UIFont systemFontOfSize:13];
    curSub.textColor = [BCLTheme textSecondary];
    curSub.text = cur.artist ?: @"";
    [nowStrip addSubview:curSub];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 122, w, self.view.bounds.size.height - 122) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.separatorColor = [BCLTheme separatorColor];
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.rowHeight = 56;
    self.tableView.editing = YES;
    self.tableView.allowsSelectionDuringEditing = YES;
    self.tableView.tableFooterView = [[UIView alloc] init];
    [self.view addSubview:self.tableView];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(reload) name:BCLPlayerStateDidChangeNotification object:nil];
}

- (void)reload { [self.tableView reloadData]; }
- (void)handleClose { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)handleClear {
    [[BCLAudioPlayer sharedPlayer] clearUpNext];
    [self.tableView reloadData];
}

- (NSInteger)upNextStartIndex {
    return MAX(0, [BCLAudioPlayer sharedPlayer].currentIndex + 1);
}

- (NSInteger)upNextCount {
    NSInteger total = (NSInteger)[BCLAudioPlayer sharedPlayer].queue.count;
    NSInteger start = [self upNextStartIndex];
    return MAX(0, total - start);
}

- (CGFloat)tableView:(UITableView *)tableView heightForHeaderInSection:(NSInteger)section { return 30; }

- (UIView *)tableView:(UITableView *)tableView viewForHeaderInSection:(NSInteger)section {
    CGFloat w = tableView.bounds.size.width;
    UIView *hdr = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 30)];
    hdr.backgroundColor = [UIColor colorWithWhite:[BCLTheme isDark] ? 1.0 : 0.0 alpha:0.08];

    UILabel *lbl = [[UILabel alloc] initWithFrame:CGRectMake(12, 0, w - 84, 30)];
    lbl.font = [UIFont systemFontOfSize:11];
    lbl.textColor = [BCLTheme textPrimary];
    NSInteger c = [self upNextCount];
    lbl.text = [NSString stringWithFormat:@"%@: %ld %@",
                [BCLL10n t:@"UP NEXT" es:@"A CONTINUACIÓN"],
                (long)c,
                (c == 1 ? [BCLL10n t:@"SONG" es:@"CANCIÓN"] : [BCLL10n t:@"SONGS" es:@"CANCIONES"])];
    [hdr addSubview:lbl];

    UIButton *clearBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    clearBtn.frame = CGRectMake(w - 72, 0, 64, 30);
    clearBtn.titleLabel.font = [UIFont systemFontOfSize:13];
    [clearBtn setTitle:[BCLL10n t:@"Clear" es:@"Vaciar"] forState:UIControlStateNormal];
    [clearBtn setTitleColor:[BCLTheme textPrimary] forState:UIControlStateNormal];
    [clearBtn addTarget:self action:@selector(handleClear) forControlEvents:UIControlEventTouchUpInside];
    [hdr addSubview:clearBtn];

    return hdr;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [self upNextCount];
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"QCell"];
    if (!cell) cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:@"QCell"];
    NSInteger qIdx = [self upNextStartIndex] + indexPath.row;
    BCLTrack *t = [BCLAudioPlayer sharedPlayer].queue[qIdx];
    cell.backgroundColor = [UIColor clearColor];
    cell.textLabel.text = t.title;
    cell.textLabel.textColor = [BCLTheme textPrimary];
    cell.detailTextLabel.text = t.artist;
    cell.detailTextLabel.textColor = [BCLTheme textSecondary];
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSInteger qIdx = [self upNextStartIndex] + indexPath.row;
    [[BCLAudioPlayer sharedPlayer] jumpToIndex:qIdx];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (BOOL)tableView:(UITableView *)tableView canEditRowAtIndexPath:(NSIndexPath *)indexPath { return YES; }
- (BOOL)tableView:(UITableView *)tableView canMoveRowAtIndexPath:(NSIndexPath *)indexPath { return YES; }

- (void)tableView:(UITableView *)tableView commitEditingStyle:(UITableViewCellEditingStyle)editingStyle forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle == UITableViewCellEditingStyleDelete) {
        NSInteger qIdx = [self upNextStartIndex] + indexPath.row;
        [[BCLAudioPlayer sharedPlayer] removeTrackAtIndex:qIdx];
        [tableView reloadData];
    }
}

- (void)tableView:(UITableView *)tableView moveRowAtIndexPath:(NSIndexPath *)sourceIndexPath toIndexPath:(NSIndexPath *)destinationIndexPath {
    NSInteger start = [self upNextStartIndex];
    [[BCLAudioPlayer sharedPlayer] moveTrackFromIndex:(start + sourceIndexPath.row) toIndex:(start + destinationIndexPath.row)];
}

- (id<UIViewControllerAnimatedTransitioning>)animationControllerForPresentedController:(UIViewController *)presented presentingController:(UIViewController *)presenting sourceController:(UIViewController *)source {
    BCLUpNextAnimator *a = [[BCLUpNextAnimator alloc] init];
    a.presenting = YES;
    a.sourceArtFrame = self.sourceArtFrame;
    a.artImage = self.sourceArtImage;
    return a;
}

- (id<UIViewControllerAnimatedTransitioning>)animationControllerForDismissedController:(UIViewController *)dismissed {
    BCLUpNextAnimator *a = [[BCLUpNextAnimator alloc] init];
    a.presenting = NO;
    a.sourceArtFrame = self.sourceArtFrame;
    a.artImage = self.sourceArtImage;
    return a;
}

@end

// Native iOS 8.4.1 frosted animated synced lyrics sheet
@interface BCLLyricsViewController : UIViewController <UITableViewDataSource, UITableViewDelegate>
@property (nonatomic, strong) BCLTrack *track;
@property (nonatomic, strong) UIColor *tintColorBg;
@property (nonatomic, strong) NSArray<BCLLyricLine *> *lines;
@property (nonatomic, assign) BOOL isSynced;
@property (nonatomic, assign) NSInteger activeIndex;
@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *emptyLabel;
@end

@implementation BCLLyricsViewController

- (void)viewDidLoad {
    [super viewDidLoad];
    self.activeIndex = -1;
    self.lines = @[];
    self.view.backgroundColor = self.tintColorBg ?: [BCLTheme backgroundColor];

    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:[BCLTheme isDark] ? UIBlurEffectStyleDark : UIBlurEffectStyleExtraLight];
    UIVisualEffectView *bg = [[UIVisualEffectView alloc] initWithEffect:blur];
    bg.frame = self.view.bounds;
    bg.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    bg.alpha = [BCLTheme isDark] ? 0.65 : 0.50;
    [self.view addSubview:bg];

    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    UIView *topBar = [[UIView alloc] initWithFrame:CGRectMake(0, 0, w, 66)];
    [self.view addSubview:topBar];

    UILabel *tLbl = [[UILabel alloc] initWithFrame:CGRectMake(56, 22, w - 112, 20)];
    tLbl.font = [UIFont boldSystemFontOfSize:15];
    tLbl.textAlignment = NSTextAlignmentCenter;
    tLbl.textColor = [BCLTheme textPrimary];
    tLbl.text = self.track.title ?: @"";
    [topBar addSubview:tLbl];

    UILabel *aLbl = [[UILabel alloc] initWithFrame:CGRectMake(56, 42, w - 112, 16)];
    aLbl.font = [UIFont systemFontOfSize:12];
    aLbl.textAlignment = NSTextAlignmentCenter;
    aLbl.textColor = [BCLTheme textSecondary];
    aLbl.text = self.track.artist ?: @"";
    [topBar addSubview:aLbl];

    UIButton *okBtn = [UIButton buttonWithType:UIButtonTypeSystem];
    okBtn.frame = CGRectMake(w - 58, 24, 48, 34);
    okBtn.titleLabel.font = [UIFont boldSystemFontOfSize:17];
    [okBtn setTitle:@"OK" forState:UIControlStateNormal];
    [okBtn setTitleColor:[BCLTheme accentColor] forState:UIControlStateNormal];
    [okBtn addTarget:self action:@selector(handleClose) forControlEvents:UIControlEventTouchUpInside];
    [topBar addSubview:okBtn];

    UIView *sep = [[UIView alloc] initWithFrame:CGRectMake(0, 65.5, w, 0.5)];
    sep.backgroundColor = [BCLTheme separatorColor];
    [topBar addSubview:sep];

    self.tableView = [[UITableView alloc] initWithFrame:CGRectMake(0, 66, w, self.view.bounds.size.height - 66) style:UITableViewStylePlain];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.dataSource = self;
    self.tableView.delegate = self;
    self.tableView.contentInset = UIEdgeInsetsMake(24, 0, 80, 0);
    [self.view addSubview:self.tableView];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:[BCLTheme isDark] ? UIActivityIndicatorViewStyleWhiteLarge : UIActivityIndicatorViewStyleGray];
    self.spinner.center = self.view.center;
    [self.spinner startAnimating];
    [self.view addSubview:self.spinner];

    self.emptyLabel = [[UILabel alloc] initWithFrame:CGRectMake(24, self.view.center.y - 24, w - 48, 48)];
    self.emptyLabel.textAlignment = NSTextAlignmentCenter;
    self.emptyLabel.numberOfLines = 2;
    self.emptyLabel.font = [UIFont systemFontOfSize:16];
    self.emptyLabel.textColor = [BCLTheme textSecondary];
    self.emptyLabel.text = [BCLL10n t:@"No lyrics found for this song." es:@"No se encontraron letras para esta canción."];
    self.emptyLabel.hidden = YES;
    [self.view addSubview:self.emptyLabel];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(updateActiveLine) name:BCLPlayerTimeDidUpdateNotification object:nil];

    __weak typeof(self) weakSelf = self;
    [[BCLLyricsService sharedService] fetchLyricsForTrack:self.track completion:^(NSArray<BCLLyricLine *> *lines, BOOL isSynced) {
        [weakSelf.spinner stopAnimating];
        weakSelf.lines = lines ?: @[];
        weakSelf.isSynced = isSynced;
        weakSelf.emptyLabel.hidden = (weakSelf.lines.count > 0);
        [weakSelf.tableView reloadData];
        [weakSelf updateActiveLine];
    }];
}

- (void)handleClose { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)updateActiveLine {
    if (!self.isSynced || self.lines.count == 0) return;
    NSTimeInterval now = [BCLAudioPlayer sharedPlayer].currentTime;
    NSInteger found = -1;
    for (NSInteger i = 0; i < (NSInteger)self.lines.count; i++) {
        if (self.lines[i].time <= now + 0.25) found = i;
        else break;
    }
    if (found != self.activeIndex && found >= 0) {
        self.activeIndex = found;
        [self.tableView scrollToRowAtIndexPath:[NSIndexPath indexPathForRow:found inSection:0]
                              atScrollPosition:UITableViewScrollPositionMiddle
                                      animated:YES];
        [UIView animateWithDuration:0.32 delay:0 options:UIViewAnimationOptionCurveEaseOut animations:^{
            for (UITableViewCell *cell in self.tableView.visibleCells) {
                NSIndexPath *ip = [self.tableView indexPathForCell:cell];
                if (!ip) continue;
                BOOL active = (ip.row == found);
                cell.textLabel.alpha = active ? 1.0 : 0.36;
                cell.textLabel.transform = active ? CGAffineTransformMakeScale(1.06, 1.06) : CGAffineTransformIdentity;
                cell.textLabel.font = active ? [UIFont boldSystemFontOfSize:21] : [UIFont systemFontOfSize:18];
            }
        } completion:nil];
    }
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.lines.count;
}

- (CGFloat)tableView:(UITableView *)tableView heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSString *txt = self.lines[indexPath.row].text ?: @"";
    BOOL active = (self.isSynced && indexPath.row == self.activeIndex);
    UIFont *font = active ? [UIFont boldSystemFontOfSize:22] : [UIFont systemFontOfSize:18];
    CGRect r = [txt boundingRectWithSize:CGSizeMake(tableView.bounds.size.width - 44, 400)
                                 options:NSStringDrawingUsesLineFragmentOrigin
                              attributes:@{NSFontAttributeName: font}
                                 context:nil];
    return MAX(36, ceil(r.size.height) + 18);
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [tableView dequeueReusableCellWithIdentifier:@"LyrCell"];
    if (!cell) {
        cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:@"LyrCell"];
        cell.backgroundColor = [UIColor clearColor];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.textLabel.numberOfLines = 0;
        cell.textLabel.textAlignment = NSTextAlignmentLeft;
    }
    BCLLyricLine *l = self.lines[indexPath.row];
    BOOL active = (self.isSynced && indexPath.row == self.activeIndex);
    cell.textLabel.text = l.text;
    cell.textLabel.font = active ? [UIFont boldSystemFontOfSize:21] : [UIFont systemFontOfSize:18];
    cell.textLabel.textColor = [BCLTheme textPrimary];
    cell.textLabel.alpha = (active || !self.isSynced) ? 1.0 : 0.36;
    cell.textLabel.transform = active ? CGAffineTransformMakeScale(1.06, 1.06) : CGAffineTransformIdentity;
    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    if (self.isSynced && indexPath.row < (NSInteger)self.lines.count) {
        [[BCLAudioPlayer sharedPlayer] seekToSeconds:self.lines[indexPath.row].time];
    }
}

@end

@interface BCLNowPlayingViewController ()
@property (nonatomic, strong) UIView *tintBackdrop;
@property (nonatomic, strong) UIVisualEffectView *blurView;
@property (nonatomic, strong) UIImageView *artworkView;
@property (nonatomic, strong) UIButton *dismissButton;
@property (nonatomic, strong) UISlider *scrubber;
@property (nonatomic, strong) UILabel *elapsedLabel;
@property (nonatomic, strong) UILabel *remainingLabel;
@property (nonatomic, strong) UILabel *qualityLabel;
@property (nonatomic, strong) UILabel *titleLabel;
@property (nonatomic, strong) UILabel *artistLabel;
@property (nonatomic, strong) UIButton *favButton;
@property (nonatomic, strong) UIButton *prevButton;
@property (nonatomic, strong) UIButton *playPauseButton;
@property (nonatomic, strong) UIButton *nextButton;
@property (nonatomic, strong) UIButton *queueButton;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UIImageView *volMinIcon;
@property (nonatomic, strong) MPVolumeView *volumeView;
@property (nonatomic, strong) UIColor *coverTintColor;
@property (nonatomic, strong) UIButton *lyricsButton;
@property (nonatomic, strong) UIButton *shuffleButton;
@property (nonatomic, strong) UIButton *repeatButton;
@property (nonatomic, strong) UIButton *moreButton;
@property (nonatomic, assign) BOOL isScrubbing;
@property (nonatomic, copy, nullable) NSString *lastTrackId;
@property (nonatomic, strong) UIColor *controlsPrimary;
@property (nonatomic, strong) UIColor *controlsSecondary;
@property (nonatomic, strong, nullable) UIPercentDrivenInteractiveTransition *interactiveDismiss;
@property (nonatomic, assign) NSInteger panAxis; // 0=none, 1=vertical, 2=horizontal
@property (nonatomic, strong, nullable) UIImageView *adjacentArtworkView;
@property (nonatomic, weak, nullable) NSURLSessionDataTask *adjacentImgTask;
@property (nonatomic, assign) NSInteger adjacentDirection;
@property (nonatomic, assign) BOOL adjacentHasTarget;
@end

@implementation BCLNowPlayingViewController

- (UIStatusBarStyle)preferredStatusBarStyle {
    return UIStatusBarStyleLightContent;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.controlsPrimary = [UIColor colorWithWhite:0.08 alpha:1.0];
    self.controlsSecondary = [UIColor colorWithWhite:0.35 alpha:1.0];
    [self setupUI];
    [self refreshState];
    [self refreshTime];

    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:BCLPlayerStateDidChangeNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshTime) name:BCLPlayerTimeDidUpdateNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self selector:@selector(refreshState) name:BCLLibraryDidChangeNotification object:nil];
}

- (UIImage *)thinPinkThumbImage {
    UIGraphicsBeginImageContextWithOptions(CGSizeMake(4, 14), NO, [UIScreen mainScreen].scale);
    [[BCLTheme accentColor] setFill];
    UIRectFill(CGRectMake(0.5, 0, 3, 14));
    UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    return img;
}

- (void)setupUI {
    CGFloat w = [UIScreen mainScreen].bounds.size.width;
    CGFloat h = [UIScreen mainScreen].bounds.size.height;
    CGFloat artSide = MIN(w, MAX(210, h - 256));

    self.view.backgroundColor = [UIColor colorWithWhite:0.92 alpha:1.0];

    self.tintBackdrop = [[UIView alloc] initWithFrame:self.view.bounds];
    self.tintBackdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tintBackdrop.backgroundColor = [UIColor colorWithWhite:0.86 alpha:1.0];
    [self.view addSubview:self.tintBackdrop];

    UIBlurEffect *blur = [UIBlurEffect effectWithStyle:[BCLTheme isDark] ? UIBlurEffectStyleDark : UIBlurEffectStyleExtraLight];
    self.blurView = [[UIVisualEffectView alloc] initWithEffect:blur];
    self.blurView.frame = self.view.bounds;
    self.blurView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.blurView.alpha = [BCLTheme isDark] ? 0.62 : 0.45;
    [self.view addSubview:self.blurView];

    self.artworkView = [[UIImageView alloc] initWithFrame:CGRectMake(0, 0, w, artSide)];
    self.artworkView.contentMode = UIViewContentModeScaleAspectFill;
    self.artworkView.clipsToBounds = YES;
    self.artworkView.image = [BCLTheme artworkPlaceholder];
    [self.view addSubview:self.artworkView];

    // Compact authentic iOS 8.4.1 circular down-chevron in top-left corner
    self.dismissButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.dismissButton.frame = CGRectMake(12, 26, 26, 26);
    self.dismissButton.backgroundColor = [UIColor colorWithWhite:1.0 alpha:0.65];
    self.dismissButton.layer.cornerRadius = 13;
    self.dismissButton.tintColor = [UIColor colorWithWhite:0.1 alpha:1.0];
    [self.dismissButton setImage:[BCLTheme icon:BCLIconChevronDown size:13] forState:UIControlStateNormal];
    [self.dismissButton addTarget:self action:@selector(handleDismiss) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.dismissButton];

    self.scrubber = [[UISlider alloc] initWithFrame:CGRectMake(0, artSide - 12, w, 24)];
    self.scrubber.minimumTrackTintColor = [BCLTheme accentColor];
    self.scrubber.maximumTrackTintColor = [UIColor colorWithWhite:0.5 alpha:0.35];
    [self.scrubber setThumbImage:[self thinPinkThumbImage] forState:UIControlStateNormal];
    [self.scrubber addTarget:self action:@selector(scrubDown) forControlEvents:UIControlEventTouchDown];
    [self.scrubber addTarget:self action:@selector(scrubChanged) forControlEvents:UIControlEventValueChanged];
    [self.scrubber addTarget:self action:@selector(scrubUp) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];
    [self.view addSubview:self.scrubber];

    CGFloat timeY = artSide + 10;
    self.elapsedLabel = [[UILabel alloc] initWithFrame:CGRectMake(12, timeY, 48, 16)];
    self.elapsedLabel.font = [UIFont systemFontOfSize:11];
    self.elapsedLabel.text = @"0:00";
    [self.view addSubview:self.elapsedLabel];

    self.qualityLabel = [[UILabel alloc] initWithFrame:CGRectMake(64, timeY, w - 128, 16)];
    self.qualityLabel.font = [UIFont boldSystemFontOfSize:10];
    self.qualityLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:self.qualityLabel];

    self.remainingLabel = [[UILabel alloc] initWithFrame:CGRectMake(w - 60, timeY, 48, 16)];
    self.remainingLabel.font = [UIFont systemFontOfSize:11];
    self.remainingLabel.textAlignment = NSTextAlignmentRight;
    self.remainingLabel.text = @"-0:00";
    [self.view addSubview:self.remainingLabel];

    CGFloat lowerTop = timeY + 20;
    CGFloat lowerH = h - lowerTop;

    self.titleLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, lowerTop + lowerH * 0.02, w - 32, 24)];
    self.titleLabel.font = [UIFont boldSystemFontOfSize:18];
    self.titleLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:self.titleLabel];

    self.artistLabel = [[UILabel alloc] initWithFrame:CGRectMake(16, CGRectGetMaxY(self.titleLabel.frame) + 2, w - 32, 20)];
    self.artistLabel.font = [UIFont systemFontOfSize:14];
    self.artistLabel.textAlignment = NSTextAlignmentCenter;
    [self.view addSubview:self.artistLabel];

    CGFloat transportY = lowerTop + lowerH * 0.36;
    self.favButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.favButton.frame = CGRectMake(14, transportY - 18, 36, 36);
    [self.favButton addTarget:self action:@selector(handleFavorite) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.favButton];

    self.prevButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.prevButton.frame = CGRectMake(w * 0.25 - 22, transportY - 22, 44, 44);
    [self.prevButton setImage:[BCLTheme icon:BCLIconPrevious size:28] forState:UIControlStateNormal];
    [self.prevButton addTarget:self action:@selector(handlePrev) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.prevButton];

    self.playPauseButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.playPauseButton.frame = CGRectMake(w * 0.5 - 26, transportY - 26, 52, 52);
    [self.playPauseButton setImage:[BCLTheme icon:BCLIconPlay size:34] forState:UIControlStateNormal];
    [self.playPauseButton addTarget:self action:@selector(handlePlayPause) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.playPauseButton];

    self.spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleGray];
    self.spinner.center = self.playPauseButton.center;
    self.spinner.hidesWhenStopped = YES;
    [self.view addSubview:self.spinner];

    self.nextButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.nextButton.frame = CGRectMake(w * 0.75 - 22, transportY - 22, 44, 44);
    [self.nextButton setImage:[BCLTheme icon:BCLIconNext size:28] forState:UIControlStateNormal];
    [self.nextButton addTarget:self action:@selector(handleNext) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.nextButton];

    self.queueButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.queueButton.frame = CGRectMake(w - 50, transportY - 18, 36, 36);
    [self.queueButton setImage:[BCLTheme icon:BCLIconQueue size:20] forState:UIControlStateNormal];
    [self.queueButton addTarget:self action:@selector(handleQueue) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.queueButton];

    // Authentic iOS 8.4.1 volume bar: small speaker ONLY on the left, AirPlay route button on the right!
    CGFloat volY = lowerTop + lowerH * 0.62;
    self.volMinIcon = [[UIImageView alloc] initWithFrame:CGRectMake(20, volY + 6, 14, 14)];
    self.volMinIcon.contentMode = UIViewContentModeScaleAspectFit;
    self.volMinIcon.image = [[UIImage imageNamed:@"ios8_vol_min"] imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
    [self.view addSubview:self.volMinIcon];

    self.volumeView = [[MPVolumeView alloc] initWithFrame:CGRectMake(40, volY, w - 58, 28)];
    self.volumeView.tintColor = [BCLTheme isDark] ? [UIColor whiteColor] : [UIColor colorWithWhite:0.15 alpha:1.0];
    [self.volumeView setRouteButtonImage:[BCLTheme icon:BCLIconAirPlay size:19] forState:UIControlStateNormal];
    [self.view addSubview:self.volumeView];

    CGFloat botY = h - 42;
    CGFloat seg = w / 4.0;
    self.lyricsButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.lyricsButton.frame = CGRectMake(seg * 0.5 - 20, botY, 40, 34);
    [self.lyricsButton setImage:[BCLTheme icon:BCLIconLyrics size:20] forState:UIControlStateNormal];
    [self.lyricsButton addTarget:self action:@selector(handleLyrics) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.lyricsButton];

    self.shuffleButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.shuffleButton.frame = CGRectMake(seg * 1.5 - 20, botY, 40, 34);
    [self.shuffleButton setImage:[BCLTheme icon:BCLIconShuffle size:20] forState:UIControlStateNormal];
    [self.shuffleButton addTarget:self action:@selector(handleShuffle) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.shuffleButton];

    self.repeatButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.repeatButton.frame = CGRectMake(seg * 2.5 - 20, botY, 40, 34);
    [self.repeatButton setImage:[BCLTheme icon:BCLIconRepeat size:20] forState:UIControlStateNormal];
    [self.repeatButton addTarget:self action:@selector(handleRepeat) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.repeatButton];

    self.moreButton = [UIButton buttonWithType:UIButtonTypeSystem];
    self.moreButton.frame = CGRectMake(seg * 3.5 - 20, botY, 40, 34);
    [self.moreButton setImage:[BCLTheme icon:BCLIconMore size:20] forState:UIControlStateNormal];
    [self.moreButton addTarget:self action:@selector(handleMore) forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:self.moreButton];

    [self applyColors];

    // Interactive swipe-down gesture on cover art / player to dismiss back into MiniPlayer!
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc] initWithTarget:self action:@selector(handlePanDismiss:)];
    [self.view addGestureRecognizer:pan];
}

- (void)bounceView:(UIView *)v {
    [UIView animateWithDuration:0.10 animations:^{
        v.transform = CGAffineTransformMakeScale(0.84, 0.84);
    } completion:^(BOOL finished) {
        [UIView animateWithDuration:0.28 delay:0 usingSpringWithDamping:0.55 initialSpringVelocity:0.8 options:0 animations:^{
            v.transform = CGAffineTransformIdentity;
        } completion:nil];
    }];
}

- (nullable BCLTrack *)adjacentTrackForDirection:(NSInteger)dir {
    BCLAudioPlayer *pm = [BCLAudioPlayer sharedPlayer];
    NSArray<BCLTrack *> *q = pm.queue;
    if (q.count == 0) return nil;
    NSInteger idx = pm.currentIndex + dir;
    if (idx >= 0 && idx < (NSInteger)q.count) return q[idx];
    if (pm.repeatMode == BCLRepeatModeAll) return dir > 0 ? q.firstObject : q.lastObject;
    return nil;
}

- (void)cleanupAdjacentArtwork {
    [self.adjacentImgTask cancel];
    self.adjacentImgTask = nil;
    [self.adjacentArtworkView removeFromSuperview];
    self.adjacentArtworkView = nil;
    self.adjacentDirection = 0;
    self.adjacentHasTarget = NO;
}

- (void)prepareAdjacentArtworkForDirection:(NSInteger)dir {
    if (self.adjacentDirection == dir && self.adjacentArtworkView) return;
    [self cleanupAdjacentArtwork];
    self.adjacentDirection = dir;
    BCLTrack *target = [self adjacentTrackForDirection:dir];
    if (!target) {
        self.adjacentHasTarget = NO;
        return;
    }
    self.adjacentHasTarget = YES;
    UIImageView *iv = [[UIImageView alloc] initWithFrame:self.artworkView.frame];
    iv.contentMode = UIViewContentModeScaleAspectFill;
    iv.clipsToBounds = YES;
    iv.image = [BCLTheme artworkPlaceholder];
    CGFloat w = self.view.bounds.size.width;
    iv.transform = CGAffineTransformMakeTranslation(dir > 0 ? w : -w, 0);
    [self.view insertSubview:iv aboveSubview:self.artworkView];
    self.adjacentArtworkView = iv;
    __weak UIImageView *weakIV = iv;
    self.adjacentImgTask = [[BCLImageLoader sharedLoader] loadURL:(target.highResArtworkURL ?: target.artworkURL) completion:^(UIImage *img) {
        if (img) weakIV.image = img;
    }];
}

- (void)handlePanDismiss:(UIPanGestureRecognizer *)pan {
    CGPoint tr = [pan translationInView:self.view];
    CGPoint vel = [pan velocityInView:self.view];
    CGFloat w = MAX(self.view.bounds.size.width, 320.0);

    if (pan.state == UIGestureRecognizerStateBegan) {
        self.panAxis = 0;
    } else if (pan.state == UIGestureRecognizerStateChanged) {
        if (self.panAxis == 0) {
            if (fabs(tr.x) < 6 && fabs(tr.y) < 6) return;
            BOOL inArt = CGRectContainsPoint(self.artworkView.frame, [pan locationInView:self.view]);
            if (inArt && fabs(tr.x) > fabs(tr.y)) {
                self.panAxis = 2;
            } else if (tr.y > 0 && fabs(tr.y) >= fabs(tr.x)) {
                self.panAxis = 1;
                self.interactiveDismiss = [[UIPercentDrivenInteractiveTransition alloc] init];
                [self dismissViewControllerAnimated:YES completion:nil];
            } else {
                return;
            }
        }
        if (self.panAxis == 1) {
            CGFloat progress = MIN(MAX(tr.y / 300.0, 0.0), 1.0);
            [self.interactiveDismiss updateInteractiveTransition:progress];
        } else if (self.panAxis == 2) {
            NSInteger dir = (tr.x < 0) ? 1 : -1;
            if (dir != self.adjacentDirection) [self prepareAdjacentArtworkForDirection:dir];
            if (self.adjacentHasTarget) {
                CGFloat ratio = MIN(fabs(tr.x) / w, 1.0);
                self.artworkView.transform = CGAffineTransformMakeTranslation(tr.x, 0);
                self.titleLabel.alpha = MAX(0.35, 1.0 - ratio * 0.8);
                self.artistLabel.alpha = MAX(0.35, 1.0 - ratio * 0.8);
                self.adjacentArtworkView.transform = CGAffineTransformMakeTranslation((dir > 0 ? w : -w) + tr.x, 0);
            } else {
                // Rubber-band resistance when at start/end of queue
                CGFloat resisted = MAX(-46.0, MIN(46.0, tr.x * 0.24));
                self.artworkView.transform = CGAffineTransformMakeTranslation(resisted, 0);
            }
        }
    } else if (pan.state == UIGestureRecognizerStateEnded || pan.state == UIGestureRecognizerStateCancelled) {
        if (self.panAxis == 1) {
            CGFloat progress = MIN(MAX(tr.y / 300.0, 0.0), 1.0);
            BOOL finish = (pan.state == UIGestureRecognizerStateEnded) && (progress > 0.28 || vel.y > 420);
            if (finish) [self.interactiveDismiss finishInteractiveTransition];
            else [self.interactiveDismiss cancelInteractiveTransition];
            self.interactiveDismiss = nil;
        } else if (self.panAxis == 2) {
            NSInteger dir = self.adjacentDirection;
            BOOL commit = (pan.state == UIGestureRecognizerStateEnded) && self.adjacentHasTarget &&
                          (fabs(tr.x) > w * 0.28 || (dir > 0 ? vel.x < -420 : vel.x > 420));
            if (commit) {
                CGFloat exitX = (dir > 0) ? -w : w;
                [UIView animateWithDuration:0.34 delay:0 usingSpringWithDamping:0.88 initialSpringVelocity:0.45 options:0 animations:^{
                    self.artworkView.transform = CGAffineTransformMakeTranslation(exitX, 0);
                    self.adjacentArtworkView.transform = CGAffineTransformIdentity;
                    self.titleLabel.alpha = 0.2;
                    self.artistLabel.alpha = 0.2;
                } completion:^(BOOL finished) {
                    if (self.adjacentArtworkView.image) {
                        self.artworkView.image = self.adjacentArtworkView.image;
                        [self applyCoverArtTint:self.adjacentArtworkView.image];
                    }
                    self.artworkView.transform = CGAffineTransformIdentity;
                    [self cleanupAdjacentArtwork];
                    if (dir > 0) [[BCLAudioPlayer sharedPlayer] nextTrack];
                    else [[BCLAudioPlayer sharedPlayer] previousTrack];
                    [UIView animateWithDuration:0.25 animations:^{
                        self.titleLabel.alpha = 1.0;
                        self.artistLabel.alpha = 1.0;
                    }];
                }];
            } else {
                CGFloat startX = (dir > 0) ? w : -w;
                [UIView animateWithDuration:0.40 delay:0 usingSpringWithDamping:(self.adjacentHasTarget ? 0.85 : 0.56) initialSpringVelocity:(self.adjacentHasTarget ? 0.4 : 0.75) options:0 animations:^{
                    self.artworkView.transform = CGAffineTransformIdentity;
                    self.adjacentArtworkView.transform = CGAffineTransformMakeTranslation(startX, 0);
                    self.titleLabel.alpha = 1.0;
                    self.artistLabel.alpha = 1.0;
                } completion:^(BOOL finished) {
                    [self cleanupAdjacentArtwork];
                }];
            }
        }
        self.panAxis = 0;
    }
}

- (id<UIViewControllerInteractiveTransitioning>)interactionControllerForDismissal:(id<UIViewControllerAnimatedTransitioning>)animator {
    return self.interactiveDismiss;
}

- (id<UIViewControllerAnimatedTransitioning>)animationControllerForPresentedController:(UIViewController *)presented presentingController:(UIViewController *)presenting sourceController:(UIViewController *)source {
    BCLNowPlayingAnimator *a = [[BCLNowPlayingAnimator alloc] init];
    a.presenting = YES;
    a.miniRect = self.miniPlayerSourceRect;
    a.tabBarView = self.tabBarSnapshotView;
    a.miniPlayerView = self.miniPlayerView;
    return a;
}

- (id<UIViewControllerAnimatedTransitioning>)animationControllerForDismissedController:(UIViewController *)dismissed {
    BCLNowPlayingAnimator *a = [[BCLNowPlayingAnimator alloc] init];
    a.presenting = NO;
    a.miniRect = self.miniPlayerSourceRect;
    a.tabBarView = self.tabBarSnapshotView;
    a.miniPlayerView = self.miniPlayerView;
    return a;
}

- (void)applyColors {
    self.titleLabel.textColor = self.controlsPrimary;
    self.artistLabel.textColor = self.controlsSecondary;
    self.elapsedLabel.textColor = self.controlsSecondary;
    self.remainingLabel.textColor = self.controlsSecondary;
    self.qualityLabel.textColor = self.controlsSecondary;
    self.prevButton.tintColor = self.controlsPrimary;
    self.playPauseButton.tintColor = self.controlsPrimary;
    self.nextButton.tintColor = self.controlsPrimary;
    self.queueButton.tintColor = self.controlsPrimary;
    self.lyricsButton.tintColor = self.controlsPrimary;
    self.moreButton.tintColor = self.controlsPrimary;
    self.volMinIcon.tintColor = self.controlsSecondary;
    self.volumeView.tintColor = self.controlsPrimary;
}

- (void)applyCoverArtTint:(UIImage *)image {
    UIColor *bg = nil, *primary = nil, *secondary = nil;
    BOOL isDark = NO;
    [BCLTheme extractPaletteFromImage:image background:&bg primary:&primary secondary:&secondary isDark:&isDark];
    // Blend toward a lighter, softly tinted pastel version of the cover color in Light Mode (Apple Music iOS 8.4 style!)
    CGFloat hue = 0, sat = 0, bri = 0, alp = 1;
    [bg getHue:&hue saturation:&sat brightness:&bri alpha:&alp];
    UIColor *panelColor = [BCLTheme isDark]
        ? [UIColor colorWithHue:hue saturation:MIN(sat, 0.55) brightness:MAX(0.16, MIN(0.32, bri)) alpha:1.0]
        : [UIColor colorWithHue:hue saturation:MIN(sat * 0.65, 0.42) brightness:MAX(0.76, MIN(0.94, bri + 0.28)) alpha:1.0];
    self.coverTintColor = panelColor;
    if ([BCLTheme isDark]) {
        self.controlsPrimary = [UIColor whiteColor];
        self.controlsSecondary = [UIColor colorWithWhite:1.0 alpha:0.68];
    } else {
        self.controlsPrimary = [UIColor colorWithWhite:0.08 alpha:1.0];
        self.controlsSecondary = [UIColor colorWithWhite:0.28 alpha:1.0];
    }
    [UIView animateWithDuration:0.30 animations:^{
        self.tintBackdrop.backgroundColor = panelColor;
        [self applyColors];
    }];
}

- (void)refreshState {
    BCLAudioPlayer *pm = [BCLAudioPlayer sharedPlayer];
    BCLTrack *track = pm.currentTrack;
    if (!track) return;

    self.titleLabel.text = track.title;
    self.artistLabel.text = (track.album.length > 0)
        ? [NSString stringWithFormat:@"%@ — %@", track.artist, track.album]
        : track.artist;
    self.qualityLabel.text = pm.activeQualityLabel;

    if (pm.isLoading) {
        self.playPauseButton.hidden = YES;
        [self.spinner startAnimating];
    } else {
        [self.spinner stopAnimating];
        self.playPauseButton.hidden = NO;
        [self.playPauseButton setImage:[BCLTheme icon:(pm.isPlaying ? BCLIconPause : BCLIconPlay) size:34] forState:UIControlStateNormal];
    }

    BOOL liked = [[BCLStore sharedStore] isFavorite:track];
    [self.favButton setImage:[BCLTheme icon:(liked ? BCLIconHeartFilled : BCLIconHeart) size:20] forState:UIControlStateNormal];
    self.favButton.tintColor = liked ? [BCLTheme accentColor] : self.controlsPrimary;

    self.shuffleButton.tintColor = pm.isShuffleEnabled ? [BCLTheme accentColor] : self.controlsPrimary;
    self.repeatButton.tintColor = (pm.repeatMode != BCLRepeatModeOff) ? [BCLTheme accentColor] : self.controlsPrimary;

    if (![self.lastTrackId isEqualToString:track.trackId]) {
        self.lastTrackId = track.trackId;
        self.artworkView.image = [BCLTheme artworkPlaceholder];
        __weak typeof(self) weakSelf = self;
        [[BCLImageLoader sharedLoader] loadURL:track.highResArtworkURL completion:^(UIImage *image) {
            if (image && [weakSelf.lastTrackId isEqualToString:track.trackId]) {
                [UIView transitionWithView:weakSelf.artworkView duration:0.25 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
                    weakSelf.artworkView.image = image;
                } completion:nil];
                [weakSelf applyCoverArtTint:image];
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
- (void)handlePrev { [self bounceView:self.prevButton]; [[BCLAudioPlayer sharedPlayer] previousTrack]; }
- (void)handlePlayPause { [self bounceView:self.playPauseButton]; [[BCLAudioPlayer sharedPlayer] togglePlayPause]; }
- (void)handleNext { [self bounceView:self.nextButton]; [[BCLAudioPlayer sharedPlayer] nextTrack]; }
- (void)handleShuffle { [self bounceView:self.shuffleButton]; [[BCLAudioPlayer sharedPlayer] toggleShuffle]; }
- (void)handleRepeat { [self bounceView:self.repeatButton]; [[BCLAudioPlayer sharedPlayer] cycleRepeatMode]; }

- (void)handleFavorite {
    [self bounceView:self.favButton];
    BCLTrack *t = [BCLAudioPlayer sharedPlayer].currentTrack;
    if (t) [[BCLStore sharedStore] toggleFavorite:t];
}

- (void)handleQueue {
    BCLUpNextViewController *upNext = [[BCLUpNextViewController alloc] init];
    upNext.modalPresentationStyle = UIModalPresentationCustom;
    upNext.transitioningDelegate = upNext;
    upNext.sourceArtFrame = self.artworkView.frame;
    upNext.sourceArtImage = self.artworkView.image;
    [self presentViewController:upNext animated:YES completion:nil];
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
    BCLLyricsViewController *lyr = [[BCLLyricsViewController alloc] init];
    lyr.track = track;
    lyr.tintColorBg = self.coverTintColor ?: [BCLTheme backgroundColor];
    lyr.modalPresentationStyle = UIModalPresentationOverFullScreen;
    [self presentViewController:lyr animated:YES completion:nil];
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
