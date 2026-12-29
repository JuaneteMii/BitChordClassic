#import "BCLLocalAudioProxy.h"
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <unistd.h>

@interface BCLLocalAudioProxy ()
@property (nonatomic, assign) int listenFD;
@property (nonatomic, assign) uint16_t port;
@property (nonatomic, strong) NSMutableDictionary<NSString *, BCLResolvedStream *> *streams;
@property (nonatomic, strong) NSURLSession *session;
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
        _streams = [NSMutableDictionary dictionary];
        _acceptQueue = dispatch_queue_create("app.bitchord.classic.proxy.accept", DISPATCH_QUEUE_SERIAL);
        _clientQueue = dispatch_queue_create("app.bitchord.classic.proxy.client", DISPATCH_QUEUE_CONCURRENT);
        NSURLSessionConfiguration *cfg = [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.timeoutIntervalForRequest = 15;
        cfg.timeoutIntervalForResource = 60;
        _session = [NSURLSession sessionWithConfiguration:cfg];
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
    addr.sin_port = htons(0); // ephemeral port

    if (bind(fd, (struct sockaddr *)&addr, sizeof(addr)) < 0) {
        close(fd);
        return;
    }

    socklen_t len = sizeof(addr);
    if (getsockname(fd, (struct sockaddr *)&addr, &len) == 0) {
        self.port = ntohs(addr.sin_port);
    }

    if (listen(fd, 16) < 0) {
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
    @synchronized (self.streams) {
        if (self.streams.count > 8) {
            [self.streams removeAllObjects];
        }
        self.streams[token] = stream;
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

    // Extract token from /audio/<token>.m4a
    NSString *fileName = [path lastPathComponent];
    NSString *token = [fileName stringByDeletingPathExtension];

    BCLResolvedStream *stream = nil;
    @synchronized (self.streams) {
        stream = self.streams[token];
    }
    if (!stream) {
        const char *notFound = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
        [self sendAll:fd bytes:notFound length:strlen(notFound)];
        return;
    }

    // Parse Range header if present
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
                if (parts.count >= 1 && parts[0].length > 0) {
                    rangeStart = [parts[0] longLongValue];
                }
                if (parts.count >= 2 && parts[1].length > 0) {
                    rangeEnd = [parts[1] longLongValue];
                }
            }
        }
    }

    long long totalLength = stream.contentLength;
    if (totalLength <= 0) {
        totalLength = [self probeContentLengthForStream:stream];
        stream.contentLength = totalLength;
    }
    if (totalLength <= 0) {
        const char *err = "HTTP/1.1 502 Bad Gateway\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
        [self sendAll:fd bytes:err length:strlen(err)];
        return;
    }

    if (!hasRange) {
        rangeStart = 0;
        rangeEnd = totalLength - 1;
    } else if (rangeEnd < 0 || rangeEnd >= totalLength) {
        rangeEnd = totalLength - 1;
    }
    if (rangeStart > rangeEnd) {
        const char *bad = "HTTP/1.1 416 Range Not Satisfiable\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
        [self sendAll:fd bytes:bad length:strlen(bad)];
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
    if ([method isEqualToString:@"HEAD"]) return;

    // Fetch upstream in fast 256 KB chunks with &range= query param (prevents googlevideo 1-min cutoff!)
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

- (long long)probeContentLengthForStream:(BCLResolvedStream *)stream {
    dispatch_semaphore_t sem = dispatch_semaphore_create(0);
    __block long long found = 0;

    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:stream.url];
    [req setValue:@"bytes=0-1" forHTTPHeaderField:@"Range"];
    for (NSString *k in stream.headers) {
        [req setValue:stream.headers[k] forHTTPHeaderField:k];
    }

    [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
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

        [[self.session dataTaskWithRequest:req completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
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
