#import "BCLLocalAudioProxy.h"
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <unistd.h>
#include <math.h>
#include <stdlib.h>

@interface BCLHLSSegment : NSObject
@property (nonatomic, assign) long long startByte;
@property (nonatomic, assign) long long endByte;
@property (nonatomic, assign) double duration;
@property (nonatomic, assign) double startTime;
@end

@implementation BCLHLSSegment
@end

@interface BCLProxySession : NSObject
@property (nonatomic, strong) BCLResolvedStream *stream;
@property (nonatomic, strong, nullable) NSArray<BCLHLSSegment *> *segments;
@property (nonatomic, copy, nullable) NSData *playlistData;
@property (nonatomic, assign) uint8_t freqIdx;
@property (nonatomic, assign) uint8_t chanCfg;
@property (nonatomic, assign) uint32_t defaultSampleSize;
@end

@implementation BCLProxySession
@end

static inline uint16_t bcl_readU16(const uint8_t *p) {
    return (uint16_t)(((uint16_t)p[0] << 8) | (uint16_t)p[1]);
}

static inline uint32_t bcl_readU32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}

static inline uint64_t bcl_readU64(const uint8_t *p) {
    return ((uint64_t)bcl_readU32(p) << 32) | (uint64_t)bcl_readU32(p + 4);
}

static uint8_t bcl_freqIndexForSampleRate(NSInteger sr) {
    switch (sr) {
        case 96000: return 0;
        case 88200: return 1;
        case 64000: return 2;
        case 48000: return 3;
        case 44100: return 4;
        case 32000: return 5;
        case 24000: return 6;
        case 22050: return 7;
        case 16000: return 8;
        case 12000: return 9;
        case 11025: return 10;
        case 8000:  return 11;
        case 7350:  return 12;
        default:    return 4; // 44100 Hz
    }
}

@interface BCLLocalAudioProxy ()
@property (nonatomic, assign) int listenFD;
@property (nonatomic, assign) uint16_t port;
@property (nonatomic, strong) NSMutableDictionary<NSString *, BCLProxySession *> *sessions;
@property (nonatomic, strong) NSMutableArray<NSString *> *sessionOrder;
@property (nonatomic, strong) NSURLSession *urlSession;
@property (nonatomic, strong) dispatch_queue_t acceptQueue;
@property (nonatomic, strong) dispatch_queue_t clientQueue;
@end

@implementation BCLLocalAudioProxy

+ (instancetype)sharedProxy {
    static BCLLocalAudioProxy *inst = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        inst = [[BCLLocalAudioProxy alloc] init];
    });
    return inst;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _listenFD = -1;
        _sessions = [NSMutableDictionary dictionary];
        _sessionOrder = [NSMutableArray array];
        _acceptQueue = dispatch_queue_create("app.bitchord.classic.proxy.accept", DISPATCH_QUEUE_SERIAL);
        _clientQueue = dispatch_queue_create("app.bitchord.classic.proxy.client", DISPATCH_QUEUE_CONCURRENT);
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.timeoutIntervalForRequest = 15;
        cfg.timeoutIntervalForResource = 60;
        cfg.HTTPMaximumConnectionsPerHost = 6;
        _urlSession = [NSURLSession sessionWithConfiguration:cfg];
        [self startServer];
    }
    return self;
}

- (void)startServer {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return;

    int yes = 1;
    setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, sizeof(yes));

    struct sockaddr_in addr;
    memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    addr.sin_port = htons(0);

    if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        close(fd);
        return;
    }

    socklen_t len = sizeof(addr);
    if (getsockname(fd, (struct sockaddr *)&addr, &len) == 0) {
        self.port = ntohs(addr.sin_port);
    }

    if (listen(fd, 24) < 0) {
        close(fd);
        return;
    }

    self.listenFD = fd;
    dispatch_async(self.acceptQueue, ^{
        while (self.listenFD >= 0) {
            struct sockaddr_in clientAddr;
            socklen_t clientLen = sizeof(clientAddr);
            int clientFD = accept(self.listenFD, (struct sockaddr *)&clientAddr, &clientLen);
            if (clientFD < 0) continue;
            int nosig = 1;
            setsockopt(clientFD, SOL_SOCKET, SO_NOSIGPIPE, &nosig, sizeof(nosig));
            dispatch_async(self.clientQueue, ^{
                [self handleClientFD:clientFD];
                close(clientFD);
            });
        }
    });
}

- (nullable NSURL *)proxyURLForStream:(BCLResolvedStream *)stream {
    if (self.port == 0 || !stream.url) return stream.url;
    NSString *token = [[NSUUID UUID] UUIDString];

    BCLProxySession *ps = [[BCLProxySession alloc] init];
    ps.stream = stream;
    ps.freqIdx = bcl_freqIndexForSampleRate(stream.audioSampleRate > 0 ? stream.audioSampleRate : 44100);
    ps.chanCfg = (uint8_t)(stream.audioChannels > 0 ? MIN(stream.audioChannels, 7) : 2);
    ps.defaultSampleSize = 0;

    @synchronized (self.sessions) {
        self.sessions[token] = ps;
        [self.sessionOrder addObject:token];
        while (self.sessionOrder.count > 16) {
            NSString *oldest = self.sessionOrder.firstObject;
            [self.sessionOrder removeObjectAtIndex:0];
            [self.sessions removeObjectForKey:oldest];
        }
    }

    BOOL isDashGoogleVideo = [stream.url.absoluteString containsString:@"googlevideo.com"] &&
                             stream.indexRangeEnd > stream.indexRangeStart;
    if (isDashGoogleVideo) {
        // Native iOS 8+ HLS v3 Packed Audio (ADTS .aac) — eliminates iOS 8 fMP4 1-minute silent cutoff!
        return [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%u/hls/%@/index.m3u8", self.port, token]];
    }
    return [NSURL URLWithString:[NSString stringWithFormat:@"http://127.0.0.1:%u/audio/%@.m4a", self.port, token]];
}

- (BOOL)sendAll:(int)fd bytes:(const void *)buf length:(size_t)len {
    const uint8_t *p = (const uint8_t *)buf;
    size_t sent = 0;
    while (sent < len) {
        ssize_t n = send(fd, p + sent, len - sent, 0);
        if (n <= 0) return NO;
        sent += (size_t)n;
    }
    return YES;
}

- (void)sendHTTPStatus:(int)fd status:(NSString *)status contentType:(NSString *)ct body:(nullable NSData *)body isHead:(BOOL)isHead {
    NSUInteger len = body.length;
    NSString *hdr = [NSString stringWithFormat:
                     @"HTTP/1.1 %@\r\n"
                     @"Content-Type: %@\r\n"
                     @"Content-Length: %lu\r\n"
                     @"Connection: close\r\n\r\n",
                     status, ct, (unsigned long)len];
    NSData *hdrData = [hdr dataUsingEncoding:NSUTF8StringEncoding];
    if (![self sendAll:fd bytes:hdrData.bytes length:hdrData.length]) return;
    if (!isHead && len > 0) {
        [self sendAll:fd bytes:body.bytes length:len];
    }
}

- (void)handleClientFD:(int)fd {
    char reqBuf[4096];
    ssize_t n = recv(fd, reqBuf, sizeof(reqBuf) - 1, 0);
    if (n <= 0) return;
    reqBuf[n] = '\0';

    NSString *reqStr = [NSString stringWithUTF8String:reqBuf];
    NSArray<NSString *> *lines = [reqStr componentsSeparatedByString:@"\r\n"];
    if (lines.count == 0) return;

    NSArray<NSString *> *firstParts = [lines[0] componentsSeparatedByString:@" "];
    if (firstParts.count < 2) return;
    NSString *method = firstParts[0];
    NSString *path = firstParts[1];
    BOOL isHead = [method isEqualToString:@"HEAD"];

    if ([path hasPrefix:@"/hls/"]) {
        [self handleHLSRequestFD:fd path:path isHead:isHead];
        return;
    }

    // Fallback progressive byte-range proxy (/audio/<token>.m4a)
    [self handleProgressiveRequestFD:fd path:path lines:lines isHead:isHead];
}

#pragma mark - iOS 8+ HLS v3 Packed Audio (fMP4 -> ADTS .aac)

- (void)handleHLSRequestFD:(int)fd path:(NSString *)path isHead:(BOOL)isHead {
    // Path format: /hls/<token>/index.m3u8  or  /hls/<token>/seg_<N>.aac
    NSArray<NSString *> *comps = [path componentsSeparatedByString:@"/"];
    if (comps.count < 4) {
        [self sendHTTPStatus:fd status:@"404 Not Found" contentType:@"text/plain" body:nil isHead:isHead];
        return;
    }
    NSString *token = comps[2];
    NSString *leaf = comps[3];

    BCLProxySession *ps = nil;
    @synchronized (self.sessions) {
        ps = self.sessions[token];
    }
    if (!ps) {
        [self sendHTTPStatus:fd status:@"404 Not Found" contentType:@"text/plain" body:nil isHead:isHead];
        return;
    }

    if ([leaf isEqualToString:@"index.m3u8"]) {
        NSData *m3u8 = [self ensureHLSPlaylistForSession:ps token:token];
        if (!m3u8) {
            [self sendHTTPStatus:fd status:@"502 Bad Gateway" contentType:@"text/plain" body:nil isHead:isHead];
            return;
        }
        [self sendHTTPStatus:fd status:@"200 OK" contentType:@"application/vnd.apple.mpegurl" body:m3u8 isHead:isHead];
        return;
    }

    if ([leaf hasPrefix:@"seg_"] && [leaf hasSuffix:@".aac"]) {
        NSString *numStr = [[leaf substringFromIndex:4] stringByDeletingPathExtension];
        NSInteger segIdx = [numStr integerValue];
        if (!ps.segments) {
            [self ensureHLSPlaylistForSession:ps token:token];
        }
        if (segIdx < 0 || segIdx >= (NSInteger)ps.segments.count) {
            [self sendHTTPStatus:fd status:@"404 Not Found" contentType:@"text/plain" body:nil isHead:isHead];
            return;
        }
        BCLHLSSegment *seg = ps.segments[segIdx];
        NSData *aacData = [self fetchAndRemuxSegment:seg session:ps];
        if (!aacData || aacData.length == 0) {
            [self sendHTTPStatus:fd status:@"502 Bad Gateway" contentType:@"text/plain" body:nil isHead:isHead];
            return;
        }
        [self sendHTTPStatus:fd status:@"200 OK" contentType:@"audio/aac" body:aacData isHead:isHead];
        return;
    }

    [self sendHTTPStatus:fd status:@"404 Not Found" contentType:@"text/plain" body:nil isHead:isHead];
}

- (nullable NSData *)ensureHLSPlaylistForSession:(BCLProxySession *)ps token:(NSString *)token {
    @synchronized (ps) {
        if (ps.playlistData) return ps.playlistData;

        BCLResolvedStream *stream = ps.stream;
        // Optionally inspect initRange if sampleRate/channels were missing in JSON
        if ((stream.audioSampleRate <= 0 || stream.audioChannels <= 0) && stream.initRangeEnd > stream.initRangeStart) {
            NSData *initData = [self fetchChunkFromStream:stream start:stream.initRangeStart end:stream.initRangeEnd];
            if (initData.length > 36) {
                [self parseInitBox:initData intoSession:ps];
            }
        }

        NSData *sidxData = [self fetchChunkFromStream:stream start:stream.indexRangeStart end:stream.indexRangeEnd];
        if (sidxData.length < 32) return nil;

        const uint8_t *b = (const uint8_t *)sidxData.bytes;
        NSUInteger len = sidxData.length;
        // Verify 'sidx' FourCC at offset 4..7
        if (b[4] != 's' || b[5] != 'i' || b[6] != 'd' || b[7] != 'x') return nil;

        uint8_t version = b[8];
        uint32_t timescale = bcl_readU32(b + 16);
        if (timescale == 0) return nil;

        long long firstOffset = 0;
        NSUInteger pos = 0;
        if (version == 0) {
            if (len < 32) return nil;
            firstOffset = (long long)bcl_readU32(b + 24);
            pos = 28;
        } else {
            if (len < 40) return nil;
            firstOffset = (long long)bcl_readU64(b + 28);
            pos = 36;
        }
        if (pos + 4 > len) return nil;
        uint16_t refCount = bcl_readU16(b + pos + 2);
        pos += 4;
        if (refCount == 0 || pos + (NSUInteger)refCount * 12 > len) return nil;

        NSMutableArray<BCLHLSSegment *> *segs = [NSMutableArray arrayWithCapacity:refCount];
        long long cursor = stream.indexRangeEnd + 1 + firstOffset;
        double curTime = 0.0;
        double maxDur = 1.0;

        for (uint16_t i = 0; i < refCount; i++) {
            uint32_t w1 = bcl_readU32(b + pos);
            uint32_t dur = bcl_readU32(b + pos + 4);
            pos += 12;
            long long sz = (long long)(w1 & 0x7FFFFFFF);
            double sec = (double)dur / (double)timescale;
            if (sz <= 0 || sec <= 0) continue;

            BCLHLSSegment *seg = [[BCLHLSSegment alloc] init];
            seg.startByte = cursor;
            seg.endByte = cursor + sz - 1;
            seg.duration = sec;
            seg.startTime = curTime;
            [segs addObject:seg];

            cursor += sz;
            curTime += sec;
            if (sec > maxDur) maxDur = sec;
        }
        if (segs.count == 0) return nil;

        NSInteger targetDur = MAX(1, (NSInteger)ceil(maxDur));
        NSMutableString *m3u8 = [NSMutableString string];
        [m3u8 appendString:@"#EXTM3U\n"];
        [m3u8 appendString:@"#EXT-X-VERSION:3\n"];
        [m3u8 appendFormat:@"#EXT-X-TARGETDURATION:%ld\n", (long)targetDur];
        [m3u8 appendString:@"#EXT-X-MEDIA-SEQUENCE:0\n"];
        [m3u8 appendString:@"#EXT-X-PLAYLIST-TYPE:VOD\n"];
        for (NSUInteger i = 0; i < segs.count; i++) {
            BCLHLSSegment *s = segs[i];
            [m3u8 appendFormat:@"#EXTINF:%.3f,\n", s.duration];
            [m3u8 appendFormat:@"/hls/%@/seg_%lu.aac\n", token, (unsigned long)i];
        }
        [m3u8 appendString:@"#EXT-X-ENDLIST\n"];

        ps.segments = segs;
        ps.playlistData = [m3u8 dataUsingEncoding:NSUTF8StringEncoding];
        return ps.playlistData;
    }
}

- (void)parseInitBox:(NSData *)initData intoSession:(BCLProxySession *)ps {
    const uint8_t *b = (const uint8_t *)initData.bytes;
    NSUInteger len = initData.length;
    for (NSUInteger i = 4; i + 36 <= len; i++) {
        if (b[i] == 'm' && b[i+1] == 'p' && b[i+2] == '4' && b[i+3] == 'a') {
            uint16_t ch = bcl_readU16(b + i + 20);
            uint16_t sr = bcl_readU16(b + i + 28);
            if (ch >= 1 && ch <= 7) ps.chanCfg = (uint8_t)ch;
            if (sr >= 7350) ps.freqIdx = bcl_freqIndexForSampleRate(sr);
        } else if (b[i] == 't' && b[i+1] == 'r' && b[i+2] == 'e' && b[i+3] == 'x' && i + 24 <= len) {
            // trex: type(4) + ver/flags(4) + trackID(4) + defSampleDesc(4) + defSampleDur(4) + defSampleSize(4)
            uint32_t defSz = bcl_readU32(b + i + 20);
            if (defSz > 0) ps.defaultSampleSize = defSz;
        }
    }
}

- (nullable NSData *)fetchAndRemuxSegment:(BCLHLSSegment *)seg session:(BCLProxySession *)ps {
    NSData *raw = [self fetchChunkFromStream:ps.stream start:seg.startByte end:seg.endByte];
    if (raw.length < 24) return nil;

    const uint8_t *b = (const uint8_t *)raw.bytes;
    NSUInteger len = raw.length;

    // Emit 73-byte HLS Packed Audio ID3v2.4 timestamp tag + ADTS AAC frames for EVERY (moof, mdat) pair in this segment
    NSMutableData *out = [NSMutableData dataWithCapacity:len + 4096];

    // ID3v2.4 PRIV com.apple.streaming.transportStreamTimestamp (73 bytes total)
    uint8_t id3[73] = {0};
    id3[0] = 'I'; id3[1] = 'D'; id3[2] = '3';
    id3[3] = 0x04; id3[4] = 0x00; id3[5] = 0x00;
    id3[6] = 0x00; id3[7] = 0x00; id3[8] = 0x00; id3[9] = 63;
    id3[10] = 'P'; id3[11] = 'R'; id3[12] = 'I'; id3[13] = 'V';
    id3[14] = 0x00; id3[15] = 0x00; id3[16] = 0x00; id3[17] = 53;
    id3[18] = 0x00; id3[19] = 0x00;
    static const char kOwner[] = "com.apple.streaming.transportStreamTimestamp";
    for (int k = 0; k < 45; k++) {
        id3[20 + k] = (uint8_t)kOwner[k];
    }
    uint64_t pts = ((uint64_t)llround(seg.startTime * 90000.0)) & 0x1FFFFFFFFULL;
    for (int k = 0; k < 8; k++) {
        id3[65 + k] = (uint8_t)((pts >> (56 - k * 8)) & 0xFF);
    }
    [out appendBytes:id3 length:sizeof(id3)];

    uint8_t profile = 1; // AAC-LC (audioObjectType 2 - 1)
    uint8_t freqIdx = ps.freqIdx;
    uint8_t chanCfg = ps.chanCfg;
    uint8_t adts[7];
    NSUInteger emittedFrames = 0;

    uint32_t *pendingSizes = NULL;
    uint32_t pendingCount = 0;

    NSUInteger pos = 0;
    while (pos + 8 <= len) {
        uint64_t boxSize = bcl_readU32(b + pos);
        NSUInteger hdrSize = 8;
        if (boxSize == 1 && pos + 16 <= len) {
            boxSize = bcl_readU64(b + pos + 8);
            hdrSize = 16;
        } else if (boxSize == 0) {
            boxSize = len - pos;
        }
        if (boxSize < hdrSize || pos + boxSize > len) break;

        if (b[pos+4] == 'm' && b[pos+5] == 'o' && b[pos+6] == 'o' && b[pos+7] == 'f') {
            if (pendingSizes) { free(pendingSizes); pendingSizes = NULL; pendingCount = 0; }
            NSUInteger moofStart = pos + hdrSize;
            NSUInteger moofEnd = (NSUInteger)(pos + boxSize);
            uint32_t defaultSampleSize = ps.defaultSampleSize;

            NSUInteger mpos = moofStart;
            while (mpos + 8 <= moofEnd) {
                uint32_t bsz = bcl_readU32(b + mpos);
                if (bsz < 8 || mpos + bsz > moofEnd) break;
                if (b[mpos+4] == 't' && b[mpos+5] == 'r' && b[mpos+6] == 'a' && b[mpos+7] == 'f') {
                    NSUInteger tpos = mpos + 8;
                    NSUInteger tend = mpos + bsz;
                    while (tpos + 8 <= tend) {
                        uint32_t csz = bcl_readU32(b + tpos);
                        if (csz < 8 || tpos + csz > tend) break;
                        if (b[tpos+4] == 't' && b[tpos+5] == 'f' && b[tpos+6] == 'h' && b[tpos+7] == 'd') {
                            if (csz >= 16) {
                                uint32_t tfFlags = ((uint32_t)b[tpos+9] << 16) | ((uint32_t)b[tpos+10] << 8) | (uint32_t)b[tpos+11];
                                NSUInteger fp = tpos + 16;
                                if (tfFlags & 0x000001) fp += 8;
                                if (tfFlags & 0x000002) fp += 4;
                                if (tfFlags & 0x000008) fp += 4;
                                if ((tfFlags & 0x000010) && fp + 4 <= tpos + csz) {
                                    defaultSampleSize = bcl_readU32(b + fp);
                                }
                            }
                        } else if (b[tpos+4] == 't' && b[tpos+5] == 'r' && b[tpos+6] == 'u' && b[tpos+7] == 'n') {
                            if (csz >= 16) {
                                uint32_t trFlags = ((uint32_t)b[tpos+9] << 16) | ((uint32_t)b[tpos+10] << 8) | (uint32_t)b[tpos+11];
                                uint32_t count = bcl_readU32(b + tpos + 12);
                                NSUInteger rp = tpos + 16;
                                if (trFlags & 0x000001) rp += 4;
                                if (trFlags & 0x000004) rp += 4;
                                if (count > 0 && count < 65536) {
                                    uint32_t *resized = (uint32_t *)realloc(pendingSizes, sizeof(uint32_t) * (pendingCount + count));
                                    if (resized) {
                                        pendingSizes = resized;
                                        for (uint32_t i = 0; i < count; i++) {
                                            if (trFlags & 0x000100) rp += 4;
                                            uint32_t ssz = defaultSampleSize;
                                            if (trFlags & 0x000200) {
                                                if (rp + 4 <= tpos + csz) ssz = bcl_readU32(b + rp);
                                                rp += 4;
                                            }
                                            if (trFlags & 0x000400) rp += 4;
                                            if (trFlags & 0x000800) rp += 4;
                                            pendingSizes[pendingCount + i] = ssz;
                                        }
                                        pendingCount += count;
                                    }
                                }
                            }
                        }
                        tpos += csz;
                    }
                }
                mpos += bsz;
            }
        } else if (b[pos+4] == 'm' && b[pos+5] == 'd' && b[pos+6] == 'a' && b[pos+7] == 't') {
            NSUInteger mdatCursor = pos + hdrSize;
            NSUInteger mdatEnd = (NSUInteger)(pos + boxSize);
            if (pendingSizes && pendingCount > 0) {
                for (uint32_t i = 0; i < pendingCount; i++) {
                    uint32_t ssz = pendingSizes[i];
                    if (ssz == 0 || mdatCursor + ssz > mdatEnd) break;
                    uint32_t frameLen = ssz + 7;
                    adts[0] = 0xFF;
                    adts[1] = 0xF1;
                    adts[2] = (uint8_t)(((profile & 0x03) << 6) | ((freqIdx & 0x0F) << 2) | ((chanCfg >> 2) & 0x01));
                    adts[3] = (uint8_t)(((chanCfg & 0x03) << 6) | ((frameLen >> 11) & 0x03));
                    adts[4] = (uint8_t)((frameLen >> 3) & 0xFF);
                    adts[5] = (uint8_t)(((frameLen & 0x07) << 5) | 0x1F);
                    adts[6] = 0xFC;
                    [out appendBytes:adts length:7];
                    [out appendBytes:(b + mdatCursor) length:ssz];
                    mdatCursor += ssz;
                    emittedFrames++;
                }
                free(pendingSizes);
                pendingSizes = NULL;
                pendingCount = 0;
            }
        }
        pos += (NSUInteger)boxSize;
    }

    if (pendingSizes) free(pendingSizes);
    return (emittedFrames > 0) ? out : nil;
}

#pragma mark - Fallback Progressive Byte-Range Proxy

- (void)handleProgressiveRequestFD:(int)fd path:(NSString *)path lines:(NSArray<NSString *> *)lines isHead:(BOOL)isHead {
    NSString *fileName = [path lastPathComponent];
    NSString *token = [fileName stringByDeletingPathExtension];

    BCLProxySession *ps = nil;
    @synchronized (self.sessions) {
        ps = self.sessions[token];
    }
    BCLResolvedStream *stream = ps.stream;
    if (!stream) {
        [self sendHTTPStatus:fd status:@"404 Not Found" contentType:@"text/plain" body:nil isHead:isHead];
        return;
    }

    BOOL hasRange = NO;
    long long rangeStart = 0;
    long long rangeEnd = -1;
    for (NSString *line in lines) {
        if ([[line lowercaseString] hasPrefix:@"range:"]) {
            NSRange eq = [line rangeOfString:@"bytes="];
            if (eq.location != NSNotFound) {
                hasRange = YES;
                NSString *spec = [[line substringFromIndex:NSMaxRange(eq)] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                NSArray<NSString *> *parts = [spec componentsSeparatedByString:@"-"];
                if (parts.count >= 1 && parts[0].length > 0) rangeStart = [parts[0] longLongValue];
                if (parts.count >= 2 && parts[1].length > 0) rangeEnd = [parts[1] longLongValue];
            }
        }
    }

    long long totalLength = stream.contentLength;
    if (totalLength <= 0) {
        totalLength = [self probeContentLengthForStream:stream];
        stream.contentLength = totalLength;
    }
    if (totalLength <= 0) {
        [self sendHTTPStatus:fd status:@"502 Bad Gateway" contentType:@"text/plain" body:nil isHead:isHead];
        return;
    }

    if (!hasRange) {
        rangeStart = 0;
        rangeEnd = totalLength - 1;
    } else if (rangeEnd < 0 || rangeEnd >= totalLength) {
        rangeEnd = totalLength - 1;
    }
    if (rangeStart > rangeEnd) {
        [self sendHTTPStatus:fd status:@"416 Range Not Satisfiable" contentType:@"text/plain" body:nil isHead:isHead];
        return;
    }

    long long contentLen = (rangeEnd - rangeStart) + 1;
    NSString *header;
    if (hasRange) {
        header = [NSString stringWithFormat:
                  @"HTTP/1.1 206 Partial Content\r\n"
                  @"Content-Type: audio/mp4\r\n"
                  @"Accept-Ranges: bytes\r\n"
                  @"Content-Range: bytes %lld-%lld/%lld\r\n"
                  @"Content-Length: %lld\r\n"
                  @"Connection: close\r\n\r\n",
                  rangeStart, rangeEnd, totalLength, contentLen];
    } else {
        header = [NSString stringWithFormat:
                  @"HTTP/1.1 200 OK\r\n"
                  @"Content-Type: audio/mp4\r\n"
                  @"Accept-Ranges: bytes\r\n"
                  @"Content-Length: %lld\r\n"
                  @"Connection: close\r\n\r\n",
                  contentLen];
    }

    NSData *headerData = [header dataUsingEncoding:NSUTF8StringEncoding];
    if (![self sendAll:fd bytes:headerData.bytes length:headerData.length]) return;
    if (isHead) return;

    const long long chunkSize = 256 * 1024;
    long long cursor = rangeStart;
    while (cursor <= rangeEnd) {
        long long chunkEnd = MIN(cursor + chunkSize - 1, rangeEnd);
        NSData *chunk = [self fetchChunkFromStream:stream start:cursor end:chunkEnd];
        if (!chunk || chunk.length == 0) break;
        if (![self sendAll:fd bytes:chunk.bytes length:chunk.length]) break;
        cursor += (long long)chunk.length;
    }
}

#pragma mark - Upstream HTTP Helpers

- (long long)probeContentLengthForStream:(BCLResolvedStream *)stream {
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    __block long long found = 0;

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:stream.url];
    [req setValue:@"bytes=0-1" forHTTPHeaderField:@"Range"];
    for (NSString *k in stream.headers) {
        [req setValue:stream.headers[k] forHTTPHeaderField:k];
    }

    [[self.urlSession dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if ([response isKindOfClass:[NSHTTPURLResponse class]]) {
            NSHTTPURLResponse *http = (NSHTTPURLResponse *)response;
            NSString *cr = http.allHeaderFields[@"Content-Range"] ?: http.allHeaderFields[@"content-range"];
            if (cr) {
                NSRange slash = [cr rangeOfString:@"/"];
                if (slash.location != NSNotFound) {
                    found = [[cr substringFromIndex:slash.location + 1] longLongValue];
                }
            }
            if (found <= 0 && http.expectedContentLength > 2) {
                found = http.expectedContentLength;
            }
        }
        dispatch_semaphore_signal(sem);
    }] resume];

    dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(10 * NSEC_PER_SEC)));
    return found;
}

- (NSURL *)rangedURLForStream:(BCLResolvedStream *)stream start:(long long)start end:(long long)end {
    NSString *abs = stream.url.absoluteString ?: @"";
    if ([abs containsString:@"googlevideo.com"]) {
        NSString *sep = [abs containsString:@"?"] ? @"&" : @"?";
        NSString *ranged = [NSString stringWithFormat:@"%@%@range=%lld-%lld", abs, sep, start, end];
        NSURL *u = [NSURL URLWithString:ranged];
        if (u) return u;
    }
    return stream.url;
}

- (nullable NSData *)fetchChunkFromStream:(BCLResolvedStream *)stream start:(long long)start end:(long long)end {
    BOOL isGoogleVideo = [stream.url.absoluteString containsString:@"googlevideo.com"];
    for (int attempt = 0; attempt < 3; attempt++) {
        dispatch_semaphore_t sem = dispatch_semaphore_create(0);
        __block NSData *result = nil;

        NSURL *reqURL = isGoogleVideo ? [self rangedURLForStream:stream start:start end:end] : stream.url;
        NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:reqURL];
        if (!isGoogleVideo) {
            [req setValue:[NSString stringWithFormat:@"bytes=%lld-%lld", start, end] forHTTPHeaderField:@"Range"];
        }
        for (NSString *k in stream.headers) {
            [req setValue:stream.headers[k] forHTTPHeaderField:k];
        }

        [[self.urlSession dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
            NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 200;
            if (!error && (status == 200 || status == 206) && data.length > 0) {
                result = data;
            }
            dispatch_semaphore_signal(sem);
        }] resume];

        dispatch_semaphore_wait(sem, dispatch_time(DISPATCH_TIME_NOW, (int64_t)(12 * NSEC_PER_SEC)));
        if (result.length > 0) return result;
        usleep(150000);
    }
    return nil;
}

@end
