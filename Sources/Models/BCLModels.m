#import "BCLModels.h"

@implementation BCLTrack

- (instancetype)initWithDictionary:(NSDictionary *)dict {
    self = [super init];
    if (self) {
        _trackId = [dict[@"id"] isKindOfClass:[NSString class]] ? dict[@"id"] : @"";
        _title = [dict[@"title"] isKindOfClass:[NSString class]] ? dict[@"title"] : @"Unknown";
        _artist = [dict[@"artist"] isKindOfClass:[NSString class]] ? dict[@"artist"] : @"Unknown Artist";
        _album = [dict[@"album"] isKindOfClass:[NSString class]] ? dict[@"album"] : nil;
        _durationSeconds = [dict[@"duration"] respondsToSelector:@selector(doubleValue)] ? [dict[@"duration"] doubleValue] : 0;
        _artworkURLString = [dict[@"artwork"] isKindOfClass:[NSString class]] ? dict[@"artwork"] : nil;
        _sourceName = [dict[@"source"] isKindOfClass:[NSString class]] ? dict[@"source"] : @"YouTube Music";
    }
    return self;
}

- (NSDictionary *)toDictionary {
    NSMutableDictionary *d = [NSMutableDictionary dictionary];
    d[@"id"] = self.trackId ?: @"";
    d[@"title"] = self.title ?: @"";
    d[@"artist"] = self.artist ?: @"";
    if (self.album) d[@"album"] = self.album;
    d[@"duration"] = @(self.durationSeconds);
    if (self.artworkURLString) d[@"artwork"] = self.artworkURLString;
    d[@"source"] = self.sourceName ?: @"YouTube Music";
    return [d copy];
}

- (id)copyWithZone:(NSZone *)zone {
    return [[BCLTrack alloc] initWithDictionary:[self toDictionary]];
}

- (nullable NSURL *)artworkURL {
    if (self.artworkURLString.length == 0) return nil;
    return [NSURL URLWithString:self.artworkURLString];
}

- (nullable NSURL *)highResArtworkURL {
    if (self.artworkURLString.length == 0) return nil;
    NSString *s = self.artworkURLString;
    if ([s containsString:@"googleusercontent.com"] || [s containsString:@"ggpht.com"]) {
        NSRange eq = [s rangeOfString:@"=" options:NSBackwardsSearch];
        if (eq.location != NSNotFound) {
            s = [[s substringToIndex:eq.location] stringByAppendingString:@"=w1080-h1080-l90-rj"];
        } else {
            s = [s stringByAppendingString:@"=w1080-h1080-l90-rj"];
        }
    } else if ([s containsString:@"i.ytimg.com"]) {
        NSRange q = [s rangeOfString:@"?"];
        if (q.location != NSNotFound) s = [s substringToIndex:q.location];
        s = [s stringByReplacingOccurrencesOfString:@"/default.jpg" withString:@"/sddefault.jpg"];
        s = [s stringByReplacingOccurrencesOfString:@"/mqdefault.jpg" withString:@"/sddefault.jpg"];
        s = [s stringByReplacingOccurrencesOfString:@"/hqdefault.jpg" withString:@"/sddefault.jpg"];
    }
    return [NSURL URLWithString:s];
}

@end

@implementation BCLCollection

- (nullable NSURL *)artworkURL {
    if (self.artworkURLString.length == 0) return nil;
    return [NSURL URLWithString:self.artworkURLString];
}

@end

@implementation BCLHomeShelf
@end

@implementation BCLLyricLine
@end

@implementation BCLResolvedStream
@end
