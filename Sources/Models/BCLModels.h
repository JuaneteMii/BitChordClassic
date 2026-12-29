#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

@interface BCLTrack : NSObject <NSCopying>
@property (nonatomic, copy) NSString *trackId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *artist;
@property (nonatomic, copy, nullable) NSString *album;
@property (nonatomic, assign) NSTimeInterval durationSeconds;
@property (nonatomic, copy, nullable) NSString *artworkURLString;
@property (nonatomic, copy) NSString *sourceName;

- (instancetype)initWithDictionary:(NSDictionary *)dict;
- (NSDictionary *)toDictionary;
- (nullable NSURL *)artworkURL;
- (nullable NSURL *)highResArtworkURL;
@end

@interface BCLCollection : NSObject
@property (nonatomic, copy) NSString *browseId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *subtitle;
@property (nonatomic, copy, nullable) NSString *artworkURLString;
@property (nonatomic, copy) NSString *kind; // album, playlist, artist

- (nullable NSURL *)artworkURL;
@end

@interface BCLHomeShelf : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSArray<BCLTrack *> *tracks;
@property (nonatomic, copy) NSArray<BCLCollection *> *collections;
@end

@interface BCLLyricLine : NSObject
@property (nonatomic, assign) NSTimeInterval time;
@property (nonatomic, copy) NSString *text;
@end

@interface BCLResolvedStream : NSObject
@property (nonatomic, strong) NSURL *url;
@property (nonatomic, copy) NSString *qualityLabel;
@property (nonatomic, copy) NSString *sourceName;
@property (nonatomic, assign) BOOL isExternal;
@property (nonatomic, assign) NSTimeInterval durationSeconds;
@property (nonatomic, assign) long long contentLength;
@property (nonatomic, assign) long long initRangeStart;
@property (nonatomic, assign) long long initRangeEnd;
@property (nonatomic, assign) long long indexRangeStart;
@property (nonatomic, assign) long long indexRangeEnd;
@property (nonatomic, assign) NSInteger audioSampleRate;
@property (nonatomic, assign) NSInteger audioChannels;
@property (nonatomic, copy) NSDictionary<NSString *, NSString *> *headers;
@end

NS_ASSUME_NONNULL_END
