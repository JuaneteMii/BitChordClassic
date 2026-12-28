#import "BCLTrackCell.h"
#import "BCLTheme.h"
#import "BCLImageLoader.h"

@interface BCLTrackCell ()
@property (nonatomic, strong) UIImageView *artView;
@property (nonatomic, strong) UILabel *titleLbl;
@property (nonatomic, strong) UILabel *subLbl;
@property (nonatomic, strong, nullable) NSURLSessionDataTask *imgTask;
@end

@implementation BCLTrackCell

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)reuseIdentifier {
    self = [super initWithStyle:style reuseIdentifier:reuseIdentifier];
    if (self) {
        self.backgroundColor = [UIColor clearColor];
        self.artView = [[UIImageView alloc] initWithImage:[BCLTheme artworkPlaceholder]];
        self.artView.translatesAutoresizingMaskIntoConstraints = NO;
        self.artView.contentMode = UIViewContentModeScaleAspectFill;
        self.artView.layer.cornerRadius = 5;
        self.artView.clipsToBounds = YES;

        self.titleLbl = [[UILabel alloc] init];
        self.titleLbl.translatesAutoresizingMaskIntoConstraints = NO;
        self.titleLbl.font = [UIFont systemFontOfSize:15 weight:UIFontWeightMedium];

        self.subLbl = [[UILabel alloc] init];
        self.subLbl.translatesAutoresizingMaskIntoConstraints = NO;
        self.subLbl.font = [UIFont systemFontOfSize:13 weight:UIFontWeightRegular];

        [self.contentView addSubview:self.artView];
        [self.contentView addSubview:self.titleLbl];
        [self.contentView addSubview:self.subLbl];

        NSDictionary *v = @{@"art": self.artView, @"t": self.titleLbl, @"s": self.subLbl};
        [self.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"H:|-15-[art(46)]-12-[t]-15-|" options:0 metrics:nil views:v]];
        [self.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|-7-[art(46)]" options:0 metrics:nil views:v]];
        [self.contentView addConstraints:[NSLayoutConstraint constraintsWithVisualFormat:@"V:|-11-[t]-2-[s]" options:0 metrics:nil views:v]];
        [self.contentView addConstraint:[NSLayoutConstraint constraintWithItem:self.subLbl attribute:NSLayoutAttributeLeading relatedBy:NSLayoutRelationEqual toItem:self.titleLbl attribute:NSLayoutAttributeLeading multiplier:1 constant:0]];
        [self.contentView addConstraint:[NSLayoutConstraint constraintWithItem:self.subLbl attribute:NSLayoutAttributeTrailing relatedBy:NSLayoutRelationEqual toItem:self.titleLbl attribute:NSLayoutAttributeTrailing multiplier:1 constant:0]];
    }
    return self;
}

- (void)prepareForReuse {
    [super prepareForReuse];
    [self.imgTask cancel];
    self.imgTask = nil;
    self.artView.image = [BCLTheme artworkPlaceholder];
}

- (void)configureWithTrack:(BCLTrack *)track isActive:(BOOL)active {
    self.titleLbl.text = track.title;
    self.titleLbl.textColor = active ? [BCLTheme accentColor] : [BCLTheme textPrimary];
    self.subLbl.text = track.artist;
    self.subLbl.textColor = [BCLTheme textSecondary];
    self.artView.image = [BCLTheme artworkPlaceholder];
    __weak typeof(self) weakSelf = self;
    self.imgTask = [[BCLImageLoader sharedLoader] loadURL:track.artworkURL completion:^(UIImage *image) {
        if (image) weakSelf.artView.image = image;
    }];
}

@end
