#import <UIKit/UIKit.h>

@interface BCLNowPlayingViewController : UIViewController <UIViewControllerTransitioningDelegate>
@property (nonatomic, assign) CGRect miniPlayerSourceRect;
@property (nonatomic, weak, nullable) UIView *tabBarSnapshotView;
@property (nonatomic, weak, nullable) UIView *miniPlayerView;
@end
