#import <UIKit/UIKit.h>
#import "Engine.h"
#import "gecko/BCGecko.h"
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import <dlfcn.h>
#import <sys/mman.h>
#import <sys/types.h>
#import <unistd.h>
#import <string.h>
#import <libkern/OSCacheControl.h>
#import <sys/socket.h>
#import <netdb.h>
#import <arpa/inet.h>
#import <stdio.h>
#import <zlib.h>
#import <stdlib.h>
#import <AVFoundation/AVFoundation.h>
#import <WebKit/WebKit.h>
#import <CoreImage/CoreImage.h>
#import <UserNotifications/UserNotifications.h>
#import <LocalAuthentication/LocalAuthentication.h>
#import <mach/mach.h>
#import <CoreLocation/CoreLocation.h>
#import <Security/Security.h>
#import <sys/sysctl.h>
#import <sys/stat.h>
#import <errno.h>
#import <spawn.h>
#import <sys/wait.h>
#import <CommonCrypto/CommonDigest.h>

static UIColor *BCColor(double r, double g, double b, double a) {
    return [UIColor colorWithRed:r / 255.0 green:g / 255.0 blue:b / 255.0 alpha:a];
}

static NSString *BCKey(NSString *key) { return key ? [@"rf.f." stringByAppendingString:key] : nil; }
static id BCGet(NSString *key) { return key ? [[NSUserDefaults standardUserDefaults] objectForKey:BCKey(key)] : nil; }
static void BCSet(NSString *key, id value) {
    if (!key) return;
    if (value) [[NSUserDefaults standardUserDefaults] setObject:value forKey:BCKey(key)];
    else [[NSUserDefaults standardUserDefaults] removeObjectForKey:BCKey(key)];
}
static BOOL BCBoolDefault(NSString *key, BOOL def) {
    id v = BCGet(key);
    if ([v isKindOfClass:[NSNumber class]]) return [v boolValue];
    if ([v isKindOfClass:[NSString class]])
        return ![v isEqualToString:@"オフ"] && ![v isEqualToString:@"false"]
            && ![v isEqualToString:@"0"];
    return def;
}


static NSArray<NSArray<NSString *> *> *BCDnsProviders(void) {
    return @[
        @[@"cloudflare", @"Cloudflare", @"https://cloudflare-dns.com/dns-query", @"one.one.one.one"],
        @[@"google", @"Google", @"https://dns.google/dns-query", @"dns.google"],
        @[@"quad9", @"Quad9", @"https://dns.quad9.net/dns-query", @"dns.quad9.net"],
        @[@"adguard", @"AdGuard", @"https://dns.adguard-dns.com/dns-query", @"dns.adguard-dns.com"],
        @[@"controld", @"Control D", @"https://freedns.controld.com/p0", @"p0.freedns.controld.com"],
        @[@"mullvad", @"Mullvad", @"https://dns.mullvad.net/dns-query", @"dns.mullvad.net"],
        @[@"nextdns", @"NextDNS", @"https://dns.nextdns.io", @""],
        @[@"custom", @"カスタム", @"", @""],
    ];
}
static NSArray<NSString *> *BCDnsProvider(void) {
    NSString *id = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.dns.provider"] ?: @"cloudflare";
    for (NSArray *provider in BCDnsProviders())
        if ([provider[0] isEqualToString:id]) return provider;
    return BCDnsProviders()[0];
}
static NSString *BCDnsMode(void) {
    return [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.dns.mode"] ?: @"system";
}
static NSString *BCDnsModeName(void) {
    if ([BCDnsMode() isEqualToString:@"doh-first"]) return @"DNS over HTTPS（優先）";
    if ([BCDnsMode() isEqualToString:@"doh-only"]) return @"DNS over HTTPS（のみ）";
    return @"システムDNS";
}
static NSString *BCDohUrl(void) {
    if ([BCDnsProvider()[0] isEqualToString:@"custom"])
        return [[NSUserDefaults standardUserDefaults]
            stringForKey:@"baccus.dns.customUrl"] ?: @"";
    return BCDnsProvider()[2];
}
static NSString *BCSchemeOf(NSString *url) {
    NSRange colon = [url rangeOfString:@":"];
    if (colon.location == NSNotFound || colon.location == 0) return nil;
    NSString *scheme = [url substringToIndex:colon.location];
    NSCharacterSet *allowed = [NSCharacterSet
        characterSetWithCharactersInString:
        @"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789+-"];
    if ([scheme rangeOfCharacterFromSet:allowed.invertedSet].location != NSNotFound)
        return nil;
    unichar first = [scheme characterAtIndex:0];
    if (!((first >= 'a' && first <= 'z') || (first >= 'A' && first <= 'Z')))
        return nil;
    return scheme.lowercaseString;
}
static NSString *BCSchemeAction(NSString *url) {
    NSString *scheme = BCSchemeOf(url);
    if (!scheme) return @"search";
    NSDictionary *map = @{
        @"http": @"engine", @"https": @"engine", @"file": @"engine",
        @"data": @"engine", @"blob": @"engine", @"view-source": @"engine",
        @"about": @"engine", @"resource": @"engine", @"chrome": @"engine",
        @"moz-extension": @"engine", @"jar": @"engine", @"javascript": @"engine",
        @"home": @"engine",
        @"ftp": @"ftp", @"ftps": @"ftp", @"gopher": @"gopher",
        @"ipfs": @"gateway", @"ipns": @"gateway", @"dweb": @"gateway",
        @"urn": @"notice", @"ws": @"notice", @"wss": @"notice",
        @"mid": @"notice", @"cid": @"notice",
    };
    if (map[scheme]) return map[scheme];
    NSString *rest = [url substringFromIndex:scheme.length + 1];
    NSCharacterSet *digits = NSCharacterSet.decimalDigitCharacterSet;
    NSUInteger i = 0;
    while (i < rest.length && [digits characterIsMember:[rest characterAtIndex:i]]) i++;
    if (i > 0 && (i == rest.length || [rest characterAtIndex:i] == '/'))
        return @"search";
    return @"external";
}
static NSString *BCGatewayUrl(NSString *url) {
    NSString *scheme = BCSchemeOf(url);
    NSString *rest = [url substringFromIndex:scheme.length + 1];
    while ([rest hasPrefix:@"/"]) rest = [rest substringFromIndex:1];
    if ([scheme isEqualToString:@"ipfs"])
        return [@"https://ipfs.io/ipfs/" stringByAppendingString:rest];
    if ([scheme isEqualToString:@"ipns"])
        return [@"https://ipfs.io/ipns/" stringByAppendingString:rest];
    if ([scheme isEqualToString:@"dweb"])
        return [@"https://dweb.link/" stringByAppendingString:rest];
    return nil;
}
static BOOL BCIsPdfUrl(NSString *url) {
    NSString *value = url.lowercaseString;
    NSRange query = [value rangeOfString:@"?"];
    if (query.location != NSNotFound) value = [value substringToIndex:query.location];
    NSRange fragment = [value rangeOfString:@"#"];
    if (fragment.location != NSNotFound) value = [value substringToIndex:fragment.location];
    return [value hasSuffix:@".pdf"];
}

static NSArray<NSDictionary *> *BCFeatures(void) {
    static NSArray *cached = nil;
    if (!cached) {
        NSString *path = [[NSBundle mainBundle] pathForResource:@"features" ofType:@"json"];
        NSData *data = path ? [NSData dataWithContentsOfFile:path] : nil;
        id obj = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
        cached = [obj isKindOfClass:[NSArray class]] ? obj : @[];
    }
    return cached;
}

static NSDictionary *BCFeatureForKey(NSString *key);
static id BCFeatureValue(NSDictionary *f);
static void BCMigrateBlurTheme(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults boolForKey:@"baccus.migration.blurThemeStandard"]) return;
    NSString *value = [defaults stringForKey:BCKey(@"blurTheme")];
    if ([value isEqualToString:@"ネオン"]
        || [value isEqualToString:@"ブラー＋ネオン"])
        [defaults setObject:@"標準" forKey:BCKey(@"blurTheme")];
    [defaults setBool:YES forKey:@"baccus.migration.blurThemeStandard"];
}
static void BCRegisterDefaults(void) {
    BCMigrateBlurTheme();
    NSMutableDictionary *defaults = [NSMutableDictionary dictionary];
    defaults[@"baccus.tor.enabled"] = @NO;
    defaults[@"baccus.jit.off"] = @NO;
    defaults[@"baccus.perf.tabUnload"] = @YES;
    defaults[@"baccus.perf.imageLight"] = @NO;
    defaults[@"baccus.perf.cacheLight"] = @NO;
    defaults[@"baccus.dns.mode"] = @"system";
    defaults[@"baccus.dns.provider"] = @"cloudflare";
    defaults[@"baccus.dns.customUrl"] = @"";
    defaults[@"baccus.pdf.scripting"] = @YES;
    defaults[@"baccus.perf.hwaccel"] = @YES;
    defaults[@"baccus.sync.enabled"] = @NO;
    defaults[@"baccus.password.autofill"] = @YES;
    defaults[@"baccus.password.biometric"] = @YES;
    defaults[@"baccus.compat.enabled"] = @YES;
    defaults[@"baccus.update.mode"] = @"manual";
    defaults[@"baccus.update.notify"] = @NO;
    [[NSUserDefaults standardUserDefaults] registerDefaults:defaults];
    if (![[NSUserDefaults standardUserDefaults]
            objectForKey:@"baccus.desktop.enabled"]
        && [BCFeatureValue(BCFeatureForKey(@"desktopSite")) boolValue])
        [[NSUserDefaults standardUserDefaults] setBool:YES
            forKey:@"baccus.desktop.enabled"];
    if (![[NSUserDefaults standardUserDefaults]
            stringForKey:@"baccus.search.engine"].length) {
        NSString *engine = BCFeatureValue(BCFeatureForKey(@"searchEngine"));
        if (engine.length)
            [[NSUserDefaults standardUserDefaults] setObject:engine
                forKey:@"baccus.search.engine"];
    }
}

static NSDictionary *BCFeatureForKey(NSString *key) {
    static NSDictionary *index = nil;
    if (!index) {
        NSMutableDictionary *built = [NSMutableDictionary dictionary];
        for (NSDictionary *f in BCFeatures())
            if (f[@"key"]) built[f[@"key"]] = f;
        index = built;
    }
    return key ? index[key] : nil;
}
static id BCFeatureValue(NSDictionary *f) {
    if (!f) return nil;
    id value = BCGet(f[@"key"]);
    NSString *type = f[@"type"] ?: @"b";
    if ([type isEqualToString:@"b"]) {
        if ([value isKindOfClass:[NSNumber class]]) return value;
        if ([value isKindOfClass:[NSString class]])
            return @((BOOL)(![value isEqualToString:@"オフ"]
                     && ![value isEqualToString:@"false"]
                     && ![value isEqualToString:@"0"]));
        return f[@"default"] ?: @NO;
    }
    if ([type isEqualToString:@"s"]) {
        if ([value isKindOfClass:[NSNumber class]]) return value;
        if ([value isKindOfClass:[NSString class]]) return @([value doubleValue]);
        return f[@"default"] ?: @0;
    }
    if ([type isEqualToString:@"c"]) {
        NSArray *options = f[@"options"] ?: @[];
        if ([value isKindOfClass:[NSString class]]
            && [options containsObject:value]) return value;
        return f[@"default"] ?: options.firstObject ?: @"";
    }
    return value ?: f[@"default"];
}
static BOOL BCFeatureIsDefault(NSDictionary *f) {
    id value = BCFeatureValue(f);
    id def = f[@"default"];
    if ([f[@"type"] isEqualToString:@"s"])
        return fabs([value doubleValue] - [def doubleValue]) < 0.0001;
    return value == def || [value isEqual:def];
}
static NSString *BCJSEscape(NSString *value) {
    return [[value ?: @""
        stringByReplacingOccurrencesOfString:@"\\" withString:@"\\\\"]
        stringByReplacingOccurrencesOfString:@"'" withString:@"\\'"];
}
static NSString *BCDarkPageCss(NSString *value) {
    if ([value isEqualToString:@"セピア"])
        return @"html{filter:sepia(0.65) contrast(0.95);background:#f4ecd8}";
    if ([value isEqualToString:@"ダーク"])
        return @"html{filter:invert(1) hue-rotate(180deg);background:#111}"
            @"img,video,canvas{filter:invert(1) hue-rotate(180deg)}";
    if ([value isEqualToString:@"色反転"])
        return @"html{filter:invert(1);background:#000}"
            @"img,video,canvas{filter:invert(1)}";
    if ([value isEqualToString:@"モノクロ"]) return @"html{filter:grayscale(1)}";
    return @"";
}
static NSString *BCFeatureRuntimeJS(void) {
    static NSString *cached = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *path = [[NSBundle mainBundle].bundlePath
            stringByAppendingPathComponent:@"baccus-features.js"];
        cached = [NSString stringWithContentsOfFile:path
            encoding:NSUTF8StringEncoding error:nil] ?: @"";
    });
    return cached;
}
static NSString *BCFeatureConfigJSON(void) {
    NSMutableDictionary *config = [NSMutableDictionary dictionary];
    for (NSDictionary *f in BCFeatures()) {
        if ([f[@"type"] isEqualToString:@"a"] || !f[@"key"]) continue;
        id value = BCFeatureValue(f);
        if (value) config[f[@"key"]] = value;
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:config
        options:0 error:nil];
    return data ? [[NSString alloc] initWithData:data
        encoding:NSUTF8StringEncoding] : @"{}";
}
static NSString *BCFeatureInjectionJS(void) {
    NSString *runtime = BCFeatureRuntimeJS();
    if (!runtime.length) {
        NSMutableString *js = [NSMutableString stringWithString:
            @"(function(){var root=document.documentElement;"];
        for (NSDictionary *f in BCFeatures()) {
            if ([f[@"type"] isEqualToString:@"a"]
                || BCFeatureIsDefault(f)) continue;
            [js appendFormat:@"root.dataset.baccus_%@='%@';", f[@"key"],
                BCJSEscape([NSString stringWithFormat:@"%@",
                    BCFeatureValue(f) ?: @""])];
        }
        [js appendString:@"})();"];
        return js;
    }
    return [NSString stringWithFormat:
        @"window.__baccusFeatureConfig=%@;\n%@", BCFeatureConfigJSON(), runtime];
}
static void BCInjectFeatures(BCEngineSession *session) {
    if (!session) return;
    if (!BCFeatureRuntimeJS().length) {
        [session evaluateJavaScript:BCFeatureInjectionJS() completion:nil];
        return;
    }
    NSString *config = BCFeatureConfigJSON();
    NSString *probe = [NSString stringWithFormat:
        @"window.__baccusFeatureConfig=%@;"
        @"(function(){if(window.__baccusFeaturesLoaded"
        @"&&window.__baccusFeaturesRefresh){"
        @"window.__baccusFeaturesRefresh();return true;}return false;})()",
        config];
    [session evaluateJavaScript:probe
        completion:^(id result, NSError *error) {
            if ([result isKindOfClass:[NSNumber class]]
                && [result boolValue]) return;
            NSString *full = [NSString stringWithFormat:
                @"window.__baccusFeatureConfig=%@;\n%@",
                config, BCFeatureRuntimeJS()];
            [session evaluateJavaScript:full completion:nil];
        }];
}
static void BCClearWebsiteData(BOOL all, void (^done)(void)) {
    [[BCEngineRuntime shared] clearWebsiteDataAll:all
        completion:^(BOOL cleared) {
            if (done) dispatch_async(dispatch_get_main_queue(), done);
        }];
}

static NSString *BCEntitlementUncached(NSString *key);
static NSString *BCEntitlement(NSString *key) {
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary dictionary]; });
    if (cache[key]) return cache[key];
    NSString *result = nil;
    @try { result = BCEntitlementUncached(key); }
    @catch (NSException *e) { result = @"判定できない"; }
    cache[key] = result ?: @"判定できない";
    return cache[key];
}
static NSString *BCEntitlementUncached(NSString *key) {
    void *sec = dlopen("/System/Library/Frameworks/Security.framework/Security", RTLD_NOW);
    if (!sec) return @"判定できない";
    typedef CFTypeRef (*CreateFn)(CFAllocatorRef);
    typedef CFTypeRef (*CopyFn)(CFTypeRef, CFStringRef, CFErrorRef *);
    CreateFn create = (CreateFn)dlsym(sec, "SecTaskCreateFromSelf");
    CopyFn copy = (CopyFn)dlsym(sec, "SecTaskCopyValueForEntitlement");
    if (!create || !copy) return @"判定できない";
    CFTypeRef task = create(kCFAllocatorDefault);
    if (!task) return @"判定できない";
    CFTypeRef value = copy(task, (__bridge CFStringRef)key, NULL);
    CFRelease(task);
    if (!value) return @"なし";
    NSString *result = nil;
    if (CFGetTypeID(value) == CFBooleanGetTypeID())
        result = CFBooleanGetValue((CFBooleanRef)value) ? @"あり (true)" : @"あり (false)";
    else
        result = [NSString stringWithFormat:@"%@", (__bridge id)value];
    CFRelease(value);
    return result;
}

static NSString *BCCodeSignFlags(void) {
    typedef int (*CsopsFn)(pid_t, unsigned int, void *, size_t);
    CsopsFn csopsFn = (CsopsFn)dlsym(RTLD_DEFAULT, "csops");
    if (!csopsFn) return @"判定できない";
    uint32_t flags = 0;
    if (csopsFn(getpid(), 0, &flags, sizeof(flags)) != 0) return @"判定できない";
    NSMutableArray *parts = [NSMutableArray arrayWithObject:[NSString stringWithFormat:@"0x%08x", flags]];
    if (flags & 0x00000002) [parts addObject:@"adhoc"];
    if (flags & 0x00000004) [parts addObject:@"get-task-allow"];
    if (flags & 0x00010000) [parts addObject:@"runtime"];
    if (flags & 0x10000000) [parts addObject:@"debugged"];
    if (flags & 0x20000000) [parts addObject:@"signed"];
    return [parts componentsJoinedByString:@" / "];
}

static BOOL BCTorEnabled(void);
static int BCConnectDirect(NSString *host, int port);
static int BCConnectHost(NSString *host, int port) {
    BOOL local = [host isEqualToString:@"127.0.0.1"]
        || [host isEqualToString:@"localhost"]
        || [host isEqualToString:@"::1"];
    if (!BCTorEnabled() || local) return BCConnectDirect(host, port);
    int fd = BCConnectDirect(@"127.0.0.1", 9050);
    if (fd < 0) return -1;
    unsigned char greeting[3] = {0x05, 0x01, 0x00};
    if (write(fd, greeting, 3) != 3) { close(fd); return -1; }
    unsigned char reply[2];
    if (read(fd, reply, 2) != 2 || reply[0] != 0x05 || reply[1] != 0x00) {
        close(fd);
        return -1;
    }
    NSData *hostData = [host dataUsingEncoding:NSUTF8StringEncoding];
    if (!hostData.length || hostData.length > 255) {
        close(fd);
        return -1;
    }
    NSMutableData *request = [NSMutableData data];
    unsigned char head[4] = {0x05, 0x01, 0x00, 0x03};
    [request appendBytes:head length:4];
    unsigned char len = (unsigned char)hostData.length;
    [request appendBytes:&len length:1];
    [request appendData:hostData];
    unsigned char portBytes[2] = {(unsigned char)(port >> 8),
        (unsigned char)(port & 0xff)};
    [request appendBytes:portBytes length:2];
    if (write(fd, request.bytes, request.length)
            != (ssize_t)request.length) {
        close(fd);
        return -1;
    }
    unsigned char response[4];
    if (read(fd, response, 4) != 4 || response[0] != 0x05
        || response[1] != 0x00) {
        close(fd);
        return -1;
    }
    int skip = 0;
    if (response[3] == 0x01) skip = 4;
    else if (response[3] == 0x04) skip = 16;
    else if (response[3] == 0x03) {
        unsigned char domainLen = 0;
        if (read(fd, &domainLen, 1) != 1) { close(fd); return -1; }
        skip = domainLen;
    } else { close(fd); return -1; }
    unsigned char buffer[256];
    int remaining = skip + 2;
    while (remaining > 0) {
        ssize_t got = read(fd, buffer,
            MIN((int)sizeof(buffer), remaining));
        if (got <= 0) { close(fd); return -1; }
        remaining -= (int)got;
    }
    return fd;
}
static int BCConnectDirect(NSString *host, int port) {
    struct addrinfo hints;
    memset(&hints, 0, sizeof(hints));
    hints.ai_socktype = SOCK_STREAM;
    hints.ai_family = AF_UNSPEC;
    struct addrinfo *result = NULL;
    NSString *service = [NSString stringWithFormat:@"%d", port];
    if (getaddrinfo(host.UTF8String, service.UTF8String, &hints, &result) != 0)
        return -1;
    int fd = -1;
    for (struct addrinfo *ai = result; ai; ai = ai->ai_next) {
        fd = socket(ai->ai_family, ai->ai_socktype, ai->ai_protocol);
        if (fd < 0) continue;
        struct timeval timeout;
        timeout.tv_sec = 20;
        timeout.tv_usec = 0;
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
        if (connect(fd, ai->ai_addr, ai->ai_addrlen) == 0) break;
        close(fd);
        fd = -1;
    }
    freeaddrinfo(result);
    return fd;
}
static NSString *BCReadLineFd(FILE *file) {
    char buffer[8192];
    if (!fgets(buffer, sizeof(buffer), file)) return nil;
    return [[NSString stringWithUTF8String:buffer]
        stringByTrimmingCharactersInSet:
            [NSCharacterSet characterSetWithCharactersInString:@"\r\n"]];
}
static NSString *BCFtpReply(FILE *file, int *code) {
    NSString *line = BCReadLineFd(file);
    if (!line) {
        if (code) *code = 0;
        return @"";
    }
    NSMutableString *reply = [NSMutableString stringWithString:line];
    if (line.length >= 4 && [line characterAtIndex:3] == '-') {
        NSString *prefix = [line substringToIndex:3];
        while ((line = BCReadLineFd(file))) {
            [reply appendFormat:@"\n%@", line];
            if (line.length >= 4 && [line hasPrefix:prefix] &&
                [line characterAtIndex:3] == ' ') break;
        }
    }
    if (code) *code = reply.length >= 3 ? [reply substringToIndex:3].intValue : 0;
    return reply;
}
static NSString *BCFtpCommand(FILE *file, NSString *command, int *code) {
    NSString *line = [command stringByAppendingString:@"\r\n"];
    fwrite(line.UTF8String, 1, strlen(line.UTF8String), file);
    fflush(file);
    return BCFtpReply(file, code);
}
static int BCFtpDataFd(FILE *file, NSString *host) {
    int code = 0;
    NSString *reply = BCFtpCommand(file, @"EPSV", &code);
    if (code == 229) {
        NSRange open = [reply rangeOfString:@"("];
        NSRange closeRange = [reply rangeOfString:@")"];
        if (open.location != NSNotFound
            && closeRange.location > open.location) {
            NSString *inside = [reply substringWithRange:
                NSMakeRange(open.location + 1,
                    closeRange.location - open.location - 1)];
            NSArray *parts = [inside componentsSeparatedByString:@"|"];
            if (parts.count >= 4) {
                int dataPort = [parts[3] intValue];
                if (dataPort > 0) {
                    int fd = BCConnectHost(host, dataPort);
                    if (fd >= 0) return fd;
                }
            }
        }
    }
    reply = BCFtpCommand(file, @"PASV", &code);
    if (code != 227) return -1;
    NSRange open = [reply rangeOfString:@"("];
    NSRange closeRange = [reply rangeOfString:@")"];
    if (open.location == NSNotFound || closeRange.location <= open.location)
        return -1;
    NSString *inside = [reply substringWithRange:
        NSMakeRange(open.location + 1,
            closeRange.location - open.location - 1)];
    NSArray *parts = [inside componentsSeparatedByString:@","];
    if (parts.count != 6) return -1;
    int dataPort = [parts[4] intValue] * 256 + [parts[5] intValue];
    if (dataPort <= 0) return -1;
    NSString *dataHost = BCTorEnabled() ? host
        : [NSString stringWithFormat:@"%@.%@.%@.%@",
            [parts[0] stringByTrimmingCharactersInSet:
                NSCharacterSet.whitespaceCharacterSet],
            parts[1], parts[2], parts[3]];
    return BCConnectHost(dataHost, dataPort);
}
static NSData *BCReadAllFd(int fd, long limit) {
    NSMutableData *data = [NSMutableData data];
    char buffer[65536];
    ssize_t readBytes;
    while ((readBytes = read(fd, buffer, sizeof(buffer))) > 0) {
        [data appendBytes:buffer length:(NSUInteger)readBytes];
        if (limit > 0 && (long)data.length > limit) break;
    }
    return data;
}
static NSString *BCDownloadDir(void) {
    NSString *docs = BCAppDocumentsDir();
    NSString *dir = [docs stringByAppendingPathComponent:@"Download"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}
static NSString *BCUniquePath(NSString *dir, NSString *name) {
    NSString *safe = [name stringByReplacingOccurrencesOfString:@"/" withString:@"_"];
    if (!safe.length) safe = @"download";
    NSString *path = [dir stringByAppendingPathComponent:safe];
    int index = 1;
    while ([[NSFileManager defaultManager] fileExistsAtPath:path]) {
        NSString *base = safe.stringByDeletingPathExtension;
        NSString *ext = safe.pathExtension;
        NSString *next = ext.length
            ? [NSString stringWithFormat:@"%@ (%d).%@", base, index, ext]
            : [NSString stringWithFormat:@"%@ (%d)", safe, index];
        path = [dir stringByAppendingPathComponent:next];
        index++;
    }
    return path;
}
static NSArray<NSString *> *BCSplitMax(NSString *line, int maxParts) {
    NSMutableArray *parts = [NSMutableArray array];
    NSScanner *scanner = [NSScanner scannerWithString:line];
    scanner.charactersToBeSkipped = NSCharacterSet.whitespaceCharacterSet;
    while (!scanner.isAtEnd && (int)parts.count < maxParts - 1) {
        NSString *part = nil;
        if (![scanner scanUpToCharactersFromSet:
                NSCharacterSet.whitespaceCharacterSet intoString:&part]) break;
        [parts addObject:part];
    }
    if (!scanner.isAtEnd) {
        NSString *rest = [[line substringFromIndex:scanner.scanLocation]
            stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        if (rest.length) [parts addObject:rest];
    }
    return parts;
}
static NSDictionary *BCFtpFetch(NSString *urlString) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url.host.length)
        return @{@"error": @"URLの形式が正しくありません"};
    if ([url.scheme.lowercaseString isEqualToString:@"ftps"])
        return @{@"error": @"iOS版ではFTPSに未対応です。外部アプリで開いてください"};
    int port = url.port ? url.port.intValue : 21;
    int fd = BCConnectHost(url.host, port);
    if (fd < 0) return @{@"error": @"接続できませんでした"};
    FILE *file = fdopen(fd, "r+");
    if (!file) {
        close(fd);
        return @{@"error": @"接続できませんでした"};
    }
    NSDictionary *result = nil;
    int code = 0;
    BCFtpReply(file, &code);
    if (code != 220) {
        result = @{@"error": @"FTPサーバーに接続できませんでした"};
    } else {
        NSString *user = url.user.length
            ? (url.user.stringByRemovingPercentEncoding ?: url.user)
            : @"anonymous";
        BCFtpCommand(file, [@"USER " stringByAppendingString:user], &code);
        if (code == 331) {
            NSString *password = url.password.length
                ? (url.password.stringByRemovingPercentEncoding
                    ?: url.password)
                : @"baccus@example.com";
            BCFtpCommand(file, [@"PASS " stringByAppendingString:password], &code);
        }
        if (code != 230) {
            result = @{@"error": @"FTPログインに失敗しました"};
        } else {
            BCFtpCommand(file, @"OPTS UTF8 ON", &code);
            BCFtpCommand(file, @"TYPE I", &code);
            NSString *path = url.path.length ? url.path : @"/";
            path = path.stringByRemovingPercentEncoding ?: path;
            BOOL directory = [path hasSuffix:@"/"];
            if (!directory) {
                BCFtpCommand(file, [@"CWD " stringByAppendingString:path], &code);
                directory = code == 250;
                if (directory) path = [path stringByAppendingString:@"/"];
            } else if (![path isEqualToString:@"/"]) {
                BCFtpCommand(file, [@"CWD " stringByAppendingString:path], &code);
                if (code != 250)
                    result = @{@"error": @"フォルダを開けませんでした"};
            }
            if (!result && directory) {
                NSArray *lines = nil;
                for (NSString *command in @[@"MLSD", @"LIST"]) {
                    int dataFd = BCFtpDataFd(file, url.host);
                    if (dataFd < 0) continue;
                    BCFtpCommand(file, command, &code);
                    if (code != 150 && code != 125) {
                        close(dataFd);
                        continue;
                    }
                    NSData *data = BCReadAllFd(dataFd, 32 * 1024 * 1024);
                    close(dataFd);
                    BCFtpReply(file, &code);
                    NSString *text = [[NSString alloc] initWithData:data
                        encoding:NSUTF8StringEncoding] ?: @"";
                    NSMutableArray *parsed = [NSMutableArray array];
                    for (NSString *line in [text componentsSeparatedByCharactersInSet:
                            [NSCharacterSet characterSetWithCharactersInString:@"\r\n"]]) {
                        if (!line.length) continue;
                        NSString *name = nil;
                        BOOL isDir = NO;
                        NSString *detail = @"";
                        if ([command isEqualToString:@"MLSD"]) {
                            NSRange marker = [line rangeOfString:@"; "];
                            if (marker.location == NSNotFound) continue;
                            NSString *facts = [[line substringToIndex:marker.location]
                                lowercaseString];
                            if ([facts containsString:@"type=cdir"] ||
                                [facts containsString:@"type=pdir"]) continue;
                            name = [line substringFromIndex:marker.location + 2];
                            isDir = [facts containsString:@"type=dir"];
                            detail = facts;
                        } else if (line.length > 10 &&
                                   [@"dl-" containsString:[line substringToIndex:1]]) {
                            NSArray *parts = BCSplitMax(line, 9);
                            if (parts.count != 9) continue;
                            name = parts[8];
                            NSRange arrow = [name rangeOfString:@" -> "];
                            if (arrow.location != NSNotFound)
                                name = [name substringToIndex:arrow.location];
                            isDir = [line hasPrefix:@"d"];
                            detail = [NSString stringWithFormat:@"%@ %@ %@ %@",
                                parts[4], parts[5], parts[6], parts[7]];
                        } else {
                            NSArray *parts = BCSplitMax(line, 4);
                            if (parts.count != 4) continue;
                            name = parts[3];
                            isDir = [parts[2] caseInsensitiveCompare:@"<DIR>"]
                                == NSOrderedSame;
                            detail = [NSString stringWithFormat:@"%@ %@ %@",
                                parts[2], parts[0], parts[1]];
                        }
                        if (!name.length || [name isEqualToString:@"."] ||
                            [name isEqualToString:@".."]) continue;
                        NSString *child = [path stringByAppendingFormat:@"%@%@",
                            name, isDir ? @"/" : @""];
                        NSString *encoded = [child
                            stringByAddingPercentEncodingWithAllowedCharacters:
                                NSCharacterSet.URLPathAllowedCharacterSet];
                        NSMutableString *target = [NSMutableString
                            stringWithFormat:@"ftp://"];
                        if (url.user.length) {
                            [target appendString:url.user];
                            if (url.password.length)
                                [target appendFormat:@":%@", url.password];
                            [target appendString:@"@"];
                        }
                        [target appendString:url.host];
                        if (port != 21) [target appendFormat:@":%d", port];
                        [target appendString:encoded];
                        [parsed addObject:@{
                            @"title": name, @"detail": detail,
                            @"target": target, @"kind": @"remote",
                        }];
                    }
                    if (![path isEqualToString:@"/"]) {
                        NSString *trimmed = [path hasSuffix:@"/"]
                            ? [path substringToIndex:path.length - 1] : path;
                        NSString *parent = [trimmed
                            stringByDeletingLastPathComponent];
                        if (!parent.length) parent = @"/";
                        if (![parent hasSuffix:@"/"])
                            parent = [parent stringByAppendingString:@"/"];
                        NSString *encodedParent = [parent
                            stringByAddingPercentEncodingWithAllowedCharacters:
                                NSCharacterSet.URLPathAllowedCharacterSet];
                        NSMutableString *target = [NSMutableString
                            stringWithString:@"ftp://"];
                        if (url.user.length) {
                            [target appendString:url.user];
                            if (url.password.length)
                                [target appendFormat:@":%@", url.password];
                            [target appendString:@"@"];
                        }
                        [target appendString:url.host];
                        if (port != 21)
                            [target appendFormat:@":%d", port];
                        [target appendString:encodedParent];
                        [parsed insertObject:@{
                            @"title": @"..", @"detail": @"上のフォルダ",
                            @"target": target, @"kind": @"remote",
                        } atIndex:0];
                    }
                    lines = parsed;
                    break;
                }
                result = lines ? @{@"entries": lines}
                               : @{@"error": @"一覧を取得できませんでした"};
            } else if (!result) {
                int dataFd = BCFtpDataFd(file, url.host);
                if (dataFd < 0) {
                    result = @{@"error": @"データ接続を開けませんでした"};
                } else {
                    BCFtpCommand(file, [@"RETR " stringByAppendingString:path], &code);
                    if (code != 150 && code != 125) {
                        close(dataFd);
                        result = @{@"error": @"ダウンロードできませんでした"};
                    } else {
                        NSString *name = path.lastPathComponent;
                        NSString *dest = BCUniquePath(BCDownloadDir(), name);
                        FILE *out = fopen(dest.UTF8String, "wb");
                        char buffer[65536];
                        ssize_t readBytes;
                        while ((readBytes = read(dataFd, buffer, sizeof(buffer))) > 0)
                            if (out) fwrite(buffer, 1, (size_t)readBytes, out);
                        if (out) fclose(out);
                        close(dataFd);
                        BCFtpReply(file, &code);
                        result = @{@"file": dest};
                    }
                }
            }
        }
    }
    BCFtpCommand(file, @"QUIT", &code);
    fclose(file);
    return result ?: @{@"error": @"開けませんでした"};
}
static NSDictionary *BCGopherFetch(NSString *urlString) {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url.host.length)
        return @{@"error": @"URLの形式が正しくありません"};
    int port = url.port ? url.port.intValue : 70;
    NSString *path = url.path ?: @"";
    unichar type = '1';
    NSString *selector = @"";
    if (path.length > 1) {
        type = [path characterAtIndex:1];
        selector = [path substringFromIndex:2];
        selector = selector.stringByRemovingPercentEncoding ?: selector;
    }
    NSString *query = nil;
    for (NSURLQueryItem *item in
            [NSURLComponents componentsWithString:urlString].queryItems) {
        if ([item.name isEqualToString:@"q"]) query = item.value;
    }
    if (type == '7' && !query.length)
        return @{@"search": @YES, @"selector": selector};
    int fd = BCConnectHost(url.host, port);
    if (fd < 0) return @{@"error": @"接続できませんでした"};
    NSString *request = selector;
    if (type == '7' && query.length)
        request = [NSString stringWithFormat:@"%@\t%@", selector, query];
    NSString *line = [request stringByAppendingString:@"\r\n"];
    write(fd, line.UTF8String, strlen(line.UTF8String));
    BOOL binary = [@"9gIspd;" containsString:
        [NSString stringWithCharacters:&type length:1]];
    NSDictionary *result = nil;
    if (binary) {
        NSString *name = selector.lastPathComponent;
        if (!name.length) name = @"gopher-download";
        NSString *dest = BCUniquePath(BCDownloadDir(), name);
        FILE *out = fopen(dest.UTF8String, "wb");
        char buffer[65536];
        ssize_t readBytes;
        while ((readBytes = read(fd, buffer, sizeof(buffer))) > 0)
            if (out) fwrite(buffer, 1, (size_t)readBytes, out);
        if (out) fclose(out);
        result = @{@"file": dest};
    } else {
        NSData *data = BCReadAllFd(fd, 32 * 1024 * 1024);
        NSString *text = [[NSString alloc] initWithData:data
            encoding:NSUTF8StringEncoding] ?: @"";
        if (type == '0') {
            result = @{@"text": text};
        } else {
            NSMutableArray *entries = [NSMutableArray array];
            for (NSString *menuLine in [text componentsSeparatedByCharactersInSet:
                    [NSCharacterSet characterSetWithCharactersInString:@"\r\n"]]) {
                if (!menuLine.length || [menuLine isEqualToString:@"."]) continue;
                unichar entryType = [menuLine characterAtIndex:0];
                NSArray *parts = [[menuLine substringFromIndex:1]
                    componentsSeparatedByString:@"\t"];
                NSString *display = parts.count ? parts[0] : @"";
                if (entryType == 'i' || entryType == '3' || parts.count < 4) {
                    [entries addObject:@{
                        @"title": display, @"detail": @"",
                        @"target": @"", @"kind": @"info",
                    }];
                    continue;
                }
                NSString *targetSelector = parts[1];
                NSString *targetHost = parts[2];
                int targetPort = [parts[3] intValue] ?: 70;
                NSString *target = nil;
                NSString *kind = @"remote";
                if (entryType == 'h' && [targetSelector hasPrefix:@"URL:"]) {
                    target = [targetSelector substringFromIndex:4];
                    kind = @"web";
                } else {
                    NSString *encoded = [targetSelector
                        stringByAddingPercentEncodingWithAllowedCharacters:
                            NSCharacterSet.URLPathAllowedCharacterSet];
                    target = [NSString stringWithFormat:@"gopher://%@%@/%C%@%@",
                        targetHost,
                        targetPort != 70
                            ? [NSString stringWithFormat:@":%d", targetPort] : @"",
                        entryType,
                        targetSelector.length &&
                            ![targetSelector hasPrefix:@"/"] ? @"/" : @"",
                        encoded];
                }
                [entries addObject:@{
                    @"title": display.length ? display : target,
                    @"detail": [NSString stringWithFormat:@"%C ・ %@",
                        entryType, targetHost],
                    @"target": target, @"kind": kind,
                }];
            }
            result = @{@"entries": entries};
        }
    }
    close(fd);
    return result;
}


int minherit(void *addr, size_t len, int inherit) {
    (void)addr; (void)len; (void)inherit;
    return 0;
}

typedef struct tor_main_configuration_t tor_main_configuration_t;
extern tor_main_configuration_t *tor_main_configuration_new(void);
extern int tor_main_configuration_set_command_line(
    tor_main_configuration_t *cfg, int argc, char *argv[]);
extern void tor_main_configuration_free(tor_main_configuration_t *cfg);
extern int tor_run_main(const tor_main_configuration_t *cfg);
extern const char *tor_api_get_provider_version(void);

static BOOL BCTorStarted = NO;
static NSString *BCTorStatus = nil;

static void BCTorSetStatus(NSString *status) {
    BCTorStatus = [status copy];
    [[NSUserDefaults standardUserDefaults] setObject:status
        forKey:@"baccus.tor.status"];
}

static NSString *BCTorStatusText(void) {
    return [BCTorStatus isEqualToString:@"接続済み"] ? @"接続済み" : @"未接続";
}
static NSURLSession *BCTorSession(void) {
    static NSURLSession *session = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *cfg =
            [NSURLSessionConfiguration ephemeralSessionConfiguration];
        cfg.connectionProxyDictionary = @{
            (NSString *)kCFStreamPropertySOCKSProxyHost: @"127.0.0.1",
            (NSString *)kCFStreamPropertySOCKSProxyPort: @9050,
            (NSString *)kCFStreamPropertySOCKSVersion:
                (NSString *)kCFStreamSocketSOCKSVersion5,
        };
        cfg.timeoutIntervalForRequest = 60;
        session = [NSURLSession sessionWithConfiguration:cfg];
    });
    return session;
}
static BOOL BCTorEnabled(void) {
    return [[NSUserDefaults standardUserDefaults]
        boolForKey:@"baccus.tor.enabled"];
}
static NSString *BCTorDataDir(void) {
    NSString *dir = [BCAppSupportDir()
        stringByAppendingPathComponent:@"BaccusTor"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

static NSString *BCTorControlCommand(FILE *file, NSString *command) {
    NSString *line = [command stringByAppendingString:@"\r\n"];
    fwrite(line.UTF8String, 1, strlen(line.UTF8String), file);
    fflush(file);
    NSMutableString *reply = [NSMutableString string];
    char buffer[4096];
    while (fgets(buffer, sizeof(buffer), file)) {
        NSString *part = [NSString stringWithUTF8String:buffer] ?: @"";
        [reply appendString:part];
        if (part.length >= 4 && [part characterAtIndex:3] == ' ') break;
        if ([part hasPrefix:@"250 OK"]) break;
    }
    return reply;
}

static void BCTorPollBootstrap(void) {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        NSInteger lastProgress = -1;
        for (int attempt = 0; attempt < 300; attempt++) {
            [NSThread sleepForTimeInterval:2.0];
            int fd = BCConnectHost(@"127.0.0.1", 9051);
            if (fd < 0) continue;
            struct timeval timeout;
            timeout.tv_sec = 3;
            timeout.tv_usec = 0;
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
            setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
            FILE *file = fdopen(fd, "r+");
            if (!file) {
                close(fd);
                continue;
            }
            NSString *cookiePath = [BCTorDataDir()
                stringByAppendingPathComponent:@"control_auth_cookie"];
            NSData *cookie = [NSData dataWithContentsOfFile:cookiePath];
            NSMutableString *hex = [NSMutableString string];
            const unsigned char *bytes = cookie.bytes;
            for (NSUInteger i = 0; i < cookie.length; i++)
                [hex appendFormat:@"%02x", bytes[i]];
            NSString *auth = hex.length
                ? BCTorControlCommand(file,
                    [@"AUTHENTICATE " stringByAppendingString:hex])
                : @"";
            if (![auth hasPrefix:@"250"]) {
                fclose(file);
                continue;
            }
            NSString *info = BCTorControlCommand(file,
                @"GETINFO status/bootstrap-phase");
            BCTorControlCommand(file, @"QUIT");
            fclose(file);
            NSRange marker = [info rangeOfString:@"PROGRESS="];
            if (marker.location == NSNotFound) continue;
            NSInteger progress = [[info substringFromIndex:
                marker.location + marker.length] integerValue];
            if (progress != lastProgress) {
                lastProgress = progress;
                BCStartupLog([NSString stringWithFormat:
                    @"tor bootstrap progress=%ld %@",
                    (long)progress, BCMonitorSummary()]);
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                BCTorSetStatus(progress >= 100 ? @"接続済み" : @"未接続");
            });
            if (progress >= 100) {
                [[NSUserDefaults standardUserDefaults] setBool:NO
                    forKey:@"baccus.tor.starting"];
                return;
            }
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (![BCTorStatus isEqualToString:@"接続済み"])
                BCTorSetStatus(@"未接続");
        });
    });
}

static void BCTorStop(void) {
    BCTorSetStatus(@"未接続");
    [[NSUserDefaults standardUserDefaults] setBool:NO
        forKey:@"baccus.tor.starting"];
    if (!BCTorStarted) return;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        int fd = BCConnectHost(@"127.0.0.1", 9051);
        if (fd < 0) return;
        struct timeval timeout;
        timeout.tv_sec = 3;
        timeout.tv_usec = 0;
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeout, sizeof(timeout));
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeout, sizeof(timeout));
        FILE *file = fdopen(fd, "r+");
        if (!file) {
            close(fd);
            return;
        }
        NSString *cookiePath = [BCTorDataDir()
            stringByAppendingPathComponent:@"control_auth_cookie"];
        NSData *cookie = [NSData dataWithContentsOfFile:cookiePath];
        NSMutableString *hex = [NSMutableString string];
        const unsigned char *bytes = cookie.bytes;
        for (NSUInteger i = 0; i < cookie.length; i++)
            [hex appendFormat:@"%02x", bytes[i]];
        if (hex.length) {
            NSString *auth = BCTorControlCommand(file,
                [@"AUTHENTICATE " stringByAppendingString:hex]);
            if ([auth hasPrefix:@"250"])
                BCTorControlCommand(file, @"SIGNAL SHUTDOWN");
        }
        fclose(file);
    });
}

static int BCTorSysctlFlag(const char *name) {
    int value = 0;
    size_t size = sizeof(value);
    if (sysctlbyname(name, &value, &size, NULL, 0) != 0) return 0;
    return value;
}

static void BCTorRunMain(NSString *dataDir) {
    @autoreleasepool {
        @try {
            chmod(dataDir.fileSystemRepresentation, 0700);
            if (!getenv("OPENSSL_armcap")
                && BCTorSysctlFlag("hw.optional.armv8_2_sha512") != 1) {
                setenv("OPENSSL_armcap", "0x3d", 1);
            }
            BCStartupLog([NSString stringWithFormat:
                @"tor start stack=%lu armcap=%s sha512=%d crc32=%d %@",
                (unsigned long)[NSThread currentThread].stackSize,
                getenv("OPENSSL_armcap") ?: "auto",
                BCTorSysctlFlag("hw.optional.armv8_2_sha512"),
                BCTorSysctlFlag("hw.optional.armv8_crc32"),
                BCMonitorSummary()]);
            tor_main_configuration_t *cfg = tor_main_configuration_new();
            if (!cfg) {
                BCStartupLog(@"tor config allocation failed");
                dispatch_async(dispatch_get_main_queue(), ^{
                    BCTorStarted = NO;
                    BCTorSetStatus(@"未接続");
                });
                return;
            }
            NSMutableArray<NSString *> *args = [@[
                @"tor",
                @"--ignore-missing-torrc",
                @"--ClientOnly", @"1",
                @"--SocksPort", @"127.0.0.1:9050",
                @"--ControlPort", @"127.0.0.1:9051",
                @"--CookieAuthentication", @"1",
                @"--DataDirectory", dataDir,
                @"--AvoidDiskWrites", @"0",
                @"--SafeSocks", @"1",
                @"--Log", @"notice stdout",
                @"--DisableAllSwap", @"0",
                @"--DisableDebuggerAttachment", @"0",
                @"--HardwareAccel", @"0",
                @"--MaxMemInQueues", @"16777216",
                                                                @"--UseMicrodescriptors", @"1",
                @"--FetchDirInfoEarly", @"0",
                @"--FetchUselessDescriptors", @"0",
                @"--DownloadExtraInfo", @"0",
                @"--ClientUseIPv6", @"1",
                @"--ClientPreferIPv6ORPort", @"0",
                @"--NewCircuitPeriod", @"60",
                @"--MaxCircuitDirtiness", @"600",
                @"--CircuitBuildTimeout", @"60",
                @"--SocksTimeout", @"45",
                @"--KeepalivePeriod", @"60",
            ] mutableCopy];
            NSString *httpsProxy = [[NSUserDefaults standardUserDefaults]
                stringForKey:@"baccus.tor.httpsProxy"];
            if (httpsProxy.length) {
                [args addObject:@"--HTTPSProxy"];
                [args addObject:httpsProxy];
                NSString *proxyAuth = [[NSUserDefaults standardUserDefaults]
                    stringForKey:@"baccus.tor.httpsProxyAuthenticator"];
                if (proxyAuth.length) {
                    [args addObject:@"--HTTPSProxyAuthenticator"];
                    [args addObject:proxyAuth];
                }
            }
            int argc = (int)args.count;
            char **argv = calloc((size_t)argc + 1, sizeof(char *));
            for (int i = 0; i < argc; i++)
                argv[i] = strdup(args[i].UTF8String);
            tor_main_configuration_set_command_line(cfg, argc, argv);
            int result = tor_run_main(cfg);
            tor_main_configuration_free(cfg);
            for (int i = 0; i < argc; i++) free(argv[i]);
            free(argv);
            BCStartupLog([NSString stringWithFormat:
                @"tor exit result=%d %@", result, BCMonitorSummary()]);
            dispatch_async(dispatch_get_main_queue(), ^{
                BCTorStarted = NO;
                BCTorSetStatus(result == 0 ? @"停止"
                    : @"失敗（Torが終了しました）");
            });
        } @catch (NSException *e) {
            BCStartupLog([NSString stringWithFormat:
                @"tor exception name=%@ reason=%@", e.name, e.reason]);
            dispatch_async(dispatch_get_main_queue(), ^{
                BCTorStarted = NO;
                BCTorSetStatus(@"未接続");
            });
        }
    }
}

static void BCTorStart(void) {
    [[NSUserDefaults standardUserDefaults] setBool:YES
        forKey:@"baccus.tor.starting"];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(120 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [[NSUserDefaults standardUserDefaults] setBool:NO
            forKey:@"baccus.tor.starting"];
    });
    if (BCTorStarted) {
        BCTorPollBootstrap();
        return;
    }
    BCTorStarted = YES;
    BCTorSetStatus(@"未接続");
    NSString *dataDir = BCTorDataDir();
    NSThread *thread = [[NSThread alloc] initWithBlock:^{
        BCTorRunMain(dataDir);
    }];
    thread.name = @"BaccusTor";
    thread.stackSize = 8 * 1024 * 1024;
    thread.qualityOfService = NSQualityOfServiceUtility;
    [thread start];
    BCTorPollBootstrap();
}

static void BCTorStartIfEnabled(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults boolForKey:@"baccus.tor.starting"])
        [defaults setBool:NO forKey:@"baccus.tor.starting"];
    if ([defaults boolForKey:@"baccus.tor.enabled"])
        BCTorStart();
}

@class BCOverlay;
@class BCBrowserVC;
static BCOverlay *BCSharedOverlay(void);
@interface BCSyncManager : NSObject
+ (instancetype)shared;
- (void)start;
- (void)stop;
- (void)sendNow;
- (NSString *)statusText;
@end
static void BCRegisterCredentialIdentities(void);
static NSDictionary *BCBuildGeckoPrefs(void);
static void BCApplyGeckoPrefs(void);
static void BCInstallBuiltinStoreExtension(void);
static NSString *BCSearchTemplate(NSString *engine);
static NSString *BCSearchEngineName(void);
static NSString *BCAcceptLanguages(void);
static NSString *BCWebLanguage(void);

static NSString *BCStr(NSString *key, NSString *def) {
    NSString *v = [[NSUserDefaults standardUserDefaults] stringForKey:key];
    return v.length ? v : def;
}
static double BCNum(NSString *key, double def) {
    id v = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    return v ? [v doubleValue] : def;
}
static void BCStore(NSString *key, id value) {
    if (value) [[NSUserDefaults standardUserDefaults] setObject:value forKey:key];
    else [[NSUserDefaults standardUserDefaults] removeObjectForKey:key];
}

static NSString *BCSearchEngineName(void) {
    NSString *engine = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.search.engine"];
    if (!engine.length)
        engine = BCFeatureValue(BCFeatureForKey(@"searchEngine"));
    return engine.length ? engine : @"DuckDuckGo";
}

static NSString *BCSearchTemplate(NSString *engine) {
    NSDictionary *templates = @{
        @"DuckDuckGo": @"https://duckduckgo.com/?q=",
        @"Google": @"https://www.google.com/search?q=",
        @"Bing": @"https://www.bing.com/search?q=",
        @"Yahoo! JAPAN": @"https://search.yahoo.co.jp/search?p=",
        @"Brave": @"https://search.brave.com/search?q=",
        @"Startpage": @"https://www.startpage.com/sp/search?query=",
        @"Ecosia": @"https://www.ecosia.org/search?q=",
        @"Mojeek": @"https://www.mojeek.com/search?q=",
        @"Yandex": @"https://yandex.com/search/?text=",
        @"Baidu": @"https://www.baidu.com/s?wd=",
        @"Naver": @"https://search.naver.com/search.naver?query=",
        @"Qwant": @"https://www.qwant.com/?q=",
        @"Swisscows": @"https://swisscows.com/en/web?query=",
        @"MetaGer": @"https://metager.org/meta/meta.ger3?eingabe=",
        @"SearXNG": @"https://searx.be/search?q=",
        @"Wikipedia": @"https://ja.wikipedia.org/w/index.php?search=",
        @"YouTube": @"https://www.youtube.com/results?search_query=",
        @"GitHub": @"https://github.com/search?q=",
    };
    if ([engine isEqualToString:@"カスタム"]) {
        NSString *custom = BCStr(@"baccus.search.customTemplate", @"");
        if (custom.length) return custom;
    }
    return templates[engine] ?: templates[@"DuckDuckGo"];
}

static NSString *BCHomeStoredPath(void) {
    NSString *dir = [BCAppSupportDir()
        stringByAppendingPathComponent:@"BaccusHome"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return [dir stringByAppendingPathComponent:@"home.html"];
}

static NSString *BCHomeHash(NSData *data) {
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString stringWithCapacity:64];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++)
        [hex appendFormat:@"%02x", digest[i]];
    return hex;
}

static NSString *BCHomeValidStoredPath(void) {
    NSString *path = BCHomeStoredPath();
    NSData *data = [NSData dataWithContentsOfFile:path];
    NSString *expected = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.home.sha256"];
    if (!data.length || !expected.length
        || ![BCHomeHash(data) isEqualToString:expected]) {
        if (data.length) {
            [[NSFileManager defaultManager]
                setAttributes:@{NSFilePosixPermissions: @0644}
                ofItemAtPath:path error:nil];
            [[NSFileManager defaultManager] removeItemAtPath:path error:nil];
            [[NSUserDefaults standardUserDefaults]
                removeObjectForKey:@"baccus.home.sha256"];
            [[NSUserDefaults standardUserDefaults]
                removeObjectForKey:@"baccus.home.fetchedDay"];
        }
        return nil;
    }
    return path;
}

static NSString *BCHomeDisplayPath(void) {
    NSString *stored = BCHomeValidStoredPath();
    if (stored) {
        NSString *logoDest = [stored.stringByDeletingLastPathComponent
            stringByAppendingPathComponent:@"logo.png"];
        if (![[NSFileManager defaultManager]
                fileExistsAtPath:logoDest]) {
            NSString *logoSrc = [[NSBundle mainBundle].bundlePath
                stringByAppendingPathComponent:@"home/logo.png"];
            [[NSFileManager defaultManager] copyItemAtPath:logoSrc
                toPath:logoDest error:nil];
        }
        return stored;
    }
    return [[NSBundle mainBundle].bundlePath
        stringByAppendingPathComponent:@"home/home.html"];
}

static void BCAdKeyDailyRecheck(void);
static BOOL BCAdFreeActive(void);
static void BCHomeMaybeUpdate(void) {
    static BOOL attempted = NO;
    if (attempted) return;
    NSDateFormatter *fmt = [[NSDateFormatter alloc] init];
    fmt.dateFormat = @"yyyy-MM-dd";
    fmt.locale = [NSLocale localeWithLocaleIdentifier:@"en_US_POSIX"];
    NSString *today = [fmt stringFromDate:[NSDate date]];
    if ([[[NSUserDefaults standardUserDefaults]
            stringForKey:@"baccus.home.fetchedDay"] isEqualToString:today]
        && BCHomeValidStoredPath())
        return;
    attempted = YES;
    BCAdKeyDailyRecheck();
    NSURL *url = [NSURL URLWithString:
        @"https://kyrokage-ame.github.io/Baccus/"];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.timeoutInterval = 30;
    [req setValue:@"Baccus/1.0" forHTTPHeaderField:@"User-Agent"];
    NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
        : [NSURLSession sharedSession];
    [[session dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *response,
                            NSError *error) {
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        if (error || status != 200 || data.length < 500
            || data.length > 2 * 1024 * 1024)
            return;
        NSString *html = [[NSString alloc] initWithData:data
            encoding:NSUTF8StringEncoding];
        if (![html containsString:@"baccus://search"]
            || ![html.lowercaseString containsString:@"<html"])
            return;
        NSString *path = BCHomeStoredPath();
        NSString *tmp = [path stringByAppendingString:@".tmp"];
        NSFileManager *fm = [NSFileManager defaultManager];
        if (![data writeToFile:tmp atomically:NO]) return;
        [fm setAttributes:@{NSFilePosixPermissions: @0644}
            ofItemAtPath:path error:nil];
        [fm removeItemAtPath:path error:nil];
        if (![fm moveItemAtPath:tmp toPath:path error:nil]) {
            [fm removeItemAtPath:tmp error:nil];
            return;
        }
        [fm setAttributes:@{NSFilePosixPermissions: @0444}
            ofItemAtPath:path error:nil];
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        [defaults setObject:BCHomeHash(data) forKey:@"baccus.home.sha256"];
        [defaults setObject:today forKey:@"baccus.home.fetchedDay"];
    }] resume];
}

static BOOL BCAdFreeActive(void) {
    return [[NSUserDefaults standardUserDefaults]
        boolForKey:@"baccus.adfree.active"];
}

static BOOL BCAdsHidden(void) {
    if (BCAdFreeActive()) return YES;
    double until = [[NSUserDefaults standardUserDefaults]
        doubleForKey:@"baccus.adfree.hideUntil"];
    return until > [[NSDate date] timeIntervalSince1970];
}

static void BCAdClicked(void) {
    [[NSUserDefaults standardUserDefaults]
        setDouble:[[NSDate date] timeIntervalSince1970] + 300
        forKey:@"baccus.adfree.hideUntil"];
}

static void BCAdKeySave(NSString *name, NSString *secret) {
    NSDictionary *q = @{(__bridge id)kSecClass:
        (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"app.kyrokage-ame.baccus.adkey",
        (__bridge id)kSecAttrAccount: name};
    SecItemDelete((__bridge CFDictionaryRef)q);
    NSMutableDictionary *add = [q mutableCopy];
    add[(__bridge id)kSecValueData] =
        [secret dataUsingEncoding:NSUTF8StringEncoding];
    add[(__bridge id)kSecAttrAccessible] =
        (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
    SecItemAdd((__bridge CFDictionaryRef)add, NULL);
    [[NSUserDefaults standardUserDefaults] setObject:name
        forKey:@"baccus.adfree.name"];
}

static NSString *BCAdKeySecret(NSString *name) {
    if (!name.length) return nil;
    NSDictionary *q = @{(__bridge id)kSecClass:
        (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"app.kyrokage-ame.baccus.adkey",
        (__bridge id)kSecAttrAccount: name,
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne};
    CFTypeRef r = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &r)
            == errSecSuccess && r) {
        NSData *d = (__bridge_transfer NSData *)r;
        return [[NSString alloc] initWithData:d
            encoding:NSUTF8StringEncoding];
    }
    return nil;
}

static void BCAdKeyClear(void) {
    NSString *name = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.adfree.name"];
    if (name.length) {
        NSDictionary *q = @{(__bridge id)kSecClass:
            (__bridge id)kSecClassGenericPassword,
            (__bridge id)kSecAttrService: @"app.kyrokage-ame.baccus.adkey",
            (__bridge id)kSecAttrAccount: name};
        SecItemDelete((__bridge CFDictionaryRef)q);
    }
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    [d removeObjectForKey:@"baccus.adfree.name"];
    [d setBool:NO forKey:@"baccus.adfree.active"];
}

static void BCAdKeyVerify(NSString *name, NSString *secret,
                          void (^done)(BOOL ok, BOOL fetched)) {
    NSURL *url = [NSURL URLWithString:
        @"https://kyrokage-ame.github.io/Baccus/keys.json"];
    NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
    req.timeoutInterval = 30;
    [req setValue:@"Baccus/1.0" forHTTPHeaderField:@"User-Agent"];
    NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
        : [NSURLSession sharedSession];
    [[session dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *response,
                            NSError *error) {
        NSInteger status = [(NSHTTPURLResponse *)response statusCode];
        id obj = data ? [NSJSONSerialization JSONObjectWithData:data
            options:0 error:nil] : nil;
        NSArray *keys = [obj isKindOfClass:[NSDictionary class]]
            ? obj[@"keys"] : nil;
        if (error || status != 200 || ![keys isKindOfClass:[NSArray class]]) {
            if (done) done(NO, NO);
            return;
        }
        BOOL ok = NO;
        for (NSDictionary *entry in keys) {
            if (![entry isKindOfClass:[NSDictionary class]]) continue;
            if (![entry[@"name"] isEqualToString:name]) continue;
            NSString *salt = entry[@"salt"];
            NSString *hash = entry[@"hash"];
            if (![salt isKindOfClass:[NSString class]]
                || ![hash isKindOfClass:[NSString class]]) continue;
            NSString *material = [NSString stringWithFormat:@"%@:%@:%@",
                salt, name, secret];
            if ([BCHomeHash([material dataUsingEncoding:
                    NSUTF8StringEncoding]) isEqualToString:hash.lowercaseString])
                ok = YES;
        }
        if (done) done(ok, YES);
    }] resume];
}

static void BCAdKeyDailyRecheck(void) {
    if (!BCAdFreeActive()) return;
    NSString *name = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.adfree.name"];
    NSString *secret = BCAdKeySecret(name);
    if (!name.length || !secret.length) return;
    BCAdKeyVerify(name, secret, ^(BOOL ok, BOOL fetched) {
        if (fetched && !ok)
            [[NSUserDefaults standardUserDefaults] setBool:NO
                forKey:@"baccus.adfree.active"];
    });
}

static id BCFeatureNamedValue(NSString *key) {
    return BCFeatureValue(BCFeatureForKey(key));
}

static BOOL BCJitToggleOff(void) {
    return [[NSUserDefaults standardUserDefaults]
        boolForKey:@"baccus.jit.off"];
}
static BOOL BCJitOff(void) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    id applied = [d objectForKey:@"baccus.jit.appliedOff"];
    if (applied) return [applied boolValue];
    return [d boolForKey:@"baccus.jit.off"];
}
static uint32_t BCJitCodeSignFlags(void) {
    uint32_t flags = 0;
    extern int csops(pid_t, unsigned int, void *, size_t);
    if (csops(getpid(), 0, &flags, sizeof(flags)) != 0) return 0;
    return flags;
}
static BOOL BCJitDebugged(void) {
    return (BCJitCodeSignFlags() & 0x10000000) != 0;
}
static BOOL BCJitEntitlementTrue(NSString *key) {
    return [BCEntitlement(key) hasPrefix:@"あり (true)"];
}
static BOOL BCEnableJitViaPtrace(void) {
    NSString *helper = [[[NSBundle mainBundle] bundlePath]
        stringByAppendingPathComponent:@"ts_ptrace_jit"];
    if (![[NSFileManager defaultManager]
            isExecutableFileAtPath:helper])
        return NO;
    char pidText[32];
    snprintf(pidText, sizeof(pidText), "%d", (int)getpid());
    char *args[] = {(char *)helper.fileSystemRepresentation, pidText, NULL};
    pid_t spawned = 0;
    extern char **environ;
    if (posix_spawn(&spawned, args[0], NULL, NULL, args, environ) != 0)
        return NO;
    int status = 0;
    waitpid(spawned, &status, 0);
    if (!WIFEXITED(status) || WEXITSTATUS(status) != 0) return NO;
    return BCJitDebugged();
}
static sigjmp_buf BCJitProbeJump;
static volatile sig_atomic_t BCJitProbeSignal;
static void BCJitProbeHandler(int sig) {
    BCJitProbeSignal = sig;
    siglongjmp(BCJitProbeJump, 1);
}
static BOOL BCJitCallProbe(void *p) {
    struct sigaction action, oldBus, oldSegv;
    memset(&action, 0, sizeof(action));
    action.sa_handler = BCJitProbeHandler;
    sigemptyset(&action.sa_mask);
    if (sigaction(SIGBUS, &action, &oldBus) != 0) return NO;
    if (sigaction(SIGSEGV, &action, &oldSegv) != 0) {
        sigaction(SIGBUS, &oldBus, NULL);
        return NO;
    }
    BCJitProbeSignal = 0;
    int result = -1;
    if (sigsetjmp(BCJitProbeJump, 1) == 0) {
        int (*fn)(void) = (int (*)(void))p;
        result = fn();
    }
    sigaction(SIGBUS, &oldBus, NULL);
    sigaction(SIGSEGV, &oldSegv, NULL);
    return result == 42 && BCJitProbeSignal == 0;
}
static void BCJitWriteProbeCode(void *p) {
#if defined(__arm64__)
    uint32_t code[] = {0x52800540, 0xd65f03c0};
    memcpy(p, code, sizeof(code));
    sys_icache_invalidate(p, sizeof(code));
#elif defined(__x86_64__)
    unsigned char code[] = {0xb8, 42, 0, 0, 0, 0xc3};
    memcpy(p, code, sizeof(code));
#else
    memset(p, 0, 8);
#endif
}
static NSString *BCJitExecProbe(BOOL allowMapJit) {
    size_t size = (size_t)sysconf(_SC_PAGESIZE);
    if (size < 4096) size = 16384;
    int mapJitErrno = 0;
    if (allowMapJit) {
        void *p = mmap(NULL, size, PROT_READ | PROT_WRITE | PROT_EXEC,
            MAP_PRIVATE | MAP_ANON | MAP_JIT, -1, 0);
        if (p != MAP_FAILED) {
            BCJitWriteProbeCode(p);
            BOOL ok = BCJitCallProbe(p);
            munmap(p, size);
            if (ok) return @"map-jit";
            mapJitErrno = -1;
        } else {
            mapJitErrno = errno;
        }
    }
    void *p = mmap(NULL, size, PROT_READ | PROT_WRITE,
        MAP_PRIVATE | MAP_ANON, -1, 0);
    if (p == MAP_FAILED)
        return [NSString stringWithFormat:@"failed mmap=%d jit=%d",
            errno, mapJitErrno];
    BCJitWriteProbeCode(p);
    if (mprotect(p, size, PROT_READ | PROT_EXEC) != 0) {
        int protectErrno = errno;
        munmap(p, size);
        return [NSString stringWithFormat:@"failed mprotect=%d jit=%d",
            protectErrno, mapJitErrno];
    }
    BOOL ok = BCJitCallProbe(p);
    int sig = (int)BCJitProbeSignal;
    mprotect(p, size, PROT_READ | PROT_WRITE);
    munmap(p, size);
    if (ok) return @"mprotect";
    return [NSString stringWithFormat:@"failed exec-signal=%d jit=%d",
        sig, mapJitErrno];
}
static void BCResolveJit(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    BOOL toggleOff = BCJitToggleOff();
    NSString *method = @"off";
    NSString *probe = @"not-run";
    BOOL appliedOff = toggleOff;
    BOOL fallback = NO;
    BOOL ptraceUsable = NO;
    if (!toggleOff) {
        BOOL simulator = [NSProcessInfo processInfo]
            .environment[@"SIMULATOR_DEVICE_NAME"] != nil;
        BOOL dynamicCodesigning =
            BCJitEntitlementTrue(@"dynamic-codesigning");
        BOOL allowJit =
            BCJitEntitlementTrue(@"com.apple.security.cs.allow-jit");
        BOOL debuggedBefore = BCJitDebugged();
        NSString *candidate = nil;
        if (simulator) candidate = @"simulator";
        else if (dynamicCodesigning) candidate = @"dynamic-codesigning";
        else if (allowJit) candidate = @"allow-jit";
        else if (debuggedBefore) candidate = @"debugged";
        else if (BCEnableJitViaPtrace()
            || BCEnableJitViaPtrace()) {
            candidate = @"trollstore-ptrace";
            ptraceUsable = YES;
        }
        if (candidate) {
            probe = BCJitExecProbe(simulator || dynamicCodesigning
                || allowJit);
            if ([probe isEqualToString:@"map-jit"]
                || [probe isEqualToString:@"mprotect"]) {
                method = candidate;
                appliedOff = NO;
            } else if (!debuggedBefore
                && ![candidate isEqualToString:@"trollstore-ptrace"]
                && (BCEnableJitViaPtrace()
                    || BCEnableJitViaPtrace())) {
                probe = BCJitExecProbe(NO);
                if ([probe isEqualToString:@"mprotect"]) {
                    method = @"trollstore-ptrace";
                    appliedOff = NO;
                    ptraceUsable = YES;
                } else {
                    candidate = nil;
                }
            } else {
                candidate = nil;
            }
        }
        if (!candidate) {
            method = @"none";
            appliedOff = YES;
            fallback = YES;
            ptraceUsable = NO;
            if ([probe isEqualToString:@"not-run"])
                probe = @"failed no-method";
        }
    }
    [defaults setBool:appliedOff forKey:@"baccus.jit.appliedOff"];
    [defaults setBool:fallback forKey:@"baccus.jit.fallback"];
    [defaults setBool:ptraceUsable forKey:@"baccus.jit.ptrace"];
    [defaults setObject:method forKey:@"baccus.jit.method"];
    [defaults setObject:probe forKey:@"baccus.jit.execProbe"];
    if (appliedOff) {
        setenv("MOZ_JS_NOJIT_TIER", "1", 1);
        unsetenv("BACCUS_JIT_EXEC_MODE");
    } else {
        unsetenv("MOZ_JS_NOJIT_TIER");
        setenv("BACCUS_JIT_EXEC_MODE",
            [probe isEqualToString:@"map-jit"] ? "map-jit" : "mprotect",
            1);
    }
    BCStartupLog([NSString stringWithFormat:
        @"jit resolve toggleOff=%d appliedOff=%d fallback=%d "
        @"method=%@ probe=%@ cs=%@",
        toggleOff, appliedOff, fallback, method, probe,
        BCCodeSignFlags()]);
}
static NSString *BCJitMethodName(NSString *method) {
    if ([method isEqualToString:@"dynamic-codesigning"])
        return @"dynamic-codesigning";
    if ([method isEqualToString:@"allow-jit"]) return @"allow-jit";
    if ([method isEqualToString:@"debugged"]) return @"デバッガ接続";
    if ([method isEqualToString:@"trollstore-ptrace"])
        return @"TrollStore ptrace";
    if ([method isEqualToString:@"simulator"]) return @"simulator";
    return method ?: @"";
}
static NSString *BCJitStatusText(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    BOOL toggleOff = [defaults boolForKey:@"baccus.jit.off"];
    id applied = [defaults objectForKey:@"baccus.jit.appliedOff"];
    BOOL appliedOff = applied ? [applied boolValue] : toggleOff;
    BOOL fallback = [defaults boolForKey:@"baccus.jit.fallback"];
    NSString *method = [defaults stringForKey:@"baccus.jit.method"];
    NSString *probe = [defaults stringForKey:@"baccus.jit.execProbe"];
    NSString *base;
    if (!appliedOff)
        base = [NSString stringWithFormat:@"オン（通常JIT・%@・%@）で実行中",
            BCJitMethodName(method), probe ?: @""];
    else if (fallback && BCJitDebugged())
        base = @"オン設定・有効化できずsm-nojit（デバッガ接続を検出・再起動で通常JIT）";
    else if (fallback)
        base = @"オン設定・有効化できずsm-nojit（TrollStoreかデバッガ接続が必要）";
    else
        base = @"オフ（sm-nojit）で実行中";
    if (toggleOff != appliedOff && !fallback)
        return [base stringByAppendingFormat:@"・再起動後に%@",
            toggleOff ? @"オフ" : @"オン"];
    return base;
}
static NSDictionary *BCBuildGeckoPrefs(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    BOOL tor = BCTorEnabled();
    BOOL jitOff = BCJitOff();
    BOOL lite = [BCFeatureNamedValue(@"liteMode") boolValue]
        || [BCFeatureNamedValue(@"batterySaver") boolValue];
    BOOL hw = [defaults objectForKey:@"baccus.perf.hwaccel"]
        ? [defaults boolForKey:@"baccus.perf.hwaccel"] : YES;
    if ([NSProcessInfo processInfo].operatingSystemVersion.majorVersion
        < 17)
        hw = NO;
    if ([NSProcessInfo processInfo].environment[@"SIMULATOR_DEVICE_NAME"])
        hw = NO;
    BOOL cacheLight = [defaults boolForKey:@"baccus.perf.cacheLight"];
    NSString *tracker = BCFeatureNamedValue(@"trackerBlock");
    NSString *mediaLimit = BCFeatureNamedValue(@"mediaAutoplayLimit");
    NSString *dnsMode = BCDnsMode();
    NSMutableDictionary *prefs = [NSMutableDictionary dictionaryWithDictionary:@{
        @"baccus.enabled": @YES,
        @"baccus.version": @"1.0",
        @"baccus.lightweight.profile": @YES,
        @"baccus.webextension.native": @YES,
        @"baccus.webextension.store_install": @YES,
        @"baccus.tor.enabled": @(tor),
        @"baccus.jit.off": @(jitOff),
        @"baccus.jit.method":
            [defaults stringForKey:@"baccus.jit.method"] ?: @"off",
        @"baccus.desktop.enabled":
            @([defaults boolForKey:@"baccus.desktop.enabled"]),
        @"baccus.search.engine": BCSearchEngineName(),
        @"baccus.search.template": BCSearchTemplate(BCSearchEngineName()),
        @"baccus.dns.mode": dnsMode,
        @"baccus.dns.provider": BCDnsProvider()[0],
        @"devtools.debugger.remote-enabled": @NO,
        @"devtools.chrome.enabled": @NO,
        @"storage.sqlite.exclusiveLock.enabled": @NO,
        @"permissions.memory_only": @YES,
        @"toolkit.telemetry.enabled": @NO,
        @"toolkit.telemetry.unified": @NO,
        @"datareporting.healthreport.uploadEnabled": @NO,
        @"datareporting.policy.dataSubmissionEnabled": @NO,
        @"browser.ping-centre.telemetry": @NO,
        @"app.shield.optoutstudies.enabled": @NO,
        @"browser.discovery.enabled": @NO,
        @"browser.newtabpage.activity-stream.showSponsored": @NO,
        @"browser.newtabpage.activity-stream.showSponsoredTopSites": @NO,
        @"browser.aboutwelcome.enabled": @NO,
        @"media.mediasource.enabled": @YES,
        @"media.mediasource.mp4.enabled": @YES,
        @"media.mp4.enabled": @YES,
        @"media.webm.enabled": @YES,
        @"dom.webnotifications.enabled": @YES,
        @"signon.rememberSignons": @YES,
        @"signon.autofillForms": @YES,
        @"extensions.formautofill.addresses.enabled": @YES,
        @"extensions.formautofill.creditCards.enabled": @YES,
        @"browser.shell.checkDefaultBrowser": @NO,
        @"browser.startup.homepage_override.mstone": @"ignore",
        @"datareporting.policy.firstRunURL": @"",
        @"termsofuse.bypassNotification": @YES,
        @"browser.newtabpage.enabled": @NO,
        @"browser.startup.page": @1,
        @"browser.startup.homepage": @"about:blank",
        @"browser.urlbar.placeholderName": @"",
        @"browser.urlbar.suggest.searches": @YES,
        @"browser.urlbar.suggest.bookmark": @YES,
        @"browser.urlbar.suggest.history": @YES,
        @"browser.search.suggest.enabled": @YES,
        @"browser.search.defaultenginename": BCSearchEngineName(),
        @"browser.tabs.loadInBackground": @YES,
        @"browser.tabs.unloadOnLowMemory": @YES,
        @"browser.tabs.min_inactive_duration_before_unload": @300000,
        @"browser.sessionstore.resume_from_crash": @YES,
        @"browser.sessionstore.restore_on_demand": @YES,
        @"browser.sessionstore.restore_pinned_tabs_on_demand": @YES,
        @"browser.sessionstore.restore_hidden_tabs": @NO,
        @"browser.sessionhistory.max_total_viewers": @1,
        @"browser.sessionhistory.max_entries": @25,
        @"browser.privatebrowsing.autostart": @NO,
        @"dom.ipc.processCount": @1,
        @"browser.tabs.remote.autostart": @NO,
        @"dom.ipc.processCount.webIsolated": @0,
        @"dom.ipc.processCount.extension": @0,
        @"dom.ipc.processPrelaunch.enabled": @NO,
        @"dom.ipc.processPrelaunch.fission.number": @0,
        @"fission.autostart": @NO,
        @"browser.cache.disk.enable": @YES,
        @"browser.cache.disk.capacity": cacheLight ? @65536 : @262144,
        @"browser.cache.disk.smart_size.enabled": @NO,
        @"browser.cache.memory.enable": @YES,
        @"browser.cache.memory.capacity": cacheLight ? @8192 : @32768,
        @"image.mem.decode_bytes_at_a_time": @65536,
        @"image.mem.max_decoded_image_kb": lite ? @32768 : @65536,
        @"image.decode-immediately.enabled": @YES,
        @"media.memory_cache_max_size": @16384,
        @"media.cache_size": @65536,
        @"network.http.max-connections": lite ? @64 : @128,
        @"network.http.max-persistent-connections-per-server": @6,
        @"network.dnsCacheEntries": @200,
        @"network.dnsCacheExpiration": @600,
        @"network.prefetch-next": @NO,
        @"network.dns.disablePrefetch": @YES,
        @"network.predictor.enabled": @NO,
        @"browser.urlbar.speculativeConnect.enabled": @NO,
        @"javascript.options.wasm": @YES,
        @"javascript.options.disable_jit": @(jitOff),
        @"javascript.options.main_process_disable_jit": @(jitOff),
        @"javascript.options.other_processes_disable_jit": @(jitOff),
        @"javascript.options.baselinejit": @((BOOL)(!jitOff)),
        @"javascript.options.ion": @((BOOL)(!jitOff)),
        @"javascript.options.warp": @((BOOL)(!jitOff)),
        @"javascript.options.wasm_baselinejit": @NO,
        @"javascript.options.wasm_ionjit": @NO,
        @"javascript.options.baselinejit.threshold": @10,
        @"javascript.options.ion.threshold": @10000,
        @"javascript.options.ion.offthread_compilation": @YES,
        @"javascript.options.mem.gc_incremental_slice_ms": @5,
        @"javascript.options.mem.gc_allocation_threshold_mb": @16,
        @"javascript.options.mem.gc_dynamic_heap_growth": @YES,
        @"javascript.options.mem.gc_compacting": @YES,
        @"javascript.options.mem.gc_parallel_marking": @NO,
        @"javascript.options.mem.gc_max_empty_chunk_count": @10,
        @"javascript.options.mem.gc_min_empty_chunk_count": @1,
        @"javascript.options.mem.max": lite ? @256 : @384,
        @"javascript.options.compact_on_user_inactive": @YES,
        @"gfx.webrender.all": @(hw),
        @"gfx.webrender.software": @((BOOL)(!hw)),
        @"gfx.webrender.precache-shaders": @NO,
        @"layers.async-pan-zoom.enabled": @YES,
        @"apz.allow_zooming": @YES,
        @"apz.overscroll.enabled": @YES,
        @"general.smoothScroll": @YES,
        @"browser.tabs.animate": @NO,
        @"toolkit.cosmeticAnimations.enabled": @NO,
        @"toolkit.lazyHiddenWindow": @YES,
        @"toolkit.legacyUserProfileCustomizations.stylesheets": @YES,
        @"extensions.webextensions.remote": @NO,
        @"extensions.webextensions.background-delayed-startup": @NO,
        @"extensions.webextensions.content_scripts.primeOnStartup": @YES,
        @"extensions.webextensions.userScripts.enabled": @YES,
        @"extensions.webextensions.scripting.enabled": @YES,
        @"extensions.webextensions.dnr.enabled": @YES,
        @"extensions.webextensions.mv3.enabled": @YES,
        @"extensions.webextensions.mv3.background_service_worker": @YES,
        @"extensions.webextensions.declarativeNetRequest.enabled": @YES,
        @"extensions.webextensions.webRequestBlocking.enabled": @YES,
        @"extensions.dnr.feedback": @YES,
        @"extensions.webextensions.sidebar.enabled": @YES,
        @"extensions.webextensions.theme.enabled": @YES,
        @"extensions.autoDisableScopes": @0,
        @"extensions.enabledScopes": @15,
        @"xpinstall.signatures.required": @NO,
        @"xpinstall.whitelist.required": @NO,
        @"extensions.webextensions.restrictedDomains": @"",
        @"extensions.quarantinedDomains.enabled": @NO,
        @"extensions.install.requireBuiltInCerts": @NO,
        @"extensions.langpacks.signatures.required": @NO,
        @"privacy.trackingprotection.enabled":
            @((BOOL)(![tracker isEqualToString:@"オフ"])),
        @"privacy.trackingprotection.socialtracking.enabled":
            @([tracker isEqualToString:@"厳格"]),
        @"privacy.trackingprotection.cryptomining.enabled":
            @([tracker isEqualToString:@"厳格"]),
        @"privacy.trackingprotection.fingerprinting.enabled":
            @([tracker isEqualToString:@"厳格"]),
        @"network.cookie.cookieBehavior": @5,
        @"dom.security.https_only_mode":
            @((BOOL)([BCFeatureNamedValue(@"sec01") isEqualToString:@"HTTPSのみ"]
                || [BCFeatureNamedValue(@"sec01") isEqualToString:@"すべて"])),
        @"privacy.resistFingerprinting":
            @((BOOL)([BCFeatureNamedValue(@"fingerprintReduction") boolValue] || tor)),
        @"privacy.firstparty.isolate": @(tor),
        @"media.peerconnection.enabled": @((BOOL)(!tor)),
        @"media.navigator.enabled": @((BOOL)(!tor)),
        @"geo.enabled": @((BOOL)(!tor)),
        @"dom.battery.enabled": @NO,
        @"dom.gamepad.enabled": @NO,
        @"media.autoplay.default":
            [mediaLimit isEqualToString:@"オフ"] ? @5 : @1,
        @"media.autoplay.blocking_policy": @2,
        @"pdfjs.disabled": @NO,
        @"pdfjs.enableScripting":
            @([defaults objectForKey:@"baccus.pdf.scripting"]
                ? [defaults boolForKey:@"baccus.pdf.scripting"] : YES),
        @"pdfjs.enableXfa": @YES,
        @"pdfjs.sidebarViewOnLoad": @0,
        @"browser.download.useDownloadDir": @YES,
        @"browser.download.alwaysOpenPanel": @YES,
        @"layout.spellcheckDefault":
            [BCFeatureNamedValue(@"input07") boolValue] ? @1 : @0,
        @"intl.accept_languages": BCAcceptLanguages(),
        @"network.trr.mode":
            [dnsMode isEqualToString:@"doh-only"] ? @3
            : [dnsMode isEqualToString:@"doh-first"] ? @2 : @5,
        @"network.trr.uri": BCDohUrl(),
        @"network.trr.custom_uri": BCDohUrl(),
        @"network.trr.default_provider_uri": BCDohUrl(),
        @"network.proxy.type": tor ? @1 : @0,
        @"extensions.startupScanScopes": @1,
        @"network.proxy.socks": @"127.0.0.1",
        @"network.proxy.socks_port": @9050,
        @"network.proxy.socks_version": @5,
        @"network.proxy.socks_remote_dns": @YES,
        @"network.proxy.no_proxies_on": @"",
        @"network.dns.blockDotOnion": @((BOOL)(!tor)),
        @"dom.securecontext.allowlist_onions": @YES,
    }];
    {
        NSString *sec01 = BCFeatureNamedValue(@"sec01");
        prefs[@"security.mixed_content.block_active_content"] =
            @((BOOL)([sec01 isEqualToString:@"混在コンテンツブロック"]
              || [sec01 isEqualToString:@"すべて"]));
        prefs[@"security.mixed_content.block_display_content"] =
            prefs[@"security.mixed_content.block_active_content"];
        prefs[@"browser.xul.error_pages.expert_bad_cert"] =
            @((BOOL)([sec01 isEqualToString:@"証明書エラーで停止"]
              || [sec01 isEqualToString:@"すべて"]));
        prefs[@"dom.disable_open_during_load"] =
            @([BCFeatureNamedValue(@"sec13") boolValue]);
        prefs[@"browser.link.open_newwindow"] =
            @([BCFeatureNamedValue(@"win15") isEqualToString:@"オフ"] ? 3 : 3);
        prefs[@"browser.link.open_newwindow.restriction"] =
            @([BCFeatureNamedValue(@"win15") isEqualToString:@"オフ"] ? 0 : 2);
        prefs[@"network.dns.disablePrefetch"] =
            @((BOOL)([BCFeatureNamedValue(@"sec17") boolValue]
              || [BCFeatureNamedValue(@"net01") isEqualToString:@"オフ"]));
        prefs[@"network.prefetch-next"] =
            @((BOOL)(![BCFeatureNamedValue(@"net01") isEqualToString:@"オフ"]));
        prefs[@"network.predictor.enabled"] =
            prefs[@"network.prefetch-next"];
        NSString *net04 = BCFeatureNamedValue(@"net04");
        prefs[@"browser.cache.disk.enable"] =
            @((BOOL)(![net04 isEqualToString:@"キャッシュ無効化"]));
        prefs[@"browser.cache.memory.enable"] =
            prefs[@"browser.cache.disk.enable"];
        prefs[@"browser.cache.check_doc_frequency"] =
            @([net04 isEqualToString:@"再読み込みで無視"] ? 1
              : [net04 isEqualToString:@"キャッシュ優先"] ? 2 : 3);
        prefs[@"network.http.max-connections"] =
            @([BCFeatureNamedValue(@"net03") boolValue] ? 64 : 128);
        prefs[@"network.http.connection-retry-timeout"] =
            @((int)([BCFeatureNamedValue(@"net16") doubleValue] * 1000));
        prefs[@"network.http.response.timeout"] =
            prefs[@"network.http.connection-retry-timeout"];
        NSString *net19 = BCFeatureNamedValue(@"net19");
        prefs[@"network.http.referer.XOriginPolicy"] =
            @([net19 isEqualToString:@"同一サイトのみ"] ? 1
              : [net19 isEqualToString:@"送信しない"] ? 2 : 0);
        prefs[@"network.http.sendRefererHeader"] =
            @([net19 isEqualToString:@"送信しない"] ? 0 : 2);
        NSString *net20 = BCFeatureNamedValue(@"net20");
        prefs[@"network.cookie.cookieBehavior"] =
            @([net20 isEqualToString:@"ブロック"] ? 2
              : [net20 isEqualToString:@"同一サイトのみ"] ? 1 : 5);
        prefs[@"javascript.enabled"] =
            @((BOOL)(![BCFeatureNamedValue(@"dev12") boolValue]));
        prefs[@"browser.display.use_document_fonts"] =
            @([BCFeatureNamedValue(@"font12") boolValue] ? 0 : 1);
        prefs[@"font.minimum-size.ja"] =
            @((int)[BCFeatureNamedValue(@"font01") doubleValue]);
        prefs[@"font.size.variable.ja"] =
            @((int)(16 * [BCFeatureNamedValue(@"textZoom") doubleValue] / 100));
        prefs[@"media.autoplay.enabled"] =
            @([mediaLimit isEqualToString:@"オフ"]);
        prefs[@"media.block-autoplay-until-in-foreground"] =
            @((BOOL)(![mediaLimit isEqualToString:@"オフ"]));
        prefs[@"media.videocontrols.picture-in-picture.enabled"] = @YES;
        prefs[@"dom.serviceWorkers.enabled"] =
            @((BOOL)([BCFeatureNamedValue(@"pwa09") boolValue]
              || [BCFeatureNamedValue(@"pwa01") boolValue]));
        prefs[@"dom.push.enabled"] =
            @((BOOL)([BCFeatureNamedValue(@"pwa05") boolValue]
              || ![BCFeatureNamedValue(@"notify01") isEqualToString:@"オフ"]));
        prefs[@"dom.webnotifications.enabled"] =
            prefs[@"dom.push.enabled"];
        prefs[@"geo.enabled"] =
            @((BOOL)([BCFeatureNamedValue(@"geo01") boolValue] && !tor));
        prefs[@"geo.provider.use_corelocation"] = @YES;
        prefs[@"media.navigator.permission.disabled"] =
            @([BCFeatureNamedValue(@"sec10")
                isEqualToString:@"カメラ・マイクの都度確認"]);
        prefs[@"permissions.default.camera"] =
            @([BCFeatureNamedValue(@"sec10")
                isEqualToString:@"カメラ・マイクの都度確認"] ? 0 : 0);
        prefs[@"permissions.default.microphone"] =
            prefs[@"permissions.default.camera"];
        prefs[@"permissions.default.geo"] =
            @([BCFeatureNamedValue(@"geo01") boolValue] ? 1 : 0);
        prefs[@"permissions.default.desktop-notification"] =
            @([BCFeatureNamedValue(@"sec10")
                isEqualToString:@"通知の自動拒否"] ? 2 : 0);
        prefs[@"signon.rememberSignons"] =
            @([BCFeatureNamedValue(@"pw01") boolValue]);
        prefs[@"signon.autofillForms"] =
            @([BCFeatureNamedValue(@"pw02") boolValue]);
        prefs[@"extensions.formautofill.addresses.enabled"] =
            @((BOOL)(![BCFeatureNamedValue(@"pay01") isEqualToString:@"オフ"]));
        prefs[@"extensions.formautofill.creditCards.enabled"] =
            @((BOOL)([BCFeatureNamedValue(@"pay01") isEqualToString:@"カード"]
              || [BCFeatureNamedValue(@"pay01") isEqualToString:@"両方"]));
        prefs[@"browser.formfill.enable"] =
            @([BCFeatureNamedValue(@"input08") boolValue]);
        prefs[@"layout.spellcheckDefault"] =
            @([BCFeatureNamedValue(@"input07") boolValue] ? 1 : 0);
        prefs[@"intl.accept_languages"] = BCAcceptLanguages();
        if (BCWebLanguage().length) {
            prefs[@"intl.locale.requested"] = BCWebLanguage();
            prefs[@"general.useragent.locale"] = BCWebLanguage();
        }
        prefs[@"browser.translations.enable"] =
            @((BOOL)(![BCFeatureNamedValue(@"translatePage")
                isEqualToString:@"オフ"]));
        prefs[@"browser.translations.automaticallyPopup"] =
            @((BOOL)([BCFeatureNamedValue(@"lang05") isEqualToString:@"確認して翻訳"]
              || [BCFeatureNamedValue(@"lang05") isEqualToString:@"自動翻訳"]));
        prefs[@"general.smoothScroll"] =
            @((BOOL)(![BCFeatureNamedValue(@"anim03") isEqualToString:@"即時に"]));
        prefs[@"toolkit.cosmeticAnimations.enabled"] =
            @((BOOL)(![BCFeatureNamedValue(@"anim01") isEqualToString:@"全停止"]));
        prefs[@"ui.prefersReducedMotion"] =
            @([BCFeatureNamedValue(@"anim01") isEqualToString:@"全停止"]
              || ![BCFeatureNamedValue(@"anim12") isEqualToString:@"オフ"] ? 1 : 0);
        prefs[@"image.animation_mode"] =
            [BCFeatureNamedValue(@"anim10") boolValue] ? @"none" : @"normal";
        prefs[@"browser.download.always_ask_before_handling_new_types"] =
            @([BCFeatureNamedValue(@"sec05") boolValue]);
        prefs[@"browser.safebrowsing.malware.enabled"] =
            @((BOOL)(![BCFeatureNamedValue(@"sec06") isEqualToString:@"オフ"]));
        prefs[@"browser.safebrowsing.phishing.enabled"] =
            prefs[@"browser.safebrowsing.malware.enabled"];
        prefs[@"privacy.trackingprotection.enabled"] =
            @((BOOL)(![tracker isEqualToString:@"オフ"]
              || [BCFeatureNamedValue(@"blocklist") boolValue]));
        prefs[@"privacy.annotate_channels.strict_list.enabled"] =
            @([tracker isEqualToString:@"厳格"]);
        prefs[@"network.cookie.lifetimePolicy"] =
            @([BCFeatureNamedValue(@"auto09") isEqualToString:@"Cookie"]
              || [BCFeatureNamedValue(@"auto09") isEqualToString:@"両方"] ? 2 : 0);
        prefs[@"privacy.sanitize.sanitizeOnShutdown"] =
            @([BCFeatureNamedValue(@"clearOnExit") boolValue]);
        prefs[@"privacy.clearOnShutdown.cache"] =
            @((BOOL)([BCFeatureNamedValue(@"clearOnExit") boolValue]
              || [BCFeatureNamedValue(@"auto09") isEqualToString:@"キャッシュ"]
              || [BCFeatureNamedValue(@"auto09") isEqualToString:@"両方"]));
        prefs[@"privacy.clearOnShutdown.cookies"] =
            @([BCFeatureNamedValue(@"clearOnExit") boolValue]);
        prefs[@"browser.sessionstore.max_tabs_undo"] =
            @([BCFeatureNamedValue(@"undoCloseTab") boolValue] ? 25 : 0);
        prefs[@"browser.tabs.warnOnClose"] =
            @((BOOL)([BCFeatureNamedValue(@"tabLimit") doubleValue] > 0));
        prefs[@"browser.tabs.loadInBackground"] =
            @((BOOL)(![BCFeatureNamedValue(@"share202") isEqualToString:@"新規タブ"]));
        prefs[@"browser.search.openintab"] =
            @([BCFeatureNamedValue(@"sea09") boolValue]);
        prefs[@"browser.urlbar.suggest.searches"] =
            @((BOOL)(![BCFeatureNamedValue(@"sea01") isEqualToString:@"なし"]));
        prefs[@"browser.urlbar.suggest.bookmark"] =
            @((BOOL)([BCFeatureNamedValue(@"sea01") isEqualToString:@"ブックマーク"]
              || [BCFeatureNamedValue(@"sea01") isEqualToString:@"すべて"]));
        prefs[@"browser.urlbar.suggest.openpage"] =
            @((BOOL)([BCFeatureNamedValue(@"sea01") isEqualToString:@"開いているタブ"]
              || [BCFeatureNamedValue(@"sea01") isEqualToString:@"すべて"]));
        prefs[@"browser.urlbar.suggest.history"] =
            @((BOOL)([BCFeatureNamedValue(@"sea01") isEqualToString:@"検索履歴"]
              || [BCFeatureNamedValue(@"sea01") isEqualToString:@"すべて"]));
        prefs[@"dom.event.clipboardevents.enabled"] =
            @((BOOL)(![BCFeatureNamedValue(@"sec10")
                isEqualToString:@"クリップボード読み取り拒否"]));
        prefs[@"browser.policies.loglevel"] =
            [BCFeatureNamedValue(@"dev04") boolValue] ? @"debug" : @"error";
        prefs[@"devtools.console.stdout.content"] =
            @([BCFeatureNamedValue(@"dev04") boolValue]);
        prefs[@"media.hardware-video-decoding.enabled"] =
            @((BOOL)(![BCFeatureNamedValue(@"game19") boolValue]));
        prefs[@"layers.acceleration.disabled"] =
            @((BOOL)(!hw
              || [BCFeatureNamedValue(@"game19") boolValue]
              || [BCFeatureNamedValue(@"batterySaver") boolValue]));
        prefs[@"browser.privatebrowsing.autostart"] =
            @([BCFeatureNamedValue(@"start216") boolValue]);
        prefs[@"privacy.userContext.enabled"] =
            @([BCFeatureNamedValue(@"containerTabs") boolValue]);
        prefs[@"privacy.userContext.ui.enabled"] =
            prefs[@"privacy.userContext.enabled"];
        prefs[@"browser.tabs.groups.enabled"] =
            @((BOOL)(![BCFeatureNamedValue(@"tabGroups") isEqualToString:@"オフ"]));
        prefs[@"browser.workspaces.enabled"] =
            @([BCFeatureNamedValue(@"workspaces") boolValue]);
        if ([BCFeatureNamedValue(@"sec16") boolValue]
            && [dnsMode isEqualToString:@"system"]) {
            prefs[@"network.trr.mode"] = @2;
            prefs[@"network.trr.uri"] = BCDohUrl();
            prefs[@"network.trr.custom_uri"] = BCDohUrl();
        }
        if ([BCFeatureNamedValue(@"dataSaver") boolValue]
            || [BCFeatureNamedValue(@"liteMode") boolValue]) {
            prefs[@"image.mem.max_decoded_image_kb"] = @16384;
            prefs[@"browser.cache.memory.capacity"] = @4096;
            prefs[@"media.memory_cache_max_size"] = @4096;
        }
        NSString *ua = BCFeatureNamedValue(@"userAgent");
        if ([ua isEqualToString:@"Android"])
            prefs[@"general.useragent.override"] =
                @"Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36";
        else if ([ua isEqualToString:@"Firefox"])
            prefs[@"general.useragent.override"] =
                @"Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Safari/605.1.15 Firefox/162.0 Baccus/1.0";
        else if ([ua isEqualToString:@"デスクトップ"])
            prefs[@"general.useragent.override"] =
                [BCEngineRuntime desktopUserAgent];
        else
            prefs[@"general.useragent.override"] =
                @"Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Safari/605.1.15 Firefox/162.0 Baccus/1.0";
    }
    NSDictionary *uuids = [BCEngineRuntime shared].extensionUUIDs;
    if (uuids.count) {
        NSData *data = [NSJSONSerialization dataWithJSONObject:uuids
            options:0 error:nil];
        if (data)
            prefs[@"extensions.webextensions.uuids"] =
                [[NSString alloc] initWithData:data
                    encoding:NSUTF8StringEncoding];
    }
    if ([NSProcessInfo processInfo].physicalMemory <= 2147483648ULL) {
        prefs[@"dom.ipc.processCount"] = @1;
        prefs[@"browser.tabs.remote.autostart"] = @NO;
        prefs[@"dom.ipc.processCount.webIsolated"] = @0;
        prefs[@"dom.ipc.processCount.extension"] = @0;
        prefs[@"dom.ipc.processCount.file"] = @0;
        prefs[@"dom.ipc.processCount.privilegedabout"] = @0;
        prefs[@"dom.ipc.processCount.privilegedmozilla"] = @0;
        prefs[@"dom.ipc.processCount.inference"] = @0;
        prefs[@"fission.autostart"] = @NO;
        prefs[@"network.process.enabled"] = @NO;
        prefs[@"layers.gpu-process.enabled"] = @NO;
        prefs[@"media.rdd-process.enabled"] = @NO;
        prefs[@"browser.translations.enable"] = @NO;
        prefs[@"extensions.webextensions.content_scripts.primeOnStartup"] = @NO;
        prefs[@"extensions.webextensions.background-delayed-startup"] = @YES;
        prefs[@"javascript.options.mem.max"] = @160;
        prefs[@"javascript.options.mem.gc_max_empty_chunk_count"] = @2;
        prefs[@"javascript.options.mem.gc_allocation_threshold_mb"] = @8;
        prefs[@"javascript.options.mem.gc_malloc_threshold_base_mb"] = @12;
        prefs[@"javascript.options.mem.gc_urgent_threshold_mb"] = @8;
        prefs[@"javascript.options.mem.gc_low_frequency_heap_growth"] = @110;
        prefs[@"javascript.options.mem.gc_high_frequency_small_heap_growth"] =
            @150;
        prefs[@"javascript.options.mem.gc_high_frequency_large_heap_growth"] =
            @115;
        prefs[@"javascript.options.mem.gc_small_heap_size_max_mb"] = @64;
        prefs[@"javascript.options.mem.gc_large_heap_size_min_mb"] = @256;
        prefs[@"javascript.options.mem.gc_max_helper_threads"] = @1;
        prefs[@"javascript.options.baselinejit.threshold"] = @100;
        prefs[@"javascript.options.ion.threshold"] = @20000;
        prefs[@"javascript.options.wasm_disable_huge_memory"] = @YES;
        prefs[@"javascript.options.wasm_caching"] = @NO;
        prefs[@"javascript.options.wasm_optimizingjit"] = @NO;
        prefs[@"image.mem.max_decoded_image_kb"] = @24576;
        prefs[@"image.cache.size"] = @4194304;
        prefs[@"image.decode-immediately.enabled"] = @NO;
        prefs[@"browser.cache.memory.capacity"] = @8192;
        prefs[@"media.cache_size"] = @16384;
        prefs[@"media.memory_cache_max_size"] = @4096;
        prefs[@"browser.sessionhistory.max_total_viewers"] = @0;
        prefs[@"browser.tabs.unloadOnLowMemory"] = @YES;
        prefs[@"browser.tabs.min_inactive_duration_before_unload"] = @60000;
        prefs[@"network.http.max-connections"] = @48;
    }
    return prefs;
}

static void BCApplyGeckoPrefs(void) {
    [[BCEngineRuntime shared] applyPrefs:BCBuildGeckoPrefs()];
}

static void BCPrepareGeckoProfile(void) {
    BCInstallBuiltinStoreExtension();
    [[BCEngineRuntime shared] prepareProfileWithPrefs:BCBuildGeckoPrefs()];
}

static UIColor *BCHex(NSString *hex) {
    unsigned int rgb = 0;
    [[NSScanner scannerWithString:[hex stringByReplacingOccurrencesOfString:@"#" withString:@""]]
        scanHexInt:&rgb];
    return BCColor((rgb >> 16) & 0xff, (rgb >> 8) & 0xff, rgb & 0xff, 1);
}

static NSArray<NSDictionary *> *BCThemes(void) {
    static NSArray *themes = nil;
    if (themes) return themes;
    NSArray *rows = @[
        @[@"system", @"システム", @"", @"", @"", @"", @"#0060df"],
        @[@"white", @"ホワイト", @"#f2f2f7", @"#ffffff", @"#15141a", @"#8a8a93", @"#0060df"],
        @[@"dark", @"ダーク", @"#1c1b22", @"#2b2a33", @"#fbfbfe", @"#9f9fad", @"#00b0ff"],
        @[@"black", @"ブラック", @"#000000", @"#121212", @"#ffffff", @"#8e8e93", @"#0a84ff"],
        @[@"blue", @"ブルー", @"#040a20", @"#08183a", @"#ffffff", @"#9db4d4", @"#00d2ff"],
        @[@"gray", @"グレー", @"#e5e5ea", @"#f2f2f7", @"#1c1c1e", @"#636366", @"#48484a"],
        @[@"silver", @"シルバー", @"#dfe3e8", @"#f7f9fb", @"#1a1d21", @"#6b7280", @"#5b8def"],
        @[@"navy", @"ネイビー", @"#0a1628", @"#12233d", @"#eef4ff", @"#8fa8c8", @"#4da3ff"],
        @[@"sky", @"スカイ", @"#e3f2fd", @"#ffffff", @"#102a43", @"#627d98", @"#0288d1"],
        @[@"mint", @"ミント", @"#e0f5ec", @"#ffffff", @"#12332a", @"#5f7a6e", @"#00a676"],
        @[@"green", @"グリーン", @"#e8f5e9", @"#ffffff", @"#1b331f", @"#5f7263", @"#2e7d32"],
        @[@"lime", @"ライム", @"#f4f8e1", @"#ffffff", @"#2c3312", @"#707a52", @"#7cb342"],
        @[@"yellow", @"イエロー", @"#fff8e1", @"#ffffff", @"#3a2f0b", @"#85794d", @"#f9a825"],
        @[@"orange", @"オレンジ", @"#fff3e0", @"#ffffff", @"#3d2703", @"#8a6d4f", @"#ef6c00"],
        @[@"red", @"レッド", @"#fdecea", @"#ffffff", @"#3d0f0c", @"#8a5a56", @"#d32f2f"],
        @[@"pink", @"ピンク", @"#fce4ec", @"#ffffff", @"#3d1220", @"#8a5a6a", @"#d81b60"],
        @[@"purple", @"パープル", @"#f3e5f5", @"#ffffff", @"#2a1233", @"#75607f", @"#7b1fa2"],
        @[@"lavender", @"ラベンダー", @"#e8eaf6", @"#ffffff", @"#1a1f3d", @"#62688a", @"#5c6bc0"],
        @[@"brown", @"ブラウン", @"#efebe9", @"#ffffff", @"#2e1f16", @"#7a675a", @"#6d4c41"],
        @[@"beige", @"ベージュ", @"#f7f0e6", @"#fffdf8", @"#33291d", @"#857660", @"#a67c52"],
        @[@"sepia", @"セピア", @"#f4ecd8", @"#fbf6e9", @"#433422", @"#8a755a", @"#8d6e63"],
        @[@"teal", @"ティール", @"#e0f2f1", @"#ffffff", @"#0f2e2c", @"#55706d", @"#00897b"],
        @[@"indigo", @"インディゴ", @"#e8eaf6", @"#ffffff", @"#141a3d", @"#5a608a", @"#3949ab"],
        @[@"rose", @"ローズ", @"#fff0f3", @"#ffffff", @"#3d1420", @"#8a5f6b", @"#e91e63"],
    ];
    NSMutableArray *out = [NSMutableArray array];
    for (NSArray *r in rows) {
        [out addObject:@{@"id": r[0], @"name": r[1], @"bg": r[2], @"panel": r[3],
                         @"text": r[4], @"muted": r[5], @"accent": r[6]}];
    }
    themes = out;
    return themes;
}

static NSDictionary *BCTheme(void) {
    NSString *tid = BCStr(@"baccus.theme", @"white");
    if ([tid isEqualToString:@"system"]) {
        BOOL dark = NO;
        @try {
            dark = [UIApplication sharedApplication].keyWindow
                .traitCollection.userInterfaceStyle == UIUserInterfaceStyleDark;
        } @catch (NSException *e) {}
        tid = dark ? @"dark" : @"white";
    }
    static NSDictionary *cachedTheme = nil;
    static NSString *cachedId = nil;
    if (cachedTheme && [cachedId isEqualToString:tid])
        return cachedTheme;
    for (NSDictionary *t in BCThemes())
        if ([t[@"id"] isEqualToString:tid]) {
            cachedTheme = t;
            cachedId = [tid copy];
            return t;
        }
    return BCThemes()[1];
}
static UIColor *BCBgC(void) { return BCHex(BCTheme()[@"bg"]); }
static UIColor *BCPanelC(void) { return BCHex(BCTheme()[@"panel"]); }
static UIColor *BCTextC(void) { return BCHex(BCTheme()[@"text"]); }
static UIColor *BCMutedC(void) { return BCHex(BCTheme()[@"muted"]); }
static UIColor *BCAccentC(void) {
    NSString *custom = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.style.accent"];
    if (custom.length) return BCHex(custom);
    NSDictionary *map = @{@"オレンジ": @"#ff9500", @"ブルー": @"#007aff",
        @"パープル": @"#af52de", @"グリーン": @"#34c759",
        @"ピンク": @"#ff2d55"};
    NSString *feature = BCGet(@"accentColor");
    if (map[feature]) return BCHex(map[feature]);
    return BCHex(BCTheme()[@"accent"]);
}
static UIColor *BCButtonC(void) {
    NSString *custom = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.style.buttonColor"];
    if (custom.length) return BCHex(custom);
    return BCMutedC();
}
static NSArray<NSArray<NSString *> *> *BCLanguages(void) {
    return @[
        @[@"ja", @"日本語", @"日本語"],
        @[@"en", @"英語", @"English"],
        @[@"en-US", @"英語（アメリカ）", @"English (US)"],
        @[@"en-GB", @"英語（イギリス）", @"English (UK)"],
        @[@"zh-Hans", @"中国語（簡体字）", @"简体中文"],
        @[@"zh-Hant", @"中国語（繁体字）", @"繁體中文"],
        @[@"ko", @"韓国語", @"한국어"],
        @[@"es", @"スペイン語", @"Español"],
        @[@"fr", @"フランス語", @"Français"],
        @[@"de", @"ドイツ語", @"Deutsch"],
        @[@"it", @"イタリア語", @"Italiano"],
        @[@"pt", @"ポルトガル語", @"Português"],
        @[@"pt-BR", @"ポルトガル語（ブラジル）", @"Português (Brasil)"],
        @[@"ru", @"ロシア語", @"Русский"],
        @[@"ar", @"アラビア語", @"العربية"],
        @[@"hi", @"ヒンディー語", @"हिन्दी"],
        @[@"id", @"インドネシア語", @"Bahasa Indonesia"],
        @[@"vi", @"ベトナム語", @"Tiếng Việt"],
        @[@"th", @"タイ語", @"ไทย"],
        @[@"tr", @"トルコ語", @"Türkçe"],
        @[@"nl", @"オランダ語", @"Nederlands"],
        @[@"pl", @"ポーランド語", @"Polski"],
        @[@"uk", @"ウクライナ語", @"Українська"],
        @[@"sv", @"スウェーデン語", @"Svenska"],
        @[@"da", @"デンマーク語", @"Dansk"],
        @[@"nb", @"ノルウェー語", @"Norsk bokmål"],
        @[@"fi", @"フィンランド語", @"Suomi"],
        @[@"cs", @"チェコ語", @"Čeština"],
        @[@"sk", @"スロバキア語", @"Slovenčina"],
        @[@"hu", @"ハンガリー語", @"Magyar"],
        @[@"ro", @"ルーマニア語", @"Română"],
        @[@"bg", @"ブルガリア語", @"Български"],
        @[@"hr", @"クロアチア語", @"Hrvatski"],
        @[@"sr", @"セルビア語", @"Српски"],
        @[@"el", @"ギリシャ語", @"Ελληνικά"],
        @[@"he", @"ヘブライ語", @"עברית"],
        @[@"fa", @"ペルシャ語", @"فارسی"],
        @[@"ur", @"ウルドゥー語", @"اردو"],
        @[@"bn", @"ベンガル語", @"বাংলা"],
        @[@"ta", @"タミル語", @"தமிழ்"],
        @[@"te", @"テルグ語", @"తెలుగు"],
        @[@"ml", @"マラヤーラム語", @"മലയാളം"],
        @[@"mr", @"マラーティー語", @"मराठी"],
        @[@"ms", @"マレー語", @"Bahasa Melayu"],
        @[@"fil", @"フィリピン語", @"Filipino"],
        @[@"my", @"ビルマ語", @"မြန်မာ"],
        @[@"km", @"クメール語", @"ខ្មែរ"],
        @[@"lo", @"ラオ語", @"ລາວ"],
        @[@"ne", @"ネパール語", @"नेपाली"],
        @[@"si", @"シンハラ語", @"සිංහල"],
        @[@"sw", @"スワヒリ語", @"Kiswahili"],
        @[@"am", @"アムハラ語", @"አማርኛ"],
        @[@"ka", @"ジョージア語", @"ქართული"],
        @[@"hy", @"アルメニア語", @"Հայերեն"],
        @[@"az", @"アゼルバイジャン語", @"Azərbaycan"],
        @[@"kk", @"カザフ語", @"Қазақша"],
        @[@"uz", @"ウズベク語", @"Oʻzbek"],
        @[@"mn", @"モンゴル語", @"Монгол"],
        @[@"ca", @"カタルーニャ語", @"Català"],
        @[@"eu", @"バスク語", @"Euskara"],
        @[@"gl", @"ガリシア語", @"Galego"],
        @[@"is", @"アイスランド語", @"Íslenska"],
        @[@"ga", @"アイルランド語", @"Gaeilge"],
        @[@"cy", @"ウェールズ語", @"Cymraeg"],
        @[@"lt", @"リトアニア語", @"Lietuvių"],
        @[@"lv", @"ラトビア語", @"Latviešu"],
        @[@"et", @"エストニア語", @"Eesti"],
        @[@"sl", @"スロベニア語", @"Slovenščina"],
        @[@"mk", @"マケドニア語", @"Македонски"],
        @[@"sq", @"アルバニア語", @"Shqip"],
        @[@"af", @"アフリカーンス語", @"Afrikaans"],
        @[@"zu", @"ズールー語", @"isiZulu"],
        @[@"xh", @"コサ語", @"isiXhosa"],
        @[@"yo", @"ヨルバ語", @"Yorùbá"],
        @[@"ig", @"イボ語", @"Igbo"],
        @[@"ha", @"ハウサ語", @"Hausa"],
        @[@"ps", @"パシュトー語", @"پښتو"],
        @[@"ku", @"クルド語", @"Kurdî"],
        @[@"tl", @"タガログ語", @"Tagalog"],
    ];
}
static NSString *BCLanguageName(NSString *code) {
    for (NSArray<NSString *> *row in BCLanguages())
        if ([row[0] isEqualToString:code]) return row[1];
    return code.length ? code : @"システム";
}
static NSString *BCUILanguage(void) {
    NSString *stored = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.language.ui"];
    if (stored.length) return stored;
    return [NSLocale preferredLanguages].firstObject ?: @"ja";
}
static NSString *BCWebLanguage(void) {
    NSString *stored = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.language.web"];
    if (stored.length) return stored;
    if ([[NSUserDefaults standardUserDefaults]
            stringForKey:@"baccus.language.ui"].length)
        return BCUILanguage();
    return @"";
}
static NSString *BCAcceptLanguages(void) {
    NSString *web = BCWebLanguage();
    if (!web.length) {
        id pref = BCGet(@"lang19");
        return [pref isEqualToString:@"英語優先"]
            ? @"en-US, en, ja" : @"ja, en-US, en";
    }
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    for (NSString *code in @[web,
            [web componentsSeparatedByString:@"-"].firstObject ?: web,
            @"ja", @"en-US", @"en"])
        if (code.length && ![parts containsObject:code])
            [parts addObject:code];
    return [parts componentsJoinedByString:@", "];
}
static NSString *BCTranslateTarget(void) {
    NSString *web = BCWebLanguage();
    if (web.length) {
        if ([web isEqualToString:@"zh-Hans"]) return @"zh-CN";
        if ([web isEqualToString:@"zh-Hant"]) return @"zh-TW";
        if ([web isEqualToString:@"nb"]) return @"no";
        if ([web isEqualToString:@"fil"]) return @"tl";
        if ([web hasPrefix:@"pt-"] || [web hasPrefix:@"en-"])
            return [web componentsSeparatedByString:@"-"].firstObject;
        return web;
    }
    NSDictionary *langs = @{@"日本語": @"ja", @"英語": @"en",
        @"韓国語": @"ko", @"中国語": @"zh-CN"};
    return langs[BCGet(@"lang03")] ?: @"ja";
}
static NSString *BCEncodeQueryValue(NSString *value) {
    NSMutableCharacterSet *allowed = [NSMutableCharacterSet
        alphanumericCharacterSet];
    [allowed addCharactersInString:@"-._~"];
    return [value stringByAddingPercentEncodingWithAllowedCharacters:allowed]
        ?: @"";
}
static NSString *BCCursorHex(void) {
    return [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.cursor.color"] ?: @"";
}
static UIColor *BCCursorC(void) {
    NSString *hex = BCCursorHex();
    return hex.length ? BCHex(hex) : BCAccentC();
}
static BOOL BCValidHexColor(NSString *value) {
    NSString *hex = [value hasPrefix:@"#"]
        ? [value substringFromIndex:1] : value;
    if (hex.length != 6) return NO;
    return [hex rangeOfCharacterFromSet:
        [[NSCharacterSet characterSetWithCharactersInString:
            @"0123456789abcdefABCDEF"] invertedSet]].location == NSNotFound;
}
static NSArray<NSString *> *BCSettingsSectionTitles(void) {
    NSString *lang = [BCUILanguage()
        componentsSeparatedByString:@"-"].firstObject ?: @"ja";
    NSDictionary *map = @{
        @"en": @[@"General", @"Appearance", @"Home Page", @"Privacy",
            @"Extensions", @"Sync & Input", @"Performance", @"PDF",
            @"DNS", @"Scripts", @"Custom", @"Engine", @"About"],
        @"zh": @[@"通用", @"外观", @"主页", @"隐私", @"扩展功能",
            @"同步与输入", @"性能", @"PDF", @"DNS 设置", @"脚本",
            @"自定义", @"引擎", @"关于"],
        @"ko": @[@"일반", @"모양", @"홈페이지", @"개인정보 보호",
            @"확장 기능", @"동기화 및 입력", @"성능", @"PDF",
            @"DNS 설정", @"스크립트", @"사용자 지정", @"엔진", @"정보"],
        @"es": @[@"General", @"Apariencia", @"Página de inicio",
            @"Privacidad", @"Extensiones", @"Sincronización y entrada",
            @"Rendimiento", @"PDF", @"DNS", @"Scripts", @"Personalizado",
            @"Motor", @"Acerca de"],
        @"fr": @[@"Général", @"Apparence", @"Page d'accueil",
            @"Confidentialité", @"Extensions", @"Synchronisation et saisie",
            @"Performances", @"PDF", @"DNS", @"Scripts", @"Personnalisé",
            @"Moteur", @"À propos"],
        @"de": @[@"Allgemein", @"Erscheinungsbild", @"Startseite",
            @"Datenschutz", @"Erweiterungen", @"Synchronisierung & Eingabe",
            @"Leistung", @"PDF", @"DNS", @"Skripte", @"Anpassen",
            @"Engine", @"Info"],
        @"pt": @[@"Geral", @"Aparência", @"Página inicial",
            @"Privacidade", @"Extensões", @"Sincronização e entrada",
            @"Desempenho", @"PDF", @"DNS", @"Scripts", @"Personalizado",
            @"Motor", @"Sobre"],
        @"ru": @[@"Основные", @"Внешний вид", @"Домашняя страница",
            @"Конфиденциальность", @"Расширения", @"Синхронизация и ввод",
            @"Производительность", @"PDF", @"DNS", @"Скрипты",
            @"Настройка", @"Движок", @"О программе"],
    };
    if (map[lang]) return map[lang];
    return @[@"基本", @"見た目", @"ホームページ", @"プライバシー",
             @"拡張機能", @"同期・入力", @"性能", @"PDF", @"DNS設定",
             @"スクリプト", @"カスタム", @"エンジン", @"About"];
}
static NSString *BCSettingsTitle(void) {
    NSString *lang = [BCUILanguage()
        componentsSeparatedByString:@"-"].firstObject ?: @"ja";
    NSDictionary *map = @{@"en": @"Settings", @"zh": @"设置",
        @"ko": @"설정", @"es": @"Ajustes", @"fr": @"Réglages",
        @"de": @"Einstellungen", @"pt": @"Ajustes",
        @"ru": @"Настройки", @"it": @"Impostazioni",
        @"nl": @"Instellingen", @"tr": @"Ayarlar",
        @"ar": @"الإعدادات", @"hi": @"सेटिंग", @"th": @"การตั้งค่า",
        @"vi": @"Cài đặt", @"id": @"Pengaturan"};
    return map[lang] ?: @"設定";
}
@interface BCCaretField : UITextField
- (void)refreshCaret;
@end
@interface BCCaretField ()
@property (nonatomic, strong) UIView *caretView;
@property (nonatomic, strong) NSTimer *blinkTimer;
@property (nonatomic, assign) BOOL caretOn;
@end
@implementation BCCaretField
- (CGRect)caretRectForPosition:(UITextPosition *)position {
    CGRect rect = [super caretRectForPosition:position];
    rect.size.width = 0;
    return rect;
}
- (void)refreshCaret {
    UITextRange *range = self.selectedTextRange;
    if (!self.isFirstResponder || !range || !range.empty) {
        self.caretView.hidden = YES;
        return;
    }
    if (!self.caretView) {
        self.caretView = [[UIView alloc] init];
        self.caretView.userInteractionEnabled = NO;
        [self addSubview:self.caretView];
    }
    CGRect rect = [super caretRectForPosition:range.start];
    if (rect.size.height <= 0)
        rect.size.height = self.font.lineHeight ?: 17;
    double width = MAX(1, MIN(8, BCNum(@"baccus.cursor.width", 2)));
    CGFloat x = rect.origin.x + (rect.size.width - width) / 2;
    if (self.bounds.size.width > width)
        x = MAX(0, MIN(x, self.bounds.size.width - width));
    self.caretView.frame = CGRectMake(x, rect.origin.y, width,
        rect.size.height);
    self.caretView.backgroundColor = self.tintColor;
    self.caretView.hidden = !self.caretOn;
    [self bringSubviewToFront:self.caretView];
}
- (void)resetBlink {
    [self.blinkTimer invalidate];
    self.blinkTimer = nil;
    self.caretOn = YES;
    if (!self.isFirstResponder) return;
    __weak BCCaretField *weak = self;
    self.blinkTimer = [NSTimer scheduledTimerWithTimeInterval:0.53
        repeats:YES block:^(NSTimer *timer) {
            weak.caretOn = !weak.caretOn;
            [weak refreshCaret];
        }];
}
- (BOOL)becomeFirstResponder {
    BOOL result = [super becomeFirstResponder];
    if (result) {
        [self resetBlink];
        __weak BCCaretField *weak = self;
        dispatch_async(dispatch_get_main_queue(), ^{
            [weak refreshCaret];
        });
    }
    return result;
}
- (BOOL)resignFirstResponder {
    BOOL result = [super resignFirstResponder];
    if (result) {
        [self.blinkTimer invalidate];
        self.blinkTimer = nil;
        self.caretView.hidden = YES;
    }
    return result;
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (!self.window) {
        [self.blinkTimer invalidate];
        self.blinkTimer = nil;
        self.caretView.hidden = YES;
    }
}
- (void)layoutSubviews {
    [super layoutSubviews];
    [self refreshCaret];
}
- (void)setSelectedTextRange:(UITextRange *)range {
    [super setSelectedTextRange:range];
    if (self.isFirstResponder) [self resetBlink];
    [self refreshCaret];
}
- (void)setText:(NSString *)text {
    [super setText:text];
    [self refreshCaret];
}
- (void)insertText:(NSString *)text {
    [super insertText:text];
    [self resetBlink];
    [self refreshCaret];
}
- (void)deleteBackward {
    [super deleteBackward];
    [self resetBlink];
    [self refreshCaret];
}
- (void)tintColorDidChange {
    [super tintColorDidChange];
    [self refreshCaret];
}
@end
static NSArray<NSDictionary *> *BCGestureActions(void) {
    return @[
        @{@"id": @"none", @"name": @"なし"},
        @{@"id": @"back", @"name": @"戻る"},
        @{@"id": @"forward", @"name": @"進む"},
        @{@"id": @"sidebar", @"name": @"サイドバー"},
        @{@"id": @"tabs", @"name": @"タブ一覧"},
        @{@"id": @"newTab", @"name": @"新しいタブ"},
        @{@"id": @"closeTab", @"name": @"タブを閉じる"},
        @{@"id": @"reload", @"name": @"再読み込み"},
        @{@"id": @"settings", @"name": @"設定"},
    ];
}
static NSString *BCGestureActionName(NSString *action) {
    if ([action hasPrefix:@"feature:"]) {
        NSDictionary *f = BCFeatureForKey([action substringFromIndex:8]);
        return f[@"title"] ?: @"カスタム機能";
    }
    for (NSDictionary *item in BCGestureActions())
        if ([item[@"id"] isEqualToString:action]) return item[@"name"];
    return @"なし";
}
static NSString *BCGestureStored(NSString *zone, NSString *dir) {
    NSString *key = [NSString stringWithFormat:@"baccus.gesture.%@.%@", zone, dir];
    NSString *value = [[NSUserDefaults standardUserDefaults] stringForKey:key];
    if (value.length) return value;
    NSDictionary *parent = @{@"leftUpper": @"left", @"leftLower": @"left",
        @"rightUpper": @"right", @"rightLower": @"right",
        @"topLeft": @"top", @"topRight": @"top",
        @"bottomLeft": @"bottom", @"bottomRight": @"bottom"};
    if (parent[zone]) {
        NSString *pkey = [NSString stringWithFormat:@"baccus.gesture.%@.%@",
            parent[zone], dir];
        NSString *pv = [[NSUserDefaults standardUserDefaults]
            stringForKey:pkey];
        if (pv.length) return pv;
    }
    if ([zone hasPrefix:@"left"] && [dir isEqualToString:@"right"])
        return @"back";
    if ([zone hasPrefix:@"right"] && [dir isEqualToString:@"left"])
        return @"forward";
    return @"none";
}
static BOOL BCHighContrast(void) {
    return [BCFeatureValue(BCFeatureForKey(@"highContrast")) boolValue];
}
static double BCFeatureNum(NSString *key, double def) {
    id value = BCFeatureValue(BCFeatureForKey(key));
    return value ? [value doubleValue] : def;
}
static BOOL BCFeatureOn(NSString *key) {
    return [BCFeatureValue(BCFeatureForKey(key)) boolValue];
}
static NSString *BCFeatureStr(NSString *key) {
    id value = BCFeatureValue(BCFeatureForKey(key));
    return [value isKindOfClass:[NSString class]] ? value : @"";
}
static BOOL BCIsDarkTheme(void) {
    NSString *tid = BCTheme()[@"id"];
    return [@[@"dark", @"black", @"blue", @"navy"] containsObject:tid];
}

static NSArray<NSDictionary *> *BCStylePresets(void) {
    return @[
        @{@"id": @"floating", @"name": @"フローティング",
          @"detail": @"下・浮遊"},
        @{@"id": @"flat", @"name": @"フラット", @"detail": @"下・全幅"},
        @{@"id": @"compact", @"name": @"コンパクト", @"detail": @"下・細身"},
        @{@"id": @"bottombar", @"name": @"下部バー", @"detail": @"下・全幅"},
        @{@"id": @"topbar", @"name": @"上部バー", @"detail": @"上・全幅"},
        @{@"id": @"orion", @"name": @"Orion風",
          @"detail": @"下フローティング・角丸14・余白8・高さ42"},
        @{@"id": @"firefox", @"name": @"Firefox風",
          @"detail": @"下バー・角丸8・余白6・高さ46"},
        @{@"id": @"cake", @"name": @"Cake風",
          @"detail": @"下フローティング・角丸26・余白12・高さ48"},
    ];
}
static NSString *BCStyleId(void) {
    NSString *value = BCStr(@"baccus.style.preset", @"floating");
    if ([value isEqualToString:@"top"]) return @"topbar";
    if ([value isEqualToString:@"island"]) return @"floating";
    return value;
}
static NSDictionary *BCStyleSpec(void) {
    NSDictionary *specs = @{
        @"floating": @{@"position": @"bottom", @"radius": @24, @"margin": @10,
                       @"height": @44, @"opacity": @0.96, @"border": @YES,
                       @"icon": @22},
        @"flat": @{@"position": @"bottom", @"radius": @0, @"margin": @0,
                   @"height": @44, @"opacity": @1.0, @"border": @YES,
                   @"icon": @22},
        @"compact": @{@"position": @"bottom", @"radius": @18, @"margin": @8,
                      @"height": @40, @"opacity": @0.97, @"border": @YES,
                      @"icon": @20},
        @"bottombar": @{@"position": @"bottom", @"radius": @0, @"margin": @0,
                        @"height": @48, @"opacity": @1.0, @"border": @YES,
                        @"icon": @22},
        @"topbar": @{@"position": @"top", @"radius": @0, @"margin": @0,
                     @"height": @46, @"opacity": @1.0, @"border": @YES,
                     @"icon": @22},
        @"orion": @{@"position": @"bottom", @"radius": @14, @"margin": @8,
                    @"height": @42, @"opacity": @0.94, @"border": @YES,
                    @"icon": @20},
        @"firefox": @{@"position": @"bottom", @"radius": @8, @"margin": @6,
                      @"height": @46, @"opacity": @1.0, @"border": @YES,
                      @"icon": @22},
        @"cake": @{@"position": @"bottom", @"radius": @26, @"margin": @12,
                   @"height": @48, @"opacity": @0.96, @"border": @NO,
                   @"icon": @22},
    };
    return specs[BCStyleId()] ?: specs[@"floating"];
}
static UIImageSymbolWeight BCIconWeight(void) {
    NSString *value = BCStr(@"baccus.style.iconStroke", @"standard");
    if ([value isEqualToString:@"thin"]) return UIImageSymbolWeightLight;
    if ([value isEqualToString:@"bold"]) return UIImageSymbolWeightBold;
    return UIImageSymbolWeightRegular;
}
static UIImage *BCIcon(NSString *symbol, CGFloat size) {
    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration
        configurationWithPointSize:size weight:BCIconWeight()];
    return [UIImage systemImageNamed:symbol withConfiguration:config];
}
static BOOL BCBarOnTop(void) {
    NSString *position = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.style.position"];
    if (position.length) return [position isEqualToString:@"top"];
    if ([BCStyleSpec()[@"position"] isEqualToString:@"top"]) return YES;
    id feature = BCGet(@"addressBarPosition");
    return [feature isKindOfClass:[NSString class]]
        && [feature isEqualToString:@"上"];
}
static CGFloat BCBarRadius(void) {
    return (CGFloat)MIN(34, MAX(0,
        BCNum(@"baccus.style.radius", [BCStyleSpec()[@"radius"] doubleValue])));
}
static CGFloat BCBarMargin(void) {
    return (CGFloat)MIN(24, MAX(0,
        BCNum(@"baccus.style.margin", [BCStyleSpec()[@"margin"] doubleValue])));
}
static CGFloat BCBarHeight(void) {
    id stored = [[NSUserDefaults standardUserDefaults]
        objectForKey:@"baccus.style.height"];
    if (stored) return (CGFloat)MIN(68, MAX(36, [stored doubleValue]));
    CGFloat base = [BCStyleSpec()[@"height"] doubleValue];
    NSString *density = BCStr(@"baccus.style.density", @"standard");
    if ([density isEqualToString:@"compact"]) base -= 4;
    else if ([density isEqualToString:@"roomy"]) base += 6;
    return (CGFloat)MIN(68, MAX(36, base));
}
static CGFloat BCBarOpacity(void) {
    return (CGFloat)MIN(1.0, MAX(0.5,
        BCNum(@"baccus.style.opacity", [BCStyleSpec()[@"opacity"] doubleValue])));
}
static BOOL BCBarBorder(void) {
    id stored = [[NSUserDefaults standardUserDefaults]
        objectForKey:@"baccus.style.border"];
    if (stored) return [stored boolValue];
    return [BCStyleSpec()[@"border"] boolValue];
}
static CGFloat BCBarIconSize(void) {
    return (CGFloat)MIN(28, MAX(14,
        BCNum(@"baccus.style.iconSize", [BCStyleSpec()[@"icon"] doubleValue])));
}
static void BCApplyStylePreset(NSString *presetId) {
    BCStore(@"baccus.style.preset", presetId);
    NSDictionary *spec = BCStyleSpec();
    BCStore(@"baccus.style.radius", spec[@"radius"]);
    BCStore(@"baccus.style.margin", spec[@"margin"]);
    BCStore(@"baccus.style.height", spec[@"height"]);
    BCStore(@"baccus.style.opacity", spec[@"opacity"]);
    BCStore(@"baccus.style.border", spec[@"border"]);
    BCStore(@"baccus.style.iconSize", spec[@"icon"]);
    BCStore(@"baccus.style.position", spec[@"position"]);
    BCStore(@"baccus.style.density", @"standard");
    BCSet(@"addressBarPosition",
        [spec[@"position"] isEqualToString:@"top"] ? @"上" : @"下");
}
static BOOL BCToolbarTabsButtonOn(void) {
    id stored = [[NSUserDefaults standardUserDefaults]
        objectForKey:@"baccus.toolbar.tabsButton"];
    return stored ? [stored boolValue] : NO;
}

static NSArray<NSDictionary *> *BCSidebarItems(void) {
    NSArray *all = @[
        @{@"id": @"tabs", @"name": @"タブ一覧", @"icon": @"square.on.square"},
        @{@"id": @"bookmarks", @"name": @"ブックマーク", @"icon": @"bookmark"},
        @{@"id": @"history", @"name": @"履歴",
          @"icon": @"clock.arrow.circlepath"},
        @{@"id": @"extensions", @"name": @"拡張機能", @"icon": @"puzzlepiece"},
        @{@"id": @"downloads", @"name": @"ダウンロード",
          @"icon": @"arrow.down.circle"},
        @{@"id": @"my", @"name": @"My", @"icon": @"my"},
        @{@"id": @"settings", @"name": @"設定", @"icon": @"gearshape"},
        @{@"id": @"web:reload", @"name": @"再読込", @"icon": @"arrow.clockwise"},
        @{@"id": @"web:share", @"name": @"共有", @"icon": @"square.and.arrow.up"},
        @{@"id": @"web:find", @"name": @"ページ内検索", @"icon": @"magnifyingglass"},
        @{@"id": @"web:bookmark", @"name": @"ブックマーク", @"icon": @"bookmark"},
        @{@"id": @"web:reader", @"name": @"リーダー", @"icon": @"doc.text"},
        @{@"id": @"web:translate", @"name": @"翻訳", @"icon": @"character.bubble"},
        @{@"id": @"web:tts", @"name": @"読み上げ", @"icon": @"speaker.wave.2"},
        @{@"id": @"web:desktop", @"name": @"デスクトップ表示", @"icon": @"desktopcomputer"},
        @{@"id": @"web:darkpage", @"name": @"ページ色", @"icon": @"circle.lefthalf.filled"},
        @{@"id": @"web:zoomin", @"name": @"拡大", @"icon": @"plus.magnifyingglass"},
        @{@"id": @"web:zoomout", @"name": @"縮小", @"icon": @"minus.magnifyingglass"},
        @{@"id": @"web:copy", @"name": @"リンクをコピー", @"icon": @"doc.on.doc"},
        @{@"id": @"web:qr", @"name": @"QRコード", @"icon": @"qrcode"},
        @{@"id": @"web:screenshot", @"name": @"撮影", @"icon": @"camera"},
        @{@"id": @"web:pdfopen", @"name": @"PDFを開く", @"icon": @"doc"},
        @{@"id": @"web:pdfsave", @"name": @"PDFを保存", @"icon": @"arrow.down.doc"},
        @{@"id": @"web:print", @"name": @"印刷", @"icon": @"printer"},
        @{@"id": @"web:offline", @"name": @"オフライン保存", @"icon": @"arrow.down.circle"},
        @{@"id": @"web:pwa", @"name": @"PWA・ホームに追加", @"icon": @"house"},
        @{@"id": @"web:pwamanage", @"name": @"PWA管理", @"icon": @"square.grid.2x2"},
        @{@"id": @"web:pageinfo", @"name": @"ページ情報", @"icon": @"info.circle"},
        @{@"id": @"web:source", @"name": @"ページソース", @"icon": @"chevron.left.forwardslash.chevron.right"},
        @{@"id": @"web:images", @"name": @"ページ画像", @"icon": @"photo.on.rectangle"},
        @{@"id": @"web:reading", @"name": @"リーディングリスト", @"icon": @"eyeglasses"},
        @{@"id": @"web:password", @"name": @"パスワード入力", @"icon": @"key"},
        @{@"id": @"web:extstore", @"name": @"拡張機能ストア", @"icon": @"bag"},
        @{@"id": @"web:extfile", @"name": @"拡張機能をファイルから追加", @"icon": @"puzzlepiece"},
        @{@"id": @"web:downloads", @"name": @"ダウンロード", @"icon": @"arrow.down.circle"},
        @{@"id": @"web:voice", @"name": @"音声検索", @"icon": @"mic"},
        @{@"id": @"web:summary", @"name": @"要約", @"icon": @"text.alignleft"},
        @{@"id": @"web:pip", @"name": @"ピクチャインピクチャ", @"icon": @"pip.enter"},
        @{@"id": @"web:fullscreen", @"name": @"フルスクリーン", @"icon": @"arrow.up.left.and.arrow.down.right"},
        @{@"id": @"web:split", @"name": @"分割表示", @"icon": @"rectangle.split.2x1"},
        @{@"id": @"web:home", @"name": @"ホームページ", @"icon": @"house"},
        @{@"id": @"web:newtab", @"name": @"新しいタブ", @"icon": @"plus.square"},
        @{@"id": @"web:privatetab", @"name": @"プライベートタブ", @"icon": @"eyeglasses"},
        @{@"id": @"web:closetab", @"name": @"タブを閉じる", @"icon": @"xmark.square"},
        @{@"id": @"web:reopen", @"name": @"閉じたタブを戻す", @"icon": @"arrow.uturn.backward.square"},
        @{@"id": @"web:actualsize", @"name": @"等倍表示", @"icon": @"rectangle"},
        @{@"id": @"web:remote", @"name": @"FTP / Gopherを開く", @"icon": @"globe"},
        @{@"id": @"web:tor", @"name": @"Tor", @"icon": @"network"},
    ];
    NSArray *order = [[NSUserDefaults standardUserDefaults]
        arrayForKey:@"baccus.sidebar.order"];
    if (!order.count) return all;
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *itemId in order)
        for (NSDictionary *item in all)
            if ([item[@"id"] isEqualToString:itemId]
                && ![out containsObject:item]) [out addObject:item];
    for (NSDictionary *item in all)
        if (![out containsObject:item]) [out addObject:item];
    return out;
}
static BOOL BCSidebarItemOn(NSString *itemId) {
    if ([itemId isEqualToString:@"my"]) return YES;
    id v = [[NSUserDefaults standardUserDefaults]
        objectForKey:[@"baccus.sidebar." stringByAppendingString:itemId]];
    if (v) return [v boolValue];
    return ![itemId hasPrefix:@"web:"];
}

static NSString *BCMyIconPath(void) {
    return [BCAppDocumentsDir()
        stringByAppendingPathComponent:@"baccus-my-icon.png"];
}
static UIImage *BCMyCustomIcon(void) {
    static UIImage *cached = nil;
    static NSDate *cachedDate = nil;
    NSDictionary *attrs = [[NSFileManager defaultManager]
        attributesOfItemAtPath:BCMyIconPath() error:nil];
    NSDate *date = attrs[NSFileModificationDate];
    if (!date) { cached = nil; cachedDate = nil; return nil; }
    if (cached && [cachedDate isEqualToDate:date]) return cached;
    cached = [UIImage imageWithContentsOfFile:BCMyIconPath()];
    cachedDate = date;
    return cached;
}
static UIImage *BCMyIcon(CGFloat size) {
    CGFloat side = MAX(14, size);
    UIImage *custom = BCMyCustomIcon();
    if (custom) {
        UIGraphicsImageRendererFormat *cf =
            [UIGraphicsImageRendererFormat defaultFormat];
        cf.opaque = NO;
        cf.scale = [UIScreen mainScreen].scale;
        UIGraphicsImageRenderer *cr = [[UIGraphicsImageRenderer alloc]
            initWithSize:CGSizeMake(side, side) format:cf];
        UIImage *round = [cr imageWithActions:
            ^(UIGraphicsImageRendererContext *context) {
                [[UIBezierPath bezierPathWithOvalInRect:
                    CGRectMake(0, 0, side, side)] addClip];
                CGFloat scale = MAX(side / custom.size.width,
                    side / custom.size.height);
                CGSize draw = CGSizeMake(custom.size.width * scale,
                    custom.size.height * scale);
                [custom drawInRect:CGRectMake((side - draw.width) / 2,
                    (side - draw.height) / 2, draw.width, draw.height)];
            }];
        return [round imageWithRenderingMode:
            UIImageRenderingModeAlwaysOriginal];
    }
    UIGraphicsImageRendererFormat *format =
        [UIGraphicsImageRendererFormat defaultFormat];
    format.opaque = NO;
    format.scale = [UIScreen mainScreen].scale;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc]
        initWithSize:CGSizeMake(side, side) format:format];
    UIImage *image = [renderer imageWithActions:
        ^(UIGraphicsImageRendererContext *context) {
            UIImageSymbolWeight weight = BCIconWeight();
            CGFloat line = (weight == UIImageSymbolWeightLight ? 1.3
                : weight == UIImageSymbolWeightBold ? 2.3 : 1.7)
                * side / 22.0;
            UIFontWeight fontWeight = weight == UIImageSymbolWeightLight
                ? UIFontWeightLight
                : weight == UIImageSymbolWeightBold
                    ? UIFontWeightBold : UIFontWeightRegular;
            [[UIColor blackColor] setStroke];
            [[UIColor blackColor] setFill];
            UIBezierPath *circle = [UIBezierPath bezierPathWithOvalInRect:
                CGRectInset(CGRectMake(0, 0, side, side),
                    line / 2 + 0.5, line / 2 + 0.5)];
            circle.lineWidth = line;
            [circle stroke];
            NSMutableParagraphStyle *style =
                [[NSMutableParagraphStyle alloc] init];
            style.alignment = NSTextAlignmentCenter;
            NSDictionary *attrs = @{
                NSFontAttributeName: [UIFont systemFontOfSize:side * 0.5
                    weight:fontWeight],
                NSForegroundColorAttributeName: [UIColor blackColor],
                NSParagraphStyleAttributeName: style,
            };
            [@"M" drawInRect:CGRectMake(0, side * 0.22, side, side * 0.56)
                withAttributes:attrs];
        }];
    return [image imageWithRenderingMode:UIImageRenderingModeAlwaysTemplate];
}
static UIImage *BCItemIcon(NSString *icon, CGFloat size) {
    if (!icon.length || [icon isEqualToString:@"my"]) return BCMyIcon(size);
    return BCIcon(icon, size);
}
static NSArray<NSDictionary *> *BCWebMenuItems(void) {
    return @[
        @{@"id": @"web:tor", @"name": @"Tor",
          @"icon": @"network", @"detail": @"Tor"},
        @{@"id": @"web:reload", @"name": @"再読込",
          @"icon": @"arrow.clockwise", @"detail": @"ページ"},
        @{@"id": @"web:back", @"name": @"戻る",
          @"icon": @"chevron.backward", @"detail": @"ページ"},
        @{@"id": @"web:forward", @"name": @"進む",
          @"icon": @"chevron.forward", @"detail": @"ページ"},
        @{@"id": @"web:home", @"name": @"Home Page",
          @"icon": @"house", @"detail": @"ページ"},
        @{@"id": @"feature:findInPage", @"name": @"ページ内検索",
          @"icon": @"magnifyingglass", @"detail": @"ページ"},
        @{@"id": @"feature:readerMode", @"name": @"リーダーモード",
          @"icon": @"doc.text", @"detail": @"ページ"},
        @{@"id": @"web:translate", @"name": @"翻訳",
          @"icon": @"character.bubble", @"detail": @"ページ"},
        @{@"id": @"web:tts", @"name": @"読み上げ",
          @"icon": @"speaker.wave.2", @"detail": @"ページ"},
        @{@"id": @"feature:tts07", @"name": @"読み上げ操作",
          @"icon": @"speaker.wave.3", @"detail": @"ページ"},
        @{@"id": @"web:desktop", @"name": @"デスクトップ表示",
          @"icon": @"desktopcomputer", @"detail": @"ページ"},
        @{@"id": @"web:fullscreen", @"name": @"フルスクリーン",
          @"icon": @"arrow.up.left.and.arrow.down.right", @"detail": @"ページ"},
        @{@"id": @"feature:pictureInPicture", @"name": @"ピクチャインピクチャ",
          @"icon": @"pip.enter", @"detail": @"ページ"},
        @{@"id": @"feature:sharePage", @"name": @"共有",
          @"icon": @"square.and.arrow.up", @"detail": @"共有・保存"},
        @{@"id": @"web:copy", @"name": @"リンクをコピー",
          @"icon": @"doc.on.doc", @"detail": @"共有・保存"},
        @{@"id": @"feature:urlQRCode", @"name": @"URLのQRコード",
          @"icon": @"qrcode", @"detail": @"共有・保存"},
        @{@"id": @"web:bookmark", @"name": @"ブックマーク",
          @"icon": @"bookmark", @"detail": @"共有・保存"},
        @{@"id": @"web:reading", @"name": @"リーディングリストに追加",
          @"icon": @"eyeglasses", @"detail": @"共有・保存"},
        @{@"id": @"web:offline", @"name": @"オフライン保存",
          @"icon": @"arrow.down.circle", @"detail": @"共有・保存"},
        @{@"id": @"feature:savePDF", @"name": @"PDFを保存",
          @"icon": @"arrow.down.doc", @"detail": @"共有・保存"},
        @{@"id": @"feature:print01", @"name": @"印刷",
          @"icon": @"printer", @"detail": @"共有・保存"},
        @{@"id": @"web:screenshot", @"name": @"スクリーンショット",
          @"icon": @"camera", @"detail": @"共有・保存"},
        @{@"id": @"feature:shot05", @"name": @"画面録画",
          @"icon": @"record.circle", @"detail": @"共有・保存"},
        @{@"id": @"feature:externalAppMenu", @"name": @"外部アプリで開く",
          @"icon": @"arrow.up.forward.app", @"detail": @"共有・保存"},
        @{@"id": @"web:newtab", @"name": @"新しいタブ",
          @"icon": @"plus.square", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"feature:duplicateTab", @"name": @"タブ複製",
          @"icon": @"plus.square.on.square", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"web:closetab", @"name": @"タブを閉じる",
          @"icon": @"xmark.square", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"web:reopen", @"name": @"閉じたタブを戻す",
          @"icon": @"arrow.uturn.backward.square", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"feature:recentClosed", @"name": @"最近閉じたタブ",
          @"icon": @"clock.arrow.circlepath", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"feature:pinnedTabs", @"name": @"ピン留め",
          @"icon": @"pin", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"web:privatetab", @"name": @"プライベートタブ",
          @"icon": @"eyeglasses", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"feature:containerTabs", @"name": @"コンテナタブ",
          @"icon": @"square.grid.2x2", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"feature:tabGroups", @"name": @"タブグループ",
          @"icon": @"square.stack.3d.up", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"feature:wsx05", @"name": @"ワークスペース",
          @"icon": @"rectangle.3.group", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"web:split", @"name": @"分割表示",
          @"icon": @"rectangle.split.2x1", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"feature:win06", @"name": @"タブを別ウィンドウ化",
          @"icon": @"macwindow", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"feature:win07", @"name": @"ウィンドウ一覧",
          @"icon": @"macwindow.on.rectangle", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"tabs", @"name": @"タブ検索",
          @"icon": @"magnifyingglass", @"detail": @"タブ・ウィンドウ"},
        @{@"id": @"web:pwa", @"name": @"PWAをインストール",
          @"icon": @"house", @"detail": @"PWA"},
        @{@"id": @"web:pwa", @"name": @"ホーム画面に追加",
          @"icon": @"plus.app", @"detail": @"PWA"},
        @{@"id": @"feature:pwa02", @"name": @"PWA管理",
          @"icon": @"square.grid.2x2", @"detail": @"PWA"},
        @{@"id": @"feature:pwa07", @"name": @"PWA共有",
          @"icon": @"square.and.arrow.up", @"detail": @"PWA"},
        @{@"id": @"web:pdfopen", @"name": @"PDFを開く",
          @"icon": @"doc", @"detail": @"ファイル"},
        @{@"id": @"downloads", @"name": @"ダウンロード",
          @"icon": @"arrow.down.circle", @"detail": @"ファイル"},
        @{@"id": @"feature:downloadsList", @"name": @"ダウンロード管理",
          @"icon": @"arrow.down.circle", @"detail": @"ファイル"},
        @{@"id": @"feature:downloadResume", @"name": @"ダウンロード再開",
          @"icon": @"arrow.clockwise.circle", @"detail": @"ファイル"},
        @{@"id": @"feature:file04", @"name": @"ファイル操作",
          @"icon": @"folder", @"detail": @"ファイル"},
        @{@"id": @"web:remote", @"name": @"FTP / Gopherを開く",
          @"icon": @"globe", @"detail": @"ファイル"},
        @{@"id": @"feature:pageInfo", @"name": @"ページ情報",
          @"icon": @"info.circle", @"detail": @"調べる"},
        @{@"id": @"feature:sitePermissions", @"name": @"サイト権限",
          @"icon": @"lock.shield", @"detail": @"調べる"},
        @{@"id": @"feature:viewSource", @"name": @"ページソース",
          @"icon": @"chevron.left.forwardslash.chevron.right", @"detail": @"調べる"},
        @{@"id": @"feature:consoleLog", @"name": @"コンソールログ",
          @"icon": @"terminal", @"detail": @"調べる"},
        @{@"id": @"feature:dev05", @"name": @"検査・計測",
          @"icon": @"wrench.and.screwdriver", @"detail": @"調べる"},
        @{@"id": @"feature:img17", @"name": @"ページ画像一覧",
          @"icon": @"photo.on.rectangle", @"detail": @"調べる"},
        @{@"id": @"feature:sea07", @"name": @"画像で検索",
          @"icon": @"photo", @"detail": @"調べる"},
        @{@"id": @"feature:lang13", @"name": @"辞書",
          @"icon": @"book", @"detail": @"調べる"},
        @{@"id": @"web:summary", @"name": @"AI要約",
          @"icon": @"text.alignleft", @"detail": @"調べる"},
        @{@"id": @"feature:aix03", @"name": @"AI質問応答",
          @"icon": @"questionmark.bubble", @"detail": @"調べる"},
        @{@"id": @"web:summary", @"name": @"AI文章作成",
          @"icon": @"pencil.line", @"detail": @"調べる"},
        @{@"id": @"web:summary", @"name": @"AI説明",
          @"icon": @"text.bubble", @"detail": @"調べる"},
        @{@"id": @"web:summary", @"name": @"AI整理提案",
          @"icon": @"list.bullet.rectangle", @"detail": @"調べる"},
        @{@"id": @"web:summary", @"name": @"AI抽出・分析",
          @"icon": @"doc.text.magnifyingglass", @"detail": @"調べる"},
        @{@"id": @"feature:voiceSearch", @"name": @"音声検索",
          @"icon": @"mic", @"detail": @"入力・音声"},
        @{@"id": @"feature:audio12", @"name": @"音声メモ・録音",
          @"icon": @"mic.circle", @"detail": @"入力・音声"},
        @{@"id": @"feature:gestureTest", @"name": @"ジェスチャテスト",
          @"icon": @"hand.draw", @"detail": @"入力・音声"},
        @{@"id": @"feature:drawingGestures", @"name": @"描画ジェスチャ",
          @"icon": @"scribble", @"detail": @"入力・音声"},
        @{@"id": @"feature:macro01", @"name": @"マクロ",
          @"icon": @"play.rectangle", @"detail": @"入力・音声"},
        @{@"id": @"feature:cam01", @"name": @"カメラ読み取り",
          @"icon": @"camera.viewfinder", @"detail": @"カメラ・位置"},
        @{@"id": @"feature:geo02", @"name": @"位置情報・地図",
          @"icon": @"location", @"detail": @"カメラ・位置"},
        @{@"id": @"history", @"name": @"履歴",
          @"icon": @"clock.arrow.circlepath", @"detail": @"データ"},
        @{@"id": @"bookmarks", @"name": @"ブックマーク一覧",
          @"icon": @"bookmark", @"detail": @"データ"},
        @{@"id": @"feature:exportImportBookmarks", @"name": @"ブックマーク書き出し／読み込み",
          @"icon": @"arrow.up.arrow.down", @"detail": @"データ"},
        @{@"id": @"feature:pw06", @"name": @"パスワード管理",
          @"icon": @"key", @"detail": @"データ"},
        @{@"id": @"feature:pw10", @"name": @"パスワード書き出し／読み込み",
          @"icon": @"key.horizontal", @"detail": @"データ"},
        @{@"id": @"feature:data201", @"name": @"サイトデータ",
          @"icon": @"cylinder", @"detail": @"データ"},
        @{@"id": @"feature:data202", @"name": @"データ削除",
          @"icon": @"trash", @"detail": @"データ"},
        @{@"id": @"feature:clearCache", @"name": @"キャッシュ削除",
          @"icon": @"trash.circle", @"detail": @"データ"},
        @{@"id": @"feature:off10", @"name": @"オフライン管理",
          @"icon": @"arrow.down.circle", @"detail": @"データ"},
        @{@"id": @"feature:sync03", @"name": @"設定の書き出し／読み込み",
          @"icon": @"arrow.up.arrow.down.circle", @"detail": @"データ"},
        @{@"id": @"feature:sync19", @"name": @"データ書き出し",
          @"icon": @"square.and.arrow.up", @"detail": @"データ"},
        @{@"id": @"feature:fileSync", @"name": @"ファイル同期",
          @"icon": @"arrow.triangle.2.circlepath", @"detail": @"データ"},
        @{@"id": @"feature:data210", @"name": @"他ブラウザから読み込み",
          @"icon": @"square.and.arrow.down", @"detail": @"データ"},
        @{@"id": @"feature:data218", @"name": @"リセット・初期化",
          @"icon": @"arrow.counterclockwise", @"detail": @"データ"},
        @{@"id": @"feature:notify06", @"name": @"サイト通知",
          @"icon": @"bell", @"detail": @"通知・その他"},
        @{@"id": @"feature:notify12", @"name": @"通知履歴",
          @"icon": @"bell.badge", @"detail": @"通知・その他"},
        @{@"id": @"feature:notify16", @"name": @"タイマー・リマインダー",
          @"icon": @"timer", @"detail": @"通知・その他"},
        @{@"id": @"feature:media218", @"name": @"自動再生の許可サイト",
          @"icon": @"play.circle", @"detail": @"通知・その他"},
        @{@"id": @"feature:pay04", @"name": @"決済・購入履歴",
          @"icon": @"creditcard", @"detail": @"通知・その他"},
        @{@"id": @"feature:wid19", @"name": @"ウィジェット編集",
          @"icon": @"square.grid.3x3", @"detail": @"通知・その他"},
        @{@"id": @"feature:share213", @"name": @"クリップボード履歴",
          @"icon": @"doc.on.clipboard", @"detail": @"通知・その他"},
        @{@"id": @"feature:sharex11", @"name": @"共有履歴",
          @"icon": @"clock.arrow.circlepath", @"detail": @"通知・その他"},
        @{@"id": @"feature:sea19", @"name": @"ショートカット一覧",
          @"icon": @"keyboard", @"detail": @"通知・その他"},
        @{@"id": @"feature:panel16", @"name": @"My・固定ボタン編集",
          @"icon": @"slider.horizontal.3", @"detail": @"通知・その他"},
        @{@"id": @"feature:sidebarAddPanel", @"name": @"サイドバー項目編集",
          @"icon": @"sidebar.left", @"detail": @"通知・その他"},
        @{@"id": @"feature:sidebarBackupLayout", @"name": @"サイドバー配置の書き出し",
          @"icon": @"square.and.arrow.up", @"detail": @"通知・その他"},
        @{@"id": @"web:extstore", @"name": @"拡張機能ストア",
          @"icon": @"bag", @"detail": @"通知・その他"},
        @{@"id": @"extensions", @"name": @"拡張機能",
          @"icon": @"puzzlepiece", @"detail": @"通知・その他"},
        @{@"id": @"settings", @"name": @"ユーザースクリプト",
          @"icon": @"scroll", @"detail": @"通知・その他"},
        @{@"id": @"settings", @"name": @"設定",
          @"icon": @"gearshape", @"detail": @"通知・その他"},
    ];
}
static void BCAddCatalogItem(NSMutableArray<NSDictionary *> *out,
                             NSMutableSet<NSString *> *seen,
                             NSDictionary *item) {
    NSString *itemId = item[@"id"] ?: @"";
    if (!itemId.length || [seen containsObject:itemId]) return;
    [seen addObject:itemId];
    [out addObject:item];
}
static NSArray<NSDictionary *> *BCMyCatalog(void) {
    static NSArray<NSDictionary *> *cached = nil;
    if (cached) return cached;
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    NSMutableSet<NSString *> *seen = [NSMutableSet set];
    for (NSDictionary *item in BCSidebarItems()) {
        NSString *itemId = item[@"id"] ?: @"";
        if ([itemId hasPrefix:@"web:"] || [itemId isEqualToString:@"settings"])
            continue;
        BCAddCatalogItem(out, seen,
            @{@"id": itemId, @"name": item[@"name"] ?: @"",
              @"icon": item[@"icon"] ?: @"", @"detail": @"サイドバー"});
    }
    for (NSDictionary *item in BCWebMenuItems()) {
        if ([item[@"id"] isEqualToString:@"settings"]) continue;
        BCAddCatalogItem(out, seen, item);
    }
    for (NSDictionary *item in BCSidebarItems()) {
        NSString *itemId = item[@"id"] ?: @"";
        if (![itemId hasPrefix:@"web:"]) continue;
        BCAddCatalogItem(out, seen,
            @{@"id": itemId, @"name": item[@"name"] ?: @"",
              @"icon": item[@"icon"] ?: @"", @"detail": @"Web操作"});
    }
    BCAddCatalogItem(out, seen,
        @{@"id": @"settings", @"name": @"設定",
          @"icon": @"gearshape", @"detail": @""});
    for (NSDictionary *feature in BCFeatures()) {
        if (![feature[@"type"] isEqualToString:@"a"]) continue;
        if (![feature[@"key"] length]) continue;
        BCAddCatalogItem(out, seen, @{
            @"id": [@"feature:" stringByAppendingString:feature[@"key"]],
            @"name": feature[@"title"] ?: feature[@"key"],
            @"icon": @"bolt",
            @"detail": feature[@"category"] ?: @""});
    }
    cached = [out copy];
    return cached;
}
static NSDictionary *BCMyCatalogItem(NSString *itemId) {
    if ([itemId isEqualToString:@"site"])
        return @{@"id": @"site", @"name": @"サイト", @"icon": @"globe",
            @"detail": @""};
    if ([itemId isEqualToString:@"rss"])
        return @{@"id": @"rss", @"name": @"RSS",
            @"icon": @"dot.radiowaves.left.and.right", @"detail": @""};
    for (NSDictionary *item in BCMyCatalog())
        if ([item[@"id"] isEqualToString:itemId]) return item;
    return nil;
}
static NSDictionary *BCMyResolvedItem(NSDictionary *item) {
    NSString *itemId = item[@"id"] ?: @"";
    NSDictionary *base = BCMyCatalogItem(itemId) ?: @{};
    NSString *name = [item[@"title"] length] ? item[@"title"]
        : base[@"name"] ?: itemId;
    NSString *detail = [item[@"url"] length] ? item[@"url"]
        : base[@"detail"] ?: @"";
    return @{@"id": itemId, @"name": name,
        @"icon": base[@"icon"] ?: @"globe", @"detail": detail,
        @"url": item[@"url"] ?: @""};
}
static NSMutableArray<NSDictionary *> *BCMyItems(void) {
    id stored = [[NSUserDefaults standardUserDefaults]
        objectForKey:@"baccus.my.items"];
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    if ([stored isKindOfClass:[NSArray class]]) {
        for (id item in stored)
            if ([item isKindOfClass:[NSDictionary class]]
                && [item[@"id"] isKindOfClass:[NSString class]]
                && [item[@"id"] length])
                [out addObject:item];
        return out;
    }
    [out addObjectsFromArray:@[
        @{@"id": @"web:reload", @"title": @"再読込"},
        @{@"id": @"feature:findInPage", @"title": @"ページ内検索"},
        @{@"id": @"feature:sharePage", @"title": @"共有"},
        @{@"id": @"web:bookmark", @"title": @"ブックマーク"},
        @{@"id": @"web:desktop", @"title": @"デスクトップ表示"},
        @{@"id": @"settings", @"title": @"設定"},
    ]];
    return out;
}
static void BCSaveMyItems(NSArray<NSDictionary *> *items) {
    [[NSUserDefaults standardUserDefaults] setObject:items ?: @[]
        forKey:@"baccus.my.items"];
}
static NSMutableArray<NSDictionary *> *BCPinnedItems(void) {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (![defaults boolForKey:@"baccus.toolbar.pinnedRssRemoved"]) {
        [defaults setBool:YES forKey:@"baccus.toolbar.pinnedRssRemoved"];
        id existing = [defaults objectForKey:@"baccus.toolbar.pinned"];
        if ([existing isKindOfClass:[NSArray class]]) {
            NSMutableArray *kept = [NSMutableArray array];
            for (id item in existing)
                if (![item isKindOfClass:[NSDictionary class]]
                    || ![item[@"id"] isEqualToString:@"rss"])
                    [kept addObject:item];
            [defaults setObject:kept forKey:@"baccus.toolbar.pinned"];
        } else if ([existing isKindOfClass:[NSDictionary class]]
            && [existing[@"id"] isEqualToString:@"rss"]) {
            [defaults setObject:@[] forKey:@"baccus.toolbar.pinned"];
        }
    }
    id stored = [defaults objectForKey:@"baccus.toolbar.pinned"];
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    if ([stored isKindOfClass:[NSArray class]]) {
        for (id item in stored)
            if ([item isKindOfClass:[NSDictionary class]]
                && [item[@"id"] isKindOfClass:[NSString class]]
                && [item[@"id"] length]
                && ![item[@"id"] isEqualToString:@"none"]
                && out.count < 4)
                [out addObject:item];
        return out;
    }
    if ([stored isKindOfClass:[NSDictionary class]]) {
        NSString *itemId = stored[@"id"];
        if ([itemId isKindOfClass:[NSString class]] && itemId.length
            && ![itemId isEqualToString:@"none"])
            [out addObject:stored];
        return out;
    }
    return out;
}
static void BCSavePinnedItems(NSArray<NSDictionary *> *items) {
    NSArray *next = items.count > 4
        ? [items subarrayWithRange:NSMakeRange(0, 4)] : items ?: @[];
    [[NSUserDefaults standardUserDefaults] setObject:next
        forKey:@"baccus.toolbar.pinned"];
}
static BOOL BCPinnedVisible(void) {
    id stored = [[NSUserDefaults standardUserDefaults]
        objectForKey:@"baccus.toolbar.pinnedVisible"];
    return stored ? [stored boolValue] : YES;
}
static void BCSavePinnedVisible(BOOL visible) {
    [[NSUserDefaults standardUserDefaults] setBool:visible
        forKey:@"baccus.toolbar.pinnedVisible"];
}

static NSString *BCSessionFilePath(void) {
    return [BCAppDocumentsDir()
        stringByAppendingPathComponent:@"baccus-session.json"];
}
static NSArray *BCLoadSavedTabs(void) {
    NSData *data = [NSData dataWithContentsOfFile:BCSessionFilePath()];
    id obj = data ? [NSJSONSerialization JSONObjectWithData:data
        options:0 error:nil] : nil;
    if (![obj isKindOfClass:[NSArray class]]) return @[];
    NSMutableArray *tabs = [NSMutableArray array];
    for (id entry in obj) {
        if (![entry isKindOfClass:[NSDictionary class]]) continue;
        id url = entry[@"url"];
        id title = entry[@"title"];
        [tabs addObject:@{
            @"url": [url isKindOfClass:[NSString class]]
                ? url : @"home://page",
            @"title": [title isKindOfClass:[NSString class]]
                ? title : @"",
        }];
    }
    return tabs;
}
static NSString *BCDocumentsDir(NSString *name) {
    NSString *docs = BCAppDocumentsDir();
    NSString *dir = [docs stringByAppendingPathComponent:name];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

static NSString *BCPhotoThemePath(void) {
    NSString *docs = BCAppDocumentsDir();
    return [docs stringByAppendingPathComponent:@"baccus-theme-photo.jpg"];
}
static BOOL BCPhotoThemeOn(void) {
    return [[NSUserDefaults standardUserDefaults]
        boolForKey:@"baccus.theme.photo.enabled"]
        && [[NSFileManager defaultManager]
            fileExistsAtPath:BCPhotoThemePath()];
}
static UIImage *BCPhotoThemeImage(void) {
    static UIImage *cached = nil;
    static NSDate *cachedDate = nil;
    if (!BCPhotoThemeOn()) { cached = nil; cachedDate = nil; return nil; }
    NSDictionary *attrs = [[NSFileManager defaultManager]
        attributesOfItemAtPath:BCPhotoThemePath() error:nil];
    NSDate *date = attrs[NSFileModificationDate];
    if (cached && [cachedDate isEqualToDate:date]) return cached;
    cached = [UIImage imageWithContentsOfFile:BCPhotoThemePath()];
    cachedDate = date;
    return cached;
}
static void BCApplyPhotoBackground(UIView *host) {
    if (!host) return;
    UIImage *image = BCPhotoThemeImage();
    UIView *wrap = nil;
    for (UIView *sub in host.subviews)
        if (sub.tag == 9911) { wrap = sub; break; }
    if (!image) {
        [wrap removeFromSuperview];
        return;
    }
    if (!wrap) {
        wrap = [[UIView alloc] init];
        wrap.tag = 9911;
        wrap.userInteractionEnabled = NO;
        wrap.autoresizingMask = UIViewAutoresizingFlexibleWidth
            | UIViewAutoresizingFlexibleHeight;
        UIImageView *iv = [[UIImageView alloc] init];
        iv.tag = 9912;
        iv.contentMode = UIViewContentModeScaleAspectFill;
        iv.clipsToBounds = YES;
        iv.autoresizingMask = UIViewAutoresizingFlexibleWidth
            | UIViewAutoresizingFlexibleHeight;
        [wrap addSubview:iv];
        UIVisualEffectView *blur = [[UIVisualEffectView alloc]
            initWithEffect:[UIBlurEffect
                effectWithStyle:UIBlurEffectStyleSystemMaterial]];
        blur.tag = 9913;
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth
            | UIViewAutoresizingFlexibleHeight;
        [wrap addSubview:blur];
        UIView *overlay = [[UIView alloc] init];
        overlay.tag = 9914;
        overlay.autoresizingMask = UIViewAutoresizingFlexibleWidth
            | UIViewAutoresizingFlexibleHeight;
        [wrap addSubview:overlay];
        [host insertSubview:wrap atIndex:0];
    }
    wrap.frame = host.bounds;
    wrap.clipsToBounds = YES;
    UIImageView *iv = [wrap viewWithTag:9912];
    iv.frame = wrap.bounds;
    iv.image = image;
    double pScale = MIN(3.0, MAX(0.5,
        BCNum(@"baccus.theme.photo.scale", 100) / 100.0));
    double pX = BCNum(@"baccus.theme.photo.offsetX", 0);
    double pY = BCNum(@"baccus.theme.photo.offsetY", 0);
    double pRot = BCNum(@"baccus.theme.photo.rotation", 0)
        * M_PI / 180.0;
    iv.transform = CGAffineTransformConcat(
        CGAffineTransformMakeScale(pScale, pScale),
        CGAffineTransformConcat(
            CGAffineTransformMakeRotation(pRot),
            CGAffineTransformMakeTranslation(pX, pY)));
    iv.alpha = MIN(1.0, MAX(0.1,
        BCNum(@"baccus.theme.photo.opacity", 100) / 100.0));
    UIVisualEffectView *blur = [wrap viewWithTag:9913];
    blur.frame = wrap.bounds;
    double blurValue = BCNum(@"baccus.theme.photo.blur", 6);
    blur.alpha = MIN(1.0, MAX(0.0, blurValue / 24.0));
    blur.hidden = blurValue <= 0;
    UIView *overlay = [wrap viewWithTag:9914];
    overlay.frame = wrap.bounds;
    double overlayAlpha = MIN(0.80, MAX(0.0,
        BCNum(@"baccus.theme.photo.overlay", 40) / 100.0));
    double brightness = BCNum(@"baccus.theme.photo.brightness", 0);
    UIColor *base = BCBgC();
    if (brightness > 0)
        base = [UIColor colorWithWhite:1 alpha:MIN(1.0, brightness / 100.0)];
    else if (brightness < 0)
        base = [UIColor colorWithWhite:0 alpha:MIN(1.0, -brightness / 100.0)];
    overlay.backgroundColor = brightness == 0
        ? [base colorWithAlphaComponent:overlayAlpha]
        : [base colorWithAlphaComponent:MAX(overlayAlpha,
            MIN(0.80, fabs(brightness) / 100.0))];
    [host sendSubviewToBack:wrap];
}
static void BCApplyThemeToVC(UIViewController *vc) {
    vc.view.backgroundColor = BCPhotoThemeOn()
        ? [UIColor clearColor] : BCBgC();
    vc.overrideUserInterfaceStyle = BCIsDarkTheme()
        ? UIUserInterfaceStyleDark : UIUserInterfaceStyleLight;
    UINavigationBar *bar = vc.navigationController.navigationBar;
    bar.barTintColor = BCPhotoThemeOn()
        ? [BCBgC() colorWithAlphaComponent:0.72] : BCBgC();
    bar.tintColor = BCAccentC();
    bar.titleTextAttributes = @{NSForegroundColorAttributeName: BCTextC()};
    bar.shadowImage = [[UIImage alloc] init];
    BCApplyPhotoBackground(vc.view);
    if ([vc isKindOfClass:[UITableViewController class]]) {
        UITableView *table = [(UITableViewController *)vc tableView];
        table.backgroundColor = BCPhotoThemeOn()
            ? [UIColor clearColor] : BCBgC();
        table.separatorColor = [BCMutedC() colorWithAlphaComponent:0.25];
    }
}

static UITableViewCell *BCBaseCell(UITableViewCellStyle style) {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:style
                                                   reuseIdentifier:nil];
    cell.backgroundColor = BCPhotoThemeOn()
        ? [BCPanelC() colorWithAlphaComponent:0.82] : BCPanelC();
    cell.textLabel.textColor = BCTextC();
    cell.textLabel.font = [UIFont systemFontOfSize:15];
    cell.detailTextLabel.textColor = BCMutedC();
    cell.detailTextLabel.font = [UIFont systemFontOfSize:13];
    cell.tintColor = BCAccentC();
    return cell;
}

@interface BCChoiceVC : UITableViewController
@property (nonatomic, copy) NSString *choiceTitle;
@property (nonatomic, strong) NSArray<NSDictionary *> *options;
@property (nonatomic, copy) NSString *defaultsKey;
@property (nonatomic, copy) void (^onPick)(NSString *value);
@end

@interface BCCustomVC : UITableViewController <UISearchBarDelegate>
@property (nonatomic, strong) NSArray<NSString *> *categories;
@property (nonatomic, strong) NSDictionary<NSString *, NSArray<NSDictionary *> *> *byCategory;
@property (nonatomic, strong) NSMutableSet<NSString *> *openCategories;
@property (nonatomic, strong) NSMutableSet<NSString *> *openGroups;
@property (nonatomic, copy) NSString *query;
@end

@interface BCAdFreeVC : UIViewController
@end
@interface BCSettingsVC : UITableViewController <UIImagePickerControllerDelegate, UINavigationControllerDelegate, UIDocumentPickerDelegate>
@property (nonatomic, strong) NSMutableSet<NSNumber *> *openSections;
@property (nonatomic) BOOL pickingMyIcon;
@end
@interface BCCursorVC : UITableViewController
@property (nonatomic) double hue;
@property (nonatomic) double saturation;
@property (nonatomic) double brightness;
@property (nonatomic, strong) BCCaretField *preview;
@property (nonatomic, weak) UILabel *hexLabel;
@end
@interface BCLanguageVC : UITableViewController <UISearchBarDelegate>
@property (nonatomic) NSInteger mode;
@property (nonatomic, copy) NSString *query;
@end
@interface BCPhotoEditVC : UIViewController
@end
@interface BCGestureVC : UIViewController
@end

@interface BCGenericListVC : UITableViewController <UISearchBarDelegate>
@property (nonatomic, copy) NSString *listTitle;
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *items;
@property (nonatomic, copy) void (^onSelect)(NSDictionary *item);
@property (nonatomic, copy) void (^onDelete)(NSDictionary *item);
@property (nonatomic, copy) NSString *query;
@end

@interface BCSidebarItemsVC : UITableViewController
@end

@interface BCMyItemsVC : UITableViewController
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *items;
@property (nonatomic) BOOL pinnedMode;
@end

@interface BCMyCatalogVC : UITableViewController <UISearchBarDelegate>
@property (nonatomic, copy) NSString *query;
@property (nonatomic, copy) void (^onPick)(NSDictionary *item);
@property (nonatomic) BOOL excludeMy;
@end

@interface BCPinnedVC : BCMyItemsVC
@end

@interface BCRssVC : UITableViewController <NSXMLParserDelegate>
@property (nonatomic, copy) NSString *feedTitle;
@property (nonatomic, copy) NSString *feedUrl;
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *entries;
@property (nonatomic, copy) NSString *statusText;
@property (nonatomic, strong) NSMutableDictionary *currentEntry;
@property (nonatomic, strong) NSMutableString *currentText;
@property (nonatomic, copy) NSString *currentElement;
@property (nonatomic) BOOL inEntry;
- (instancetype)initWithTitle:(NSString *)title url:(NSString *)url;
@end

@interface BCExtensionsVC : UITableViewController <UIDocumentPickerDelegate>
@property (nonatomic, strong) NSArray<NSDictionary *> *items;
@end

@interface BCUserscriptsVC : UITableViewController <UIDocumentPickerDelegate>
@property (nonatomic, strong) NSArray<NSString *> *files;
@end

@interface BCScriptEditVC : UIViewController
@property (nonatomic, copy) NSString *fileName;
@property (nonatomic, strong) UITextView *editor;
@end

@interface BCListVC : UITableViewController <UISearchBarDelegate>
@property (nonatomic, copy) NSString *kind;
@property (nonatomic, strong) NSArray<NSDictionary *> *entries;
@property (nonatomic, copy) NSString *query;
- (instancetype)initWithKind:(NSString *)kind;
@end

@interface BCTabsVC : UIViewController <UICollectionViewDataSource,
    UICollectionViewDelegateFlowLayout>
@property (nonatomic, strong) UICollectionView *collection;
@property (nonatomic, strong) NSArray<NSDictionary *> *tabs;
@end

@interface BCWelcomeVC : UIViewController
@property (nonatomic, copy) NSString *welcomePath;
@end

@interface BCHomeWidgetsVC : UITableViewController <UIImagePickerControllerDelegate, UINavigationControllerDelegate>
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *widgets;
@end

@interface BCRemoteVC : UITableViewController
@property (nonatomic, copy) NSString *urlString;
@property (nonatomic, strong) NSArray<NSDictionary *> *entries;
@property (nonatomic, copy) NSString *statusText;
@property (nonatomic, copy) void (^onOpenURL)(NSString *url);
- (instancetype)initWithURLString:(NSString *)urlString;
@end

static BOOL BCShowErrorGame(UIViewController *presenter, NSInteger code,
    NSString *message, void (^onRetry)(void));
static BOOL BCErrorInfoForAlert(NSString *title, NSString *message,
    NSInteger *outCode, NSString **outMessage);
static void BCClassifyNSError(NSError *error,
    NSInteger *outCode, NSString **outMessage);
static NSString *BCHTTPErrorMessage(NSInteger status);

@interface BCBrowserVC : UIViewController
- (NSString *)currentURLString;
- (BCEngineSession *)currentSession;
- (BCEngineSession *)sessionAtIndex:(NSInteger)index;
- (NSArray<NSDictionary *> *)tabEntries;
- (void)loadURLString:(NSString *)url;
- (void)openURLString:(NSString *)url inNewTab:(BOOL)newTab private:(BOOL)priv;
- (void)newTab;
- (void)newPrivateTab;
- (void)selectTabAtIndex:(NSInteger)index;
- (void)closeTabAtIndex:(NSInteger)index;
- (void)closeCurrentTab;
- (void)suspendTabAtIndex:(NSInteger)index;
- (void)reopenClosedTab;
- (void)nextTab;
- (void)previousTab;
- (void)goBack;
- (void)goForward;
- (void)reloadPage;
- (void)applyUserAgentAndReload;
- (void)performMenuAction:(NSString *)action;
- (void)trimLiveTabs;
- (void)applyPerformanceSettings;
@end

@interface BCOverlay : NSObject <UIGestureRecognizerDelegate, UIDocumentPickerDelegate, CLLocationManagerDelegate, UIImagePickerControllerDelegate, UINavigationControllerDelegate,
    UITextFieldDelegate>
@property (nonatomic, weak) BCBrowserVC *browser;
@property (nonatomic, strong) UIView *bar;
@property (nonatomic, strong) UIView *progressBar;
@property (nonatomic) NSTimeInterval loadingUntil;
@property (nonatomic, strong) UITextField *addressField;
@property (nonatomic, strong) UIView *dim;
@property (nonatomic, strong) UIView *sidebar;
@property (nonatomic, strong) UIButton *storeButton;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic) BOOL sidebarOpen;
@property (nonatomic, copy) NSString *lastAddress;
@property (nonatomic, copy) NSString *injectedAddress;
@property (nonatomic) NSInteger pickerMode;
@property (nonatomic, strong) UIPanGestureRecognizer *addressPan;
@property (nonatomic, strong) UITapGestureRecognizer *addressTap;
@property (nonatomic) NSTimeInterval lastRefreshTime;
@property (nonatomic) CGRect lastHostBounds;
@property (nonatomic) CGFloat keyboardHeight;
@property (nonatomic, strong) UITapGestureRecognizer *outsideTap;
@property (nonatomic, copy) NSString *sidebarSection;
@property (nonatomic, strong) UIView *findBar;
@property (nonatomic, strong) UITextField *findField;
@property (nonatomic, strong) UILabel *findCount;
@property (nonatomic, strong) UIView *bookmarkBar;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIView *splitPanel;
@property (nonatomic, strong) BCEngineSession *splitSession;
@property (nonatomic, strong) NSMutableArray<UIView *> *splitExtraPanels;
@property (nonatomic, strong) NSMutableArray<BCEngineSession *> *splitExtraSessions;
@property (nonatomic, strong) UIView *pipPanel;
@property (nonatomic, strong) BCEngineSession *pipSession;
@property (nonatomic) BOOL pipSizeLocked;
@property (nonatomic) BOOL pipPosLocked;
@property (nonatomic) CGRect pipSavedFrame;
@property (nonatomic) BOOL barsHiddenByScroll;
@property (nonatomic) BOOL pwaStandalone;
@property (nonatomic, copy) NSString *pwaThemeColor;
@property (nonatomic, strong) AVSpeechSynthesizer *speech;
@property (nonatomic, strong) NSTimer *featureTimer;
@property (nonatomic, copy) NSString *lastPwaManifest;
@property (nonatomic, strong) CLLocationManager *locationManager;
@property (nonatomic, copy) NSString *cameraMode;
- (void)installOn:(BCBrowserVC *)browser;
- (void)refresh;
- (void)applyStyle;
- (void)callBrowser:(NSString *)selectorName;
- (void)openURLString:(NSString *)url;
- (void)showSettings;
- (void)showCustom;
- (void)showExtensions;
- (void)showExtensionPage:(NSDictionary *)ext kind:(NSString *)kind;
- (void)showUserscripts;
- (void)showTabs;
- (void)showListKind:(NSString *)kind;
- (BOOL)showWelcome;
- (void)showWelcomeIfFirstLaunch;
- (void)navigateToURLString:(NSString *)url;
- (void)handleInputURLString:(NSString *)url;
- (void)pickPdf;
- (void)pickExtension;
- (void)promptRemoteUrl;
- (void)setSidebarOpen:(BOOL)open animated:(BOOL)animated;
- (void)openSidebarSection:(NSString *)section;
- (void)showExtensionActions:(NSDictionary *)item;
- (void)openExtensionItem:(NSDictionary *)item;
- (void)openFind;
- (void)runFeatureAction:(NSDictionary *)feature;
- (void)runMyItem:(NSDictionary *)item;
- (void)showRssTitle:(NSString *)title url:(NSString *)url;
- (void)refreshPinnedButton;
- (void)runGestureAction:(NSString *)action;
- (void)closeSplit;
- (void)layoutSplit;
- (UIViewController *)topPresenter;
- (NSString *)currentAddress;
- (void)runUserscriptsForAddress:(NSString *)address manual:(BOOL)manual;
- (void)installExtensionFile:(NSString *)path;
- (void)downloadExtensionFromURL:(NSString *)urlString name:(NSString *)name;
- (void)handleStoreMessage:(id)body;
- (void)welcomeFinished;
- (void)selectTabEntry:(NSDictionary *)tab;
- (void)closeTabEntry:(NSDictionary *)tab;
- (void)suspendTabEntry:(NSDictionary *)tab;
- (void)loadFaviconForHost:(NSString *)host imageView:(UIImageView *)imageView;
- (BOOL)tabEntrySuspended:(NSDictionary *)tab;
- (void)runWebAction:(NSString *)action;
- (void)handleFeatureNative:(NSString *)key value:(id)value;
- (void)handleFeatureMessage:(NSDictionary *)body;
- (void)showPwaInstall;
- (void)showPwaManager;
- (void)toggleSplit;
- (void)togglePip;
- (void)applyPhotoTheme;
- (void)speakPage;
- (void)stopSpeaking;
- (void)showGenericListTitle:(NSString *)title items:(NSArray<NSDictionary *> *)items onSelect:(void (^)(NSDictionary *))onSelect onDelete:(void (^)(NSDictionary *))onDelete;
@end

static BCOverlay *BCSharedOverlay(void) {
    static BCOverlay *shared = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [[BCOverlay alloc] init]; });
    return shared;
}

static void BCApplyFeatureSideEffect(NSString *key, id value) {
    if ([key isEqualToString:@"searchEngine"]
        && [value isKindOfClass:[NSString class]])
        BCStore(@"baccus.search.engine", value);
    if ([key isEqualToString:@"addressBarPosition"]
        && [value isKindOfClass:[NSString class]]) {
        if ([value isEqualToString:@"上"]) {
            BCStore(@"baccus.style.position", @"top");
        } else if ([value isEqualToString:@"フローティング"]) {
            BCStore(@"baccus.style.position", @"bottom");
            if (BCBarMargin() == 0) BCStore(@"baccus.style.margin", @10);
            if (BCBarRadius() < 18) BCStore(@"baccus.style.radius", @24);
            BCStore(@"baccus.style.preset", @"floating");
        } else {
            BCStore(@"baccus.style.position", @"bottom");
        }
    }
    if ([key isEqualToString:@"desktopSite"]) {
        [[NSUserDefaults standardUserDefaults]
            setBool:[value boolValue] forKey:@"baccus.desktop.enabled"];
        [BCSharedOverlay().browser applyUserAgentAndReload];
    }
    if ([key isEqualToString:@"accentColor"]) {
        NSDictionary *map = @{@"オレンジ": @"#ff9500", @"ブルー": @"#007aff",
            @"パープル": @"#af52de", @"グリーン": @"#34c759",
            @"ピンク": @"#ff2d55"};
        if (map[value]) BCStore(@"baccus.style.accent", map[value]);
    }
    if ([key isEqualToString:@"cornerRadius"])
        BCStore(@"baccus.style.radius", value);
    if ([key isEqualToString:@"toolbarHeight"]) {
        double height = [value doubleValue];
        BCStore(@"baccus.style.height",
            @(MIN(68, MAX(36, height * 44.0 / 64.0))));
    }
    if ([key isEqualToString:@"buttonSize"])
        BCStore(@"baccus.style.iconSize",
            @(MIN(28, MAX(14, [value doubleValue] * 22.0 / 56.0))));
    if ([key isEqualToString:@"userAgent"]
        || [key isEqualToString:@"desktopSite"])
        [BCSharedOverlay().browser applyUserAgentAndReload];
    if ([key isEqualToString:@"win01"]) {
        if ([value isEqualToString:@"オフ"])
            [BCSharedOverlay() closeSplit];
        else if (BCSharedOverlay().splitPanel)
            [BCSharedOverlay() layoutSplit];
        else
            [BCSharedOverlay() toggleSplit];
    }
    if ([key isEqualToString:@"win02"] || [key isEqualToString:@"win04"])
        [BCSharedOverlay() layoutSplit];
    if ([key isEqualToString:@"panel01"] && [value boolValue])
        [BCSharedOverlay() setSidebarOpen:YES animated:YES];
    if ([key isEqualToString:@"panel04"]) {
        NSDictionary *map = @{@"ブックマーク": @"bookmarks",
            @"履歴": @"history", @"ダウンロード": @"downloads",
            @"タブ": @"tabs", @"拡張機能": @"extensions",
            @"設定": @"settings", @"スタートページ": @"my"};
        if (map[value]) [BCSharedOverlay() openSidebarSection:map[value]];
    }
    if ([key isEqualToString:@"auto11"]) {
        if ([value isEqualToString:@"夜間にダーク"]) {
            NSInteger hour = [[NSCalendar currentCalendar]
                component:NSCalendarUnitHour fromDate:[NSDate date]];
            BCStore(@"baccus.theme", (hour >= 19 || hour < 6)
                ? @"dark" : @"white");
        } else if ([value isEqualToString:@"時刻で切替"]) {
            NSInteger hour = [[NSCalendar currentCalendar]
                component:NSCalendarUnitHour fromDate:[NSDate date]];
            BCStore(@"baccus.theme", hour >= 18 ? @"black" : @"white");
        }
    }
    if ([key isEqualToString:@"notify07"] || [key isEqualToString:@"pwa06"]) {
        [UIApplication sharedApplication].applicationIconBadgeNumber =
            [value boolValue]
                ? (NSInteger)[BCSharedOverlay().browser tabEntries].count : 0;
    }
    if ([key isEqualToString:@"geo01"] && [value boolValue]) {
        [[UNUserNotificationCenter currentNotificationCenter]
            requestAuthorizationWithOptions:
                UNAuthorizationOptionAlert | UNAuthorizationOptionBadge
                | UNAuthorizationOptionSound
            completionHandler:^(BOOL granted, NSError *error) {}];
    }
    if (([key isEqualToString:@"notify01"]
            && ![value isEqualToString:@"オフ"])
        || [key isEqualToString:@"pwa05"]) {
        [[UNUserNotificationCenter currentNotificationCenter]
            requestAuthorizationWithOptions:
                UNAuthorizationOptionAlert | UNAuthorizationOptionBadge
                | UNAuthorizationOptionSound
            completionHandler:^(BOOL granted, NSError *error) {}];
    }
    [BCSharedOverlay() handleFeatureNative:key value:value];
    BCApplyGeckoPrefs();
    if ([key isEqualToString:@"liteMode"]
        || [key isEqualToString:@"tabFreezeMinutes"]
        || [key isEqualToString:@"auto14"]
        || [key isEqualToString:@"auto15"]
        || [key isEqualToString:@"tabLimit"])
        [BCSharedOverlay().browser trimLiveTabs];
    [BCSharedOverlay() applyStyle];
    BCEngineSession *session = [BCSharedOverlay().browser currentSession];
    NSString *address = [BCSharedOverlay().browser currentURLString];
    if (session && ([address hasPrefix:@"http://"]
        || [address hasPrefix:@"https://"]))
        [session evaluateJavaScript:BCFeatureInjectionJS() completion:nil];
}

static UIButton *BCIconButton(NSString *symbol, id target, SEL action) {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    UIImage *img = BCIcon(symbol, 22);
    if (img) [b setImage:img forState:UIControlStateNormal];
    else [b setTitle:@"・" forState:UIControlStateNormal];
    b.tintColor = BCTextC();
    b.titleLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    [b addTarget:target action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

static NSData *BCZipEntry(NSString *zipPath, NSString *entryName);
static NSInteger BCZipBaseOffset(NSData *data) {
    const unsigned char *bytes = data.bytes;
    NSUInteger len = data.length;
    if (len < 16) return -1;
    if (bytes[0] == 0x50 && bytes[1] == 0x4b) return 0;
    NSUInteger offset = 0;
    for (int layer = 0; layer < 4; layer++) {
        if (offset + 16 > len) return -1;
        if (bytes[offset] == 0x50 && bytes[offset + 1] == 0x4b)
            return (NSInteger)offset;
        if (!(bytes[offset] == 'C' && bytes[offset + 1] == 'r'
              && bytes[offset + 2] == '2' && bytes[offset + 3] == '4'))
            return -1;
        unsigned int version = bytes[offset + 4] | (bytes[offset + 5] << 8)
            | (bytes[offset + 6] << 16)
            | ((unsigned int)bytes[offset + 7] << 24);
        if (version == 3) {
            unsigned int header = bytes[offset + 8] | (bytes[offset + 9] << 8)
                | (bytes[offset + 10] << 16)
                | ((unsigned int)bytes[offset + 11] << 24);
            offset += 12 + header;
        } else if (version == 2) {
            unsigned int pub = bytes[offset + 8] | (bytes[offset + 9] << 8)
                | (bytes[offset + 10] << 16)
                | ((unsigned int)bytes[offset + 11] << 24);
            unsigned int sig = bytes[offset + 12] | (bytes[offset + 13] << 8)
                | (bytes[offset + 14] << 16)
                | ((unsigned int)bytes[offset + 15] << 24);
            offset += 16 + pub + sig;
        } else return -1;
        if (offset + 4 > len) return -1;
    }
    return -1;
}

static NSDictionary *BCParseManifestData(NSData *data) {
    if (!data) return nil;
    id obj = [NSJSONSerialization JSONObjectWithData:data options:0 error:nil];
    if ([obj isKindOfClass:[NSDictionary class]]) return obj;
    NSString *text = [[NSString alloc] initWithData:data
        encoding:NSUTF8StringEncoding];
    if (!text.length) return nil;
    if ([text hasPrefix:@"\uFEFF"]) text = [text substringFromIndex:1];
    NSMutableString *out = [NSMutableString string];
    BOOL inStr = NO, esc = NO;
    for (NSUInteger i = 0; i < text.length; i++) {
        unichar c = [text characterAtIndex:i];
        unichar n = i + 1 < text.length ? [text characterAtIndex:i + 1] : 0;
        if (inStr) {
            [out appendFormat:@"%C", c];
            if (esc) esc = NO;
            else if (c == '\\') esc = YES;
            else if (c == '"') inStr = NO;
        } else if (c == '"') {
            inStr = YES;
            [out appendFormat:@"%C", c];
        } else if (c == '/' && n == '/') {
            while (i < text.length && [text characterAtIndex:i] != '\n') i++;
            [out appendString:@"\n"];
        } else if (c == '/' && n == '*') {
            i += 2;
            while (i + 1 < text.length
                   && !([text characterAtIndex:i] == '*'
                        && [text characterAtIndex:i + 1] == '/')) i++;
            i++;
        } else [out appendFormat:@"%C", c];
    }
    NSRegularExpression *re = [NSRegularExpression
        regularExpressionWithPattern:@",\\s*([}\\]])" options:0 error:nil];
    NSString *clean = [re stringByReplacingMatchesInString:out options:0
        range:NSMakeRange(0, out.length) withTemplate:@"$1"];
    obj = [NSJSONSerialization JSONObjectWithData:
        [clean dataUsingEncoding:NSUTF8StringEncoding] options:0 error:nil];
    return [obj isKindOfClass:[NSDictionary class]] ? obj : nil;
}

static NSArray<NSString *> *BCZipEntryNames(NSString *zipPath);

static NSString *BCManifestPath(NSString *zipPath) {
    NSString *best = nil;
    NSInteger bestScore = NSIntegerMin;
    for (NSString *raw in BCZipEntryNames(zipPath)) {
        NSString *p = [raw stringByReplacingOccurrencesOfString:@"\\"
            withString:@"/"];
        if (![p isEqualToString:@"manifest.json"]
            && ![p hasSuffix:@"/manifest.json"]) continue;
        if ([p containsString:@"__MACOSX/"] || [p containsString:@"/._"])
            continue;
        NSInteger score = 100 - (NSInteger)[p componentsSeparatedByString:@"/"].count * 4;
        if ([p isEqualToString:@"Resources/manifest.json"]
            || [p hasSuffix:@"/Resources/manifest.json"]) score += 30;
        NSString *lower = p.lowercaseString;
        for (NSString *bad in @[@"/test/", @"/tests/", @"/example/",
                @"/examples/", @"/sample/", @"/samples/", @"/demo/"])
            if ([lower containsString:bad]) score -= 60;
        NSDictionary *m = BCParseManifestData(BCZipEntry(zipPath, p));
        if (m) {
            if (m[@"name"]) score += 10;
            if (m[@"version"]) score += 10;
            if (m[@"background"] || m[@"content_scripts"] || m[@"action"]
                || m[@"browser_action"]) score += 20;
            NSInteger mv = [m[@"manifest_version"] integerValue];
            if (mv == 2 || mv == 3) score += 10;
            if (m[@"kind"]) score -= 40;
        }
        if (score > bestScore) {
            bestScore = score;
            best = p;
        }
    }
    return best;
}

static NSString *BCManifestPrefix(NSString *zipPath) {
    NSString *path = BCManifestPath(zipPath);
    if (!path) return @"";
    return [path substringToIndex:path.length - @"manifest.json".length];
}

static NSDictionary *BCExtMessages(NSString *zipPath, NSDictionary *manifest) {
    NSMutableDictionary *messages = [NSMutableDictionary dictionary];
    NSString *prefix = BCManifestPrefix(zipPath);
    NSMutableArray *locales = [NSMutableArray array];
    if ([manifest[@"default_locale"] isKindOfClass:[NSString class]])
        [locales addObject:manifest[@"default_locale"]];
    [locales addObjectsFromArray:@[@"ja", @"en", @"en_US"]];
    NSMutableArray *messageFiles = [NSMutableArray array];
    for (NSString *name in BCZipEntryNames(zipPath)) {
        NSString *rel = [name hasPrefix:prefix]
            ? [name substringFromIndex:prefix.length] : name;
        if ([rel hasPrefix:@"_locales/"]
            && [rel hasSuffix:@"/messages.json"])
            [messageFiles addObject:name];
    }
    [messageFiles sortUsingComparator:^NSComparisonResult(NSString *a,
        NSString *b) {
        NSString *ra = [a hasPrefix:prefix]
            ? [a substringFromIndex:prefix.length] : a;
        NSString *rb = [b hasPrefix:prefix]
            ? [b substringFromIndex:prefix.length] : b;
        NSUInteger ia = [locales indexOfObject:
            [ra componentsSeparatedByString:@"/"][1]];
        NSUInteger ib = [locales indexOfObject:
            [rb componentsSeparatedByString:@"/"][1]];
        if (ia == NSNotFound) ia = locales.count;
        if (ib == NSNotFound) ib = locales.count;
        if (ia != ib) return ia < ib ? NSOrderedAscending : NSOrderedDescending;
        return [a compare:b];
    }];
    for (NSString *name in messageFiles) {
        NSDictionary *parsed = BCParseManifestData(BCZipEntry(zipPath, name));
        for (NSString *key in parsed)
            if (!messages[key]) messages[key] = parsed[key];
    }
    return messages;
}

static NSString *BCResolveMsg(NSString *value, NSDictionary *messages,
    NSString *fallback) {
    if (![value isKindOfClass:[NSString class]]
        || ![value hasPrefix:@"__MSG_"]) return value ?: fallback;
    NSString *key = [value substringFromIndex:6];
    if ([key hasSuffix:@"__"]) key = [key substringToIndex:key.length - 2];
    id item = messages[key];
    if ([item isKindOfClass:[NSDictionary class]] && item[@"message"])
        return item[@"message"];
    if ([item isKindOfClass:[NSString class]]) return item;
    return fallback ?: key;
}

static NSString *BCHash8(NSString *s) {
    uint32_t h = 0x811c9dc5;
    for (NSUInteger i = 0; i < s.length; i++) {
        h ^= [s characterAtIndex:i];
        h = h * 0x01000193;
    }
    return [NSString stringWithFormat:@"%08x", h];
}

static NSString *BCGeneratedExtensionId(NSString *seed, NSString *name) {
    NSString *base = [[seed ?: @"extension" lowercaseString]
        stringByReplacingOccurrencesOfString:@"[^a-z0-9._-]+"
        withString:@"-" options:NSRegularExpressionSearch
        range:NSMakeRange(0, (seed ?: @"extension").length)];
    while ([base hasPrefix:@"-"]) base = [base substringFromIndex:1];
    while ([base hasSuffix:@"-"])
        base = [base substringToIndex:base.length - 1];
    if (base.length < 3) base = @"extension";
    return [NSString stringWithFormat:@"%@-%@@baccus", base,
        BCHash8([NSString stringWithFormat:@"%@:%@", base, name ?: @""])];
}

static BOOL BCIsGeneratedExtensionId(NSString *seed) {
    if (![seed isKindOfClass:[NSString class]]) return NO;
    NSRegularExpression *re = [NSRegularExpression
        regularExpressionWithPattern:
            @"^[a-z0-9._-]+-[0-9a-f]{8}@baccus$" options:0 error:nil];
    return [re firstMatchInString:seed options:0
        range:NSMakeRange(0, seed.length)] != nil;
}

static NSString *BCCleanExtPath(id value) {
    if (![value isKindOfClass:[NSString class]]) return nil;
    NSString *path = [value stringByReplacingOccurrencesOfString:@"\\"
        withString:@"/"];
    while ([path hasPrefix:@"./"]) path = [path substringFromIndex:2];
    while ([path hasPrefix:@"/"]) path = [path substringFromIndex:1];
    return path;
}

static BOOL BCIsHostPattern(NSString *pattern) {
    if (![pattern isKindOfClass:[NSString class]]) return NO;
    if ([pattern isEqualToString:@"<all_urls>"]) return YES;
    NSRegularExpression *re = [NSRegularExpression
        regularExpressionWithPattern:@"^[a-z*][a-z0-9+.-]*://"
        options:NSRegularExpressionCaseInsensitive error:nil];
    return [re firstMatchInString:pattern options:0
        range:NSMakeRange(0, pattern.length)] != nil;
}

static NSString *BCFixMatchPattern(id value) {
    if (![value isKindOfClass:[NSString class]]) return nil;
    NSString *pattern = [value stringByTrimmingCharactersInSet:
        NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if ([pattern isEqualToString:@"<all_urls>"]) return pattern;
    NSRegularExpression *re = [NSRegularExpression
        regularExpressionWithPattern:
            @"^(\\*|https?|wss?|ftp|file)://([^/]*)(/.*)?$"
        options:NSRegularExpressionCaseInsensitive error:nil];
    NSTextCheckingResult *match = [re firstMatchInString:pattern options:0
        range:NSMakeRange(0, pattern.length)];
    if (!match) return nil;
    NSString *scheme = [[pattern substringWithRange:[match rangeAtIndex:1]]
        lowercaseString];
    NSString *host = [pattern substringWithRange:[match rangeAtIndex:2]];
    NSString *path = [match rangeAtIndex:3].location == NSNotFound
        ? @"/*" : [pattern substringWithRange:[match rangeAtIndex:3]];
    if ([scheme isEqualToString:@"file"])
        return [NSString stringWithFormat:@"file://%@%@", host, path];
    NSRegularExpression *port = [NSRegularExpression
        regularExpressionWithPattern:@":(\\*|[0-9]+)$" options:0 error:nil];
    host = [port stringByReplacingMatchesInString:host options:0
        range:NSMakeRange(0, host.length) withTemplate:@""];
    if (!host.length) return nil;
    if (![host isEqualToString:@"*"] && ![host hasPrefix:@"*."]
        && [host containsString:@"*"]) {
        host = [host stringByReplacingOccurrencesOfString:@"*" withString:@""];
        if (!host.length || [host hasPrefix:@"."])
            host = [@"*" stringByAppendingString:host];
    }
    return [NSString stringWithFormat:@"%@://%@%@", scheme, host, path];
}

static NSArray<NSString *> *BCFixPatterns(id value) {
    NSMutableArray *out = [NSMutableArray array];
    if (![value isKindOfClass:[NSArray class]]) return out;
    for (id item in value) {
        NSString *fixed = BCFixMatchPattern(item);
        if (fixed && ![out containsObject:fixed]) [out addObject:fixed];
    }
    return out;
}

static NSDictionary *BCConvertManifest(NSDictionary *input, NSString *zipPath,
    NSString *seed) {
    if (!input || input[@"app"]) return nil;
    NSMutableDictionary *m = [input mutableCopy];
    NSSet *entries = [NSSet setWithArray:BCZipEntryNames(zipPath)];
    NSString *prefix = BCManifestPrefix(zipPath);
    BOOL (^exists)(NSString *) = ^BOOL(NSString *p) {
        if (![p isKindOfClass:[NSString class]] || !p.length) return NO;
        NSString *clean = p;
        while ([clean hasPrefix:@"./"]) clean = [clean substringFromIndex:2];
        while ([clean hasPrefix:@"/"]) clean = [clean substringFromIndex:1];
        if ([entries containsObject:[prefix stringByAppendingString:clean]])
            return YES;
        if ([clean containsString:@"*"]) {
            NSString *head = [prefix stringByAppendingString:
                [clean substringToIndex:[clean rangeOfString:@"*"].location]];
            for (NSString *entry in entries)
                if ([entry hasPrefix:head]) return YES;
        }
        return NO;
    };
    NSArray *removeKeys = @[@"update_url", @"key", @"minimum_chrome_version",
        @"minimum_opera_version", @"minimum_edge_version", @"offline_enabled",
        @"sandbox", @"oauth2", @"tts_engine", @"nacl_modules",
        @"file_browser_handlers", @"file_handlers", @"chrome_settings_overrides",
        @"system_indicator", @"input_components", @"differential_fingerprint",
        @"bluetooth", @"usb_printers", @"platforms", @"requirements",
        @"kiosk", @"kiosk_only", @"container", @"kind", @"entry",
        @"developer", @"import", @"export", @"content_capabilities",
        @"converted_from_user_script", @"current_locale",
        @"display_in_launcher", @"display_in_new_tab_page", @"event_rules",
        @"gcm_sender_id", @"natively_connectable", @"replacement_web_app",
        @"signature", @"sockets", @"spellcheck", @"url_handlers", @"webview",
        @"file_system_provider_capabilities", @"side_panel"];
    for (NSString *key in removeKeys) {
        if ([key isEqualToString:@"side_panel"]
            && [m[key] isKindOfClass:[NSDictionary class]]
            && m[key][@"default_path"] && !m[@"sidebar_action"]) {
            m[@"sidebar_action"] = @{
                @"default_panel": BCCleanExtPath(m[key][@"default_path"]) ?: @"",
                @"default_title": m[@"name"] ?: @""};
        }
        [m removeObjectForKey:key];
    }
    NSInteger mv = [m[@"manifest_version"] integerValue] == 3 ? 3 : 2;
    m[@"manifest_version"] = @(mv);
    if ([m[@"author"] isKindOfClass:[NSDictionary class]])
        m[@"author"] = m[@"author"][@"name"] ?: m[@"author"][@"email"] ?: @"";
    if (![m[@"author"] isKindOfClass:[NSString class]]
        || ![m[@"author"] length]) [m removeObjectForKey:@"author"];
    if (m[@"incognito"] && ![m[@"incognito"] isEqualToString:@"spanning"])
        [m removeObjectForKey:@"incognito"];
    if (m[@"applications"] && !m[@"browser_specific_settings"])
        m[@"browser_specific_settings"] = m[@"applications"];
    [m removeObjectForKey:@"applications"];
    NSArray *(^filterFiles)(id) = ^NSArray *(id value) {
        NSMutableArray *out = [NSMutableArray array];
        if (![value isKindOfClass:[NSArray class]]) return out;
        for (id item in value) {
            NSString *clean = BCCleanExtPath(item);
            if (clean && exists(clean) && ![out containsObject:clean])
                [out addObject:clean];
        }
        return out;
    };
    if ([m[@"background"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *bg = [m[@"background"] mutableCopy];
        [bg removeObjectForKey:@"preferred_environment"];
        if (bg[@"service_worker"]) {
            NSString *worker = BCCleanExtPath(bg[@"service_worker"]);
            [bg removeObjectForKey:@"service_worker"];
            if (worker && exists(worker)) bg[@"scripts"] = @[worker];
        }
        if ([bg[@"scripts"] isKindOfClass:[NSArray class]]) {
            bg[@"scripts"] = filterFiles(bg[@"scripts"]);
            if (![bg[@"scripts"] count]) [bg removeObjectForKey:@"scripts"];
        }
        if (bg[@"page"]) {
            bg[@"page"] = BCCleanExtPath(bg[@"page"]) ?: @"";
            if (!exists(bg[@"page"])) [bg removeObjectForKey:@"page"];
        }
        if (bg[@"page"] && bg[@"scripts"]) [bg removeObjectForKey:@"scripts"];
        if (bg[@"type"] && ![bg[@"type"] isEqualToString:@"module"])
            [bg removeObjectForKey:@"type"];
        if ([bg[@"type"] isEqualToString:@"module"] && !bg[@"scripts"])
            [bg removeObjectForKey:@"type"];
        if (mv == 3) [bg removeObjectForKey:@"persistent"];
        if (!bg[@"page"] && !bg[@"scripts"])
            [m removeObjectForKey:@"background"];
        else m[@"background"] = bg;
    }
    NSDictionary *(^cleanAction)(id) = ^NSDictionary *(id value) {
        if (![value isKindOfClass:[NSDictionary class]]) return nil;
        NSMutableDictionary *out = [value mutableCopy];
        [out removeObjectForKey:@"chrome_style"];
        if ([out[@"default_icon"] isKindOfClass:[NSString class]]) {
            out[@"default_icon"] = BCCleanExtPath(out[@"default_icon"]) ?: @"";
            if (!exists(out[@"default_icon"]))
                [out removeObjectForKey:@"default_icon"];
        } else if ([out[@"default_icon"] isKindOfClass:[NSDictionary class]]) {
            NSMutableDictionary *icons = [NSMutableDictionary dictionary];
            for (NSString *size in out[@"default_icon"]) {
                NSString *path = BCCleanExtPath(out[@"default_icon"][size]);
                if (path && exists(path)) icons[size] = path;
            }
            if (icons.count) out[@"default_icon"] = icons;
            else [out removeObjectForKey:@"default_icon"];
        }
        if (out[@"default_popup"]) {
            out[@"default_popup"] = BCCleanExtPath(out[@"default_popup"]) ?: @"";
            if (!exists(out[@"default_popup"]))
                [out removeObjectForKey:@"default_popup"];
        }
        if ([out[@"show_matches"] isKindOfClass:[NSArray class]])
            out[@"show_matches"] = BCFixPatterns(out[@"show_matches"]);
        if ([out[@"hide_matches"] isKindOfClass:[NSArray class]])
            out[@"hide_matches"] = BCFixPatterns(out[@"hide_matches"]);
        if ([out[@"theme_icons"] isKindOfClass:[NSArray class]]) {
            NSMutableArray *kept = [NSMutableArray array];
            for (id item in out[@"theme_icons"])
                if ([item isKindOfClass:[NSDictionary class]]
                    && exists(item[@"light"]) && exists(item[@"dark"]))
                    [kept addObject:item];
            if (kept.count) out[@"theme_icons"] = kept;
            else [out removeObjectForKey:@"theme_icons"];
        }
        return out;
    };
    if (mv == 3) {
        NSDictionary *action = cleanAction(m[@"action"] ?: m[@"browser_action"]
            ?: m[@"page_action"]);
        [m removeObjectForKey:@"browser_action"];
        [m removeObjectForKey:@"page_action"];
        if (action) m[@"action"] = action;
        else [m removeObjectForKey:@"action"];
    } else {
        NSDictionary *browserAction = cleanAction(m[@"browser_action"]
            ?: m[@"action"]);
        [m removeObjectForKey:@"action"];
        if (browserAction) m[@"browser_action"] = browserAction;
        else [m removeObjectForKey:@"browser_action"];
        NSDictionary *pageAction = cleanAction(m[@"page_action"]);
        if (pageAction) m[@"page_action"] = pageAction;
        else [m removeObjectForKey:@"page_action"];
    }
    if ([m[@"commands"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *commands = [m[@"commands"] mutableCopy];
        NSString *from = mv == 3 ? @"_execute_browser_action"
            : @"_execute_action";
        NSString *to = mv == 3 ? @"_execute_action"
            : @"_execute_browser_action";
        if (commands[from] && !commands[to]) commands[to] = commands[from];
        [commands removeObjectForKey:from];
        for (NSString *name in commands.allKeys) {
            if (![commands[name] isKindOfClass:[NSDictionary class]]) continue;
            NSMutableDictionary *command = [commands[name] mutableCopy];
            if ([command[@"suggested_key"]
                    isKindOfClass:[NSDictionary class]]) {
                NSMutableDictionary *keys =
                    [command[@"suggested_key"] mutableCopy];
                for (NSString *platform in @[@"chromeos", @"ios", @"android"])
                    [keys removeObjectForKey:platform];
                command[@"suggested_key"] = keys;
            }
            commands[name] = command;
        }
        m[@"commands"] = commands;
    }
    if (m[@"devtools_page"]) {
        m[@"devtools_page"] = BCCleanExtPath(m[@"devtools_page"]) ?: @"";
        if (!exists(m[@"devtools_page"]))
            [m removeObjectForKey:@"devtools_page"];
    }
    if ([m[@"sidebar_action"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *sidebar = [m[@"sidebar_action"] mutableCopy];
        [sidebar removeObjectForKey:@"chrome_style"];
        if (sidebar[@"default_panel"]) {
            sidebar[@"default_panel"] =
                BCCleanExtPath(sidebar[@"default_panel"]) ?: @"";
            if (!exists(sidebar[@"default_panel"])) sidebar = nil;
        }
        if (sidebar
            && [sidebar[@"default_icon"] isKindOfClass:[NSString class]]) {
            sidebar[@"default_icon"] =
                BCCleanExtPath(sidebar[@"default_icon"]) ?: @"";
            if (!exists(sidebar[@"default_icon"]))
                [sidebar removeObjectForKey:@"default_icon"];
        }
        if (sidebar) m[@"sidebar_action"] = sidebar;
        else [m removeObjectForKey:@"sidebar_action"];
    }
    if ([m[@"chrome_url_overrides"] isKindOfClass:[NSDictionary class]]) {
        NSString *newtab = BCCleanExtPath(m[@"chrome_url_overrides"][@"newtab"]);
        if (newtab && exists(newtab))
            m[@"chrome_url_overrides"] = @{@"newtab": newtab};
        else [m removeObjectForKey:@"chrome_url_overrides"];
    }
    if ([m[@"externally_connectable"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *external = [NSMutableDictionary dictionary];
        if ([m[@"externally_connectable"][@"ids"]
                isKindOfClass:[NSArray class]])
            external[@"ids"] = m[@"externally_connectable"][@"ids"];
        NSArray *matches = BCFixPatterns(
            m[@"externally_connectable"][@"matches"]);
        if (matches.count) external[@"matches"] = matches;
        if (external[@"ids"] || matches.count)
            m[@"externally_connectable"] = external;
        else [m removeObjectForKey:@"externally_connectable"];
    }
    if ([m[@"storage"] isKindOfClass:[NSDictionary class]]
        && m[@"storage"][@"managed_schema"]
        && !exists(m[@"storage"][@"managed_schema"]))
        [m removeObjectForKey:@"storage"];
    if ([m[@"user_scripts"] isKindOfClass:[NSDictionary class]]
        && m[@"user_scripts"][@"api_script"]
        && !exists(m[@"user_scripts"][@"api_script"]))
        [m removeObjectForKey:@"user_scripts"];
    if (m[@"options_page"] && !m[@"options_ui"])
        m[@"options_ui"] = @{@"page": BCCleanExtPath(m[@"options_page"]) ?: @"",
            @"open_in_tab": @YES};
    [m removeObjectForKey:@"options_page"];
    if ([m[@"options_ui"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *options = [m[@"options_ui"] mutableCopy];
        [options removeObjectForKey:@"chrome_style"];
        options[@"page"] = BCCleanExtPath(options[@"page"]) ?: @"";
        if (!exists(options[@"page"])) [m removeObjectForKey:@"options_ui"];
        else m[@"options_ui"] = options;
    }
    id csp = m[@"content_security_policy"];
    if ([csp isKindOfClass:[NSString class]]) {
        NSString *clean = mv == 3
            ? [[csp stringByReplacingOccurrencesOfString:@"'unsafe-eval'"
                withString:@""] stringByReplacingOccurrencesOfString:@"  "
                withString:@" "] : csp;
        m[@"content_security_policy"] = mv == 3
            ? @{@"extension_pages": clean} : clean;
    } else if ([csp isKindOfClass:[NSDictionary class]]) {
        if (csp[@"extension_pages"]) {
            NSString *clean = mv == 3
                ? [[csp[@"extension_pages"]
                    stringByReplacingOccurrencesOfString:@"'unsafe-eval'"
                    withString:@""] stringByReplacingOccurrencesOfString:@"  "
                    withString:@" "] : csp[@"extension_pages"];
            m[@"content_security_policy"] = mv == 3
                ? @{@"extension_pages": clean} : clean;
        } else [m removeObjectForKey:@"content_security_policy"];
    } else if (csp) [m removeObjectForKey:@"content_security_policy"];
    if ([m[@"web_accessible_resources"] isKindOfClass:[NSArray class]]) {
        NSMutableArray *war = [NSMutableArray array];
        for (id item in m[@"web_accessible_resources"]) {
            if ([item isKindOfClass:[NSString class]]) {
                NSString *clean = BCCleanExtPath(item);
                if (!clean || !exists(clean)) continue;
                if (mv == 3) [war addObject:@{@"resources": @[clean],
                    @"matches": @[@"*://*/*"]}];
                else if (![war containsObject:clean]) [war addObject:clean];
            } else if ([item isKindOfClass:[NSDictionary class]]) {
                NSArray *resources = filterFiles(item[@"resources"]);
                if (!resources.count) continue;
                if (mv == 3) {
                    NSMutableDictionary *entry =
                        [@{@"resources": resources} mutableCopy];
                    NSArray *matches = BCFixPatterns(item[@"matches"]);
                    if (matches.count) entry[@"matches"] = matches;
                    if ([item[@"extension_ids"] count])
                        entry[@"extension_ids"] = item[@"extension_ids"];
                    if (!entry[@"matches"] && !entry[@"extension_ids"])
                        entry[@"matches"] = @[@"*://*/*"];
                    [war addObject:entry];
                } else {
                    for (NSString *resource in resources)
                        if (![war containsObject:resource])
                            [war addObject:resource];
                }
            }
        }
        if (war.count) m[@"web_accessible_resources"] = war;
        else [m removeObjectForKey:@"web_accessible_resources"];
    }

    if ([m[@"content_scripts"] isKindOfClass:[NSArray class]]) {
        NSMutableArray *keptScripts = [NSMutableArray array];
        for (id item in m[@"content_scripts"]) {
            if (![item isKindOfClass:[NSDictionary class]]) continue;
            NSMutableDictionary *script = [item mutableCopy];
            [script removeObjectForKey:@"match_origin_as_fallback"];
            script[@"matches"] = BCFixPatterns(script[@"matches"]);
            if ([script[@"exclude_matches"] isKindOfClass:[NSArray class]]) {
                script[@"exclude_matches"] =
                    BCFixPatterns(script[@"exclude_matches"]);
                if (![script[@"exclude_matches"] count])
                    [script removeObjectForKey:@"exclude_matches"];
            }
            if ([script[@"js"] isKindOfClass:[NSArray class]])
                script[@"js"] = filterFiles(script[@"js"]);
            if ([script[@"css"] isKindOfClass:[NSArray class]])
                script[@"css"] = filterFiles(script[@"css"]);
            if (script[@"world"]
                && ![script[@"world"] isEqualToString:@"MAIN"]
                && ![script[@"world"] isEqualToString:@"ISOLATED"])
                [script removeObjectForKey:@"world"];
            if (script[@"run_at"]
                && ![@[@"document_start", @"document_end", @"document_idle"]
                    containsObject:script[@"run_at"]])
                [script removeObjectForKey:@"run_at"];
            BOOL hasJs = [script[@"js"] count] > 0;
            BOOL hasCss = [script[@"css"] count] > 0;
            if (!hasJs) [script removeObjectForKey:@"js"];
            if (!hasCss) [script removeObjectForKey:@"css"];
            if ((hasJs || hasCss) && [script[@"matches"] count])
                [keptScripts addObject:script];
        }
        if (keptScripts.count) m[@"content_scripts"] = keptScripts;
        else [m removeObjectForKey:@"content_scripts"];
    }
    if ([m[@"icons"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *icons = [NSMutableDictionary dictionary];
        for (NSString *size in m[@"icons"]) {
            NSString *path = BCCleanExtPath(m[@"icons"][size]);
            if (path && exists(path)) icons[size] = path;
        }
        if (icons.count) m[@"icons"] = icons;
        else [m removeObjectForKey:@"icons"];
    }
    NSSet *known = [NSSet setWithArray:[@"activeTab alarms bookmarks "
        @"browserSettings browsingData captivePortal clipboardRead "
        @"clipboardWrite contentScripts contextMenus contextualIdentities "
        @"cookies declarativeNetRequest declarativeNetRequestFeedback "
        @"declarativeNetRequestWithHostAccess dns downloads downloads.open "
        @"find geolocation history identity idle management menus "
        @"menus.overrideContext nativeMessaging notifications pkcs11 privacy "
        @"proxy scripting search sessions storage tabGroups tabs theme "
        @"topSites unlimitedStorage userScripts webNavigation webRequest "
        @"webRequestAuthProvider webRequestBlocking webRequestFilterResponse "
        @"webRequestFilterResponse.serviceWorkerScript"
        componentsSeparatedByString:@" "]];
    NSDictionary *(^filterPermissions)(id) = ^NSDictionary *(id value) {
        NSMutableArray *plain = [NSMutableArray array];
        NSMutableArray *hosts = [NSMutableArray array];
        if ([value isKindOfClass:[NSArray class]]) {
            for (id perm in value) {
                if (![perm isKindOfClass:[NSString class]]) continue;
                if (BCIsHostPattern(perm)) {
                    NSString *fixed = BCFixMatchPattern(perm);
                    if (fixed && ![hosts containsObject:fixed])
                        [hosts addObject:fixed];
                } else if (![known containsObject:perm]) continue;
                else if (mv == 2
                    && ([perm hasPrefix:@"declarativeNetRequest"]
                        || [perm isEqualToString:@"scripting"])) continue;
                else if (![plain containsObject:perm]) [plain addObject:perm];
            }
        }
        return @{@"plain": plain, @"hosts": hosts};
    };
    NSDictionary *perms = filterPermissions(m[@"permissions"]);
    NSMutableArray *hostPerms = [BCFixPatterns(m[@"host_permissions"])
        mutableCopy];
    if (mv == 3)
        for (NSString *host in perms[@"hosts"])
            if (![hostPerms containsObject:host]) [hostPerms addObject:host];
    if (mv == 3) {
        if ([perms[@"plain"] count]) m[@"permissions"] = perms[@"plain"];
        else [m removeObjectForKey:@"permissions"];
        if (hostPerms.count) m[@"host_permissions"] = hostPerms;
        else [m removeObjectForKey:@"host_permissions"];
    } else {
        NSMutableArray *all = [perms[@"plain"] mutableCopy];
        for (NSString *host in perms[@"hosts"])
            if (![all containsObject:host]) [all addObject:host];
        for (NSString *host in hostPerms)
            if (![all containsObject:host]) [all addObject:host];
        if (all.count) m[@"permissions"] = all;
        else [m removeObjectForKey:@"permissions"];
        [m removeObjectForKey:@"host_permissions"];
        [m removeObjectForKey:@"declarative_net_request"];
    }
    NSDictionary *optional = filterPermissions(m[@"optional_permissions"]);
    NSMutableArray *optionalHosts =
        [BCFixPatterns(m[@"optional_host_permissions"]) mutableCopy];
    for (NSString *host in optional[@"hosts"])
        if (![optionalHosts containsObject:host])
            [optionalHosts addObject:host];
    if (mv == 3) {
        if ([optional[@"plain"] count])
            m[@"optional_permissions"] = optional[@"plain"];
        else [m removeObjectForKey:@"optional_permissions"];
        if (optionalHosts.count)
            m[@"optional_host_permissions"] = optionalHosts;
        else [m removeObjectForKey:@"optional_host_permissions"];
    } else {
        NSMutableArray *all = [optional[@"plain"] mutableCopy];
        for (NSString *host in optionalHosts)
            if (![all containsObject:host]) [all addObject:host];
        if (all.count) m[@"optional_permissions"] = all;
        else [m removeObjectForKey:@"optional_permissions"];
        [m removeObjectForKey:@"optional_host_permissions"];
    }
    if (mv == 3
        && [m[@"declarative_net_request"] isKindOfClass:[NSDictionary class]]) {
        NSArray *resources = m[@"declarative_net_request"][@"rule_resources"];
        NSMutableArray *kept = [NSMutableArray array];
        NSMutableSet *seenIds = [NSMutableSet set];
        if ([resources isKindOfClass:[NSArray class]]) {
            for (id item in resources) {
                if (![item isKindOfClass:[NSDictionary class]]
                    || !item[@"id"] || [seenIds containsObject:item[@"id"]])
                    continue;
                NSString *path = BCCleanExtPath(item[@"path"]);
                if (!path || !exists(path)) continue;
                [seenIds addObject:item[@"id"]];
                [kept addObject:@{@"id": [item[@"id"] description],
                    @"enabled": @([item[@"enabled"] boolValue]),
                    @"path": path}];
            }
        }
        if (kept.count > 50) {
            NSMutableArray *ordered = [NSMutableArray array];
            for (NSDictionary *item in kept)
                if ([item[@"enabled"] boolValue]) [ordered addObject:item];
            for (NSDictionary *item in kept)
                if (![item[@"enabled"] boolValue]) [ordered addObject:item];
            kept = [[ordered subarrayWithRange:NSMakeRange(0, 50)]
                mutableCopy];
        }
        NSInteger enabledCount = 0;
        for (NSUInteger i = 0; i < kept.count; i++) {
            if (![kept[i][@"enabled"] boolValue]) continue;
            enabledCount++;
            if (enabledCount > 10) {
                NSMutableDictionary *item = [kept[i] mutableCopy];
                item[@"enabled"] = @NO;
                kept[i] = item;
            }
        }
        if (kept.count) {
            m[@"declarative_net_request"] = @{@"rule_resources": kept};
            NSMutableArray *permissions =
                [m[@"permissions"] mutableCopy] ?: [NSMutableArray array];
            if (![permissions containsObject:@"declarativeNetRequest"])
                [permissions addObject:@"declarativeNetRequest"];
            m[@"permissions"] = permissions;
        } else [m removeObjectForKey:@"declarative_net_request"];
    }
    NSDictionary *messages = BCExtMessages(zipPath, input);
    NSString *locale = input[@"default_locale"];
    BOOL localeExists = [locale isKindOfClass:[NSString class]]
        && exists([NSString stringWithFormat:
            @"_locales/%@/messages.json", locale]);
    if (locale && !localeExists) {
        [m removeObjectForKey:@"default_locale"];
        locale = nil;
    }
    m[@"name"] = BCResolveMsg(m[@"name"], messages, seed ?: @"extension");
    if (m[@"description"])
        m[@"description"] = BCResolveMsg(m[@"description"], messages, @"");
    if (m[@"short_name"])
        m[@"short_name"] = BCResolveMsg(m[@"short_name"], messages, @"");
    for (NSString *key in @[@"action", @"browser_action", @"page_action",
            @"sidebar_action"]) {
        if ([m[key] isKindOfClass:[NSDictionary class]]
            && m[key][@"default_title"]) {
            NSMutableDictionary *action = [m[key] mutableCopy];
            action[@"default_title"] = BCResolveMsg(action[@"default_title"],
                messages, m[@"name"]);
            m[key] = action;
        }
    }
    if (![m[@"name"] length]) m[@"name"] = seed ?: @"extension";
    NSString *version = [m[@"version"] isKindOfClass:[NSString class]]
        ? m[@"version"] : [m[@"version"] description];
    NSRegularExpression *vre = [NSRegularExpression
        regularExpressionWithPattern:@"[0-9]+(\\.[0-9]+){0,3}"
        options:0 error:nil];
    NSTextCheckingResult *match = [vre firstMatchInString:version ?: @""
        options:0 range:NSMakeRange(0, (version ?: @"").length)];
    m[@"version"] = match ? [version substringWithRange:match.range] : @"1.0";
    NSMutableDictionary *specific =
        [m[@"browser_specific_settings"] isKindOfClass:[NSDictionary class]]
            ? [m[@"browser_specific_settings"] mutableCopy]
            : [NSMutableDictionary dictionary];
    [specific removeObjectForKey:@"safari"];
    NSMutableDictionary *gecko =
        [specific[@"gecko"] isKindOfClass:[NSDictionary class]]
            ? [specific[@"gecko"] mutableCopy] : [NSMutableDictionary dictionary];
    NSString *gid = gecko[@"id"];
    if (![gid isKindOfClass:[NSString class]] || !gid.length
        || (![gid containsString:@"@"] && ![gid hasPrefix:@"{"]))
        gecko[@"id"] = BCIsGeneratedExtensionId(seed) ? seed
            : BCGeneratedExtensionId(seed, m[@"name"]);
    [gecko removeObjectForKey:@"strict_min_version"];
    [gecko removeObjectForKey:@"strict_max_version"];
    specific[@"gecko"] = gecko;
    if ([specific[@"gecko_android"] isKindOfClass:[NSDictionary class]]) {
        NSMutableDictionary *android = [specific[@"gecko_android"] mutableCopy];
        [android removeObjectForKey:@"strict_min_version"];
        [android removeObjectForKey:@"strict_max_version"];
        if (android.count) specific[@"gecko_android"] = android;
        else [specific removeObjectForKey:@"gecko_android"];
    }
    m[@"browser_specific_settings"] = specific;
    return m;
}

static NSDictionary *BCExtensionManifest(NSString *xpiPath) {
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary dictionary]; });
    NSDictionary *attrs = [[NSFileManager defaultManager]
        attributesOfItemAtPath:xpiPath error:nil];
    NSString *cacheKey = [NSString stringWithFormat:@"%@|%@|%@",
        xpiPath, attrs[NSFileSize], attrs[NSFileModificationDate]];
    @synchronized (cache) {
        if (cache[cacheKey]) return cache[cacheKey];
    }
    NSString *manifestPath = BCManifestPath(xpiPath);
    if (!manifestPath) return nil;
    NSDictionary *raw = BCParseManifestData(BCZipEntry(xpiPath, manifestPath));
    if (!raw) return nil;
    NSString *seed = xpiPath.lastPathComponent.stringByDeletingPathExtension;
    NSDictionary *converted = BCConvertManifest(raw, xpiPath, seed);
    if (converted) {
        @synchronized (cache) {
            cache[cacheKey] = converted;
        }
    }
    return converted;
}

static NSString *BCExtensionId(NSDictionary *manifest, NSString *fallbackName) {
    NSString *eid = manifest[@"browser_specific_settings"][@"gecko"][@"id"];
    if ([eid isKindOfClass:[NSString class]] && eid.length) return eid;
    return BCGeneratedExtensionId(
        fallbackName.stringByDeletingPathExtension, manifest[@"name"]);
}

static NSData *BCZipEntry(NSString *zipPath, NSString *entryName) {
    NSData *data = [NSData dataWithContentsOfFile:zipPath];
    if (data.length < 22) return nil;
    const unsigned char *bytes = data.bytes;
    NSUInteger len = data.length;
    NSInteger eocd = -1;
    for (NSInteger i = (NSInteger)len - 22; i >= 0 && i > (NSInteger)len - 66000; i--) {
        if (bytes[i] == 0x50 && bytes[i + 1] == 0x4b && bytes[i + 2] == 0x05
            && bytes[i + 3] == 0x06) { eocd = i; break; }
    }
    if (eocd < 0) return nil;
    NSInteger baseSigned = BCZipBaseOffset(data);
    if (baseSigned < 0) return nil;
    NSUInteger base = (NSUInteger)baseSigned;
    unsigned int cdOffset = bytes[eocd + 16] | (bytes[eocd + 17] << 8)
        | (bytes[eocd + 18] << 16) | ((unsigned int)bytes[eocd + 19] << 24);
    NSUInteger off = base + cdOffset;
    while (off + 46 <= len && bytes[off] == 0x50 && bytes[off + 1] == 0x4b
           && bytes[off + 2] == 0x01 && bytes[off + 3] == 0x02) {
        unsigned int method = bytes[off + 10] | (bytes[off + 11] << 8);
        unsigned int compSize = bytes[off + 20] | (bytes[off + 21] << 8)
            | (bytes[off + 22] << 16) | ((unsigned int)bytes[off + 23] << 24);
        unsigned int rawSize = bytes[off + 24] | (bytes[off + 25] << 8)
            | (bytes[off + 26] << 16) | ((unsigned int)bytes[off + 27] << 24);
        unsigned int nameLen = bytes[off + 28] | (bytes[off + 29] << 8);
        unsigned int extraLen = bytes[off + 30] | (bytes[off + 31] << 8);
        unsigned int commentLen = bytes[off + 32] | (bytes[off + 33] << 8);
        unsigned int localOff = bytes[off + 42] | (bytes[off + 43] << 8)
            | (bytes[off + 44] << 16) | ((unsigned int)bytes[off + 45] << 24);
        if (off + 46 + nameLen > len) return nil;
        NSString *name = [[NSString alloc] initWithBytes:bytes + off + 46
            length:nameLen encoding:NSUTF8StringEncoding];
        if ([name isEqualToString:entryName]) {
            NSUInteger local = base + localOff;
            if (local + 30 > len) return nil;
            unsigned int lNameLen = bytes[local + 26] | (bytes[local + 27] << 8);
            unsigned int lExtraLen = bytes[local + 28] | (bytes[local + 29] << 8);
            NSUInteger start = local + 30 + lNameLen + lExtraLen;
            if (start + compSize > len || rawSize > 32 * 1024 * 1024) return nil;
            if (method == 0)
                return [data subdataWithRange:NSMakeRange(start, compSize)];
            if (method != 8) return nil;
            NSMutableData *out = [NSMutableData dataWithLength:rawSize];
            z_stream stream;
            memset(&stream, 0, sizeof(stream));
            stream.next_in = (Bytef *)(bytes + start);
            stream.avail_in = compSize;
            stream.next_out = out.mutableBytes;
            stream.avail_out = rawSize;
            if (inflateInit2(&stream, -MAX_WBITS) != Z_OK) return nil;
            int rc = inflate(&stream, Z_FINISH);
            inflateEnd(&stream);
            if (rc != Z_STREAM_END && rc != Z_OK && rc != Z_BUF_ERROR) return nil;
            out.length = stream.total_out;
            return out;
        }
        off += 46 + nameLen + extraLen + commentLen;
    }
    return nil;
}

static NSArray *BCExtensionsCache = nil;
static NSTimeInterval BCExtensionsCacheTime = 0;
static void BCInvalidateExtensionsCache(void) {
    BCExtensionsCache = nil;
    BCExtensionsCacheTime = 0;
}
static NSArray<NSDictionary *> *BCInstalledExtensions(void) {
    NSTimeInterval now = [NSDate timeIntervalSinceReferenceDate];
    if (BCExtensionsCache && now - BCExtensionsCacheTime < 10)
        return BCExtensionsCache;
    NSMutableDictionary *byId = [NSMutableDictionary dictionary];
    NSFileManager *fm = [NSFileManager defaultManager];
    BCEngineRuntime *runtime = [BCEngineRuntime shared];
    NSArray *sources = @[
        @[runtime.extensionsDir, @YES, @NO],
        @[runtime.disabledExtensionsDir, @NO, @NO],
        @[BCDocumentsDir(@"BaccusExtensions"), @YES, @YES],
    ];
    for (NSArray *source in sources) {
        NSString *dir = source[0];
        BOOL active = [source[1] boolValue];
        BOOL legacy = [source[2] boolValue];
        for (NSString *file in [fm contentsOfDirectoryAtPath:dir error:nil]
                ?: @[]) {
            NSString *lower = file.lowercaseString;
            if (![lower hasSuffix:@".xpi"] && ![lower hasSuffix:@".crx"]
                && ![lower hasSuffix:@".zip"]) continue;
            NSString *path = [dir stringByAppendingPathComponent:file];
            NSDictionary *manifest = BCExtensionManifest(path);
            if (!manifest) continue;
            NSString *eid = BCExtensionId(manifest, file);
            if ([eid isEqualToString:@"baccus-store@kyrokage-ame"])
                continue;
            if (byId[eid]) continue;
            NSString *name = manifest[@"name"];
            if (![name isKindOfClass:[NSString class]]
                || [name hasPrefix:@"__MSG_"])
                name = eid;
            BOOL enabled = active;
            if (legacy) {
                id stored = [[NSUserDefaults standardUserDefaults]
                    objectForKey:[@"baccus.ext.enabled."
                        stringByAppendingString:eid]];
                if (stored) enabled = [stored boolValue];
            }
            byId[eid] = @{@"id": eid, @"name": name,
                @"version": manifest[@"version"] ?: @"",
                @"active": @(enabled), @"file": path,
                @"legacy": @(legacy)};
        }
    }
    NSArray *sorted = [[byId allValues] sortedArrayUsingComparator:
        ^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
            return [a[@"name"] localizedCaseInsensitiveCompare:b[@"name"]];
        }];
    BCExtensionsCache = sorted;
    BCExtensionsCacheTime = now;
    return sorted;
}
static void BCAddPlace(NSString *kind, NSString *title, NSString *url) {
    if (!url.length || ![url hasPrefix:@"http"]) return;
    NSString *key = [@"baccus.places." stringByAppendingString:kind];
    NSMutableArray *items = [[[NSUserDefaults standardUserDefaults]
        arrayForKey:key] mutableCopy] ?: [NSMutableArray array];
    for (NSInteger i = (NSInteger)items.count - 1; i >= 0; i--)
        if ([items[i][@"url"] isEqualToString:url]) [items removeObjectAtIndex:i];
    [items insertObject:@{@"title": title.length ? title : url, @"url": url}
                atIndex:0];
    while (items.count > 500) [items removeLastObject];
    [[NSUserDefaults standardUserDefaults] setObject:items forKey:key];
}
static NSArray<NSString *> *BCZipEntryNames(NSString *zipPath) {
    NSData *data = [NSData dataWithContentsOfFile:zipPath];
    if (data.length < 22) return @[];
    const unsigned char *bytes = data.bytes;
    NSUInteger len = data.length;
    NSInteger eocd = -1;
    for (NSInteger i = (NSInteger)len - 22;
         i >= 0 && i > (NSInteger)len - 66000; i--) {
        if (bytes[i] == 0x50 && bytes[i + 1] == 0x4b && bytes[i + 2] == 0x05
            && bytes[i + 3] == 0x06) { eocd = i; break; }
    }
    if (eocd < 0) return @[];
    NSInteger baseSigned = BCZipBaseOffset(data);
    if (baseSigned < 0) return @[];
    NSUInteger base = (NSUInteger)baseSigned;
    unsigned int cdOffset = bytes[eocd + 16] | (bytes[eocd + 17] << 8)
        | (bytes[eocd + 18] << 16) | ((unsigned int)bytes[eocd + 19] << 24);
    NSUInteger off = base + cdOffset;
    NSMutableArray *names = [NSMutableArray array];
    while (off + 46 <= len && bytes[off] == 0x50 && bytes[off + 1] == 0x4b
           && bytes[off + 2] == 0x01 && bytes[off + 3] == 0x02) {
        unsigned int nameLen = bytes[off + 28] | (bytes[off + 29] << 8);
        unsigned int extraLen = bytes[off + 30] | (bytes[off + 31] << 8);
        unsigned int commentLen = bytes[off + 32] | (bytes[off + 33] << 8);
        if (off + 46 + nameLen > len) break;
        NSString *name = [[NSString alloc] initWithBytes:bytes + off + 46
            length:nameLen encoding:NSUTF8StringEncoding];
        if (name.length) [names addObject:name];
        off += 46 + nameLen + extraLen + commentLen;
    }
    return names;
}

static void BCAppendLE16(NSMutableData *data, unsigned int value) {
    unsigned char bytes[2] = {value & 0xff, (value >> 8) & 0xff};
    [data appendBytes:bytes length:2];
}

static void BCAppendLE32(NSMutableData *data, unsigned int value) {
    unsigned char bytes[4] = {value & 0xff, (value >> 8) & 0xff,
        (value >> 16) & 0xff, (value >> 24) & 0xff};
    [data appendBytes:bytes length:4];
}

static BOOL BCWriteStoredZip(NSDictionary<NSString *, NSData *> *entries,
    NSString *destPath) {
    NSMutableData *out = [NSMutableData data];
    NSMutableArray *central = [NSMutableArray array];
    NSArray *names = [entries.allKeys sortedArrayUsingComparator:
        ^NSComparisonResult(NSString *a, NSString *b) {
            if ([a isEqualToString:@"manifest.json"]) return NSOrderedAscending;
            if ([b isEqualToString:@"manifest.json"]) return NSOrderedDescending;
            return [a compare:b];
        }];
    for (NSString *name in names) {
        NSData *data = entries[name];
        NSData *nameData = [name dataUsingEncoding:NSUTF8StringEncoding];
        unsigned int crc = (unsigned int)crc32(0, data.bytes,
            (unsigned int)data.length);
        unsigned int offset = (unsigned int)out.length;
        BCAppendLE32(out, 0x04034b50);
        BCAppendLE16(out, 20);
        BCAppendLE16(out, 0x0800);
        BCAppendLE16(out, 0);
        BCAppendLE16(out, 0);
        BCAppendLE16(out, 0x21);
        BCAppendLE32(out, crc);
        BCAppendLE32(out, (unsigned int)data.length);
        BCAppendLE32(out, (unsigned int)data.length);
        BCAppendLE16(out, (unsigned int)nameData.length);
        BCAppendLE16(out, 0);
        [out appendData:nameData];
        [out appendData:data];
        [central addObject:@{@"name": nameData, @"crc": @(crc),
            @"size": @(data.length), @"offset": @(offset)}];
    }
    unsigned int centralOffset = (unsigned int)out.length;
    for (NSDictionary *item in central) {
        NSData *nameData = item[@"name"];
        BCAppendLE32(out, 0x02014b50);
        BCAppendLE16(out, 20);
        BCAppendLE16(out, 20);
        BCAppendLE16(out, 0x0800);
        BCAppendLE16(out, 0);
        BCAppendLE16(out, 0);
        BCAppendLE16(out, 0x21);
        BCAppendLE32(out, [item[@"crc"] unsignedIntValue]);
        BCAppendLE32(out, [item[@"size"] unsignedIntValue]);
        BCAppendLE32(out, [item[@"size"] unsignedIntValue]);
        BCAppendLE16(out, (unsigned int)nameData.length);
        BCAppendLE16(out, 0);
        BCAppendLE16(out, 0);
        BCAppendLE16(out, 0);
        BCAppendLE16(out, 0);
        BCAppendLE32(out, 0);
        BCAppendLE32(out, [item[@"offset"] unsignedIntValue]);
        [out appendData:nameData];
    }
    unsigned int centralSize = (unsigned int)out.length - centralOffset;
    BCAppendLE32(out, 0x06054b50);
    BCAppendLE16(out, 0);
    BCAppendLE16(out, 0);
    BCAppendLE16(out, (unsigned int)central.count);
    BCAppendLE16(out, (unsigned int)central.count);
    BCAppendLE32(out, centralSize);
    BCAppendLE32(out, centralOffset);
    BCAppendLE16(out, 0);
    return [out writeToFile:destPath atomically:YES];
}

static BOOL BCRepackExtension(NSString *sourcePath, NSDictionary *manifest,
    NSString *destPath) {
    NSString *prefix = BCManifestPrefix(sourcePath);
    NSMutableDictionary *entries = [NSMutableDictionary dictionary];
    unsigned long long total = 0;
    for (NSString *name in BCZipEntryNames(sourcePath)) {
        if (prefix.length && ![name hasPrefix:prefix]) continue;
        NSString *rel = prefix.length
            ? [name substringFromIndex:prefix.length] : name;
        if (!rel.length || [rel hasSuffix:@"/"]
            || [rel hasPrefix:@"META-INF/"] || [rel hasPrefix:@"_metadata/"]
            || [rel hasPrefix:@"__MACOSX/"]
            || [rel isEqualToString:@".DS_Store"]
            || [rel hasSuffix:@"/.DS_Store"]
            || [rel containsString:@"../"] || [rel hasPrefix:@"/"])
            continue;
        if ([rel isEqualToString:@"manifest.json"]) continue;
        NSData *data = BCZipEntry(sourcePath, name);
        if (!data) return NO;
        total += data.length;
        if (total > 128 * 1024 * 1024) return NO;
        entries[rel] = data;
    }
    NSData *manifestData = [NSJSONSerialization dataWithJSONObject:manifest
        options:0 error:nil];
    if (!manifestData) return NO;
    entries[@"manifest.json"] = manifestData;
    return BCWriteStoredZip(entries, destPath);
}

static BOOL BCInstallExtensionPackage(NSString *sourcePath,
    NSDictionary *manifest, NSString *eid, BOOL enabled) {
    if (!sourcePath.length || !manifest || !eid.length) return NO;
    BCEngineRuntime *runtime = [BCEngineRuntime shared];
    [runtime extensionUUIDForId:eid];
    NSString *manifestPath = BCManifestPath(sourcePath);
    NSDictionary *raw = manifestPath
        ? BCParseManifestData(BCZipEntry(sourcePath, manifestPath)) : nil;
    NSString *rawId = raw[@"browser_specific_settings"][@"gecko"][@"id"];
    BOOL plainXpi = [sourcePath.pathExtension.lowercaseString
            isEqualToString:@"xpi"]
        && !BCManifestPrefix(sourcePath).length
        && [rawId isKindOfClass:[NSString class]]
        && [rawId isEqualToString:eid];
    BOOL placed = NO;
    NSString *installPath = sourcePath;
    NSString *temp = nil;
    if (!plainXpi) {
        temp = [runtime.profileDir stringByAppendingPathComponent:
            [NSString stringWithFormat:@"install-%@.xpi",
                [NSUUID UUID].UUIDString]];
        if (!BCRepackExtension(sourcePath, manifest, temp)) {
            [[NSFileManager defaultManager] removeItemAtPath:temp error:nil];
            return NO;
        }
        installPath = temp;
    }
    if (enabled) {
        __block BOOL done = NO;
        __block BOOL ok = NO;
        [runtime installExtensionFileAtPath:installPath extensionId:eid
            completion:^(BOOL installed, NSError *error) {
                ok = installed;
                done = YES;
            }];
        NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:35];
        while (!done && [deadline timeIntervalSinceNow] > 0)
            [[NSRunLoop currentRunLoop] runMode:NSDefaultRunLoopMode
                beforeDate:[NSDate dateWithTimeIntervalSinceNow:0.05]];
        placed = ok;
    } else {
        placed = [runtime installExtensionFileAtPath:installPath
            extensionId:eid];
    }
    if (temp)
        [[NSFileManager defaultManager] removeItemAtPath:temp error:nil];
    if (placed && !enabled)
        [runtime setExtensionEnabled:NO extensionId:eid];
    if (placed) {
        [[NSUserDefaults standardUserDefaults] setBool:enabled
            forKey:[@"baccus.ext.enabled." stringByAppendingString:eid]];
        BCInvalidateExtensionsCache();
        BCApplyGeckoPrefs();
    }
    return placed;
}

static void BCMigrateLegacyExtensions(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *docsDir = BCDocumentsDir(@"BaccusExtensions");
    BCEngineRuntime *runtime = [BCEngineRuntime shared];
    for (NSString *file in [fm contentsOfDirectoryAtPath:docsDir error:nil]
            ?: @[]) {
        NSString *lower = file.lowercaseString;
        if (![lower hasSuffix:@".xpi"] && ![lower hasSuffix:@".crx"]
            && ![lower hasSuffix:@".zip"]) continue;
        NSString *path = [docsDir stringByAppendingPathComponent:file];
        NSDictionary *manifest = BCExtensionManifest(path);
        if (!manifest) continue;
        NSString *eid = BCExtensionId(manifest, file);
        NSString *name = [runtime extensionFileNameForId:eid];
        if ([fm fileExistsAtPath:
                [runtime.extensionsDir stringByAppendingPathComponent:name]]
            || [fm fileExistsAtPath:
                [runtime.disabledExtensionsDir
                    stringByAppendingPathComponent:name]])
            continue;
        id stored = [[NSUserDefaults standardUserDefaults]
            objectForKey:[@"baccus.ext.enabled." stringByAppendingString:eid]];
        BCInstallExtensionPackage(path, manifest, eid,
            stored ? [stored boolValue] : YES);
    }
}

static NSString *BCBundledJS(NSString *name) {
    NSString *path = [[NSBundle mainBundle].bundlePath
        stringByAppendingPathComponent:name];
    return [NSString stringWithContentsOfFile:path
        encoding:NSUTF8StringEncoding error:nil] ?: @"";
}

static NSString *BCBundledStoreJS(void) {
    static NSString *cached = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cached = BCBundledJS(@"store-content.js"); });
    return cached;
}


static void BCInstallBuiltinStoreExtension(void) {
    NSString *storeJS = BCBundledStoreJS();
    if (!storeJS.length) return;
    NSDictionary *manifest = @{
        @"manifest_version": @2,
        @"name": @"Baccus Store",
        @"version": @"1.0",
        @"browser_specific_settings": @{@"gecko":
            @{@"id": @"baccus-store@kyrokage-ame"}},
        @"content_scripts": @[@{
            @"matches": @[@"*://addons.mozilla.org/*",
                @"*://chromewebstore.google.com/*",
                @"*://chrome.google.com/webstore/*",
                @"*://addons.opera.com/*",
                @"*://apps.apple.com/*"],
            @"js": @[@"bridge.js", @"store-content.js"],
            @"run_at": @"document_start",
            @"all_frames": @NO,
        }],
    };
    NSData *manifestData = [NSJSONSerialization
        dataWithJSONObject:manifest options:0 error:nil];
    NSString *bridge = @"(function(){if(window.BaccusStoreBridge)return;"
        "window.BaccusStoreBridge={postMessage:function(s){var o;"
        "try{o=JSON.parse(s);}catch(e){o={};}"
        "try{prompt('\\u0001BACCUS\\u0001'+JSON.stringify("
        "{bridge:'baccusStore',body:o.body||o}));}catch(e){}}};})();";
    NSDictionary *entries = @{
        @"manifest.json": manifestData ?: [NSData data],
        @"bridge.js": [bridge dataUsingEncoding:NSUTF8StringEncoding],
        @"store-content.js":
            [storeJS dataUsingEncoding:NSUTF8StringEncoding],
    };
    BCEngineRuntime *runtime = [BCEngineRuntime shared];
    NSString *dir = runtime.extensionsDir;
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *dest = [dir stringByAppendingPathComponent:
        @"baccus-store@kyrokage-ame.xpi"];
    NSString *temp = [dest stringByAppendingString:@".tmp"];
    if (!BCWriteStoredZip(entries, temp)) return;
    NSData *newData = [NSData dataWithContentsOfFile:temp];
    NSData *oldData = [NSData dataWithContentsOfFile:dest];
    if ([newData isEqualToData:oldData]) {
        [[NSFileManager defaultManager] removeItemAtPath:temp error:nil];
        return;
    }
    [[NSFileManager defaultManager] removeItemAtPath:dest error:nil];
    [[NSFileManager defaultManager] moveItemAtPath:temp
        toPath:dest error:nil];
}

@interface BCExtensionPageVC : UIViewController <BCEngineSessionDelegate>
@property (nonatomic, strong) NSDictionary *ext;
@property (nonatomic, copy) NSString *pagePath;
@property (nonatomic, copy) NSString *pageTitle;
@property (nonatomic, strong) BCEngineSession *session;
@end

@implementation BCExtensionPageVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.pageTitle;
    self.view.backgroundColor = BCPanelC();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(closeTapped)];
    self.session = [[BCEngineRuntime shared] createSessionPrivate:NO
        delegate:self];
    UIView *content = self.session.contentView;
    content.frame = self.view.bounds;
    content.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleHeight;
    content.backgroundColor = BCPanelC();
    [self.view addSubview:content];
    NSString *urlString = [[BCEngineRuntime shared]
        extensionPageURLStringForId:self.ext[@"id"] path:self.pagePath];
    BCStartupLog([NSString stringWithFormat:
        @"extension page open id=%@ url=%@", self.ext[@"id"], urlString]);
    UILabel *status = [[UILabel alloc] initWithFrame:CGRectMake(
        20, 100, self.view.bounds.size.width - 40, 80)];
    status.tag = 9950;
    status.numberOfLines = 0;
    status.textAlignment = NSTextAlignmentCenter;
    status.textColor = BCMutedC();
    status.font = [UIFont systemFontOfSize:14];
    status.text = @"読み込み中…";
    [self.view addSubview:status];
    [self.session loadURLString:urlString];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.session.contentView.frame = self.view.bounds;
}
- (void)closeTapped {
    [self.session close];
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (BOOL)engineSession:(BCEngineSession *)session
    shouldLoadURLString:(NSString *)urlString isNewWindow:(BOOL)isNewWindow {
    NSString *scheme = [NSURL URLWithString:urlString].scheme.lowercaseString;
    if ([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"]) {
        [BCSharedOverlay().browser openURLString:urlString
            inNewTab:YES private:NO];
        return NO;
    }
    return YES;
}
- (void)engineSession:(BCEngineSession *)session
    didRequestNewTabWithURLString:(NSString *)urlString {
    if (urlString.length)
        [BCSharedOverlay().browser openURLString:urlString
            inNewTab:YES private:NO];
}
- (void)engineSessionDidFinishLoad:(BCEngineSession *)session {
    [self.view viewWithTag:9950].hidden = YES;
}
- (void)engineSession:(BCEngineSession *)session
    didFailWithError:(NSError *)error {
    UILabel *status = [self.view viewWithTag:9950];
    status.hidden = NO;
    status.text = [NSString stringWithFormat:
        @"ページを開けませんでした\n%@",
        error.localizedDescription ?: @""];
    BCStartupLog([NSString stringWithFormat:
        @"extension page failed id=%@ error=%@",
        self.ext[@"id"], error.localizedDescription ?: @""]);
}
@end

static NSArray<NSString *> *BCUserscriptFiles(void) {
    NSString *dir = BCDocumentsDir(@"BaccusUserscripts");
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *file in [[NSFileManager defaultManager]
            contentsOfDirectoryAtPath:dir error:nil] ?: @[]) {
        if ([file hasSuffix:@".user.js"] || [file hasSuffix:@".js"])
            [out addObject:file];
    }
    [out sortUsingSelector:@selector(localizedCaseInsensitiveCompare:)];
    return out;
}
static NSString *BCUserscriptPath(NSString *file) {
    return [BCDocumentsDir(@"BaccusUserscripts") stringByAppendingPathComponent:file];
}
static BOOL BCUserscriptOn(NSString *file) {
    id v = [[NSUserDefaults standardUserDefaults]
        objectForKey:[@"baccus.userscript." stringByAppendingString:file]];
    return v ? [v boolValue] : YES;
}
static NSString *BCUserscriptMeta(NSString *code, NSString *key) {
    NSString *needle = [@"// @" stringByAppendingString:key];
    for (NSString *line in [code componentsSeparatedByString:@"\n"]) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:
            NSCharacterSet.whitespaceCharacterSet];
        if ([trimmed hasPrefix:needle]) {
            return [[trimmed substringFromIndex:needle.length]
                stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
        }
    }
    return nil;
}
static NSArray<NSString *> *BCUserscriptMatches(NSString *code) {
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *line in [code componentsSeparatedByString:@"\n"]) {
        NSString *trimmed = [line stringByTrimmingCharactersInSet:
            NSCharacterSet.whitespaceCharacterSet];
        if ([trimmed hasPrefix:@"// @match"] || [trimmed hasPrefix:@"// @include"]) {
            NSString *pattern = [[trimmed substringFromIndex:9]
                stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceCharacterSet];
            if (pattern.length) [out addObject:pattern];
        }
    }
    return out.count ? out : @[@"*://*/*"];
}
static BOOL BCMatchPattern(NSString *pattern, NSString *url) {
    NSMutableString *regex = [NSMutableString stringWithString:@"^"];
    for (NSUInteger i = 0; i < pattern.length; i++) {
        unichar c = [pattern characterAtIndex:i];
        if (c == '*') [regex appendString:@".*"];
        else if (strchr(".+?^$()[]{}|\\", c))
            [regex appendFormat:@"\\%C", c];
        else [regex appendFormat:@"%C", c];
    }
    [regex appendString:@"$"];
    NSRegularExpression *re = [NSRegularExpression
        regularExpressionWithPattern:regex options:0 error:nil];
    return re && [re firstMatchInString:url options:0
        range:NSMakeRange(0, url.length)] != nil;
}

static NSArray<NSDictionary *> *BCPlacesEntries(NSString *kind, NSString *query) {
    NSString *key = [@"baccus.places." stringByAppendingString:kind];
    NSArray *items = [[NSUserDefaults standardUserDefaults] arrayForKey:key] ?: @[];
    if (!query.length) return items;
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *item in items) {
        if ([item[@"title"] localizedCaseInsensitiveContainsString:query]
            || [item[@"url"] localizedCaseInsensitiveContainsString:query])
            [out addObject:item];
    }
    return out;
}
static void BCSetFrameIfNeeded(UIView *view, CGRect frame) {
    if (view && !CGRectEqualToRect(view.frame, frame)) view.frame = frame;
}
static char BCTabEntryKey;
static NSMutableDictionary<NSString *, UIImage *> *BCFaviconCache(void) {
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary dictionary]; });
    return cache;
}

static UIImage *BCFaviconImageFromData(NSData *data) {
    if (!data.length || data.length > 1024 * 1024) return nil;
    UIImage *image = [UIImage imageWithData:data];
    if (image) return image;
    const unsigned char *b = data.bytes;
    if (data.length < 22 || b[0] != 0 || b[1] != 0 || b[2] != 1 || b[3] != 0)
        return nil;
    NSUInteger count = b[4] | (b[5] << 8);
    NSUInteger best = NSNotFound;
    NSUInteger bestSize = 0;
    for (NSUInteger i = 0; i < count; i++) {
        NSUInteger off = 6 + i * 16;
        if (off + 16 > data.length) break;
        NSUInteger size = b[off + 8] | (b[off + 9] << 8)
            | (b[off + 10] << 16) | ((NSUInteger)b[off + 11] << 24);
        if (size > bestSize) { bestSize = size; best = off; }
    }
    if (best == NSNotFound) return nil;
    NSUInteger offset = b[best + 12] | (b[best + 13] << 8)
        | (b[best + 14] << 16) | ((NSUInteger)b[best + 15] << 24);
    if (offset + bestSize > data.length) return nil;
    NSData *inner = [data subdataWithRange:NSMakeRange(offset, bestSize)];
    return [UIImage imageWithData:inner];
}

static UIImage *BCExtensionIconImage(NSDictionary *item) {
    static NSMutableDictionary *cache = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ cache = [NSMutableDictionary dictionary]; });
    NSString *file = item[@"file"];
    NSString *eid = item[@"id"] ?: file;
    if (!file.length) return nil;
    if (cache[eid]) return cache[eid];
    NSDictionary *manifest = BCExtensionManifest(file);
    if (!manifest) return nil;
    NSMutableArray<NSString *> *candidates = [NSMutableArray array];
    id icons = manifest[@"icons"];
    if ([icons isKindOfClass:[NSDictionary class]]) {
        NSArray *sizes = [[icons allKeys] sortedArrayUsingComparator:
            ^NSComparisonResult(id a, id b) {
                return [@([b integerValue]) compare:@([a integerValue])];
            }];
        for (id k in sizes)
            if ([icons[k] isKindOfClass:[NSString class]])
                [candidates addObject:icons[k]];
    }
    for (NSString *key in @[@"action", @"browser_action",
            @"page_action", @"sidebar_action"]) {
        id action = manifest[key];
        if (![action isKindOfClass:[NSDictionary class]]) continue;
        id icon = action[@"default_icon"];
        if ([icon isKindOfClass:[NSString class]])
            [candidates addObject:icon];
        else if ([icon isKindOfClass:[NSDictionary class]]) {
            NSArray *sizes = [[icon allKeys] sortedArrayUsingComparator:
                ^NSComparisonResult(id a, id b) {
                    return [@([b integerValue])
                        compare:@([a integerValue])];
                }];
            for (id k in sizes)
                if ([icon[k] isKindOfClass:[NSString class]])
                    [candidates addObject:icon[k]];
        }
    }
    NSString *prefix = BCManifestPrefix(file) ?: @"";
    for (NSString *rel in candidates) {
        if ([rel hasSuffix:@".svg"]) continue;
        NSData *data = BCZipEntry(file,
            [prefix stringByAppendingString:rel]);
        UIImage *image = BCFaviconImageFromData(data);
        if (image) {
            cache[eid] = image;
            return image;
        }
    }
    return nil;
}
static NSString *BCHostOfUrl(NSString *url) {
    NSURL *parsed = [NSURL URLWithString:url ?: @""];
    return parsed.host ?: @"";
}


@implementation BCGenericListVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.listTitle ?: @"一覧";
    BCApplyThemeToVC(self);
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(closeTapped)];
    UISearchBar *search = [[UISearchBar alloc]
        initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 52)];
    search.placeholder = @"検索";
    search.delegate = self;
    search.searchBarStyle = UISearchBarStyleMinimal;
    search.barTintColor = BCBgC();
    search.tintColor = BCAccentC();
    self.tableView.tableHeaderView = search;
    self.query = @"";
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    BCApplyThemeToVC(self);
    [self.tableView reloadData];
}
- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }
- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
    self.query = text ?: @"";
    [self.tableView reloadData];
}
- (NSArray<NSDictionary *> *)visibleItems {
    if (!self.query.length) return self.items ?: @[];
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *item in self.items) {
        NSString *hay = [NSString stringWithFormat:@"%@ %@ %@",
            item[@"title"] ?: @"", item[@"detail"] ?: @"",
            item[@"url"] ?: @""];
        if ([hay localizedCaseInsensitiveContainsString:self.query])
            [out addObject:item];
    }
    return out;
}
- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return MAX(1, (NSInteger)[self visibleItems].count);
}
- (UITableViewCell *)tableView:(UITableView *)tableView
    cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSArray *visible = [self visibleItems];
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    if (!visible.count) {
        cell.textLabel.text = @"まだありません";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *item = visible[indexPath.row];
    cell.textLabel.text = item[@"title"] ?: @"";
    cell.detailTextLabel.text = item[@"detail"] ?: item[@"url"] ?: @"";
    cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    if ([item[@"icon"] length]) {
        cell.imageView.image = BCIcon(item[@"icon"], 22);
        cell.imageView.tintColor = BCAccentC();
    }
    if ([item[@"iconPath"] length]) {
        UIImage *image = [UIImage imageWithContentsOfFile:item[@"iconPath"]];
        if (image) cell.imageView.image = image;
    }
    cell.accessoryType = self.onSelect
        ? UITableViewCellAccessoryDisclosureIndicator
        : UITableViewCellAccessoryNone;
    return cell;
}
- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSArray *visible = [self visibleItems];
    if (!visible.count || !self.onSelect) return;
    NSDictionary *item = visible[indexPath.row];
    void (^handler)(NSDictionary *) = self.onSelect;
    [self dismissViewControllerAnimated:YES completion:^{
        handler(item);
    }];
}
- (BOOL)tableView:(UITableView *)tableView
    canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return self.onDelete != nil && [self visibleItems].count > 0;
}
- (void)tableView:(UITableView *)tableView
    commitEditingStyle:(UITableViewCellEditingStyle)style
    forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (style != UITableViewCellEditingStyleDelete) return;
    NSArray *visible = [self visibleItems];
    if (indexPath.row >= (NSInteger)visible.count) return;
    NSDictionary *item = visible[indexPath.row];
    [self.items removeObject:item];
    if (self.onDelete) self.onDelete(item);
    [self.tableView reloadData];
}
@end

static NSMutableArray<NSDictionary *> *BCStoredList(NSString *key) {
    NSArray *saved = [[NSUserDefaults standardUserDefaults] arrayForKey:key];
    return saved ? [saved mutableCopy] : [NSMutableArray array];
}
static void BCSaveStoredList(NSString *key, NSArray *items) {
    [[NSUserDefaults standardUserDefaults] setObject:items ?: @[]
        forKey:key];
}
static NSString *BCPasswordKeychainService(void) {
    return @"app.kyrokage-ame.baccus.passwords";
}
static NSMutableArray<NSDictionary *> *BCPasswords(void) {
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: BCPasswordKeychainService(),
        (__bridge id)kSecAttrAccount: @"vault",
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne,
    };
    CFTypeRef result = NULL;
    OSStatus status = SecItemCopyMatching(
        (__bridge CFDictionaryRef)query, &result);
    if (status == errSecSuccess && result) {
        NSData *data = (__bridge_transfer NSData *)result;
        id obj = [NSJSONSerialization JSONObjectWithData:data
            options:0 error:nil];
        if ([obj isKindOfClass:[NSArray class]])
            return [obj mutableCopy];
    }
    return BCStoredList(@"baccus.passwords.fallback");
}
static void BCSavePasswords(NSArray *items) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:items ?: @[]
        options:0 error:nil];
    if (!data) return;
    NSDictionary *query = @{
        (__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: BCPasswordKeychainService(),
        (__bridge id)kSecAttrAccount: @"vault",
    };
    SecItemDelete((__bridge CFDictionaryRef)query);
    NSMutableDictionary *add = [query mutableCopy];
    add[(__bridge id)kSecValueData] = data;
    add[(__bridge id)kSecAttrAccessible] =
        (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
    OSStatus status = SecItemAdd((__bridge CFDictionaryRef)add, NULL);
    if (status != errSecSuccess)
        BCSaveStoredList(@"baccus.passwords.fallback", items);
    else
        [[NSUserDefaults standardUserDefaults]
            removeObjectForKey:@"baccus.passwords.fallback"];
}
static void BCNotifyUser(NSString *title, NSString *body) {
    NSString *mode = BCFeatureStr(@"notify01");
    if ([mode isEqualToString:@"オフ"]
        && ![BCFeatureStr(@"notx06") isEqualToString:@"優先度"]) return;
    if ([BCFeatureStr(@"notx06") isEqualToString:@"ミュート"]) return;
    UNMutableNotificationContent *content =
        [[UNMutableNotificationContent alloc] init];
    content.title = title ?: @"Baccus";
    content.body = body ?: @"";
    NSString *sound = BCFeatureStr(@"notify08");
    if ([sound isEqualToString:@"通知音"] || [sound isEqualToString:@"両方"])
        content.sound = [UNNotificationSound defaultSound];
    if ([BCFeatureStr(@"notify18") isEqualToString:@"なし"]) return;
    if ([BCFeatureStr(@"notx13") isEqualToString:@"グループ化"]
        || [BCFeatureStr(@"notx13") isEqualToString:@"両方"])
        content.threadIdentifier = @"baccus";
    UNTimeIntervalNotificationTrigger *trigger =
        [UNTimeIntervalNotificationTrigger
            triggerWithTimeInterval:1 repeats:NO];
    UNNotificationRequest *request = [UNNotificationRequest
        requestWithIdentifier:[NSUUID UUID].UUIDString
        content:content trigger:trigger];
    [[UNUserNotificationCenter currentNotificationCenter]
        addNotificationRequest:request withCompletionHandler:nil];
    NSMutableArray *history = BCStoredList(@"baccus.notify.history");
    [history insertObject:@{@"title": title ?: @"", @"detail": body ?: @"",
        @"date": @([[NSDate date] timeIntervalSince1970])} atIndex:0];
    while (history.count > 100) [history removeLastObject];
    BCSaveStoredList(@"baccus.notify.history", history);
    if (BCFeatureOn(@"notify07") || BCFeatureOn(@"pwa06"))
        [UIApplication sharedApplication].applicationIconBadgeNumber =
            (NSInteger)history.count;
    double clearAfter = BCFeatureNum(@"notify10", 5);
    if (clearAfter > 0) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
            (int64_t)(clearAfter * NSEC_PER_SEC)),
            dispatch_get_main_queue(), ^{
                [[UNUserNotificationCenter currentNotificationCenter]
                    removeDeliveredNotificationsWithIdentifiers:
                        @[request.identifier]];
            });
    }
}
static unsigned long long BCDirectorySize(NSString *path) {
    unsigned long long total = 0;
    NSDirectoryEnumerator *enumerator = [[NSFileManager defaultManager]
        enumeratorAtPath:path];
    for (NSString *file in enumerator) {
        NSDictionary *attrs = [[NSFileManager defaultManager]
            attributesOfItemAtPath:[path stringByAppendingPathComponent:file]
            error:nil];
        total += [attrs[NSFileSize] unsignedLongLongValue];
    }
    return total;
}
static NSString *BCFormatBytes(unsigned long long bytes) {
    if (bytes < 1024) return [NSString stringWithFormat:@"%llu B", bytes];
    if (bytes < 1024 * 1024)
        return [NSString stringWithFormat:@"%.1f KB", bytes / 1024.0];
    return [NSString stringWithFormat:@"%.1f MB", bytes / 1048576.0];
}
static void BCHaptic(void) {
    NSString *level = BCFeatureStr(@"haptics");
    if ([level isEqualToString:@"オフ"]) return;
    UIImpactFeedbackStyle style = UIImpactFeedbackStyleMedium;
    if ([level isEqualToString:@"弱"]) style = UIImpactFeedbackStyleLight;
    if ([level isEqualToString:@"強"]) style = UIImpactFeedbackStyleHeavy;
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:style]
        impactOccurred];
}


@implementation BCOverlay

- (void)showGenericListTitle:(NSString *)title
    items:(NSArray<NSDictionary *> *)items
    onSelect:(void (^)(NSDictionary *))onSelect
    onDelete:(void (^)(NSDictionary *))onDelete {
    BCGenericListVC *vc = [[BCGenericListVC alloc]
        initWithStyle:UITableViewStyleInsetGrouped];
    vc.listTitle = title;
    vc.items = [items mutableCopy] ?: [NSMutableArray array];
    vc.onSelect = onSelect;
    vc.onDelete = onDelete;
    UINavigationController *nav = [[UINavigationController alloc]
        initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    [[self topPresenter] presentViewController:nav animated:YES
        completion:nil];
}
- (void)shareText:(NSString *)text title:(NSString *)title {
    if (!text.length) {
        [self showAlertTitle:@"共有する内容がありません" message:nil];
        return;
    }
    UIActivityViewController *share = [[UIActivityViewController alloc]
        initWithActivityItems:@[text] applicationActivities:nil];
    share.popoverPresentationController.sourceView = self.bar;
    share.popoverPresentationController.sourceRect = self.bar.bounds;
    [[self topPresenter] presentViewController:share animated:YES
        completion:nil];
    NSMutableArray *history = BCStoredList(@"baccus.share.history");
    [history insertObject:@{@"title": title ?: @"共有",
        @"detail": [text substringToIndex:MIN((NSUInteger)160, text.length)],
        @"url": [self currentAddress] ?: @""} atIndex:0];
    while (history.count > 100) [history removeLastObject];
    BCSaveStoredList(@"baccus.share.history", history);
}
- (void)shareCurrentPage {
    NSString *address = [self currentAddress];
    if (![address hasPrefix:@"http"]) {
        [self showAlertTitle:@"このページは共有できません" message:nil];
        return;
    }
    NSString *format = BCFeatureStr(@"share207");
    NSString *text = address;
    if ([format isEqualToString:@"タイトル付加"]
        || [format isEqualToString:@"両方"]) {
        NSString *title = @"";
        for (NSDictionary *tab in [self.browser tabEntries])
            if ([tab[@"current"] boolValue]) title = tab[@"title"] ?: @"";
        text = [NSString stringWithFormat:@"%@\n%@", title, address];
    }
    if (BCFeatureOn(@"sharex12"))
        BCStore(@"baccus.share.fixed", address);
    if ([BCFeatureStr(@"share219") isEqualToString:@"外部アプリ"]) {
        [[UIApplication sharedApplication]
            openURL:[NSURL URLWithString:address] options:@{}
            completionHandler:nil];
        return;
    }
    if ([format isEqualToString:@"URL短縮"]
        || [format isEqualToString:@"両方"]) {
        NSURL *url = [NSURL URLWithString:address];
        text = [NSString stringWithFormat:@"%@://%@%@",
            url.scheme, url.host, url.path];
    }
    if (BCFeatureOn(@"sharex14")) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"共有プレビュー" message:text
            preferredStyle:UIAlertControllerStyleAlert];
        __weak BCOverlay *weak = self;
        [ac addAction:[UIAlertAction actionWithTitle:@"共有"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak shareText:text title:@"共有"];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
        return;
    }
    [self shareText:text title:@"共有"];
}
- (void)copyCurrentLink {
    NSString *address = [self currentAddress];
    if (![address hasPrefix:@"http"]) {
        [self showAlertTitle:@"このページのリンクはありません" message:nil];
        return;
    }
    NSString *title = @"";
    for (NSDictionary *tab in [self.browser tabEntries])
        if ([tab[@"current"] boolValue]) title = tab[@"title"] ?: @"";
    NSString *format = BCFeatureStr(@"share205");
    NSString *text = address;
    if ([format isEqualToString:@"テキスト"]) text = title;
    else if ([format isEqualToString:@"引用"])
        text = [NSString stringWithFormat:@"> %@\n%@", title, address];
    else if ([format isEqualToString:@"Markdown"])
        text = [NSString stringWithFormat:@"[%@](%@)", title, address];
    else if ([format isEqualToString:@"HTML"])
        text = [NSString stringWithFormat:@"<a href=\"%@\">%@</a>",
            address, title];
    [UIPasteboard generalPasteboard].string = text;
    NSMutableArray *history = BCStoredList(@"baccus.clipboard.history");
    [history insertObject:@{@"title": text, @"detail": address}
        atIndex:0];
    while (history.count > 50) [history removeLastObject];
    BCSaveStoredList(@"baccus.clipboard.history", history);
    [self showAlertTitle:@"コピーしました" message:nil];
}
- (void)pageTextWithCompletion:(void (^)(NSDictionary *))completion {
    BCEngineSession *session = [self.browser currentSession];
    if (!session) { completion(@{}); return; }
    [session evaluateJavaScript:
        @"window.__baccusPageText?window.__baccusPageText():"
        @"JSON.stringify({title:document.title,url:location.href,"
        @"selection:String(window.getSelection()||''),"
        @"text:(document.body?document.body.innerText:'').slice(0,120000)})"
        completion:^(id result, NSError *error) {
            NSDictionary *info = @{};
            if ([result isKindOfClass:[NSString class]]) {
                id obj = [NSJSONSerialization
                    JSONObjectWithData:[result
                        dataUsingEncoding:NSUTF8StringEncoding]
                    options:0 error:nil];
                if ([obj isKindOfClass:[NSDictionary class]]) info = obj;
            }
            completion(info);
        }];
}
- (NSString *)summarizeText:(NSString *)text {
    NSMutableArray<NSString *> *sentences = [NSMutableArray array];
    for (NSString *part in [text componentsSeparatedByCharactersInSet:
            [NSCharacterSet characterSetWithCharactersInString:@"。\n"]]) {
        NSString *trimmed = [part stringByTrimmingCharactersInSet:
            NSCharacterSet.whitespaceAndNewlineCharacterSet];
        if (trimmed.length >= 12) [sentences addObject:trimmed];
    }
    if (!sentences.count)
        return [text substringToIndex:MIN((NSUInteger)600, text.length)];
    NSMutableDictionary<NSString *, NSNumber *> *scores =
        [NSMutableDictionary dictionary];
    for (NSString *sentence in sentences) {
        NSInteger score = 0;
        for (NSString *word in @[@"重要", @"発表", @"決定", @"結果",
                @"原因", @"影響", @"今後", @"対策", @"増加", @"減少"])
            if ([sentence containsString:word]) score += 3;
        score += MIN((NSInteger)5, (NSInteger)sentence.length / 30);
        scores[sentence] = @(score);
    }
    NSArray *sorted = [sentences sortedArrayUsingComparator:
        ^NSComparisonResult(NSString *a, NSString *b) {
            return [scores[b] compare:scores[a]];
        }];
    NSMutableArray *picked = [NSMutableArray array];
    for (NSString *sentence in sorted) {
        if (picked.count >= 5) break;
        if (![picked containsObject:sentence]) [picked addObject:sentence];
    }
    NSMutableString *out = [NSMutableString string];
    for (NSString *sentence in sentences)
        if ([picked containsObject:sentence])
            [out appendFormat:@"・%@。\n", sentence];
    return out;
}
- (void)speakPage {
    if (self.speech.isSpeaking) {
        [self stopSpeaking];
        return;
    }
    __weak BCOverlay *weak = self;
    [self pageTextWithCompletion:^(NSDictionary *info) {
        NSString *target = BCFeatureStr(@"tts01");
        NSString *text = info[@"text"] ?: @"";
        if ([target isEqualToString:@"選択範囲"]
            && [info[@"selection"] length]) text = info[@"selection"];
        if (!text.length) {
            [weak showAlertTitle:@"読み上げる文章がありません" message:nil];
            return;
        }
        if (text.length > 20000) text = [text substringToIndex:20000];
        if (!weak.speech)
            weak.speech = [[AVSpeechSynthesizer alloc] init];
        AVSpeechUtterance *utterance =
            [AVSpeechUtterance speechUtteranceWithString:text];
        NSString *lang = [BCFeatureStr(@"lang14") isEqualToString:@"英語"]
            ? @"en-US" : @"ja-JP";
        NSArray<AVSpeechSynthesisVoice *> *voices =
            [AVSpeechSynthesisVoice speechVoices];
        AVSpeechSynthesisVoice *picked =
            [AVSpeechSynthesisVoice voiceWithLanguage:lang];
        if ([BCFeatureStr(@"tts04") isEqualToString:@"別の音声"]) {
            for (AVSpeechSynthesisVoice *voice in voices)
                if ([voice.language isEqualToString:lang]
                    && ![voice.identifier isEqualToString:picked.identifier]) {
                    picked = voice;
                    break;
                }
        }
        utterance.voice = picked;
        if ([BCFeatureStr(@"tts18") isEqualToString:@"文"]
            && text.length > 500)
            text = [[text componentsSeparatedByString:@"。"]
                firstObject] ?: text;
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            * (float)(BCFeatureNum(@"tts03", 100) / 100.0);
        utterance.volume = (float)(BCFeatureNum(@"tts11", 100) / 100.0);
        utterance.pitchMultiplier =
            (float)(BCFeatureNum(@"tts12", 100) / 100.0);
        NSError *audioError = nil;
        [[AVAudioSession sharedInstance]
            setCategory:AVAudioSessionCategoryPlayback
            mode:AVAudioSessionModeSpokenAudio options:0
            error:&audioError];
        [[AVAudioSession sharedInstance] setActive:YES error:nil];
        [weak.speech speakUtterance:utterance];
        double timer = BCFeatureNum(@"tts15", 0);
        if (timer > 0)
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                (int64_t)(timer * 60 * NSEC_PER_SEC)),
                dispatch_get_main_queue(), ^{ [weak stopSpeaking]; });
        NSString *historyMode = BCFeatureStr(@"tts13");
        if ([historyMode isEqualToString:@"履歴"]
            || [historyMode isEqualToString:@"両方"]) {
            NSMutableArray *history = BCStoredList(@"baccus.tts.history");
            [history insertObject:@{@"title": info[@"title"] ?: @"読み上げ",
                @"detail": info[@"url"] ?: @"",
                @"url": info[@"url"] ?: @""} atIndex:0];
            BCSaveStoredList(@"baccus.tts.history", history);
        }
        if ([historyMode isEqualToString:@"ブックマーク"]
            || [historyMode isEqualToString:@"両方"])
            BCAddPlace(@"bookmarks", info[@"title"], info[@"url"]);
        if (BCFeatureOn(@"tts17"))
            [weak showAlertTitle:@"読み上げ中"
                message:[text substringToIndex:
                    MIN((NSUInteger)300, text.length)]];
    }];
}
- (void)stopSpeaking {
    [self.speech stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
}
- (void)translateCurrentPage {
    NSString *address = [self currentAddress];
    if (![address hasPrefix:@"http"]) {
        [self showAlertTitle:@"このページは翻訳できません" message:nil];
        return;
    }
    if (BCFeatureOn(@"trx11")) {
        NSMutableArray *excluded = BCStoredList(@"baccus.translate.excluded");
        NSString *host = [NSURL URLWithString:address].host ?: @"";
        BOOL found = NO;
        for (NSDictionary *item in excluded)
            if ([item[@"title"] isEqualToString:host]) found = YES;
        if (found) {
            [self showAlertTitle:@"翻訳除外サイトです" message:host];
            return;
        }
    }
    NSDictionary *langs = @{@"日本語": @"ja", @"英語": @"en",
        @"韓国語": @"ko", @"中国語": @"zh-CN"};
    NSString *target = langs[BCFeatureStr(@"lang03")] ?: @"ja";
    NSString *encoded = [address
        stringByAddingPercentEncodingWithAllowedCharacters:
            NSCharacterSet.URLQueryAllowedCharacterSet];
    NSString *quality = BCFeatureStr(@"trx18");
    NSString *host = [quality isEqualToString:@"速度優先"]
        ? @"translate.google.com" : @"translate.google.com";
    [self.browser openURLString:[NSString stringWithFormat:
        @"https://%@/translate?sl=auto&tl=%@&u=%@", host, target, encoded]
        inNewTab:YES private:NO];
    NSString *saveMode = BCFeatureStr(@"lang18");
    if ([saveMode isEqualToString:@"履歴"]
        || [saveMode isEqualToString:@"ブックマーク"]) {
        NSMutableArray *history = BCStoredList(@"baccus.translate.history");
        [history insertObject:@{@"title": address, @"detail": target,
            @"url": address} atIndex:0];
        BCSaveStoredList(@"baccus.translate.history", history);
    }
}
- (void)showQRCode {
    NSString *address = [self currentAddress];
    if (!address.length || [address isEqualToString:@"home://page"]) {
        [self showAlertTitle:@"QRコードにするリンクがありません" message:nil];
        return;
    }
    CIFilter *filter = [CIFilter filterWithName:@"CIQRCodeGenerator"];
    [filter setValue:[address dataUsingEncoding:NSUTF8StringEncoding]
        forKey:@"inputMessage"];
    [filter setValue:@"M" forKey:@"inputCorrectionLevel"];
    CIImage *output = filter.outputImage;
    if (!output) return;
    CIImage *scaled = [output imageByApplyingTransform:
        CGAffineTransformMakeScale(12, 12)];
    UIImage *image = [UIImage imageWithCIImage:scaled];
    UIActivityViewController *share = [[UIActivityViewController alloc]
        initWithActivityItems:@[image, address] applicationActivities:nil];
    share.popoverPresentationController.sourceView = self.bar;
    share.popoverPresentationController.sourceRect = self.bar.bounds;
    [[self topPresenter] presentViewController:share animated:YES
        completion:nil];
}
- (void)takeScreenshot {
    __weak BCOverlay *weak = self;
    [[self.browser currentSession] snapshotWithCompletion:^(UIImage *image) {
        if (!image) {
            [weak showAlertTitle:@"撮影できませんでした" message:nil];
            return;
        }
        NSString *format = BCFeatureStr(@"img16");
        NSData *data = [format isEqualToString:@"JPEG"]
            ? UIImageJPEGRepresentation(image, 0.9)
            : UIImagePNGRepresentation(image);
        NSString *name = BCFeatureOn(@"shot16")
            ? [NSString stringWithFormat:@"Baccus-%@.%@",
                [NSDateFormatter localizedStringFromDate:[NSDate date]
                    dateStyle:NSDateFormatterShortStyle
                    timeStyle:NSDateFormatterMediumStyle],
                [format isEqualToString:@"JPEG"] ? @"jpg" : @"png"]
            : [NSString stringWithFormat:@"screenshot-%lld.%@",
                (long long)[[NSDate date] timeIntervalSince1970],
                [format isEqualToString:@"JPEG"] ? @"jpg" : @"png"];
        name = [[name componentsSeparatedByCharactersInSet:
            [NSCharacterSet characterSetWithCharactersInString:@"/: "]]
            componentsJoinedByString:@"-"];
        NSString *path = [BCDocumentsDir(@"BaccusShots")
            stringByAppendingPathComponent:name];
        [data writeToFile:path atomically:YES];
        NSMutableArray *history = BCStoredList(@"baccus.shot.history");
        [history insertObject:@{@"title": name, @"detail": path,
            @"url": [weak currentAddress] ?: @""} atIndex:0];
        BCSaveStoredList(@"baccus.shot.history", history);
        UIActivityViewController *share = [[UIActivityViewController alloc]
            initWithActivityItems:@[[NSURL fileURLWithPath:path]]
            applicationActivities:nil];
        share.popoverPresentationController.sourceView = weak.bar;
        share.popoverPresentationController.sourceRect = weak.bar.bounds;
        [[weak topPresenter] presentViewController:share animated:YES
            completion:nil];
    }];
}
- (void)saveOfflinePage {
    __weak BCOverlay *weak = self;
    [[self.browser currentSession] evaluateJavaScript:
        @"JSON.stringify({title:document.title,url:location.href,"
        @"html:document.documentElement.outerHTML.slice(0,3000000)})"
        completion:^(id result, NSError *error) {
            NSDictionary *info = nil;
            if ([result isKindOfClass:[NSString class]])
                info = [NSJSONSerialization
                    JSONObjectWithData:[result
                        dataUsingEncoding:NSUTF8StringEncoding]
                    options:0 error:nil];
            if (![info isKindOfClass:[NSDictionary class]]) {
                [weak showAlertTitle:@"保存できませんでした" message:nil];
                return;
            }
            NSString *name = [NSString stringWithFormat:@"%@-%lld.html",
                BCHash8(info[@"url"] ?: @""),
                (long long)[[NSDate date] timeIntervalSince1970]];
            NSString *path = [BCDocumentsDir(@"BaccusOffline")
                stringByAppendingPathComponent:name];
            [info[@"html"] writeToFile:path atomically:YES
                encoding:NSUTF8StringEncoding error:nil];
            NSMutableArray *items = BCStoredList(@"baccus.offline.items");
            [items insertObject:@{@"title": info[@"title"] ?: name,
                @"detail": info[@"url"] ?: @"", @"url": info[@"url"] ?: @"",
                @"path": path,
                @"date": @([[NSDate date] timeIntervalSince1970])}
                atIndex:0];
            BCSaveStoredList(@"baccus.offline.items", items);
            [weak showAlertTitle:@"オフライン保存しました"
                message:info[@"title"]];
            if (BCFeatureOn(@"off17"))
                BCNotifyUser(@"オフライン保存", info[@"title"]);
        }];
}
- (void)closeSplit {
    for (BCEngineSession *session in self.splitExtraSessions) [session close];
    for (UIView *panel in self.splitExtraPanels) [panel removeFromSuperview];
    self.splitExtraSessions = nil;
    self.splitExtraPanels = nil;
    [self.splitSession close];
    self.splitSession = nil;
    [self.splitPanel removeFromSuperview];
    self.splitPanel = nil;
    [self.browser.view setNeedsLayout];
}
- (UIView *)makeSplitPanelIn:(UIView *)host session:(BCEngineSession **)outSession {
    UIView *panel = [[UIView alloc] init];
    panel.backgroundColor = BCPanelC();
    panel.layer.borderWidth = 0.5;
    panel.layer.borderColor = [BCMutedC() colorWithAlphaComponent:0.4].CGColor;
    BCEngineSession *session = [[BCEngineRuntime shared]
        createSessionPrivate:NO delegate:(id)self.browser];
    UIView *content = session.contentView;
    content.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleHeight;
    [panel addSubview:content];
    UIButton *close = BCIconButton(@"xmark", self,
        @selector(splitCloseTapped));
    close.tag = 991;
    close.tintColor = BCButtonC();
    close.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [panel addSubview:close];
    UITextField *field = [[UITextField alloc] init];
    field.tag = 992;
    field.font = [UIFont systemFontOfSize:13];
    field.textColor = BCTextC();
    field.placeholder = @"URL";
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.returnKeyType = UIReturnKeyGo;
    field.delegate = self;
    field.accessibilityIdentifier = @"splitAddress";
    [panel addSubview:field];
    [host addSubview:panel];
    if (outSession) *outSession = session;
    NSString *address = [self currentAddress];
    [session loadURLString:[address hasPrefix:@"http"]
        ? address : @"home://page"];
    return panel;
}
- (void)layoutSplit {
    if (!self.splitPanel) return;
    UIView *host = self.browser.view;
    CGRect bounds = host.bounds;
    NSString *layout = BCFeatureStr(@"win01");
    double ratio = MIN(0.85, MAX(0.15, BCFeatureNum(@"win02", 50) / 100.0));
    BOOL four = [layout isEqualToString:@"四分割"];
    if (four && !self.splitExtraPanels.count) {
        self.splitExtraPanels = [NSMutableArray array];
        self.splitExtraSessions = [NSMutableArray array];
        for (int i = 0; i < 2; i++) {
            BCEngineSession *session = nil;
            UIView *panel = [self makeSplitPanelIn:host session:&session];
            [self.splitExtraPanels addObject:panel];
            [self.splitExtraSessions addObject:session];
        }
    }
    if (!four && self.splitExtraPanels.count) {
        for (BCEngineSession *session in self.splitExtraSessions) [session close];
        for (UIView *panel in self.splitExtraPanels) [panel removeFromSuperview];
        self.splitExtraSessions = nil;
        self.splitExtraPanels = nil;
    }
    NSMutableArray<UIView *> *panels = [NSMutableArray arrayWithObject:self.splitPanel];
    [panels addObjectsFromArray:self.splitExtraPanels ?: @[]];
    for (NSUInteger i = 0; i < panels.count; i++) {
        UIView *panel = panels[i];
        CGRect frame;
        if (four) {
            CGFloat w = bounds.size.width / 2;
            CGFloat h = bounds.size.height / 2;
            frame = CGRectMake((i % 2) * w, (i / 2) * h + (i == 2 ? h : 0), w, h);
            if (i == 0) frame = CGRectMake(w, 0, w, h);
            if (i == 1) frame = CGRectMake(0, h, w, h);
            if (i == 2) frame = CGRectMake(w, h, w, h);
        } else if ([layout isEqualToString:@"上下分割"]) {
            frame = CGRectMake(0, bounds.size.height * ratio,
                bounds.size.width, bounds.size.height * (1 - ratio));
        } else {
            frame = CGRectMake(bounds.size.width * ratio, 0,
                bounds.size.width * (1 - ratio), bounds.size.height);
        }
        if (BCFeatureOn(@"win04")) {
            panel.layer.cornerRadius = 16;
            panel.clipsToBounds = YES;
            frame = CGRectInset(frame, 8, 8);
        } else {
            panel.layer.cornerRadius = 0;
        }
        panel.frame = frame;
        for (UIView *sub in panel.subviews) {
            if (sub.tag == 991)
                sub.frame = CGRectMake(frame.size.width - 40, 2, 36, 32);
            else if (sub.tag == 992)
                sub.frame = CGRectMake(12, 4, MAX(0, frame.size.width - 56), 28);
            else
                sub.frame = CGRectMake(0, 36, frame.size.width,
                    MAX(0, frame.size.height - 36));
        }
        [host bringSubviewToFront:panel];
    }
    if (self.bar.superview == host) [host bringSubviewToFront:self.bar];
    if (self.sidebar.superview == host) [host bringSubviewToFront:self.sidebar];
    [host setNeedsLayout];
}
- (void)toggleSplit {
    if (self.splitPanel) {
        [self closeSplit];
        return;
    }
    UIView *host = self.browser.view;
    BCEngineSession *session = nil;
    self.splitPanel = [self makeSplitPanelIn:host session:&session];
    self.splitSession = session;
    [self layoutSplit];
}
- (void)splitCloseTapped { [self closeSplit]; }
- (void)closePip {
    [self.pipSession close];
    self.pipSession = nil;
    [self.pipPanel removeFromSuperview];
    self.pipPanel = nil;
}
- (void)pipLayout {
    if (!self.pipPanel) return;
    CGRect f = self.pipPanel.frame;
    for (UIView *sub in self.pipPanel.subviews) {
        if (sub.tag == 993)
            sub.frame = CGRectMake(0, 0, f.size.width, 34);
        else if (sub.tag == 994)
            sub.frame = CGRectMake(f.size.width - 28, f.size.height - 28, 28, 28);
        else if (sub.tag >= 995 && sub.tag <= 998) {
            NSInteger i = sub.tag - 995;
            sub.frame = CGRectMake(f.size.width - 36 * (4 - i), 1, 32, 32);
        } else
            sub.frame = CGRectMake(0, 34, f.size.width,
                MAX(0, f.size.height - 34));
    }
}
- (void)togglePip {
    if (self.pipPanel) {
        [self closePip];
        return;
    }
    UIView *host = self.browser.view;
    CGFloat w = MIN(300, host.bounds.size.width - 24);
    CGFloat h = w * 0.72;
    UIView *panel = [[UIView alloc] initWithFrame:CGRectMake(
        host.bounds.size.width - w - 12,
        host.bounds.size.height - h - 96, w, h)];
    panel.backgroundColor = BCPanelC();
    panel.layer.cornerRadius = 14;
    panel.layer.borderWidth = 0.5;
    panel.layer.borderColor = [BCMutedC() colorWithAlphaComponent:0.45].CGColor;
    panel.layer.shadowColor = [UIColor blackColor].CGColor;
    panel.layer.shadowOpacity = 0.18;
    panel.layer.shadowRadius = 12;
    panel.layer.shadowOffset = CGSizeMake(0, 4);
    panel.clipsToBounds = YES;
    self.pipPanel = panel;
    self.pipSizeLocked = NO;
    self.pipPosLocked = NO;
    UIView *header = [[UIView alloc] init];
    header.tag = 993;
    header.backgroundColor = BCPanelC();
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(12, 6, 80, 22)];
    label.text = @"PiP";
    label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    label.textColor = BCTextC();
    [header addSubview:label];
    [panel addSubview:header];
    UIPanGestureRecognizer *drag = [[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(pipDrag:)];
    [header addGestureRecognizer:drag];
    NSArray *icons = @[@"pin", @"lock.open",
        @"arrow.up.left.and.arrow.down.right", @"xmark"];
    SEL actions[4] = {@selector(pipPinTapped), @selector(pipLockTapped:),
        @selector(pipExpandTapped), @selector(closePip)};
    for (NSInteger i = 0; i < 4; i++) {
        UIButton *b = BCIconButton(icons[i], self, actions[i]);
        b.tag = 995 + i;
        b.tintColor = BCButtonC();
        [panel addSubview:b];
    }
    BCEngineSession *session = [[BCEngineRuntime shared]
        createSessionPrivate:NO delegate:(id)self.browser];
    self.pipSession = session;
    [panel addSubview:session.contentView];
    UIView *grip = [[UIView alloc] init];
    grip.tag = 994;
    grip.backgroundColor = [BCMutedC() colorWithAlphaComponent:0.35];
    grip.layer.cornerRadius = 8;
    UIPanGestureRecognizer *resize = [[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(pipResize:)];
    [grip addGestureRecognizer:resize];
    [panel addSubview:grip];
    [host addSubview:panel];
    [self pipLayout];
    NSString *address = [self currentAddress];
    [session loadURLString:[address hasPrefix:@"http"]
        ? address : @"home://page"];
}
- (void)pipDrag:(UIPanGestureRecognizer *)gr {
    if (self.pipPosLocked) return;
    CGPoint t = [gr translationInView:gr.view.superview.superview];
    CGRect f = self.pipPanel.frame;
    f.origin.x += t.x;
    f.origin.y += t.y;
    CGSize host = self.browser.view.bounds.size;
    f.origin.x = MIN(MAX(0, f.origin.x), MAX(0, host.width - f.size.width));
    f.origin.y = MIN(MAX(0, f.origin.y), MAX(0, host.height - f.size.height));
    self.pipPanel.frame = f;
    [gr setTranslation:CGPointZero inView:gr.view.superview.superview];
}
- (void)pipResize:(UIPanGestureRecognizer *)gr {
    if (self.pipSizeLocked) return;
    CGPoint t = [gr translationInView:self.pipPanel];
    CGRect f = self.pipPanel.frame;
    CGSize host = self.browser.view.bounds.size;
    f.size.width = MIN(host.width, MAX(160, f.size.width + t.x));
    f.size.height = MIN(host.height, MAX(120, f.size.height + t.y));
    self.pipPanel.frame = f;
    [self pipLayout];
    [gr setTranslation:CGPointZero inView:self.pipPanel];
}
- (void)pipPinTapped {
    self.pipPosLocked = !self.pipPosLocked;
    UIButton *b = [self.pipPanel viewWithTag:995];
    [b setImage:[UIImage systemImageNamed:
        self.pipPosLocked ? @"pin.fill" : @"pin"]
        forState:UIControlStateNormal];
    b.tintColor = self.pipPosLocked ? BCAccentC() : BCButtonC();
}
- (void)pipLockTapped:(UIButton *)sender {
    self.pipSizeLocked = !self.pipSizeLocked;
    [sender setImage:[UIImage systemImageNamed:
        self.pipSizeLocked ? @"lock.fill" : @"lock.open"]
        forState:UIControlStateNormal];
    sender.tintColor = self.pipSizeLocked ? BCAccentC() : BCButtonC();
}
- (void)pipExpandTapped {
    CGRect host = self.browser.view.bounds;
    if (CGRectEqualToRect(self.pipPanel.frame, host)) {
        self.pipPanel.frame = self.pipSavedFrame;
    } else {
        self.pipSavedFrame = self.pipPanel.frame;
        self.pipPanel.frame = host;
    }
    [self pipLayout];
}
- (void)pipVideo {
    [[self.browser currentSession] evaluateJavaScript:
        @"(function(){var v=document.querySelector('video');"
        @"if(!v)return 'none';v.setAttribute('playsinline','');"
        @"if(document.pictureInPictureEnabled&&v.requestPictureInPicture)"
        @"{v.requestPictureInPicture();return 'pip';}"
        @"if(v.webkitSetPresentationMode)"
        @"{v.webkitSetPresentationMode('picture-in-picture');return 'webkit';}"
        @"return 'unsupported';})()"
        completion:nil];
}
- (void)pipBackground {
    AVAudioSession *audio = [AVAudioSession sharedInstance];
    [audio setCategory:AVAudioSessionCategoryPlayback error:nil];
    [audio setActive:YES error:nil];
    [[self.browser currentSession] evaluateJavaScript:
        @"(function(){try{Object.defineProperty(document,'hidden',"
        @"{get:function(){return false}});"
        @"Object.defineProperty(document,'visibilityState',"
        @"{get:function(){return 'visible'}});}catch(e){}"
        @"document.addEventListener('visibilitychange',function(e){"
        @"e.stopImmediatePropagation()},true);"
        @"var v=document.querySelector('video');"
        @"if(v&&v.paused)v.play();})()"
        completion:nil];
    [self showAlertTitle:@"バックグラウンド再生" message:@"有効にしました"];
}

- (void)applyPhotoTheme {
    BCApplyPhotoBackground(self.browser.view);
    BCApplyPhotoBackground(self.sidebar);
    [self applyStyle];
}
- (void)autofillPassword {
    NSString *host = [NSURL URLWithString:[self currentAddress]].host ?: @"";
    NSMutableArray *matches = [NSMutableArray array];
    for (NSDictionary *item in BCPasswords())
        if (!host.length || [item[@"host"] isEqualToString:host]
            || [host hasSuffix:item[@"host"] ?: @"\n"])
            [matches addObject:item];
    if (!matches.count) {
        [self showAlertTitle:@"このサイトのパスワードがありません"
            message:host];
        return;
    }
    __weak BCOverlay *weak = self;
    void (^fill)(NSDictionary *) = ^(NSDictionary *item) {
        if (BCFeatureOn(@"pw18")) {
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"自動入力しますか？"
                message:item[@"user"] ?: @""
                preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:@"入力"
                style:UIAlertActionStyleDefault
                handler:^(UIAlertAction *a) {
                    [weak fillPasswordItem:item];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
                style:UIAlertActionStyleCancel handler:nil]];
            [[weak topPresenter] presentViewController:ac animated:YES
                completion:nil];
        } else {
            [weak fillPasswordItem:item];
        }
    };
    if (matches.count == 1) { fill(matches.firstObject); return; }
    NSMutableArray *items = [NSMutableArray array];
    for (NSDictionary *item in matches)
        [items addObject:@{@"title": item[@"user"] ?: item[@"host"] ?: @"",
            @"detail": item[@"host"] ?: @"", @"raw": item}];
    [self showGenericListTitle:@"パスワード" items:items
        onSelect:^(NSDictionary *item) { fill(item[@"raw"]); }
        onDelete:nil];
}
- (void)fillPasswordItem:(NSDictionary *)item {
    NSString *user = BCJSEscape(item[@"user"] ?: @"");
    NSString *pass = BCJSEscape(item[@"password"] ?: @"");
    NSString *script = [NSString stringWithFormat:
        @"(function(){var u=document.querySelector("
        @"'input[type=email],input[name*=user i],input[name*=mail i],"
        @"input[autocomplete=username],input[type=text]');"
        @"var p=document.querySelector('input[type=password]');"
        @"if(u){u.value='%@';u.dispatchEvent(new Event('input',"
        @"{bubbles:true}));}"
        @"if(p){p.value='%@';p.dispatchEvent(new Event('input',"
        @"{bubbles:true}));}return !!(u||p);})()", user, pass];
    [[self.browser currentSession] evaluateJavaScript:script
        completion:^(id result, NSError *error) {
            if (![result boolValue])
                [self showAlertTitle:@"入力欄が見つかりませんでした"
                    message:nil];
        }];
}
- (NSMutableArray<NSDictionary *> *)pwaItems {
    return BCStoredList(@"baccus.pwa.items");
}
- (void)savePwaItems:(NSArray *)items {
    BCSaveStoredList(@"baccus.pwa.items", items);
}
- (void)openPwaItem:(NSDictionary *)item {
    NSString *start = item[@"startUrl"] ?: item[@"url"] ?: @"";
    if (!start.length) return;
    NSString *display = item[@"display"] ?: @"browser";
    NSString *openMode = BCFeatureStr(@"pwa15");
    self.pwaStandalone = [display isEqualToString:@"standalone"]
        || [display isEqualToString:@"fullscreen"]
        || [display isEqualToString:@"minimal-ui"]
        || [openMode isEqualToString:@"ウィンドウ"];
    if ([openMode isEqualToString:@"タブ"]) self.pwaStandalone = NO;
    self.pwaThemeColor = item[@"themeColor"] ?: @"";
    [self.browser openURLString:start inNewTab:YES private:NO];
    [self applyStyle];
    NSMutableArray *items = [self pwaItems];
    for (NSUInteger i = 0; i < items.count; i++) {
        if ([items[i][@"startUrl"] isEqualToString:start]) {
            NSMutableDictionary *copy = [items[i] mutableCopy];
            copy[@"lastOpened"] = @([[NSDate date] timeIntervalSince1970]);
            items[i] = copy;
        }
    }
    [self savePwaItems:items];
}
- (void)showPwaManager {
    NSMutableArray *items = [NSMutableArray array];
    for (NSDictionary *pwa in [self pwaItems]) {
        NSMutableDictionary *row = [pwa mutableCopy];
        row[@"title"] = pwa[@"name"] ?: pwa[@"shortName"] ?: @"PWA";
        row[@"detail"] = [NSString stringWithFormat:@"%@ ・ %@",
            pwa[@"display"] ?: @"browser", pwa[@"startUrl"] ?: @""];
        if ([pwa[@"iconPath"] length]) row[@"iconPath"] = pwa[@"iconPath"];
        [items addObject:row];
    }
    __weak BCOverlay *weak = self;
    [self showGenericListTitle:@"PWA" items:items
        onSelect:^(NSDictionary *item) { [weak openPwaItem:item]; }
        onDelete:^(NSDictionary *item) {
            NSMutableArray *saved = [weak pwaItems];
            for (NSInteger i = (NSInteger)saved.count - 1; i >= 0; i--)
                if ([saved[i][@"startUrl"]
                        isEqualToString:item[@"startUrl"]])
                    [saved removeObjectAtIndex:i];
            [weak savePwaItems:saved];
            if ([item[@"iconPath"] length])
                [[NSFileManager defaultManager]
                    removeItemAtPath:item[@"iconPath"] error:nil];
        }];
}
- (void)showPwaInstall {
    NSString *address = [self currentAddress];
    if (![address hasPrefix:@"http"]) {
        [self showAlertTitle:@"Webページで使えます" message:nil];
        return;
    }
    __weak BCOverlay *weak = self;
    [[self.browser currentSession] evaluateJavaScript:
        @"window.__baccusPwaInfo?window.__baccusPwaInfo():"
        @"JSON.stringify({manifest:(document.querySelector("
        @"'link[rel=manifest]')||{}).href||'',title:document.title,"
        @"url:location.href,themeColor:'',icon:'',"
        @"serviceWorker:!!(navigator.serviceWorker&&"
        @"navigator.serviceWorker.controller),"
        @"serviceWorkerSupported:!!navigator.serviceWorker})"
        completion:^(id result, NSError *error) {
            NSDictionary *info = nil;
            if ([result isKindOfClass:[NSString class]])
                info = [NSJSONSerialization
                    JSONObjectWithData:[result
                        dataUsingEncoding:NSUTF8StringEncoding]
                    options:0 error:nil];
            if (![info isKindOfClass:[NSDictionary class]]) info = @{};
            [weak fetchPwaManifest:info];
        }];
}
- (void)fetchPwaManifest:(NSDictionary *)info {
    NSString *manifestUrl = info[@"manifest"] ?: @"";
    __weak BCOverlay *weak = self;
    if (!manifestUrl.length) {
        [self presentPwaSheet:@{
            @"name": info[@"appleTitle"] ?: info[@"title"] ?: @"Webアプリ",
            @"shortName": info[@"appleTitle"] ?: @"",
            @"startUrl": info[@"url"] ?: [self currentAddress],
            @"url": info[@"url"] ?: [self currentAddress],
            @"display": [info[@"appleCapable"] isEqualToString:@"yes"]
                ? @"standalone" : @"browser",
            @"themeColor": info[@"themeColor"] ?: @"",
            @"iconUrl": info[@"icon"] ?: @"",
            @"manifestUrl": @"",
            @"serviceWorker": info[@"serviceWorker"] ?: @NO,
            @"serviceWorkerSupported":
                info[@"serviceWorkerSupported"] ?: @NO,
        } manifest:nil];
        return;
    }
    NSURL *url = [NSURL URLWithString:manifestUrl];
    NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
        : [NSURLSession sharedSession];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 20;
    [request setValue:@"Baccus/1.0" forHTTPHeaderField:@"User-Agent"];
    [[session dataTaskWithRequest:request
        completionHandler:^(NSData *data, NSURLResponse *response,
                            NSError *error) {
            NSDictionary *manifest = nil;
            if (data.length)
                manifest = [NSJSONSerialization JSONObjectWithData:data
                    options:0 error:nil];
            if (![manifest isKindOfClass:[NSDictionary class]])
                manifest = @{};
            dispatch_async(dispatch_get_main_queue(), ^{
                NSURL *base = [NSURL URLWithString:
                    info[@"url"] ?: [weak currentAddress]];
                NSString *start = manifest[@"start_url"] ?: @".";
                NSURL *startUrl = [NSURL URLWithString:start
                    relativeToURL:url];
                NSString *scope = manifest[@"scope"] ?: @"";
                NSURL *scopeUrl = scope.length
                    ? [NSURL URLWithString:scope relativeToURL:url] : nil;
                NSString *bestIcon = @"";
                NSInteger bestSize = 0;
                for (NSDictionary *icon in manifest[@"icons"] ?: @[]) {
                    if (![icon isKindOfClass:[NSDictionary class]])
                        continue;
                    NSString *sizes = icon[@"sizes"] ?: @"";
                    NSInteger size = [sizes integerValue];
                    if ([sizes isEqualToString:@"any"]) size = 512;
                    NSString *purpose = icon[@"purpose"] ?: @"any";
                    if (size >= bestSize
                        && [purpose containsString:@"any"]) {
                        bestSize = size;
                        NSURL *iconUrl = [NSURL URLWithString:
                            icon[@"src"] ?: @"" relativeToURL:url];
                        bestIcon = iconUrl.absoluteString ?: @"";
                    }
                }
                if (!bestIcon.length) bestIcon = info[@"icon"] ?: @"";
                [weak presentPwaSheet:@{
                    @"name": manifest[@"name"]
                        ?: manifest[@"short_name"]
                        ?: info[@"title"] ?: @"Webアプリ",
                    @"shortName": manifest[@"short_name"] ?: @"",
                    @"startUrl": startUrl.absoluteString
                        ?: base.absoluteString ?: @"",
                    @"url": info[@"url"] ?: @"",
                    @"scope": scopeUrl.absoluteString ?: @"",
                    @"display": manifest[@"display"] ?: @"browser",
                    @"themeColor": manifest[@"theme_color"]
                        ?: info[@"themeColor"] ?: @"",
                    @"backgroundColor":
                        manifest[@"background_color"] ?: @"",
                    @"iconUrl": bestIcon,
                    @"manifestUrl": manifestUrl,
                    @"serviceWorker": info[@"serviceWorker"] ?: @NO,
                    @"serviceWorkerSupported":
                        info[@"serviceWorkerSupported"] ?: @NO,
                } manifest:manifest];
            });
        }] resume];
}
- (void)presentPwaSheet:(NSDictionary *)pwa
    manifest:(NSDictionary *)manifest {
    BOOL hasManifest = [pwa[@"manifestUrl"] length] > 0;
    NSMutableString *message = [NSMutableString string];
    [message appendFormat:@"名前: %@\n", pwa[@"name"] ?: @""];
    if ([pwa[@"shortName"] length])
        [message appendFormat:@"短い名前: %@\n", pwa[@"shortName"]];
    [message appendFormat:@"表示モード: %@\n", pwa[@"display"] ?: @"browser"];
    [message appendFormat:@"開始URL: %@\n", pwa[@"startUrl"] ?: @""];
    if ([pwa[@"themeColor"] length])
        [message appendFormat:@"テーマ色: %@\n", pwa[@"themeColor"]];
    [message appendFormat:@"manifest: %@\n",
        hasManifest ? @"あり" : @"なし"];
    [message appendFormat:@"Service Worker: %@",
        [pwa[@"serviceWorker"] boolValue] ? @"動作中"
            : ([pwa[@"serviceWorkerSupported"] boolValue]
                ? @"対応（未登録または未制御）" : @"未対応")];
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"PWA・ホームに追加" message:message
        preferredStyle:UIAlertControllerStyleActionSheet];
    __weak BCOverlay *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"Baccusに追加"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [weak installPwa:pwa];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"ホーム画面に追加"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [weak installPwa:pwa];
            UIAlertController *guide = [UIAlertController
                alertControllerWithTitle:@"ホーム画面に追加"
                message:@"iOSではアプリから直接ホーム画面に置けません。"
                    @"共有シートで「ホーム画面に追加」を選んでください。"
                    @"名前とアイコンはこのページのmanifest・"
                    @"apple-touch-iconが使われます。"
                preferredStyle:UIAlertControllerStyleAlert];
            [guide addAction:[UIAlertAction actionWithTitle:@"共有シートを開く"
                style:UIAlertActionStyleDefault
                handler:^(UIAlertAction *action) {
                    [weak shareCurrentPage];
                }]];
            [guide addAction:[UIAlertAction actionWithTitle:@"閉じる"
                style:UIAlertActionStyleCancel handler:nil]];
            [[weak topPresenter] presentViewController:guide animated:YES
                completion:nil];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"PWA管理を開く"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [weak showPwaManager];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = self.bar;
    ac.popoverPresentationController.sourceRect = self.bar.bounds;
    [[self topPresenter] presentViewController:ac animated:YES
        completion:nil];
}
- (void)installPwa:(NSDictionary *)pwa {
    NSMutableDictionary *item = [pwa mutableCopy];
    item[@"installedAt"] = @([[NSDate date] timeIntervalSince1970]);
    NSString *iconUrl = pwa[@"iconUrl"] ?: @"";
    __weak BCOverlay *weak = self;
    void (^save)(void) = ^{
        NSMutableArray *items = [weak pwaItems];
        for (NSInteger i = (NSInteger)items.count - 1; i >= 0; i--)
            if ([items[i][@"startUrl"] isEqualToString:item[@"startUrl"]])
                [items removeObjectAtIndex:i];
        [items insertObject:item atIndex:0];
        [weak savePwaItems:items];
        [weak showAlertTitle:@"追加しました" message:item[@"name"]];
        if (BCFeatureOn(@"pwa05"))
            BCNotifyUser(@"PWAを追加しました", item[@"name"]);
        if (BCFeatureOn(@"pwa08"))
            [weak rebuildSidebar];
    };
    if (!iconUrl.length) { save(); return; }
    NSURL *url = [NSURL URLWithString:iconUrl];
    NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
        : [NSURLSession sharedSession];
    [[session dataTaskWithURL:url
        completionHandler:^(NSData *data, NSURLResponse *response,
                            NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                UIImage *image = data.length
                    ? [UIImage imageWithData:data] : nil;
                if (image) {
                    CGFloat side = MIN(256, MAX(image.size.width,
                        image.size.height));
                    UIGraphicsBeginImageContextWithOptions(
                        CGSizeMake(side, side), NO, 1);
                    [image drawInRect:CGRectMake(0, 0, side, side)];
                    UIImage *scaled = UIGraphicsGetImageFromCurrentImageContext();
                    UIGraphicsEndImageContext();
                    NSString *path = [BCDocumentsDir(@"BaccusPWA")
                        stringByAppendingPathComponent:
                            [NSString stringWithFormat:@"%@.png",
                                BCHash8(item[@"startUrl"] ?: @"")]];
                    [UIImagePNGRepresentation(scaled ?: image)
                        writeToFile:path atomically:YES];
                    item[@"iconPath"] = path;
                }
                save();
            });
        }] resume];
}
- (void)handleFeatureMessage:(NSDictionary *)body {
    NSString *kind = body[@"kind"] ?: @"";
    if ([kind isEqualToString:@"scrollHide"]) {
        BOOL hide = [body[@"hide"] boolValue];
        if (hide != self.barsHiddenByScroll) {
            self.barsHiddenByScroll = hide;
            [UIView animateWithDuration:0.22 animations:^{
                [self layoutOverlay];
            }];
        }
        return;
    }
    if ([kind isEqualToString:@"gesture"]) {
        NSString *action = body[@"action"] ?: @"";
        if (BCFeatureOn(@"gestureVibration")) BCHaptic();
        if ([action isEqualToString:@"newTab"]) [self.browser newTab];
        else if ([action isEqualToString:@"closeTab"])
            [self.browser closeCurrentTab];
        else if ([action isEqualToString:@"reload"])
            [self.browser reloadPage];
        else if ([action isEqualToString:@"back"]) [self.browser goBack];
        else if ([action isEqualToString:@"forward"])
            [self.browser goForward];
        else if ([action isEqualToString:@"nextTab"])
            [self.browser nextTab];
        else if ([action isEqualToString:@"prevTab"])
            [self.browser previousTab];
        else if ([action isEqualToString:@"tabs"])
            [self openSidebarSection:@"tabs"];
        else if ([action isEqualToString:@"sidebar"])
            [self setSidebarOpen:YES animated:YES];
        else if ([action isEqualToString:@"menu"])
            [self openSidebarSection:@"my"];
        else if ([action isEqualToString:@"zoomToggle"]) {
            BCEngineSession *session = [self.browser currentSession];
            session.zoomScale = session.zoomScale > 1.05 ? 1.0 : 1.5;
        } else if ([action isEqualToString:@"zoomIn"]) {
            BCEngineSession *session = [self.browser currentSession];
            session.zoomScale = MIN(3, session.zoomScale * 1.1);
        } else if ([action isEqualToString:@"find"]) [self openFind];
        else if ([action isEqualToString:@"split"]) [self toggleSplit];
        else if ([action isEqualToString:@"screenshot"])
            [self takeScreenshot];
        else if ([action isEqualToString:@"print"])
            [self.browser performMenuAction:@"print"];
        else if ([action isEqualToString:@"tabIndex"])
            [self.browser selectTabAtIndex:[body[@"index"] integerValue]];
        else if ([action isEqualToString:@"workspace"])
            [self restoreWorkspaceAtIndex:[body[@"index"] integerValue]];
        return;
    }
    if ([kind isEqualToString:@"passwordSave"]) {
        if (!BCFeatureOn(@"pw01")) return;
        NSString *host = body[@"host"] ?: @"";
        if (BCFeatureOn(@"pw19")) {
            for (NSDictionary *item in
                    BCStoredList(@"baccus.password.excluded"))
                if ([item[@"title"] isEqualToString:host]) return;
        }
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"パスワードを保存しますか？"
            message:[NSString stringWithFormat:@"%@\n%@",
                host, body[@"user"] ?: @""]
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"保存"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSMutableArray *items = BCPasswords();
                for (NSInteger i = (NSInteger)items.count - 1; i >= 0; i--)
                    if ([items[i][@"host"] isEqualToString:host]
                        && [items[i][@"user"]
                            isEqualToString:body[@"user"] ?: @""])
                        [items removeObjectAtIndex:i];
                [items insertObject:@{@"host": host,
                    @"user": body[@"user"] ?: @"",
                    @"password": body[@"password"] ?: @"",
                    @"url": body[@"url"] ?: @"",
                    @"date": @([[NSDate date] timeIntervalSince1970])}
                    atIndex:0];
                BCSavePasswords(items);
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"保存しない"
            style:UIAlertActionStyleCancel handler:nil]];
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
        return;
    }
    if ([kind isEqualToString:@"downloadMedia"]) {
        [self.browser performMenuAction:@"pdfsave"];
        NSString *url = body[@"url"] ?: @"";
        if (url.length) [self handleInputURLString:url];
        return;
    }
    if ([kind isEqualToString:@"imageMenu"]) {
        NSString *url = body[@"url"] ?: @"";
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"画像" message:url
            preferredStyle:UIAlertControllerStyleActionSheet];
        __weak BCOverlay *weak = self;
        [ac addAction:[UIAlertAction actionWithTitle:@"新しいタブで開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak.browser openURLString:url inNewTab:YES private:NO];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"URLをコピー"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [UIPasteboard generalPasteboard].string = url;
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"画像で検索"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *encoded = [url
                    stringByAddingPercentEncodingWithAllowedCharacters:
                        NSCharacterSet.URLQueryAllowedCharacterSet];
                [weak.browser openURLString:[NSString stringWithFormat:
                    @"https://lens.google.com/uploadbyurl?url=%@", encoded]
                    inNewTab:YES private:NO];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.bar;
        ac.popoverPresentationController.sourceRect = self.bar.bounds;
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
        return;
    }
    if ([kind isEqualToString:@"linkMenu"]) {
        NSString *url = body[@"url"] ?: @"";
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:body[@"text"] ?: @"リンク" message:url
            preferredStyle:UIAlertControllerStyleActionSheet];
        __weak BCOverlay *weak = self;
        [ac addAction:[UIAlertAction actionWithTitle:@"新しいタブで開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak.browser openURLString:url inNewTab:YES private:NO];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"プライベートで開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak.browser openURLString:url inNewTab:YES private:YES];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"リンクをコピー"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [UIPasteboard generalPasteboard].string = url;
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.bar;
        ac.popoverPresentationController.sourceRect = self.bar.bounds;
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
        return;
    }
    if ([kind isEqualToString:@"selectionSearch"]) {
        NSString *text = body[@"text"] ?: @"";
        if (!text.length) return;
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:text message:nil
            preferredStyle:UIAlertControllerStyleActionSheet];
        __weak BCOverlay *weak = self;
        [ac addAction:[UIAlertAction actionWithTitle:@"検索"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak handleInputURLString:text];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"翻訳"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *encoded = [text
                    stringByAddingPercentEncodingWithAllowedCharacters:
                        NSCharacterSet.URLQueryAllowedCharacterSet];
                [weak.browser openURLString:[NSString stringWithFormat:
                    @"https://translate.google.com/?sl=auto&tl=ja&text=%@&op=translate",
                    encoded] inNewTab:YES private:NO];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.bar;
        ac.popoverPresentationController.sourceRect = self.bar.bounds;
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
        return;
    }
    if ([kind isEqualToString:@"pwaDetect"]) {
        self.lastPwaManifest = body[@"manifest"] ?: @"";
        return;
    }
    if ([kind isEqualToString:@"autoTranslate"]) {
        if ([body[@"mode"] isEqualToString:@"自動翻訳"])
            [self translateCurrentPage];
        else if ([body[@"mode"] isEqualToString:@"確認して翻訳"]) {
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"このページを翻訳しますか？"
                message:body[@"lang"] ?: @""
                preferredStyle:UIAlertControllerStyleAlert];
            __weak BCOverlay *weak = self;
            [ac addAction:[UIAlertAction actionWithTitle:@"翻訳"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [weak translateCurrentPage];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
                style:UIAlertActionStyleCancel handler:nil]];
            [[self topPresenter] presentViewController:ac animated:YES
                completion:nil];
        }
        return;
    }
    if ([kind isEqualToString:@"translate"]) {
        [self translateCurrentPage];
        return;
    }
    if ([kind isEqualToString:@"offlineAutoSave"]) {
        NSString *html = body[@"html"] ?: @"";
        if (!html.length) return;
        NSString *name = [NSString stringWithFormat:@"%@.html",
            BCHash8(body[@"url"] ?: @"")];
        NSString *path = [BCDocumentsDir(@"BaccusOffline")
            stringByAppendingPathComponent:name];
        [html writeToFile:path atomically:YES
            encoding:NSUTF8StringEncoding error:nil];
        return;
    }
    if ([kind isEqualToString:@"securityWarn"]) {
        [self showAlertTitle:@"安全警告" message:body[@"message"]];
        return;
    }
    if ([kind isEqualToString:@"splitOpen"]) {
        NSString *url = body[@"url"] ?: @"";
        if (!url.length) return;
        if (!self.splitPanel) [self toggleSplit];
        [self.splitSession loadURLString:url];
        return;
    }
    if ([kind isEqualToString:@"privateOpen"]) {
        [self.browser openURLString:body[@"url"] ?: @"" inNewTab:YES private:YES];
        return;
    }
    if ([kind isEqualToString:@"extProto"]) {
        NSString *url = body[@"url"] ?: @"";
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"外部アプリを開きますか？" message:url
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSURL *u = [NSURL URLWithString:url];
                if (u) [[UIApplication sharedApplication] openURL:u
                    options:@{} completionHandler:nil];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [[self topPresenter] presentViewController:ac animated:YES completion:nil];
        return;
    }
    if ([kind isEqualToString:@"saveImage"]) {
        NSString *url = body[@"url"] ?: @"";
        NSString *format = body[@"format"] ?: @"JPEG";
        NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
            : [NSURLSession sharedSession];
        [[session dataTaskWithURL:[NSURL URLWithString:url]
            completionHandler:^(NSData *data, NSURLResponse *r, NSError *e) {
                UIImage *image = data ? [UIImage imageWithData:data] : nil;
                if (!image) return;
                BOOL png = [format isEqualToString:@"PNG"];
                NSData *out = png ? UIImagePNGRepresentation(image)
                    : UIImageJPEGRepresentation(image, 0.92);
                NSString *name = [NSString stringWithFormat:@"image-%@.%@",
                    BCHash8(url), png ? @"png" : @"jpg"];
                [out writeToFile:[BCDocumentsDir(@"BaccusDownloads")
                    stringByAppendingPathComponent:name] atomically:YES];
            }] resume];
        return;
    }
    if ([kind isEqualToString:@"geoLink"]) {
        NSMutableDictionary *info = [body mutableCopy];
        [info removeObjectForKey:@"kind"];
        [[NSUserDefaults standardUserDefaults] setObject:info
            forKey:@"baccus.geo.link"];
        return;
    }
    if ([kind isEqualToString:@"pdfMode"]) {
        NSString *mode = body[@"mode"] ?: @"";
        if ([mode isEqualToString:@"search"]) [self openFind];
        else if ([mode isEqualToString:@"share"]) [self shareCurrentPage];
        else if ([mode isEqualToString:@"edit"])
            [self.browser performMenuAction:@"pdfsave"];
        return;
    }
    if ([kind isEqualToString:@"netLog"] || [kind isEqualToString:@"netStats"]
        || [kind isEqualToString:@"a11y"]
        || [kind isEqualToString:@"dupCheck"]
        || [kind isEqualToString:@"syncScroll"]) {
        NSMutableArray *log = BCStoredList(@"baccus.net.log");
        [log insertObject:@{@"title": body[@"url"] ?: kind,
            @"detail": [NSString stringWithFormat:@"%@", body]}
            atIndex:0];
        while (log.count > 200) [log removeLastObject];
        BCSaveStoredList(@"baccus.net.log", log);
        if ([kind isEqualToString:@"syncScroll"] && self.splitSession) {
            [self.splitSession evaluateJavaScript:
                [NSString stringWithFormat:@"window.scrollTo(0,%@)",
                    body[@"y"] ?: @0] completion:nil];
        }
        return;
    }
}
- (void)restoreWorkspaceAtIndex:(NSInteger)index {
    NSArray *items = BCStoredList(@"baccus.workspaces");
    if (index < 0 || index >= (NSInteger)items.count) return;
    NSDictionary *workspace = items[index];
    for (NSString *url in workspace[@"urls"] ?: @[])
        [self.browser openURLString:url inNewTab:YES private:NO];
}
- (void)runWebAction:(NSString *)action {
    NSString *address = [self currentAddress];
    BOOL webPage = [address hasPrefix:@"http"];
    if ([action isEqualToString:@"reload"]) [self.browser reloadPage];
    else if ([action isEqualToString:@"share"]) [self shareCurrentPage];
    else if ([action isEqualToString:@"find"]) [self openFind];
    else if ([action isEqualToString:@"bookmark"]) {
        BOOL bookmarked = NO;
        for (NSDictionary *entry in BCPlacesEntries(@"bookmarks", @""))
            if ([entry[@"url"] isEqualToString:address]) bookmarked = YES;
        if (bookmarked) {
            NSMutableArray *items = [[[NSUserDefaults standardUserDefaults]
                arrayForKey:@"baccus.places.bookmarks"] mutableCopy];
            for (NSInteger i = (NSInteger)items.count - 1; i >= 0; i--)
                if ([items[i][@"url"] isEqualToString:address])
                    [items removeObjectAtIndex:i];
            [[NSUserDefaults standardUserDefaults] setObject:items
                forKey:@"baccus.places.bookmarks"];
            [self showAlertTitle:@"ブックマークを外しました" message:nil];
        } else if (webPage) [self.browser performMenuAction:@"addBookmark"];
        else [self showAlertTitle:@"ブックマークできません" message:nil];
    }
    else if ([action isEqualToString:@"reader"])
        [self.browser performMenuAction:@"reader"];
    else if ([action isEqualToString:@"translate"])
        [self translateCurrentPage];
    else if ([action isEqualToString:@"tts"]) [self speakPage];
    else if ([action isEqualToString:@"desktop"]) {
        BOOL on = ![[NSUserDefaults standardUserDefaults]
            boolForKey:@"baccus.desktop.enabled"];
        [[NSUserDefaults standardUserDefaults] setBool:on
            forKey:@"baccus.desktop.enabled"];
        BCSet(@"desktopSite", @(on));
        [self.browser applyUserAgentAndReload];
    }
    else if ([action isEqualToString:@"darkpage"]) {
        NSArray *modes = @[@"オフ", @"セピア", @"ダーク", @"色反転",
            @"モノクロ"];
        NSUInteger index = [modes indexOfObject:BCFeatureStr(@"darkPage")];
        NSString *next = modes[(index + 1) % modes.count];
        BCSet(@"darkPage", next);
        BCApplyFeatureSideEffect(@"darkPage", next);
        [self showAlertTitle:@"ページ色" message:next];
    }
    else if ([action isEqualToString:@"zoomin"]) {
        BCEngineSession *session = [self.browser currentSession];
        session.zoomScale = MIN(3, session.zoomScale * 1.1);
    }
    else if ([action isEqualToString:@"zoomout"]) {
        BCEngineSession *session = [self.browser currentSession];
        session.zoomScale = MAX(0.5, session.zoomScale / 1.1);
    }
    else if ([action isEqualToString:@"actualsize"])
        [self.browser currentSession].zoomScale = 1.0;
    else if ([action isEqualToString:@"copy"]) [self copyCurrentLink];
    else if ([action isEqualToString:@"qr"]) [self showQRCode];
    else if ([action isEqualToString:@"screenshot"])
        [self takeScreenshot];
    else if ([action isEqualToString:@"pdfopen"]) [self pickPdf];
    else if ([action isEqualToString:@"pdfsave"]) {
        if (BCIsPdfUrl(address) || [address hasPrefix:@"file://"])
            [self.browser performMenuAction:@"pdfsave"];
        else [self saveOfflinePage];
    }
    else if ([action isEqualToString:@"print"])
        [self.browser performMenuAction:@"print"];
    else if ([action isEqualToString:@"offline"]) [self saveOfflinePage];
    else if ([action isEqualToString:@"pwa"]) [self showPwaInstall];
    else if ([action isEqualToString:@"pwamanage"]) [self showPwaManager];
    else if ([action isEqualToString:@"pageinfo"])
        [self runFeatureAction:BCFeatureForKey(@"pageInfo") ?: @{}];
    else if ([action isEqualToString:@"source"])
        [self.browser performMenuAction:@"source"];
    else if ([action isEqualToString:@"images"])
        [self.browser performMenuAction:@"images"];
    else if ([action isEqualToString:@"reading"]) {
        if (!webPage) {
            [self showAlertTitle:@"追加できません" message:nil];
            return;
        }
        NSString *title = @"";
        for (NSDictionary *tab in [self.browser tabEntries])
            if ([tab[@"current"] boolValue]) title = tab[@"title"] ?: @"";
        NSMutableArray *items = BCStoredList(@"baccus.reading.list");
        [items insertObject:@{@"title": title.length ? title : address,
            @"detail": address, @"url": address} atIndex:0];
        BCSaveStoredList(@"baccus.reading.list", items);
        [self showAlertTitle:@"リーディングリストに追加しました"
            message:title];
    }
    else if ([action isEqualToString:@"password"])
        [self autofillPassword];
    else if ([action isEqualToString:@"extstore"])
        [self openURLString:@"https://addons.mozilla.org/ja/firefox/"];
    else if ([action isEqualToString:@"extfile"]) [self pickExtension];
    else if ([action isEqualToString:@"downloads"])
        [self openSidebarSection:@"downloads"];
    else if ([action isEqualToString:@"voice"])
        [self runFeatureAction:BCFeatureForKey(@"voiceSearch") ?: @{}];
    else if ([action isEqualToString:@"summary"]) {
        __weak BCOverlay *weak = self;
        [self pageTextWithCompletion:^(NSDictionary *info) {
            NSString *summary = [weak summarizeText:info[@"text"] ?: @""];
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"要約" message:summary
                preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:@"コピー"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [UIPasteboard generalPasteboard].string = summary;
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"閉じる"
                style:UIAlertActionStyleCancel handler:nil]];
            [[weak topPresenter] presentViewController:ac animated:YES
                completion:nil];
        }];
    }
    else if ([action isEqualToString:@"pip"]) {
        if (self.pipPanel) {
            [self closePip];
        } else {
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"PiP" message:nil
                preferredStyle:UIAlertControllerStyleActionSheet];
            __weak BCOverlay *weak = self;
            [ac addAction:[UIAlertAction actionWithTitle:@"動画PiP"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [weak pipVideo];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"ウィンドウPiP"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [weak togglePip];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"バックグラウンド再生"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [weak pipBackground];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
                style:UIAlertActionStyleCancel handler:nil]];
            ac.popoverPresentationController.sourceView = self.bar;
            ac.popoverPresentationController.sourceRect = self.bar.bounds;
            [[self topPresenter] presentViewController:ac animated:YES
                completion:nil];
        }
    }
    else if ([action isEqualToString:@"fullscreen"]) {
        BOOL on = !BCFeatureOn(@"fullscreen");
        BCSet(@"fullscreen", @(on));
        BCApplyFeatureSideEffect(@"fullscreen", @(on));
        [self applyStyle];
    }
    else if ([action isEqualToString:@"split"]) [self toggleSplit];
    else if ([action isEqualToString:@"home"]) [self openHome];
    else if ([action isEqualToString:@"newtab"]) [self.browser newTab];
    else if ([action isEqualToString:@"privatetab"])
        [self.browser newPrivateTab];
    else if ([action isEqualToString:@"closetab"])
        [self.browser closeCurrentTab];
    else if ([action isEqualToString:@"reopen"])
        [self.browser reopenClosedTab];
    else if ([action isEqualToString:@"remote"]) [self promptRemoteUrl];
    else if ([action isEqualToString:@"tor"]) [self showSettings];
    else [self.browser performMenuAction:action];
    if (BCFeatureOn(@"macro01") || [[NSUserDefaults standardUserDefaults]
            boolForKey:@"baccus.macro.recording"]) {
        NSMutableArray *macro = BCStoredList(@"baccus.macro.steps");
        [macro addObject:@{@"title": action, @"detail": address ?: @""}];
        BCSaveStoredList(@"baccus.macro.steps", macro);
    }
}
- (void)handleFeatureNative:(NSString *)key value:(id)value {
    __weak BCOverlay *weak = self;
    if ([key isEqualToString:@"pw16"] || [key isEqualToString:@"pw17"]) {
        if ([value boolValue]) {
            NSMutableArray *items = [NSMutableArray array];
            for (NSDictionary *item in BCPasswords())
                [items addObject:@{@"title": item[@"host"] ?: @"",
                    @"detail": [key isEqualToString:@"pw16"]
                        ? @"二要素コード保存対象" : @"パスキー表示対象"}];
            [self showGenericListTitle:
                [key isEqualToString:@"pw16"] ? @"二要素コード" : @"パスキー"
                items:items onSelect:nil onDelete:nil];
        }
    } else if ([key isEqualToString:@"bookmarkFolders"]) {
        [self openSidebarSection:@"bookmarks"];
    } else if ([key isEqualToString:@"historySearch"]
        || [key isEqualToString:@"file02"]) {
        [self openSidebarSection:@"history"];
    } else if ([key isEqualToString:@"readingList"]) {
        [self showGenericListTitle:@"リーディングリスト"
            items:BCStoredList(@"baccus.reading.list")
            onSelect:^(NSDictionary *item) {
                [weak handleInputURLString:item[@"url"]];
            } onDelete:^(NSDictionary *item) {
                NSMutableArray *saved = BCStoredList(@"baccus.reading.list");
                [saved removeObject:item];
                BCSaveStoredList(@"baccus.reading.list", saved);
            }];
    } else if ([key isEqualToString:@"start214"]) {
        [self openHome];
    } else if ([key isEqualToString:@"pasteAndGo"]) {
        NSString *clip = [UIPasteboard generalPasteboard].string ?: @"";
        if ([value boolValue] && clip.length)
            [self showAlertTitle:@"貼り付けて移動"
                message:@"アドレス欄長押しで貼り付けた内容へ移動します"];
    } else if ([key isEqualToString:@"aix01"]
        || [key isEqualToString:@"aix04"]
        || [key isEqualToString:@"aix07"]
        || [key isEqualToString:@"aix11"]
        || [key isEqualToString:@"aix17"]) {
        [self runWebAction:@"summary"];
    } else if ([key isEqualToString:@"blurTheme"]
        || [key isEqualToString:@"anim05"]
        || [key isEqualToString:@"anim08"]) {
        [self applyStyle];
    } else if ([key isEqualToString:@"panel14"]) {
        if ([value boolValue]) [self setSidebarOpen:YES animated:YES];
    } else if ([key isEqualToString:@"side01"]) {
        if ([value isEqualToString:@"自動展開"]
            || [value isEqualToString:@"ホバーで展開"])
            [self setSidebarOpen:YES animated:YES];
        else if ([value isEqualToString:@"自動格納"]
            || [value isEqualToString:@"パネル自動非表示"])
            [self setSidebarOpen:NO animated:YES];
    } else if ([key isEqualToString:@"side04"]) {
        if ([value boolValue]) [self openSidebarSection:@"bookmarks"];
    } else if ([key isEqualToString:@"sidebarEdgeHandle"]) {
        [self applyStyle];
    } else if ([key isEqualToString:@"sidebarOverlayMode"]
        || [key isEqualToString:@"sidebarHoverDelay"]
        || [key isEqualToString:@"sidebarGestureAssign"]
        || [key isEqualToString:@"sidebarPanelZoom"]
        || [key isEqualToString:@"sidebarPanelDesktopUa"]) {
        if ([key isEqualToString:@"sidebarPanelDesktopUa"]
            && [value boolValue])
            [self.browser applyUserAgentAndReload];
        [self rebuildSidebar];
    } else if ([key isEqualToString:@"sidebarPerSitePanel"]) {
        NSString *host = [NSURL URLWithString:
            [self currentAddress]].host ?: @"";
        if ([value boolValue] && host.length) {
            NSMutableDictionary *map = [[[NSUserDefaults
                standardUserDefaults]
                dictionaryForKey:@"baccus.sidebar.perSite"] mutableCopy]
                ?: [NSMutableDictionary dictionary];
            map[host] = self.sidebarSection ?: @"tabs";
            [[NSUserDefaults standardUserDefaults] setObject:map
                forKey:@"baccus.sidebar.perSite"];
        }
    } else if ([key isEqualToString:@"win12"]
        || [key isEqualToString:@"win20"]) {
        BCStore(@"baccus.window.size",
            NSStringFromCGSize(self.browser.view.bounds.size));
        [self applyStyle];
    } else if ([key isEqualToString:@"wsx01"]
        || [key isEqualToString:@"wsx03"]
        || [key isEqualToString:@"wsx08"]
        || [key isEqualToString:@"wsx09"]
        || [key isEqualToString:@"wsx10"]
        || [key isEqualToString:@"wsx15"]) {
        if ([key isEqualToString:@"wsx15"])
            [self runFeatureAction:BCFeatureForKey(@"sync03") ?: @{}];
        else
            [self runFeatureAction:BCFeatureForKey(@"wsx05") ?: @{}];
    } else if ([key isEqualToString:@"file09"]
        || [key isEqualToString:@"file11"]
        || [key isEqualToString:@"file13"]
        || [key isEqualToString:@"file15"]
        || [key isEqualToString:@"file17"]
        || [key isEqualToString:@"file18"]) {
        [self runFeatureAction:BCFeatureForKey(@"file04") ?: @{}];
    } else if ([key isEqualToString:@"data208"]) {
        NSString *docs = BCAppDocumentsDir();
        [self showAlertTitle:@"容量"
            message:[NSString stringWithFormat:@"%@: %@",
                value, BCFormatBytes(BCDirectorySize(docs))]];
    } else if ([key isEqualToString:@"sync05"]
        || [key isEqualToString:@"sync12"]
        || [key isEqualToString:@"sync17"]) {
        [self showAlertTitle:@"同期"
            message:[NSString stringWithFormat:@"対象: %@\n端末: %@\n最終: %@",
                value, [UIDevice currentDevice].name,
                [NSDateFormatter localizedStringFromDate:[NSDate date]
                    dateStyle:NSDateFormatterShortStyle
                    timeStyle:NSDateFormatterShortStyle]]];
    } else if ([key isEqualToString:@"offlineSave"]) {
        [self saveOfflinePage];
    } else if ([key isEqualToString:@"off09"]
        || [key isEqualToString:@"off15"]) {
        [self runFeatureAction:BCFeatureForKey(@"off10") ?: @{}];
    } else if ([key isEqualToString:@"auto06"]) {
        BCStore(@"baccus.download.autoOpen", value);
    } else if ([key isEqualToString:@"macro10"]) {
        [self runFeatureAction:BCFeatureForKey(@"macro01") ?: @{}];
    } else if ([key isEqualToString:@"input01"]) {
        if ([value isEqualToString:@"アドレス欄"]
            || [value isEqualToString:@"両方"])
            [self.addressField becomeFirstResponder];
    } else if ([key isEqualToString:@"input03"]) {
        [self layoutOverlay];
    } else if ([key isEqualToString:@"notify19"]
        || [key isEqualToString:@"notx15"]) {
        [[UNUserNotificationCenter currentNotificationCenter]
            requestAuthorizationWithOptions:UNAuthorizationOptionAlert
                | UNAuthorizationOptionBadge | UNAuthorizationOptionSound
            completionHandler:^(BOOL granted, NSError *error) {}];
        if ([key isEqualToString:@"notx15"])
            [self runFeatureAction:BCFeatureForKey(@"sync19") ?: @{}];
    } else if ([key isEqualToString:@"shot01"]
        || [key isEqualToString:@"shot12"]) {
        [self takeScreenshot];
    } else if ([key isEqualToString:@"shot05"]) {
        if ([value boolValue]) {
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"動画録画"
                message:@"コントロールセンターの画面収録を使ってください"
                preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:@"撮影する"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [weak takeScreenshot];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"閉じる"
                style:UIAlertActionStyleCancel handler:nil]];
            [[self topPresenter] presentViewController:ac animated:YES
                completion:nil];
        }
    } else if ([key isEqualToString:@"cam01"]
        || [key isEqualToString:@"cam09"]
        || [key isEqualToString:@"cam13"]
        || [key isEqualToString:@"cam15"]) {
        if ([UIImagePickerController
                isSourceTypeAvailable:UIImagePickerControllerSourceTypeCamera]) {
            UIImagePickerController *picker =
                [[UIImagePickerController alloc] init];
            picker.sourceType = UIImagePickerControllerSourceTypeCamera;
            picker.delegate = self;
            self.cameraMode = [value isKindOfClass:[NSString class]]
                ? value : key;
            [[self topPresenter] presentViewController:picker
                animated:YES completion:nil];
        } else {
            [self showAlertTitle:@"カメラを使えません" message:nil];
        }
    } else if ([key isEqualToString:@"geo03"]) {
        NSString *query = [[self currentAddress]
            stringByAddingPercentEncodingWithAllowedCharacters:
                NSCharacterSet.URLQueryAllowedCharacterSet];
        [self.browser openURLString:[NSString stringWithFormat:
            @"https://maps.apple.com/?q=%@", query]
            inNewTab:YES private:NO];
    } else if ([key isEqualToString:@"disp01"]
        || [key isEqualToString:@"disp04"]
        || [key isEqualToString:@"disp05"]
        || [key isEqualToString:@"disp07"]) {
        [self showAlertTitle:@"表示"
            message:[NSString stringWithFormat:@"%@: %@\n画面: %@",
                key, value,
                NSStringFromCGSize([UIScreen mainScreen].bounds.size)]];
        [self applyStyle];
    } else if ([key isEqualToString:@"pay09"]
        || [key isEqualToString:@"pay11"]
        || [key isEqualToString:@"pay15"]
        || [key isEqualToString:@"pay16"]
        || [key isEqualToString:@"pay17"]) {
        if ([key isEqualToString:@"pay16"] && [value boolValue])
            BCNotifyUser(@"決済", @"決済通知が有効です");
        else
            [self runFeatureAction:BCFeatureForKey(@"pay04") ?: @{}];
    } else if ([key isEqualToString:@"wid01"]) {
        [self presentFullscreen:[[BCHomeWidgetsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped]];
    } else if ([key isEqualToString:@"extx01"]
        || [key isEqualToString:@"extx09"]) {
        NSString *target = [value isKindOfClass:[NSString class]]
            ? value : @"";
        NSDictionary *urls = @{@"メール": @"mailto:",
            @"カレンダー": @"calshow:", @"地図": @"maps:",
            @"音楽": @"music:", @"動画": @"videos:",
            @"プリンター": @"", @"カメラ": @"camera:"};
        NSString *url = urls[target] ?: @"";
        if (url.length)
            [[UIApplication sharedApplication]
                openURL:[NSURL URLWithString:url] options:@{}
                completionHandler:nil];
        else
            [self showAlertTitle:target
                message:@"連携先は共有シートから選べます"];
    } else if ([key isEqualToString:@"print02"]
        || [key isEqualToString:@"print11"]
        || [key isEqualToString:@"print18"]) {
        [self.browser performMenuAction:@"print"];
    } else if ([key isEqualToString:@"print16"]) {
        [self showGenericListTitle:@"印刷キュー"
            items:BCStoredList(@"baccus.print.queue")
            onSelect:nil onDelete:nil];
    } else if ([key isEqualToString:@"tabListBar"]
        || [key isEqualToString:@"pinnedTabs"]
        || [key isEqualToString:@"tabSearch"]
        || [key isEqualToString:@"swipeCloseTab"]
        || [key isEqualToString:@"duplicateTab"]
        || [key isEqualToString:@"privateTabColor"]
        || [key isEqualToString:@"readerButton"]) {
        [self rebuildSidebar];
        [self applyStyle];
    }
}
- (void)imagePickerController:(UIImagePickerController *)picker
    didFinishPickingMediaWithInfo:(NSDictionary *)info {
    UIImage *image = info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (!image) return;
    CIDetector *detector = [CIDetector
        detectorOfType:CIDetectorTypeQRCode
        context:[CIContext context] options:nil];
    NSArray *features = [detector featuresInImage:
        [CIImage imageWithCGImage:image.CGImage]];
    for (CIQRCodeFeature *feature in features) {
        if (feature.messageString.length) {
            [self handleInputURLString:feature.messageString];
            return;
        }
    }
    NSString *path = [BCDocumentsDir(@"BaccusShots")
        stringByAppendingPathComponent:
            [NSString stringWithFormat:@"camera-%lld.jpg",
                (long long)[[NSDate date] timeIntervalSince1970]]];
    [UIImageJPEGRepresentation(image, 0.9) writeToFile:path atomically:YES];
    [self showAlertTitle:@"保存しました" message:path.lastPathComponent];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:nil];
}
- (void)runFeatureAction:(NSDictionary *)feature {
    NSString *key = feature[@"key"] ?: @"";
    NSString *title = feature[@"title"] ?: key;
    NSString *address = [self.browser currentURLString] ?: @"";
    BOOL webPage = [address hasPrefix:@"http"];
    __weak BCOverlay *weak = self;
    if ([key isEqualToString:@"recentClosed"]) [self.browser reopenClosedTab];
    else if ([key isEqualToString:@"readerMode"])
        [self.browser performMenuAction:@"reader"];
    else if ([key isEqualToString:@"findInPage"]) [self openFind];
    else if ([key isEqualToString:@"sharePage"]
        || [key isEqualToString:@"externalAppMenu"]) {
        if ([key isEqualToString:@"externalAppMenu"] && webPage) {
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"外部アプリで開く" message:address
                preferredStyle:UIAlertControllerStyleActionSheet];
            NSURL *pageURL = [NSURL URLWithString:address];
            NSString *pageHost = pageURL.host.lowercaseString ?: @"";
            NSString *pagePath = pageURL.path ?: @"";
            if (([pageHost isEqualToString:@"netflix.com"]
                    || [pageHost hasSuffix:@".netflix.com"])
                && ([pagePath hasPrefix:@"/title/"]
                    || [pagePath hasPrefix:@"/watch/"])) {
                [ac addAction:[UIAlertAction
                    actionWithTitle:@"Netflixアプリで開く"
                    style:UIAlertActionStyleDefault
                    handler:^(UIAlertAction *a) {
                        [[UIApplication sharedApplication] openURL:pageURL
                            options:@{UIApplicationOpenURLOptionUniversalLinksOnly: @YES}
                            completionHandler:^(BOOL success) {
                                if (!success)
                                    [weak showAlertTitle:@"アプリが開けませんでした"
                                        message:nil];
                            }];
                    }]];
            }
            [ac addAction:[UIAlertAction actionWithTitle:@"共有シート"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [weak shareCurrentPage];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
                style:UIAlertActionStyleCancel handler:nil]];
            ac.popoverPresentationController.sourceView = self.bar;
            ac.popoverPresentationController.sourceRect = self.bar.bounds;
            [[self topPresenter] presentViewController:ac animated:YES
                completion:nil];
        } else [self shareCurrentPage];
    }
    else if ([key isEqualToString:@"downloadsList"]
        || [key isEqualToString:@"downloadResume"])
        [self openSidebarSection:@"downloads"];
    else if ([key isEqualToString:@"clearCache"]) {
        BCClearWebsiteData(NO, ^{
            [weak showAlertTitle:@"クリアしました" message:nil];
        });
    }
    else if ([key isEqualToString:@"savePDF"]) [self runWebAction:@"pdfsave"];
    else if ([key isEqualToString:@"print01"]
        || [key isEqualToString:@"print17"])
        [self.browser performMenuAction:@"print"];
    else if ([key isEqualToString:@"print15"]) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSDictionary *entry in BCPlacesEntries(@"downloads", @""))
            if (BCIsPdfUrl(entry[@"title"] ?: @"")
                || BCIsPdfUrl(entry[@"url"] ?: @""))
                [items addObject:@{@"title": entry[@"title"] ?: @"",
                    @"detail": entry[@"url"] ?: @"",
                    @"url": entry[@"url"] ?: @""}];
        [self showGenericListTitle:@"PDF履歴" items:items
            onSelect:^(NSDictionary *item) {
                [weak handleInputURLString:item[@"url"]];
            } onDelete:nil];
    }
    else if ([key isEqualToString:@"pageInfo"]
        || [key isEqualToString:@"sitePermissions"]
        || [key isEqualToString:@"net17"]) {
        NSURL *url = [NSURL URLWithString:address];
        NSString *message = [NSString stringWithFormat:
            @"URL: %@\nホスト: %@\n接続: %@\nTor: %@\n"
            @"位置情報: %@\n通知: %@\nカメラ・マイク: 都度確認\n"
            @"プロキシ: %@",
            address.length ? address : @"home://page",
            url.host ?: @"-",
            [url.scheme isEqualToString:@"https"] ? @"HTTPS" : url.scheme ?: @"-",
            BCTorStatusText(),
            BCFeatureOn(@"geo01") ? @"許可" : @"未許可",
            [BCFeatureStr(@"notify01") isEqualToString:@"オフ"]
                ? @"オフ" : BCFeatureStr(@"notify01"),
            BCTorEnabled() ? @"SOCKS5 127.0.0.1:9050" : @"なし"];
        [self showAlertTitle:title message:message];
    }
    else if ([key isEqualToString:@"viewSource"])
        [self.browser performMenuAction:@"source"];
    else if ([key isEqualToString:@"img17"])
        [self.browser performMenuAction:@"images"];
    else if ([key isEqualToString:@"pictureInPicture"])
        [self runWebAction:@"pip"];
    else if ([key isEqualToString:@"lang02"]
        || [key isEqualToString:@"lang13"]) {
        [self pageTextWithCompletion:^(NSDictionary *info) {
            NSString *text = [info[@"selection"]
                stringByTrimmingCharactersInSet:
                    NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (!text.length) {
                [weak showAlertTitle:@"テキストを選択してください"
                    message:nil];
                return;
            }
            if ([key isEqualToString:@"lang13"]
                && [UIReferenceLibraryViewController
                       dictionaryHasDefinitionForTerm:text]) {
                UIReferenceLibraryViewController *vc =
                    [[UIReferenceLibraryViewController alloc]
                        initWithTerm:text];
                [[weak topPresenter] presentViewController:vc
                    animated:YES completion:nil];
                return;
            }
            NSString *encoded = [text
                stringByAddingPercentEncodingWithAllowedCharacters:
                    NSCharacterSet.URLQueryAllowedCharacterSet];
            NSDictionary *langs = @{@"日本語": @"ja", @"英語": @"en",
                @"韓国語": @"ko", @"中国語": @"zh-CN"};
            NSString *target = langs[BCFeatureStr(@"lang03")] ?: @"ja";
            [weak.browser openURLString:[NSString stringWithFormat:
                @"https://translate.google.com/?sl=auto&tl=%@&text=%@&op=translate",
                target, encoded] inNewTab:YES private:NO];
        }];
    }
    else if ([key isEqualToString:@"sidebarAddPanel"]
        || [key isEqualToString:@"panel16"]) {
        [self presentFullscreen:[[BCSidebarItemsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped]];
    }
    else if ([key isEqualToString:@"wid19"]) {
        [self presentFullscreen:[[BCHomeWidgetsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped]];
    }
    else if ([key isEqualToString:@"sidebarKeyboardShortcut"]
        || [key isEqualToString:@"sea19"]) {
        [self showAlertTitle:title
            message:@"⌘T 新規タブ\n⌘W タブを閉じる\n⌘R 再読み込み\n"
                    @"⌘F ページ内検索\n⌘L アドレス欄"];
    }
    else if ([key isEqualToString:@"gestureTest"]) {
        [self showAlertTitle:title
            message:@"アドレス欄を左右にスワイプするとタブ切替、"
                    @"左へ強くスワイプすると新規タブになります。"
                    @"ページ上の引っ張り・端スワイプ・"
                    @"ダブルタップも設定どおり動作します。"];
    }
    else if ([key isEqualToString:@"voiceSearch"]
        || [key isEqualToString:@"audio12"]) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:title
            message:@"キーボードのマイクで話すか、入力してください"
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = @"検索語";
        }];
        [ac addAction:[UIAlertAction actionWithTitle:@"検索"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *text = ac.textFields.firstObject.text ?: @"";
                if ([key isEqualToString:@"audio12"]) {
                    NSMutableArray *memos =
                        BCStoredList(@"baccus.voice.memos");
                    [memos insertObject:@{@"title": text,
                        @"detail": [NSDateFormatter
                            localizedStringFromDate:[NSDate date]
                            dateStyle:NSDateFormatterShortStyle
                            timeStyle:NSDateFormatterShortStyle]}
                        atIndex:0];
                    BCSaveStoredList(@"baccus.voice.memos", memos);
                    [weak shareText:text title:@"音声メモ"];
                } else if (text.length) {
                    [weak handleInputURLString:text];
                }
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
    }
    else if ([key isEqualToString:@"sea07"]) {
        [[self.browser currentSession] evaluateJavaScript:
            @"(function(){var i=document.querySelector('img');"
            @"return i?(i.currentSrc||i.src):'';})()"
            completion:^(id result, NSError *error) {
                NSString *src = [result isKindOfClass:[NSString class]]
                    ? result : @"";
                if (!src.length) {
                    [weak showAlertTitle:@"画像がありません" message:nil];
                    return;
                }
                NSString *encoded = [src
                    stringByAddingPercentEncodingWithAllowedCharacters:
                        NSCharacterSet.URLQueryAllowedCharacterSet];
                [weak.browser openURLString:[NSString stringWithFormat:
                    @"https://lens.google.com/uploadbyurl?url=%@", encoded]
                    inNewTab:YES private:NO];
            }];
    }
    else if ([key isEqualToString:@"urlQRCode"]) [self showQRCode];
    else if ([key isEqualToString:@"pw06"]) {
        void (^show)(void) = ^{
            NSMutableArray *items = [NSMutableArray array];
            for (NSDictionary *item in BCPasswords())
                [items addObject:@{
                    @"title": item[@"host"] ?: @"",
                    @"detail": [NSString stringWithFormat:@"%@ ・ %@",
                        item[@"user"] ?: @"",
                        BCFeatureOn(@"pw05") ? @"漏洩確認は未実施" : @""],
                    @"raw": item}];
            [weak showGenericListTitle:@"パスワード" items:items
                onSelect:^(NSDictionary *item) {
                    NSDictionary *raw = item[@"raw"];
                    UIAlertController *ac = [UIAlertController
                        alertControllerWithTitle:raw[@"host"]
                        message:[NSString stringWithFormat:
                            @"ユーザー: %@\nパスワード: %@",
                            raw[@"user"] ?: @"", raw[@"password"] ?: @""]
                        preferredStyle:UIAlertControllerStyleAlert];
                    [ac addAction:[UIAlertAction actionWithTitle:@"コピー"
                        style:UIAlertActionStyleDefault
                        handler:^(UIAlertAction *a) {
                            [UIPasteboard generalPasteboard].string =
                                raw[@"password"] ?: @"";
                        }]];
                    [ac addAction:[UIAlertAction actionWithTitle:@"閉じる"
                        style:UIAlertActionStyleCancel handler:nil]];
                    [[weak topPresenter] presentViewController:ac
                        animated:YES completion:nil];
                }
                onDelete:^(NSDictionary *item) {
                    NSMutableArray *saved = BCPasswords();
                    for (NSInteger i = (NSInteger)saved.count - 1;
                            i >= 0; i--)
                        if ([saved[i][@"host"]
                                isEqualToString:item[@"raw"][@"host"]]
                            && [saved[i][@"user"]
                                isEqualToString:item[@"raw"][@"user"]])
                            [saved removeObjectAtIndex:i];
                    BCSavePasswords(saved);
                }];
        };
        if (BCFeatureOn(@"pw12")) {
            LAContext *context = [[LAContext alloc] init];
            NSError *authError = nil;
            if ([context canEvaluatePolicy:
                    LAPolicyDeviceOwnerAuthentication
                    error:&authError]) {
                [context evaluatePolicy:LAPolicyDeviceOwnerAuthentication
                    localizedReason:@"パスワードを表示します"
                    reply:^(BOOL success, NSError *error) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            if (success) show();
                        });
                    }];
            } else show();
        } else show();
    }
    else if ([key isEqualToString:@"pw10"]
        || [key isEqualToString:@"exportImportBookmarks"]
        || [key isEqualToString:@"fileSync"]
        || [key isEqualToString:@"sync03"]
        || [key isEqualToString:@"sync19"]
        || [key isEqualToString:@"sidebarBackupLayout"]) {
        NSMutableDictionary *bundle = [NSMutableDictionary dictionary];
        bundle[@"version"] = @"1.0";
        bundle[@"bookmarks"] = BCPlacesEntries(@"bookmarks", @"");
        bundle[@"history"] = BCPlacesEntries(@"history", @"");
        bundle[@"sidebarOrder"] = [[NSUserDefaults standardUserDefaults]
            arrayForKey:@"baccus.sidebar.order"] ?: @[];
        NSMutableDictionary *settings = [NSMutableDictionary dictionary];
        for (NSDictionary *item in BCFeatures()) {
            id value = BCGet(item[@"key"]);
            if (value) settings[item[@"key"]] = value;
        }
        bundle[@"settings"] = settings;
        if ([key isEqualToString:@"pw10"])
            bundle[@"passwords"] = BCPasswords();
        NSData *data = [NSJSONSerialization dataWithJSONObject:bundle
            options:NSJSONWritingPrettyPrinted error:nil];
        NSString *path = [BCDocumentsDir(@"BaccusBackup")
            stringByAppendingPathComponent:
                [NSString stringWithFormat:@"baccus-backup-%lld.json",
                    (long long)[[NSDate date] timeIntervalSince1970]]];
        [data writeToFile:path atomically:YES];
        UIActivityViewController *share = [[UIActivityViewController alloc]
            initWithActivityItems:@[[NSURL fileURLWithPath:path]]
            applicationActivities:nil];
        share.popoverPresentationController.sourceView = self.bar;
        share.popoverPresentationController.sourceRect = self.bar.bounds;
        [[self topPresenter] presentViewController:share animated:YES
            completion:nil];
    }
    else if ([key isEqualToString:@"data210"]) {
        [self pickExtension];
        [self showAlertTitle:@"読み込み"
            message:@"書き出したJSON・ブックマークファイルを選んでください"];
    }
    else if ([key isEqualToString:@"data201"]
        || [key isEqualToString:@"data202"]
        || [key isEqualToString:@"data218"]) {
        NSString *docs = BCAppDocumentsDir();
        NSMutableArray *items = [NSMutableArray array];
        for (NSString *name in [[NSFileManager defaultManager]
                contentsOfDirectoryAtPath:docs error:nil] ?: @[]) {
            NSString *path = [docs stringByAppendingPathComponent:name];
            [items addObject:@{@"title": name,
                @"detail": BCFormatBytes(BCDirectorySize(path)),
                @"path": path}];
        }
        [items addObject:@{@"title": @"履歴",
            @"detail": [NSString stringWithFormat:@"%lu件",
                (unsigned long)BCPlacesEntries(@"history", @"").count]}];
        [items addObject:@{@"title": @"ブックマーク",
            @"detail": [NSString stringWithFormat:@"%lu件",
                (unsigned long)BCPlacesEntries(@"bookmarks", @"").count]}];
        if ([key isEqualToString:@"data201"]) {
            [self showGenericListTitle:@"サイトデータ" items:items
                onSelect:nil onDelete:nil];
        } else {
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:title
                message:@"選択したデータを削除します"
                preferredStyle:UIAlertControllerStyleActionSheet];
            [ac addAction:[UIAlertAction actionWithTitle:@"キャッシュ削除"
                style:UIAlertActionStyleDestructive
                handler:^(UIAlertAction *a) {
                    BCClearWebsiteData(NO, nil);
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"履歴削除"
                style:UIAlertActionStyleDestructive
                handler:^(UIAlertAction *a) {
                    [[NSUserDefaults standardUserDefaults]
                        setObject:@[] forKey:@"baccus.places.history"];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"全データ削除"
                style:UIAlertActionStyleDestructive
                handler:^(UIAlertAction *a) {
                    BCClearWebsiteData(YES, nil);
                    [[NSUserDefaults standardUserDefaults]
                        setObject:@[] forKey:@"baccus.places.history"];
                }]];
            if ([key isEqualToString:@"data218"])
                [ac addAction:[UIAlertAction
                    actionWithTitle:@"設定を初期化"
                    style:UIAlertActionStyleDestructive
                    handler:^(UIAlertAction *a) {
                        for (NSDictionary *item in BCFeatures())
                            BCSet(item[@"key"], nil);
                        BCApplyGeckoPrefs();
                        [weak applyStyle];
                    }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
                style:UIAlertActionStyleCancel handler:nil]];
            ac.popoverPresentationController.sourceView = self.bar;
            ac.popoverPresentationController.sourceRect = self.bar.bounds;
            [[self topPresenter] presentViewController:ac animated:YES
                completion:nil];
        }
    }
    else if ([key isEqualToString:@"file04"]) {
        NSString *docs = BCAppDocumentsDir();
        NSMutableArray *items = [NSMutableArray array];
        NSMutableArray<NSString *> *names = [[[NSFileManager defaultManager]
            contentsOfDirectoryAtPath:docs error:nil] mutableCopy]
            ?: [NSMutableArray array];
        NSString *sort = BCFeatureStr(@"file03");
        [names sortUsingComparator:^NSComparisonResult(NSString *a,
                NSString *b) {
            if ([sort isEqualToString:@"日付"]) {
                NSDate *da = [[NSFileManager defaultManager]
                    attributesOfItemAtPath:
                        [docs stringByAppendingPathComponent:a]
                    error:nil][NSFileModificationDate];
                NSDate *db = [[NSFileManager defaultManager]
                    attributesOfItemAtPath:
                        [docs stringByAppendingPathComponent:b]
                    error:nil][NSFileModificationDate];
                return [db compare:da ?: [NSDate date]];
            }
            if ([sort isEqualToString:@"サイズ"]) {
                unsigned long long sa = BCDirectorySize(
                    [docs stringByAppendingPathComponent:a]);
                unsigned long long sb = BCDirectorySize(
                    [docs stringByAppendingPathComponent:b]);
                return sa < sb ? NSOrderedDescending
                    : sa > sb ? NSOrderedAscending : NSOrderedSame;
            }
            return [a localizedCaseInsensitiveCompare:b];
        }];
        for (NSString *name in names) {
            NSString *path = [docs stringByAppendingPathComponent:name];
            [items addObject:@{@"title": name,
                @"detail": BCFormatBytes(BCDirectorySize(path)),
                @"path": path, @"icon": @"doc"}];
        }
        [self showGenericListTitle:@"ファイル" items:items
            onSelect:^(NSDictionary *item) {
                UIActivityViewController *share =
                    [[UIActivityViewController alloc]
                        initWithActivityItems:
                            @[[NSURL fileURLWithPath:item[@"path"]]]
                        applicationActivities:nil];
                share.popoverPresentationController.sourceView = weak.bar;
                share.popoverPresentationController.sourceRect =
                    weak.bar.bounds;
                [[weak topPresenter] presentViewController:share
                    animated:YES completion:nil];
            }
            onDelete:^(NSDictionary *item) {
                [[NSFileManager defaultManager]
                    removeItemAtPath:item[@"path"] error:nil];
            }];
    }
    else if ([key isEqualToString:@"share213"]) {
        [self showGenericListTitle:@"クリップボード履歴"
            items:BCStoredList(@"baccus.clipboard.history")
            onSelect:^(NSDictionary *item) {
                [UIPasteboard generalPasteboard].string = item[@"title"];
            } onDelete:nil];
    }
    else if ([key isEqualToString:@"sharex11"]) {
        [self showGenericListTitle:@"共有履歴"
            items:BCStoredList(@"baccus.share.history")
            onSelect:^(NSDictionary *item) {
                if ([item[@"url"] length])
                    [weak handleInputURLString:item[@"url"]];
            } onDelete:nil];
    }
    else if ([key isEqualToString:@"media218"]) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSString *host in [[NSUserDefaults standardUserDefaults]
                arrayForKey:@"baccus.autoplay.allowed"] ?: @[])
            [items addObject:@{@"title": host, @"detail": @"許可"}];
        NSString *host = [NSURL URLWithString:address].host ?: @"";
        if (host.length)
            [items insertObject:@{@"title": host,
                @"detail": @"現在のサイトを許可に追加"} atIndex:0];
        [self showGenericListTitle:@"自動再生の許可サイト" items:items
            onSelect:^(NSDictionary *item) {
                NSMutableArray *allowed = [[[NSUserDefaults
                    standardUserDefaults]
                    arrayForKey:@"baccus.autoplay.allowed"] mutableCopy]
                    ?: [NSMutableArray array];
                if (![allowed containsObject:item[@"title"]])
                    [allowed addObject:item[@"title"]];
                [[NSUserDefaults standardUserDefaults] setObject:allowed
                    forKey:@"baccus.autoplay.allowed"];
            }
            onDelete:^(NSDictionary *item) {
                NSMutableArray *allowed = [[[NSUserDefaults
                    standardUserDefaults]
                    arrayForKey:@"baccus.autoplay.allowed"] mutableCopy];
                [allowed removeObject:item[@"title"]];
                [[NSUserDefaults standardUserDefaults] setObject:allowed
                    forKey:@"baccus.autoplay.allowed"];
            }];
    }
    else if ([key isEqualToString:@"tts07"]) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"読み上げ" message:nil
            preferredStyle:UIAlertControllerStyleActionSheet];
        [ac addAction:[UIAlertAction actionWithTitle:@"開始・再開"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                if (weak.speech.isPaused)
                    [weak.speech continueSpeaking];
                else [weak speakPage];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"一時停止"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak.speech pauseSpeakingAtBoundary:
                    AVSpeechBoundaryWord];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"停止"
            style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
                [weak stopSpeaking];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.bar;
        ac.popoverPresentationController.sourceRect = self.bar.bounds;
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
    }
    else if ([key isEqualToString:@"win06"]) {
        if (webPage)
            [self.browser openURLString:address inNewTab:YES private:NO];
        [self toggleSplit];
    }
    else if ([key isEqualToString:@"win07"]) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSDictionary *tab in [self.browser tabEntries])
            [items addObject:@{@"title": tab[@"title"] ?: @"タブ",
                @"detail": tab[@"url"] ?: @"", @"raw": tab}];
        if (self.splitPanel)
            [items addObject:@{@"title": @"分割ウィンドウ",
                @"detail": @"表示中"}];
        [self showGenericListTitle:@"ウィンドウ" items:items
            onSelect:^(NSDictionary *item) {
                if (item[@"raw"])
                    [weak.browser selectTabAtIndex:
                        [item[@"raw"][@"index"] integerValue]];
            } onDelete:nil];
    }
    else if ([key isEqualToString:@"split05"]) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"分割操作" message:nil
            preferredStyle:UIAlertControllerStyleActionSheet];
        [ac addAction:[UIAlertAction actionWithTitle:
            self.splitPanel ? @"分割を解除" : @"分割する"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak toggleSplit];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"分割側で現在のページ"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                if (!weak.splitPanel) [weak toggleSplit];
                [weak.splitSession loadURLString:[weak currentAddress]];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.bar;
        ac.popoverPresentationController.sourceRect = self.bar.bounds;
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
    }
    else if ([key isEqualToString:@"wsx05"]
        || [key isEqualToString:@"wsx07"]) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSDictionary *workspace in
                BCStoredList(@"baccus.workspaces"))
            [items addObject:@{@"title": workspace[@"name"] ?: @"",
                @"detail": [NSString stringWithFormat:@"%luタブ",
                    (unsigned long)[workspace[@"urls"] count]],
                @"raw": workspace}];
        [items addObject:@{@"title": @"現在のタブを保存",
            @"detail": @"新しいワークスペース"}];
        [self showGenericListTitle:@"ワークスペース" items:items
            onSelect:^(NSDictionary *item) {
                if (!item[@"raw"]) {
                    UIAlertController *ac = [UIAlertController
                        alertControllerWithTitle:@"ワークスペース名"
                        message:nil
                        preferredStyle:UIAlertControllerStyleAlert];
                    [ac addTextFieldWithConfigurationHandler:
                        ^(UITextField *field) {
                            field.placeholder = @"名前";
                        }];
                    [ac addAction:[UIAlertAction actionWithTitle:@"保存"
                        style:UIAlertActionStyleDefault
                        handler:^(UIAlertAction *a) {
                            NSMutableArray *urls = [NSMutableArray array];
                            for (NSDictionary *tab in
                                    [weak.browser tabEntries])
                                [urls addObject:tab[@"url"] ?: @""];
                            NSMutableArray *saved =
                                BCStoredList(@"baccus.workspaces");
                            [saved addObject:@{
                                @"name": ac.textFields.firstObject.text
                                    ?: @"ワークスペース",
                                @"urls": urls}];
                            BCSaveStoredList(@"baccus.workspaces", saved);
                            if (BCFeatureOn(@"wsx14"))
                                BCNotifyUser(@"ワークスペース",
                                    @"保存しました");
                        }]];
                    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
                        style:UIAlertActionStyleCancel handler:nil]];
                    [[weak topPresenter] presentViewController:ac
                        animated:YES completion:nil];
                } else {
                    for (NSString *url in item[@"raw"][@"urls"] ?: @[])
                        [weak.browser openURLString:url inNewTab:YES
                            private:NO];
                }
            }
            onDelete:^(NSDictionary *item) {
                if (BCFeatureOn(@"wsx16")) {
                    [weak showAlertTitle:@"削除確認"
                        message:item[@"title"]];
                }
                NSMutableArray *saved = BCStoredList(@"baccus.workspaces");
                for (NSInteger i = (NSInteger)saved.count - 1; i >= 0; i--)
                    if ([saved[i][@"name"]
                            isEqualToString:item[@"title"]])
                        [saved removeObjectAtIndex:i];
                BCSaveStoredList(@"baccus.workspaces", saved);
            }];
    }
    else if ([key isEqualToString:@"off10"]) {
        NSMutableArray *items = [NSMutableArray array];
        unsigned long long total = BCDirectorySize(
            BCDocumentsDir(@"BaccusOffline"));
        for (NSDictionary *item in BCStoredList(@"baccus.offline.items")) {
            NSMutableDictionary *row = [item mutableCopy];
            row[@"detail"] = [NSString stringWithFormat:@"%@ ・ %@",
                item[@"url"] ?: @"",
                BCFormatBytes([[[NSFileManager defaultManager]
                    attributesOfItemAtPath:item[@"path"] ?: @""
                    error:nil][NSFileSize] unsignedLongLongValue])];
            [items addObject:row];
        }
        [items insertObject:@{@"title": @"合計",
            @"detail": BCFormatBytes(total)} atIndex:0];
        [self showGenericListTitle:@"オフライン" items:items
            onSelect:^(NSDictionary *item) {
                if ([item[@"path"] length])
                    [weak handleInputURLString:
                        [NSURL fileURLWithPath:item[@"path"]]
                            .absoluteString];
            }
            onDelete:^(NSDictionary *item) {
                if ([item[@"path"] length])
                    [[NSFileManager defaultManager]
                        removeItemAtPath:item[@"path"] error:nil];
                NSMutableArray *saved =
                    BCStoredList(@"baccus.offline.items");
                for (NSInteger i = (NSInteger)saved.count - 1; i >= 0; i--)
                    if ([saved[i][@"path"] isEqualToString:item[@"path"]])
                        [saved removeObjectAtIndex:i];
                BCSaveStoredList(@"baccus.offline.items", saved);
            }];
    }
    else if ([key isEqualToString:@"macro01"]) {
        BOOL recording = [[NSUserDefaults standardUserDefaults]
            boolForKey:@"baccus.macro.recording"];
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"マクロ" message:
                [NSString stringWithFormat:@"記録済み %lu手順",
                    (unsigned long)BCStoredList(@"baccus.macro.steps").count]
            preferredStyle:UIAlertControllerStyleActionSheet];
        [ac addAction:[UIAlertAction actionWithTitle:
            recording ? @"記録を停止" : @"記録を開始"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [[NSUserDefaults standardUserDefaults]
                    setBool:!recording forKey:@"baccus.macro.recording"];
                if (!recording)
                    BCSaveStoredList(@"baccus.macro.steps", @[]);
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"再生"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSInteger repeats =
                    [BCFeatureStr(@"macro17") isEqualToString:@"繰り返し"]
                    || [BCFeatureStr(@"macro17") isEqualToString:@"両方"]
                    ? 2 : 1;
                for (NSInteger round = 0; round < repeats; round++)
                    for (NSDictionary *step in
                            BCStoredList(@"baccus.macro.steps"))
                        [weak runWebAction:step[@"title"]];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"手順を削除"
            style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
                BCSaveStoredList(@"baccus.macro.steps", @[]);
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.bar;
        ac.popoverPresentationController.sourceRect = self.bar.bounds;
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
    }
    else if ([key isEqualToString:@"notify06"]
        || [key isEqualToString:@"notify12"]) {
        if ([key isEqualToString:@"notify06"]) {
            [[UNUserNotificationCenter currentNotificationCenter]
                requestAuthorizationWithOptions:
                    UNAuthorizationOptionAlert
                    | UNAuthorizationOptionBadge
                    | UNAuthorizationOptionSound
                completionHandler:^(BOOL granted, NSError *error) {
                    dispatch_async(dispatch_get_main_queue(), ^{
                        [weak showAlertTitle:@"通知"
                            message:granted ? @"許可されています"
                                            : @"許可されていません"];
                    });
                }];
        } else {
            [self showGenericListTitle:@"通知履歴"
                items:BCStoredList(@"baccus.notify.history")
                onSelect:nil
                onDelete:^(NSDictionary *item) {
                    NSMutableArray *saved =
                        BCStoredList(@"baccus.notify.history");
                    [saved removeObject:item];
                    BCSaveStoredList(@"baccus.notify.history", saved);
                }];
        }
    }
    else if ([key isEqualToString:@"notify16"]) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"タイマー・リマインダー"
            message:@"分を入力してください"
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.keyboardType = UIKeyboardTypeNumberPad;
            field.placeholder = @"5";
        }];
        [ac addAction:[UIAlertAction actionWithTitle:@"開始"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                double minutes =
                    [ac.textFields.firstObject.text doubleValue];
                if (minutes <= 0) minutes = 5;
                UNMutableNotificationContent *content =
                    [[UNMutableNotificationContent alloc] init];
                content.title = @"Baccus";
                content.body = @"タイマー終了";
                content.sound = [UNNotificationSound defaultSound];
                UNNotificationRequest *request = [UNNotificationRequest
                    requestWithIdentifier:[NSUUID UUID].UUIDString
                    content:content
                    trigger:[UNTimeIntervalNotificationTrigger
                        triggerWithTimeInterval:minutes * 60 repeats:NO]];
                [[UNUserNotificationCenter currentNotificationCenter]
                    requestAuthorizationWithOptions:
                        UNAuthorizationOptionAlert
                        | UNAuthorizationOptionSound
                    completionHandler:^(BOOL granted, NSError *error) {
                        [[UNUserNotificationCenter
                            currentNotificationCenter]
                            addNotificationRequest:request
                            withCompletionHandler:nil];
                    }];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
    }
    else if ([key isEqualToString:@"consoleLog"]
        || [key isEqualToString:@"dev05"]) {
        [[self.browser currentSession] evaluateJavaScript:
            @"JSON.stringify({url:location.href,title:document.title,"
            @"cookies:document.cookie,storage:Object.keys(localStorage),"
            @"session:Object.keys(sessionStorage),"
            @"net:(window.__baccusNetLog||[]).slice(-50),"
            @"a11y:window.__baccusA11y||[],"
            @"dom:document.documentElement.outerHTML.slice(0,20000)})"
            completion:^(id result, NSError *error) {
                NSString *text = [result isKindOfClass:[NSString class]]
                    ? result : @"取得できませんでした";
                UIAlertController *ac = [UIAlertController
                    alertControllerWithTitle:title message:
                        [text substringToIndex:
                            MIN((NSUInteger)3000, text.length)]
                    preferredStyle:UIAlertControllerStyleAlert];
                [ac addAction:[UIAlertAction actionWithTitle:@"コピー"
                    style:UIAlertActionStyleDefault
                    handler:^(UIAlertAction *a) {
                        [UIPasteboard generalPasteboard].string = text;
                    }]];
                [ac addAction:[UIAlertAction actionWithTitle:@"閉じる"
                    style:UIAlertActionStyleCancel handler:nil]];
                [[weak topPresenter] presentViewController:ac
                    animated:YES completion:nil];
            }];
    }
    else if ([key isEqualToString:@"aix03"]) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"ページに質問"
            message:@"キーワードを入力してください"
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = @"質問・キーワード";
        }];
        [ac addAction:[UIAlertAction actionWithTitle:@"答える"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *query = ac.textFields.firstObject.text ?: @"";
                [weak pageTextWithCompletion:^(NSDictionary *info) {
                    NSString *text = info[@"text"] ?: @"";
                    NSMutableArray *hits = [NSMutableArray array];
                    for (NSString *sentence in [text
                            componentsSeparatedByString:@"。"])
                        if (query.length
                            && [sentence containsString:query])
                            [hits addObject:sentence];
                    NSString *answer = hits.count
                        ? [[hits subarrayWithRange:
                            NSMakeRange(0, MIN((NSUInteger)5, hits.count))]
                            componentsJoinedByString:@"。\n"]
                        : [weak summarizeText:text];
                    [weak showAlertTitle:@"回答" message:answer];
                }];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
    }
    else if ([key isEqualToString:@"shot11"]) [self takeScreenshot];
    else if ([key isEqualToString:@"shot15"]) {
        NSMutableArray *items = [NSMutableArray array];
        for (NSDictionary *item in BCStoredList(@"baccus.shot.history"))
            [items addObject:item];
        [self showGenericListTitle:@"撮影履歴" items:items
            onSelect:^(NSDictionary *item) {
                UIActivityViewController *share =
                    [[UIActivityViewController alloc]
                        initWithActivityItems:@[[NSURL
                            fileURLWithPath:
                                [BCDocumentsDir(@"BaccusShots")
                                    stringByAppendingPathComponent:
                                        item[@"title"] ?: @""]]]
                        applicationActivities:nil];
                share.popoverPresentationController.sourceView = weak.bar;
                share.popoverPresentationController.sourceRect =
                    weak.bar.bounds;
                [[weak topPresenter] presentViewController:share
                    animated:YES completion:nil];
            } onDelete:nil];
    }
    else if ([key isEqualToString:@"geo02"]) {
        if (!self.locationManager) {
            self.locationManager = [[CLLocationManager alloc] init];
            self.locationManager.delegate = self;
        }
        self.locationManager.desiredAccuracy =
            [BCFeatureStr(@"geo16") isEqualToString:@"高精度"]
                ? kCLLocationAccuracyBest
                : [BCFeatureStr(@"geo16") isEqualToString:@"低精度"]
                    ? kCLLocationAccuracyKilometer
                    : kCLLocationAccuracyHundredMeters;
        [self.locationManager requestWhenInUseAuthorization];
        [self.locationManager requestLocation];
        [self showGenericListTitle:@"位置・移動履歴"
            items:BCStoredList(@"baccus.geo.history")
            onSelect:^(NSDictionary *item) {
                NSString *query = [item[@"detail"]
                    stringByAddingPercentEncodingWithAllowedCharacters:
                        NSCharacterSet.URLQueryAllowedCharacterSet];
                [weak.browser openURLString:[NSString stringWithFormat:
                    @"https://maps.apple.com/?q=%@", query]
                    inNewTab:YES private:NO];
            } onDelete:nil];
    }
    else if ([key isEqualToString:@"pay04"]) {
        [self showGenericListTitle:@"決済・購入履歴"
            items:BCStoredList(@"baccus.pay.history")
            onSelect:nil
            onDelete:^(NSDictionary *item) {
                NSMutableArray *saved = BCStoredList(@"baccus.pay.history");
                [saved removeObject:item];
                BCSaveStoredList(@"baccus.pay.history", saved);
            }];
    }
    else if ([key isEqualToString:@"pwa02"]) [self showPwaManager];
    else if ([key isEqualToString:@"pwa07"]) [self shareCurrentPage];
    else if ([key containsString:@"lear"]
        || [key containsString:@"eset"]
        || [key containsString:@"elete"]) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:title message:@"実行しますか？"
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"実行"
            style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
                if ([key.lowercaseString containsString:@"history"])
                    [[NSUserDefaults standardUserDefaults]
                        setObject:@[] forKey:@"baccus.places.history"];
                else if ([key.lowercaseString containsString:@"bookmark"])
                    [[NSUserDefaults standardUserDefaults]
                        setObject:@[] forKey:@"baccus.places.bookmarks"];
                else BCClearWebsiteData(YES, nil);
                [weak showAlertTitle:@"実行しました" message:nil];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [[self topPresenter] presentViewController:ac animated:YES
            completion:nil];
    }
    else {
        [self showAlertTitle:title
            message:@"設定画面で値を変更すると反映されます"];
    }
}
- (void)locationManager:(CLLocationManager *)manager
    didUpdateLocations:(NSArray<CLLocation *> *)locations {
    CLLocation *location = locations.lastObject;
    if (!location) return;
    NSString *detail = [NSString stringWithFormat:@"%f,%f",
        location.coordinate.latitude, location.coordinate.longitude];
    NSMutableArray *history = BCStoredList(@"baccus.geo.history");
    [history insertObject:@{@"title": [NSDateFormatter
        localizedStringFromDate:[NSDate date]
        dateStyle:NSDateFormatterShortStyle
        timeStyle:NSDateFormatterShortStyle],
        @"detail": detail} atIndex:0];
    while (history.count > 100) [history removeLastObject];
    BCSaveStoredList(@"baccus.geo.history", history);
    if (BCFeatureOn(@"geo09")) [self shareText:detail title:@"位置共有"];
    if (BCFeatureOn(@"geo08"))
        BCNotifyUser(@"位置情報", detail);
}
- (void)locationManager:(CLLocationManager *)manager
    didFailWithError:(NSError *)error {
}

- (void)callBrowser:(NSString *)selectorName {
    NSDictionary *map = @{
        @"goBackKeyCommand:": @"goBack", @"goForwardKeyCommand:": @"goForward",
        @"reloadPageKeyCommand:": @"reloadPage",
        @"newTabKeyCommand:": @"newTab", @"newPrivateTabKeyCommand:": @"newPrivateTab",
        @"closeTabKeyCommand:": @"closeCurrentTab",
        @"reopenLastClosedTabKeyCommand:": @"reopenClosedTab",
        @"nextTabKeyCommand:": @"nextTab", @"previousTabKeyCommand:": @"previousTab",
        @"focusAddressBarKeyCommand:": @"focusAddress",
    };
    NSString *name = map[selectorName] ?: selectorName;
    SEL sel = NSSelectorFromString(name);
    if (self.browser && [self.browser respondsToSelector:sel]) {
        @try { ((void (*)(id, SEL))objc_msgSend)(self.browser, sel); }
        @catch (NSException *e) {}
    }
}

- (void)openURLString:(NSString *)url {
    [self handleInputURLString:url];
}

- (void)navigateToURLString:(NSString *)url {
    if (!url.length) return;
    self.loadingUntil = [NSDate date].timeIntervalSince1970 + 4;
    [self.browser loadURLString:url];
    [self refresh];
}

- (void)confirmExternalURLString:(NSString *)url {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"外部アプリで開きますか？"
        message:url preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"開く"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSURL *u = [NSURL URLWithString:url];
            if (!u) return;
            [[UIApplication sharedApplication] openURL:u options:@{}
                completionHandler:^(BOOL success) {
                    if (!success) {
                        UIAlertController *error = [UIAlertController
                            alertControllerWithTitle:@"開けるアプリがありません"
                            message:url
                            preferredStyle:UIAlertControllerStyleAlert];
                        [error addAction:[UIAlertAction actionWithTitle:@"OK"
                            style:UIAlertActionStyleDefault handler:nil]];
                        [[self topPresenter] presentViewController:error
                            animated:YES completion:nil];
                    }
                }];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [[self topPresenter] presentViewController:ac animated:YES completion:nil];
}

- (void)handleInputURLString:(NSString *)input {
    NSString *url = [input stringByTrimmingCharactersInSet:
        NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!url.length) return;
    if ([url hasPrefix:@"baccus://start"]) {
        [self welcomeFinished];
        return;
    }
    if ([url isEqualToString:@"home://page"]
        || [url isEqualToString:@"baccus://home"]) { [self openHome]; return; }
    if ([url hasPrefix:@"baccus://"]) return;
    if ([url hasPrefix:@"about:"]) { [self navigateToURLString:url]; return; }
    NSString *action = BCSchemeAction(url);
    if ([action isEqualToString:@"ftp"] || [action isEqualToString:@"gopher"]) {
        BCRemoteVC *vc = [[BCRemoteVC alloc] initWithURLString:url];
        __weak BCOverlay *weak = self;
        vc.onOpenURL = ^(NSString *target) {
            [weak handleInputURLString:target];
        };
        UINavigationController *nav = [[UINavigationController alloc]
            initWithRootViewController:vc];
        nav.modalPresentationStyle = UIModalPresentationPageSheet;
        [[self topPresenter] presentViewController:nav animated:YES completion:nil];
    } else if ([action isEqualToString:@"gateway"]) {
        [self navigateToURLString:BCGatewayUrl(url)];
    } else if ([action isEqualToString:@"external"]) {
        [self confirmExternalURLString:url];
    } else if ([action isEqualToString:@"notice"]) {
        if ([BCSchemeOf(url) isEqualToString:@"urn"]) {
            [self navigateToURLString:
                [[url substringFromIndex:4]
                    stringByReplacingOccurrencesOfString:@":" withString:@" "]];
        } else {
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"ページとして開けません"
                message:url preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:@"OK"
                style:UIAlertActionStyleDefault handler:nil]];
            [[self topPresenter] presentViewController:ac animated:YES completion:nil];
        }
    } else if (![url containsString:@"://"]
               && ([url containsString:@" "] || ![url containsString:@"."])) {
        NSString *template = BCSearchTemplate(BCSearchEngineName());
        NSString *query = [url stringByAddingPercentEncodingWithAllowedCharacters:
            NSCharacterSet.URLQueryAllowedCharacterSet];
        NSString *target = [template containsString:@"%s"]
            ? [template stringByReplacingOccurrencesOfString:@"%s" withString:query]
            : [template stringByAppendingString:query];
        [self navigateToURLString:target];
    } else {
        [self navigateToURLString:url];
    }
}

- (void)pickPdf {
    self.pickerMode = 0;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initWithDocumentTypes:@[@"com.adobe.pdf"] inMode:UIDocumentPickerModeImport];
    picker.delegate = self;
    picker.allowsMultipleSelection = NO;
    [[self topPresenter] presentViewController:picker animated:YES completion:nil];
}

- (void)pickExtension {
    self.pickerMode = 1;
    UIDocumentPickerViewController *picker = [[UIDocumentPickerViewController alloc]
        initWithDocumentTypes:@[@"org.mozilla.xpi-extension", @"org.mozilla.xpi",
            @"public.zip-archive", @"public.data"]
        inMode:UIDocumentPickerModeImport];
    picker.delegate = self;
    picker.allowsMultipleSelection = YES;
    [[self topPresenter] presentViewController:picker animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller
    didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *source = urls.firstObject;
    if (!source) return;
    if (self.pickerMode == 1) {
        for (NSURL *file in urls) {
            NSString *dir = BCDocumentsDir(@"BaccusExtensions");
            NSString *name = file.lastPathComponent.length
                ? file.lastPathComponent : @"extension.xpi";
            NSString *dest = BCUniquePath(dir, name);
            NSError *error = nil;
            if ([[NSFileManager defaultManager] copyItemAtPath:file.path
                    toPath:dest error:&error]) {
                [self installExtensionFile:dest];
            } else {
                [self showAlertTitle:@"拡張機能を追加できませんでした"
                    message:error.localizedDescription ?: name];
            }
        }
        return;
    }
    NSString *dir = BCDocumentsDir(@"BaccusPDF");
    NSString *name = source.lastPathComponent.length
        ? source.lastPathComponent : @"document.pdf";
    NSString *dest = BCUniquePath(dir, name);
    NSError *error = nil;
    if ([[NSFileManager defaultManager] copyItemAtPath:source.path
            toPath:dest error:&error]) {
        [self navigateToURLString:[NSURL fileURLWithPath:dest].absoluteString];
    } else {
        [self showAlertTitle:@"PDFを開けませんでした"
            message:error.localizedDescription ?: name];
    }
}

- (void)showAlertTitle:(NSString *)title message:(NSString *)message {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:title message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault handler:nil]];
    [[self topPresenter] presentViewController:ac animated:YES completion:nil];
}

- (void)installExtensionFile:(NSString *)path {
    NSDictionary *manifest = BCExtensionManifest(path);
    if (!manifest) {
        [self showAlertTitle:@"拡張機能を追加できませんでした"
            message:@"manifest.jsonが見つかりません。拡張機能ファイル（.xpi・.crx・zip）を選んでください。"];
        return;
    }
    NSString *eid = BCExtensionId(manifest, path.lastPathComponent);
    NSString *name = manifest[@"name"];
    if (![name isKindOfClass:[NSString class]] || [name hasPrefix:@"__MSG_"])
        name = eid;
    __weak BCOverlay *weak = self;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        BOOL placed = BCInstallExtensionPackage(path, manifest, eid, YES);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!placed) {
                [weak showAlertTitle:@"拡張機能を追加できませんでした"
                    message:@"プロファイルへ配置できませんでした"];
                return;
            }
            [weak finishInstallExtensionManifest:manifest eid:eid name:name];
        });
    });
}

- (void)finishInstallExtensionManifest:(NSDictionary *)manifest
    eid:(NSString *)eid name:(NSString *)name {
    BCInvalidateExtensionsCache();
    NSDictionary *entry = nil;
    for (NSDictionary *item in BCInstalledExtensions())
        if ([item[@"id"] isEqualToString:eid]) entry = item;
    NSMutableArray *permissions = [NSMutableArray array];
    for (id perm in manifest[@"permissions"] ?: @[])
        if ([perm isKindOfClass:[NSString class]]) [permissions addObject:perm];
    for (id perm in manifest[@"host_permissions"] ?: @[])
        if ([perm isKindOfClass:[NSString class]]) [permissions addObject:perm];
    NSString *optionsPage = manifest[@"options_ui"][@"page"]
        ?: manifest[@"options_page"];
    NSString *popupPage = manifest[@"browser_action"][@"default_popup"]
        ?: manifest[@"action"][@"default_popup"]
        ?: manifest[@"page_action"][@"default_popup"]
        ?: manifest[@"sidebar_action"][@"default_panel"];
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:[NSString stringWithFormat:
            @"Baccusに追加しました: %@", name]
        message:[NSString stringWithFormat:
            [BCEngineRuntime shared].geckoStarted
                ? @"%@（%@）\n有効化しました。%s"
                : @"%@（%@）\n配置しました。次回起動時に有効化します。%s",
            name, eid,
            permissions.count
                ? [[@"\n権限: " stringByAppendingString:
                    [permissions componentsJoinedByString:@", "]] UTF8String]
                : ""]
        preferredStyle:UIAlertControllerStyleAlert];
    if (optionsPage.length && entry) {
        [ac addAction:[UIAlertAction actionWithTitle:@"設定ページを開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [self showExtensionPage:entry kind:@"options"];
            }]];
    } else if (popupPage.length && entry) {
        [ac addAction:[UIAlertAction actionWithTitle:@"開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [self showExtensionPage:entry kind:@"popup"];
            }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleCancel handler:nil]];
    [[self topPresenter] presentViewController:ac animated:YES completion:nil];
}

- (void)showExtensionPage:(NSDictionary *)ext kind:(NSString *)kind {
    NSDictionary *manifest = BCExtensionManifest(ext[@"file"]);
    NSString *page = nil;
    if ([kind isEqualToString:@"options"])
        page = manifest[@"options_ui"][@"page"] ?: manifest[@"options_page"];
    else if ([kind isEqualToString:@"page"])
        page = manifest[@"page_action"][@"default_popup"];
    else if ([kind isEqualToString:@"sidebar"])
        page = manifest[@"sidebar_action"][@"default_panel"];
    else
        page = manifest[@"browser_action"][@"default_popup"]
            ?: manifest[@"action"][@"default_popup"]
            ?: manifest[@"page_action"][@"default_popup"];
    if (!page.length) {
        NSMutableArray *permissions = [NSMutableArray array];
        for (id perm in manifest[@"permissions"] ?: @[])
            if ([perm isKindOfClass:[NSString class]])
                [permissions addObject:perm];
        NSString *error = [[NSUserDefaults standardUserDefaults]
            stringForKey:[@"baccus.ext.error." stringByAppendingString:ext[@"id"]]];
        [self showAlertTitle:ext[@"name"]
            message:[NSString stringWithFormat:@"%@ %@\n%@%@",
                ext[@"id"], ext[@"version"] ?: @"",
                permissions.count
                    ? [@"権限: " stringByAppendingString:
                        [permissions componentsJoinedByString:@", "]]
                    : @"設定ページはありません。",
                error.length
                    ? [@"\nエラー: " stringByAppendingString:error] : @""]];
        return;
    }
    if ([ext[@"legacy"] boolValue]) {
        NSDictionary *manifest2 = manifest;
        __weak BCOverlay *weak = self;
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            BCInstallExtensionPackage(ext[@"file"], manifest2, ext[@"id"],
                [ext[@"active"] boolValue]);
            dispatch_async(dispatch_get_main_queue(), ^{
                [weak presentExtensionPage:ext page:page];
            });
        });
        return;
    }
    [self presentExtensionPage:ext page:page];
}

- (void)presentExtensionPage:(NSDictionary *)ext page:(NSString *)page {
    BCExtensionPageVC *vc = [[BCExtensionPageVC alloc] init];
    vc.ext = ext;
    vc.pagePath = page;
    vc.pageTitle = ext[@"name"];
    UINavigationController *nav = [[UINavigationController alloc]
        initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    [[self topPresenter] presentViewController:nav animated:YES
        completion:nil];
}

- (NSString *)storeKindForAddress:(NSString *)address {
    if ([address containsString:@"addons.mozilla.org"]
        && [address containsString:@"/addon/"]) return @"firefox";
    if (([address containsString:@"chromewebstore.google.com"]
        || [address containsString:@"chrome.google.com/webstore"])
        && [address containsString:@"/detail/"]) return @"chrome";
    if ([address containsString:@"addons.opera.com"]
        && [address containsString:@"/extensions/details/"]) return @"opera";
    if ([address containsString:@"apps.apple.com"]
        && [address containsString:@"/app/"]) return @"safari";
    return nil;
}

- (void)updateStoreButtonForAddress:(NSString *)address {
    self.storeButton.hidden = YES;
}

- (NSString *)storeSlugForAddress:(NSString *)address marker:(NSString *)marker {
    NSRange range = [address rangeOfString:marker];
    if (range.location == NSNotFound) return nil;
    NSString *rest = [address substringFromIndex:range.location + range.length];
    NSCharacterSet *stop = [NSCharacterSet
        characterSetWithCharactersInString:@"/?#"];
    NSRange end = [rest rangeOfCharacterFromSet:stop];
    if (end.location != NSNotFound) rest = [rest substringToIndex:end.location];
    return rest.length ? [rest stringByRemovingPercentEncoding] : nil;
}

- (void)downloadExtensionFromURL:(NSString *)urlString name:(NSString *)name {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) {
        [self showAlertTitle:@"拡張機能を追加できませんでした"
            message:@"ダウンロード先が分かりませんでした"];
        return;
    }
    __weak BCOverlay *weak = self;
    NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
        : [NSURLSession sharedSession];
    NSURLSessionDataTask *task = [session
        dataTaskWithURL:url
        completionHandler:^(NSData *data, NSURLResponse *response,
                            NSError *error) {
            dispatch_async(dispatch_get_main_queue(), ^{
                if (!data.length || error) {
                    [weak showAlertTitle:@"拡張機能を追加できませんでした"
                        message:error.localizedDescription
                            ?: @"ダウンロードできませんでした"];
                    return;
                }
                NSData *payload = data;
                NSInteger zipOffset = BCZipBaseOffset(data);
                if (zipOffset > 0)
                    payload = [data subdataWithRange:NSMakeRange(
                        (NSUInteger)zipOffset,
                        data.length - (NSUInteger)zipOffset)];
                NSString *safeName = [[name
                    stringByReplacingOccurrencesOfString:@"/" withString:@"-"]
                    stringByReplacingOccurrencesOfString:@"\\"
                    withString:@"-"];
                if (!safeName.length) safeName = @"extension";
                NSString *dir = BCDocumentsDir(@"BaccusExtensions");
                NSString *file = [dir stringByAppendingPathComponent:
                    [safeName stringByAppendingString:@".xpi"]];
                if ([payload writeToFile:file atomically:YES]) {
                    [weak installExtensionFile:file];
                } else {
                    [weak showAlertTitle:@"拡張機能を追加できませんでした"
                        message:@"ファイルを保存できませんでした"];
                }
            });
        }];
    [task resume];
}

- (void)handleStoreMessage:(id)body {
    if (![body isKindOfClass:[NSDictionary class]]) return;
    NSString *kind = [body[@"store"] isKindOfClass:[NSString class]]
        ? body[@"store"] : nil;
    NSString *address = [body[@"url"] isKindOfClass:[NSString class]]
        ? body[@"url"] : @"";
    NSString *storeId = [body[@"id"] isKindOfClass:[NSString class]]
        ? body[@"id"] : nil;
    if (!kind) kind = [self storeKindForAddress:address];
    if (!kind) return;
    [self installFromStoreKind:kind address:address storeId:storeId
        title:[body[@"title"] isKindOfClass:[NSString class]]
            ? body[@"title"] : nil];
}

- (void)storeButtonTapped {
    NSString *address = [self currentAddress];
    NSString *kind = [self storeKindForAddress:address];
    if (!kind) return;
    [self installFromStoreKind:kind address:address storeId:nil title:nil];
}

- (void)installFromStoreKind:(NSString *)kind address:(NSString *)address
    storeId:(NSString *)storeId title:(NSString *)title {
    if ([kind isEqualToString:@"firefox"]) {
        NSString *slug = [self storeSlugForAddress:address marker:@"/addon/"]
            ?: storeId;
        if (!slug.length) {
            [self showAlertTitle:@"拡張機能を追加できませんでした"
                message:@"アドオンが特定できません"];
            return;
        }
        NSString *api = [NSString stringWithFormat:
            @"https://addons.mozilla.org/api/v5/addons/addon/%@/",
            [slug stringByAddingPercentEncodingWithAllowedCharacters:
                NSCharacterSet.URLPathAllowedCharacterSet]];
        __weak BCOverlay *weak = self;
        NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
            : [NSURLSession sharedSession];
        NSURLSessionDataTask *task = [session
            dataTaskWithURL:[NSURL URLWithString:api]
            completionHandler:^(NSData *data, NSURLResponse *response,
                                NSError *error) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    id json = data ? [NSJSONSerialization
                        JSONObjectWithData:data options:0 error:nil] : nil;
                    NSString *xpi = json[@"current_version"][@"file"][@"url"];
                    if ([xpi isKindOfClass:[NSString class]] && xpi.length) {
                        [weak downloadExtensionFromURL:xpi name:slug];
                    } else {
                        [weak showAlertTitle:@"拡張機能を追加できませんでした"
                            message:error.localizedDescription
                                ?: @"ダウンロード先が分かりませんでした"];
                    }
                });
            }];
        [task resume];
    } else if ([kind isEqualToString:@"chrome"]) {
        NSRegularExpression *re = [NSRegularExpression
            regularExpressionWithPattern:@"([a-p]{32})(?:[/?#]|$)"
            options:0 error:nil];
        NSTextCheckingResult *match = [re firstMatchInString:address
            options:0 range:NSMakeRange(0, address.length)];
        if (!match && storeId.length == 32) {
            NSString *url = [NSString stringWithFormat:
                @"https://clients2.google.com/service/update2/crx"
                @"?response=redirect&acceptformat=crx2,crx3"
                @"&prodversion=131.0.0.0&x=id%%3D%@%%26installsource%%3Dondemand%%26uc",
                storeId];
            [self downloadExtensionFromURL:url name:storeId];
            return;
        }
        if (!match) {
            [self showAlertTitle:@"拡張機能を追加できませんでした"
                message:@"拡張機能IDが特定できません"];
            return;
        }
        NSString *eid = [address substringWithRange:[match rangeAtIndex:1]];
        NSString *url = [NSString stringWithFormat:
            @"https://clients2.google.com/service/update2/crx"
            @"?response=redirect&acceptformat=crx2,crx3"
            @"&prodversion=131.0.0.0&x=id%%3D%@%%26installsource%%3Dondemand%%26uc",
            eid];
        [self downloadExtensionFromURL:url name:eid];
    } else if ([kind isEqualToString:@"opera"]) {
        NSString *slug = [self storeSlugForAddress:address
            marker:@"/extensions/details/"] ?: storeId;
        if (!slug.length) {
            [self showAlertTitle:@"拡張機能を追加できませんでした"
                message:@"拡張機能が特定できません"];
            return;
        }
        [self downloadExtensionFromURL:[NSString stringWithFormat:
            @"https://addons.opera.com/extensions/download/%@/",
            [slug stringByAddingPercentEncodingWithAllowedCharacters:
                NSCharacterSet.URLPathAllowedCharacterSet]] name:slug];
    } else {
        [self pickExtension];
    }
}

- (void)promptRemoteUrl {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"URLを開く"
        message:@"ftp://、gopher://、ipfs://、tel:、mailto: など"
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"URL";
        field.keyboardType = UIKeyboardTypeDefault;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    __weak BCOverlay *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"開く"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [weak handleInputURLString:ac.textFields.firstObject.text ?: @""];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [[self topPresenter] presentViewController:ac animated:YES completion:nil];
}

- (UIViewController *)topPresenter {
    UIViewController *vc = self.browser;
    while (vc.presentedViewController) vc = vc.presentedViewController;
    return vc;
}

- (void)presentFullscreen:(UIViewController *)vc {
    UINavigationController *nav = [[UINavigationController alloc]
        initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    [[self topPresenter] presentViewController:nav animated:YES completion:nil];
}

- (void)showSettings {
    [self setSidebarOpen:NO animated:YES];
    @try {
        [self presentFullscreen:[[BCSettingsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped]];
    } @catch (NSException *e) {}
}

- (void)showCustom {
    [self setSidebarOpen:NO animated:YES];
    [self presentFullscreen:[[BCCustomVC alloc]
        initWithStyle:UITableViewStyleInsetGrouped]];
}

- (void)showExtensions {
    [self setSidebarOpen:NO animated:YES];
    [self presentFullscreen:[[BCExtensionsVC alloc]
        initWithStyle:UITableViewStyleInsetGrouped]];
}

- (void)showUserscripts {
    [self setSidebarOpen:NO animated:YES];
    [self presentFullscreen:[[BCUserscriptsVC alloc]
        initWithStyle:UITableViewStyleInsetGrouped]];
}

- (void)showTabs {
    [self openSidebarSection:@"tabs"];
}

- (void)showRssTitle:(NSString *)title url:(NSString *)url {
    if (!url.length) return;
    [self presentFullscreen:[[BCRssVC alloc] initWithTitle:title url:url]];
}

- (void)runMyItem:(NSDictionary *)rawItem {
    if (!rawItem) return;
    NSDictionary *item = BCMyResolvedItem(rawItem);
    NSString *itemId = item[@"id"] ?: @"";
    NSArray<NSString *> *sections = @[@"tabs", @"bookmarks", @"history",
        @"extensions", @"downloads", @"my"];
    if ([sections containsObject:itemId]) {
        self.sidebarSection = itemId;
        if (self.sidebarOpen) {
            [self rebuildSidebar];
            [self scrollSidebarToAnchor];
        } else {
            [self setSidebarOpen:YES animated:YES];
        }
        return;
    }
    [self setSidebarOpen:NO animated:YES];
    if ([itemId isEqualToString:@"settings"]) {
        [self showSettings];
    } else if ([itemId isEqualToString:@"site"]) {
        [self handleInputURLString:item[@"url"]];
    } else if ([itemId isEqualToString:@"rss"]) {
        [self showRssTitle:item[@"name"] url:item[@"url"]];
    } else if ([itemId hasPrefix:@"feature:"]) {
        NSDictionary *feature = BCFeatureForKey(
            [itemId substringFromIndex:8]);
        if (feature) [self runFeatureAction:feature];
    } else if ([itemId hasPrefix:@"web:"]) {
        [self runWebAction:[itemId substringFromIndex:4]];
    }
}

- (void)refreshPinnedButton {
    NSArray<NSDictionary *> *items = BCPinnedItems();
    BOOL visible = BCPinnedVisible();
    NSString *iconStyle = BCFeatureStr(@"iconStyle");
    NSArray<NSNumber *> *tags = @[@105, @107, @108, @109];
    for (NSUInteger i = 0; i < tags.count; i++) {
        UIButton *button = [self.bar viewWithTag:tags[i].integerValue];
        if (!button) continue;
        if (!visible || i >= items.count) {
            button.hidden = YES;
            continue;
        }
        button.hidden = NO;
        NSDictionary *item = BCMyResolvedItem(items[i]);
        button.accessibilityLabel = item[@"name"];
        if ([iconStyle isEqualToString:@"文字"]
            || [iconStyle isEqualToString:@"両方"]) {
            NSString *name = item[@"name"] ?: @"";
            [button setTitle:name.length
                ? [[name substringToIndex:1] uppercaseString] : @""
                forState:UIControlStateNormal];
        } else {
            [button setTitle:@"" forState:UIControlStateNormal];
        }
        if ([iconStyle isEqualToString:@"文字"]) {
            [button setImage:nil forState:UIControlStateNormal];
        } else {
            [button setImage:BCItemIcon(item[@"icon"], BCBarIconSize())
                forState:UIControlStateNormal];
        }
        button.tintColor = BCTextC();
    }
}

- (void)pinnedTapped:(UIButton *)sender {
    NSArray<NSNumber *> *tags = @[@105, @107, @108, @109];
    NSUInteger index = [tags indexOfObject:@(sender.tag)];
    NSArray<NSDictionary *> *items = BCPinnedItems();
    if (index != NSNotFound && index < items.count)
        [self runMyItem:items[index]];
}

- (void)pinnedLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    [self setSidebarOpen:NO animated:YES];
    [self presentFullscreen:[[BCPinnedVC alloc]
        initWithStyle:UITableViewStyleInsetGrouped]];
}

- (void)showListKind:(NSString *)kind {
    [self setSidebarOpen:NO animated:YES];
    [self presentFullscreen:[[BCListVC alloc] initWithKind:kind]];
}

- (NSString *)welcomePath {
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *bundle = [NSBundle mainBundle].bundlePath;
    NSArray *candidates = @[
        [bundle stringByAppendingPathComponent:@"welcome/welcome.html"],
        [bundle stringByAppendingPathComponent:@"welcome.html"],
        [[NSBundle mainBundle] pathForResource:@"welcome" ofType:@"html"
            inDirectory:@"welcome"] ?: @"",
    ];
    for (NSString *path in candidates) {
        if (path.length && [fm fileExistsAtPath:path]) return path;
    }
    return nil;
}

- (BOOL)showWelcome {
    [self setSidebarOpen:NO animated:YES];
    UIViewController *presenter = [self topPresenter];
    if (!presenter || !presenter.view.window) return NO;
    BCWelcomeVC *vc = [[BCWelcomeVC alloc] init];
    vc.welcomePath = [self welcomePath];
    vc.modalPresentationStyle = UIModalPresentationFullScreen;
    @try {
        [presenter presentViewController:vc animated:YES completion:nil];
        return YES;
    } @catch (NSException *e) {
        return NO;
    }
}

- (void)showWelcomeIfFirstLaunch {
    static BOOL attempted = NO;
    if (attempted) return;
    attempted = YES;
    NSString *marker = [BCAppDocumentsDir()
        stringByAppendingPathComponent:@".baccus-welcome-shown"];
    if ([[NSFileManager defaultManager] fileExistsAtPath:marker]) return;
    __weak BCOverlay *weak = self;
    __block int tries = 0;
    __block void (^attempt)(void) = nil;
    attempt = ^{
        tries++;
        if ([weak showWelcome]) {
            [@"" writeToFile:marker atomically:YES
                encoding:NSUTF8StringEncoding error:nil];
            attempt = nil;
            return;
        }
        if (tries < 12) {
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                (int64_t)(1.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), attempt);
        } else {
            attempt = nil;
        }
    };
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(2.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), attempt);
}

- (void)openHome {
    [self.browser loadURLString:@"home://page"];
    [self refresh];
}

- (void)welcomeFinished {
    [self setSidebarOpen:NO animated:NO];
    [self openHome];
}

- (void)selectTabEntry:(NSDictionary *)tab {
    [self.browser selectTabAtIndex:[tab[@"index"] integerValue]];
    [self refresh];
}

- (void)closeTabEntry:(NSDictionary *)tab {
    [self.browser closeTabAtIndex:[tab[@"index"] integerValue]];
    [self refresh];
}

- (BOOL)tabEntrySuspended:(NSDictionary *)tab {
    return [tab[@"suspended"] boolValue];
}

- (void)suspendTabEntry:(NSDictionary *)tab {
    [self.browser suspendTabAtIndex:[tab[@"index"] integerValue]];
    [self refresh];
}

- (NSString *)currentAddress {
    return [self.browser currentURLString] ?: @"";
}

- (void)runUserscriptsForAddress:(NSString *)address manual:(BOOL)manual {
    if (![address hasPrefix:@"http://"] && ![address hasPrefix:@"https://"])
        return;
    BCEngineSession *session = [self.browser currentSession];
    if (!session) return;
    NSMutableString *combined = [NSMutableString string];
    for (NSString *file in BCUserscriptFiles()) {
        if (!manual && !BCUserscriptOn(file)) continue;
        NSString *code = [NSString stringWithContentsOfFile:BCUserscriptPath(file)
            encoding:NSUTF8StringEncoding error:nil];
        if (!code.length) continue;
        BOOL match = manual;
        if (!match) {
            for (NSString *pattern in BCUserscriptMatches(code)) {
                if (BCMatchPattern(pattern, address)) { match = YES; break; }
            }
        }
        if (!match) continue;
        [combined appendFormat:@"try{%@}catch(e){}\n", code];
    }
    if (!combined.length) return;
    [session evaluateJavaScript:combined completion:nil];
}

- (void)applyStyle {
    if (!self.bar) return;
    BCApplyPhotoBackground(self.browser.view);
    BCApplyPhotoBackground(self.sidebar);
    UIColor *panel = [BCPanelC() colorWithAlphaComponent:
        BCPhotoThemeOn() ? MIN(BCBarOpacity(), 0.82) : BCBarOpacity()];
    if (self.pwaThemeColor.length
        && ([BCFeatureStr(@"pwa12") isEqualToString:@"テーマ"]
            || [BCFeatureStr(@"pwa12") isEqualToString:@"すべて"]))
        panel = [BCHex([self.pwaThemeColor
            stringByReplacingOccurrencesOfString:@"#" withString:@""])
            colorWithAlphaComponent:BCBarOpacity()];
    if (BCHighContrast()) panel = [UIColor whiteColor];
    self.bar.backgroundColor = panel;
    double cornerFeature = BCFeatureNum(@"cornerRadius", 16);
    NSString *barShape = BCStr(@"baccus.style.shape", @"丸");
    if ([barShape isEqualToString:@"四角"])
        self.bar.layer.cornerRadius = 4;
    else if ([barShape isEqualToString:@"ピル"])
        self.bar.layer.cornerRadius = BCBarHeight() / 2;
    else if ([barShape isEqualToString:@"直角"])
        self.bar.layer.cornerRadius = 0;
    else
        self.bar.layer.cornerRadius = BCGet(@"cornerRadius")
            ? MIN(34, MAX(0, cornerFeature)) : BCBarRadius();
    double borderFeature = BCFeatureNum(@"borderWidth", 2);
    self.bar.layer.borderWidth = BCBarBorder()
        ? MIN(4, MAX(0, BCNum(@"baccus.style.borderWidth",
            BCGet(@"borderWidth") ? borderFeature / 2 : 0.5)))
        : 0;
    double shadow = BCNum(@"baccus.style.shadow",
        BCGet(@"shadowStrength") ? BCFeatureNum(@"shadowStrength", 5) : 0);
    BOOL shadowOn = shadow > 0;
    self.bar.layer.shadowColor = BCAccentC().CGColor;
    self.bar.layer.shadowOpacity = shadowOn
        ? (float)MIN(0.6, shadow / 20.0) : 0;
    self.bar.layer.shadowRadius = shadowOn ? (CGFloat)shadow : 0;
    self.bar.layer.shadowOffset = shadowOn ? CGSizeMake(0, 2) : CGSizeZero;
    self.bar.layer.borderColor = [BCMutedC() colorWithAlphaComponent:0.35].CGColor;
    self.bar.clipsToBounds = !shadowOn;
    NSDictionary *symbols = @{@100: @"sidebar.left", @101: @"chevron.left",
        @102: @"chevron.right", @103: @"arrow.clockwise",
        @104: @"square.on.square"};
    for (UIView *sub in self.bar.subviews) {
        if ([sub isKindOfClass:[UIButton class]]) {
            [(UIButton *)sub setTintColor:BCButtonC()];
            NSString *symbol = symbols[@(sub.tag)];
            UIImage *image = symbol ? BCIcon(symbol, BCBarIconSize()) : nil;
            if (image) [(UIButton *)sub setImage:image
                forState:UIControlStateNormal];
        }
    }
    double uiFont = BCFeatureNum(@"uiFontSize", 17);
    self.addressField.font = [UIFont systemFontOfSize:
        BCGet(@"uiFontSize") ? MIN(20, MAX(12, uiFont - 2)) : 15
        weight:BCFeatureOn(@"domainHighlight")
            ? UIFontWeightSemibold : UIFontWeightRegular];
    NSString *iconStyle = BCFeatureStr(@"iconStyle");
    NSDictionary *iconTitles = @{@100: @"≡", @101: @"‹", @102: @"›",
        @103: @"↻", @104: @"▦"};
    for (UIView *sub in self.bar.subviews) {
        if (![sub isKindOfClass:[UIButton class]] || sub.tag == 105
            || sub.tag == 107 || sub.tag == 108 || sub.tag == 109) continue;
        UIButton *button = (UIButton *)sub;
        if ([iconStyle isEqualToString:@"文字"]
            || [iconStyle isEqualToString:@"両方"])
            [button setTitle:iconTitles[@(button.tag)] ?: @""
                forState:UIControlStateNormal];
        else
            [button setTitle:@"" forState:UIControlStateNormal];
        if ([iconStyle isEqualToString:@"文字"])
            [button setImage:nil forState:UIControlStateNormal];
    }
    self.addressField.textColor = BCHighContrast()
        ? [UIColor blackColor] : BCTextC();
    self.addressField.tintColor = BCAccentC();
    self.addressField.backgroundColor = [UIColor clearColor];
    self.addressField.layer.cornerRadius = 0;
    self.addressField.layer.borderWidth = 0;
    self.sidebar.backgroundColor = BCPhotoThemeOn()
        ? [BCBgC() colorWithAlphaComponent:0.72] : BCBgC();
    self.sidebar.layer.cornerRadius =
        MIN(32, MAX(0, BCNum(@"baccus.sidebar.radius", 0)));
    self.sidebar.clipsToBounds = self.sidebar.layer.cornerRadius > 0;
    double sidebarAlpha = BCNum(@"baccus.sidebar.opacity",
        BCFeatureNum(@"side18", 100)) / 100.0;
    self.sidebar.alpha = MIN(1.0, MAX(0.3, sidebarAlpha));
    if (self.findBar) {
        self.findBar.backgroundColor = BCPanelC();
        self.findBar.layer.borderColor =
            [BCMutedC() colorWithAlphaComponent:0.35].CGColor;
        self.findField.textColor = BCTextC();
        self.findCount.textColor = BCMutedC();
    }
    if (BCFeatureOn(@"bookmarkBar")) {
        if (!self.bookmarkBar) {
            self.bookmarkBar = [[UIScrollView alloc] init];
            self.bookmarkBar.backgroundColor =
                [BCPanelC() colorWithAlphaComponent:0.94];
            self.bookmarkBar.layer.cornerRadius = 14;
            [(UIScrollView *)self.bookmarkBar setShowsHorizontalScrollIndicator:NO];
            [self.browser.view addSubview:self.bookmarkBar];
        }
        for (UIView *sub in [self.bookmarkBar.subviews copy])
            [sub removeFromSuperview];
        CGFloat x = 8;
        for (NSDictionary *entry in BCPlacesEntries(@"bookmarks", @"")) {
            UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
            NSString *label = entry[@"title"] ?: entry[@"url"] ?: @"";
            if (label.length > 18) label = [label substringToIndex:18];
            [b setTitle:label forState:UIControlStateNormal];
            b.titleLabel.font = [UIFont systemFontOfSize:13];
            [b setTitleColor:BCTextC() forState:UIControlStateNormal];
            b.accessibilityIdentifier = entry[@"url"];
            [b addTarget:self action:@selector(bookmarkBarTapped:)
                forControlEvents:UIControlEventTouchUpInside];
            [b sizeToFit];
            b.frame = CGRectMake(x, 4, b.frame.size.width + 16, 28);
            [(UIScrollView *)self.bookmarkBar addSubview:b];
            x += b.frame.size.width + 4;
        }
        [(UIScrollView *)self.bookmarkBar setContentSize:
            CGSizeMake(x + 8, 36)];
        self.bookmarkBar.hidden = NO;
    } else if (self.bookmarkBar) {
        self.bookmarkBar.hidden = YES;
    }
    NSString *statusMode = BCFeatureStr(@"panel19");
    if ([statusMode isEqualToString:@"時計表示"]
        || [statusMode isEqualToString:@"ステータスバー表示"]
        || BCFeatureOn(@"memoryMeter")) {
        if (!self.statusLabel) {
            self.statusLabel = [[UILabel alloc] init];
            self.statusLabel.font = [UIFont systemFontOfSize:11
                weight:UIFontWeightSemibold];
            self.statusLabel.textAlignment = NSTextAlignmentCenter;
            self.statusLabel.backgroundColor =
                [BCPanelC() colorWithAlphaComponent:0.9];
            self.statusLabel.layer.cornerRadius = 10;
            self.statusLabel.clipsToBounds = YES;
            [self.browser.view addSubview:self.statusLabel];
        }
        NSMutableArray *parts = [NSMutableArray array];
        if ([statusMode isEqualToString:@"時計表示"]
            || [statusMode isEqualToString:@"ステータスバー表示"])
            [parts addObject:[NSDateFormatter
                localizedStringFromDate:[NSDate date]
                dateStyle:NSDateFormatterNoStyle
                timeStyle:NSDateFormatterShortStyle]];
        if (BCFeatureOn(@"memoryMeter")) {
            mach_task_basic_info_data_t info;
            mach_msg_type_number_t count = MACH_TASK_BASIC_INFO_COUNT;
            if (task_info(mach_task_self(), MACH_TASK_BASIC_INFO,
                    (task_info_t)&info, &count) == KERN_SUCCESS)
                [parts addObject:[NSString stringWithFormat:@"%.0f MB",
                    info.resident_size / 1048576.0]];
        }
        self.statusLabel.text = [parts componentsJoinedByString:@" ・ "];
        self.statusLabel.textColor = BCTextC();
        self.statusLabel.hidden = NO;
    } else if (self.statusLabel) {
        self.statusLabel.hidden = YES;
    }
    if ([statusMode isEqualToString:@"ステータスバー非表示"]
        || [statusMode isEqualToString:@"ホームインジケーター非表示"])
        [UIApplication sharedApplication].idleTimerDisabled = NO;
    if (self.sidebarOpen) [self rebuildSidebar];
    [self refreshPinnedButton];
    [self layoutOverlay];
}

- (void)bookmarkBarTapped:(UIButton *)sender {
    if (sender.accessibilityIdentifier.length)
        [self handleInputURLString:sender.accessibilityIdentifier];
}
- (void)layoutOverlay {
    UIView *host = self.browser.view;
    if (!host || !self.bar) return;
    CGRect bounds = host.bounds;
    if (bounds.size.width < 120 || bounds.size.height < 120) return;
    if (self.splitPanel) [self layoutSplit];
    CGFloat height = BCBarHeight();
    CGFloat margin = BCBarMargin();
    CGFloat width = MAX(160, (bounds.size.width - margin * 2)
        * MIN(1.0, MAX(0.5, BCNum(@"baccus.style.width", 100) / 100.0)));
    CGFloat x = (bounds.size.width - width) / 2;
    CGFloat safePad = (CGFloat)MIN(24, MAX(0,
        BCFeatureNum(@"safeAreaPadding", 0)));
    BOOL hideBars = BCFeatureOn(@"fullscreen") || self.pwaStandalone
        || self.barsHiddenByScroll;
    self.bar.hidden = hideBars
        || !BCBoolDefault(@"bottomTabBar", YES);
    if (self.bookmarkBar && !self.bookmarkBar.hidden)
        self.bookmarkBar.hidden = hideBars;
    CGFloat y;
    if (BCBarOnTop()) {
        y = host.safeAreaInsets.top + margin + safePad;
    } else {
        y = bounds.size.height - host.safeAreaInsets.bottom - height - margin
            - safePad - self.keyboardHeight;
    }
    y = MAX(0, MIN(y, bounds.size.height - height));
    CGRect barFrame = CGRectMake(x, y, width, height);
    if (!CGRectEqualToRect(self.bar.frame, barFrame)) self.bar.frame = barFrame;
    if (self.progressBar) {
        BCEngineSession *session = [self.browser currentSession];
        double progress = session ? session.progress : 0;
        BOOL loading = session.loading && progress < 1;
        self.progressBar.hidden = !loading;
        if (loading) {
            self.progressBar.frame = CGRectMake(0,
                BCBarOnTop() ? 0 : height - 2,
                width * MAX(0.05, progress), 2);
            [self.bar bringSubviewToFront:self.progressBar];
        }
    }
    CGFloat btn = MIN(44, MAX(32, height - 6));
    CGFloat btnY = (height - btn) / 2;
    BOOL showTabs = BCToolbarTabsButtonOn();
    BOOL narrow = width < 300;
    BCEngineSession *navSession = [self.browser currentSession];
    NSMutableArray<NSNumber *> *leftTags = [NSMutableArray arrayWithObject:@100];
    if (!narrow) {
        [leftTags addObject:@101];
        if (navSession.canGoForward) [leftTags addObject:@102];
    }
    [self.bar viewWithTag:101].alpha = navSession.canGoBack ? 1 : 0.3;
    CGFloat bx = 4;
    for (NSNumber *tag in leftTags) {
        UIView *v = [self.bar viewWithTag:tag.integerValue];
        v.hidden = NO;
        BCSetFrameIfNeeded(v, CGRectMake(bx, btnY, btn, btn));
        bx += btn;
    }
    if (![leftTags containsObject:@101]) [self.bar viewWithTag:101].hidden = YES;
    if (![leftTags containsObject:@102]) [self.bar viewWithTag:102].hidden = YES;
    NSUInteger pinnedCount = BCPinnedVisible()
        ? MIN((NSUInteger)4, BCPinnedItems().count) : 0;
    NSArray<NSNumber *> *pinnedTags = @[@105, @107, @108, @109];
    CGFloat rightEdge = width - 4;
    for (NSUInteger i = 0; i < pinnedTags.count; i++) {
        UIView *pinned = [self.bar viewWithTag:pinnedTags[i].integerValue];
        if (!pinned) continue;
        if (i < pinnedCount) {
            pinned.hidden = NO;
            BCSetFrameIfNeeded(pinned, CGRectMake(
                width - 4 - btn * (pinnedCount - i), btnY, btn, btn));
        } else {
            pinned.hidden = YES;
        }
    }
    rightEdge = width - 4 - btn * pinnedCount;
    UIView *tabs = [self.bar viewWithTag:104];
    if (showTabs && !narrow) {
        tabs.hidden = NO;
        BCSetFrameIfNeeded(tabs,
            CGRectMake(rightEdge - btn, btnY, btn, btn));
        rightEdge -= btn;
    } else {
        tabs.hidden = YES;
    }
    CGFloat fieldHeight = MAX(28, height - 12);
    CGFloat fieldX = bx + 2;
    CGFloat fieldWidth = MAX(0, rightEdge - fieldX - 4);
    BCSetFrameIfNeeded(self.addressField, CGRectMake(fieldX,
        (height - fieldHeight) / 2, MAX(0, fieldWidth - 30), fieldHeight));
    UIView *reload = [self.bar viewWithTag:103];
    reload.hidden = NO;
    BCSetFrameIfNeeded(reload, CGRectMake(fieldX + fieldWidth - 30,
        (height - 30) / 2, 30, 30));
    if (self.findBar && !self.findBar.hidden) {
        CGFloat findY = BCBarOnTop()
            ? host.safeAreaInsets.top + margin + height + 6
            : bounds.size.height - host.safeAreaInsets.bottom
                - margin - height - 50 - self.keyboardHeight;
        BCSetFrameIfNeeded(self.findBar,
            CGRectMake(10, findY, bounds.size.width - 20, 44));
    }
    if (!CGRectEqualToRect(self.dim.frame, bounds)) self.dim.frame = bounds;
    if (self.bookmarkBar && BCFeatureOn(@"bookmarkBar")
        && !hideBars) {
        self.bookmarkBar.hidden = NO;
        CGFloat bookmarkY = BCBarOnTop()
            ? y + height + 6 : y - 42;
        self.bookmarkBar.frame = CGRectMake(margin, bookmarkY,
            bounds.size.width - margin * 2, 36);
        if (!self.sidebarOpen) [host bringSubviewToFront:self.bookmarkBar];
    }
    if (self.statusLabel && !self.statusLabel.hidden) {
        self.statusLabel.frame = CGRectMake(
            (bounds.size.width - 150) / 2,
            host.safeAreaInsets.top + 4, 150, 20);
        if (!self.sidebarOpen) [host bringSubviewToFront:self.statusLabel];
    }
    double storedWidth = BCNum(@"baccus.sidebar.width", 0);
    CGFloat panelW = storedWidth > 0
        ? MIN(380, MAX(240, storedWidth))
        : MIN(340, MAX(260, 260 + (BCFeatureNum(@"panel03", 72) - 72)));
    panelW = MIN(panelW, bounds.size.width * 0.94);
    BOOL sidebarRight = [BCFeatureStr(@"panel02") isEqualToString:@"右"]
        || [BCFeatureStr(@"handedness") isEqualToString:@"左利き"]
        || [BCFeatureStr(@"handedness") isEqualToString:@"片手左寄せ"];
    CGFloat panelX = self.sidebarOpen
        ? (sidebarRight ? bounds.size.width - panelW : 0)
        : (sidebarRight ? bounds.size.width + 24 : -panelW - 24);
    CGFloat sidebarHeight = self.keyboardHeight > 0
        ? MAX(0, bounds.size.height - host.safeAreaInsets.bottom
            - self.keyboardHeight
            - (BCBarOnTop() ? 0 : height + margin))
        : bounds.size.height;
    CGRect sidebarFrame = CGRectMake(panelX, 0, panelW, sidebarHeight);
    if (!CGRectEqualToRect(self.sidebar.frame, sidebarFrame))
        self.sidebar.frame = sidebarFrame;
    UIScrollView *scroll = [self.sidebar viewWithTag:200];
    CGRect scrollFrame = CGRectMake(0, host.safeAreaInsets.top + 8, panelW,
        MAX(0, sidebarHeight - host.safeAreaInsets.top - 16
            - (self.keyboardHeight > 0 ? 0 : host.safeAreaInsets.bottom)));
    if (!CGRectEqualToRect(scroll.frame, scrollFrame))
        scroll.frame = scrollFrame;
    if (self.sidebarOpen && self.sidebar.superview == host
        && !self.sidebar.hidden) {
        if (self.dim.superview == host)
            [host bringSubviewToFront:self.dim];
        [host bringSubviewToFront:self.sidebar];
    } else {
        if (self.dim.superview == host
            && host.subviews.lastObject != self.dim
            && host.subviews.lastObject != self.bar
            && host.subviews.lastObject != self.sidebar)
            [host bringSubviewToFront:self.dim];
        if (self.bar.superview == host
            && host.subviews.lastObject != self.bar)
            [host bringSubviewToFront:self.bar];
    }
    for (UIView *sub in host.subviews)
        if (sub.tag == 9940 && !sub.hidden)
            [host bringSubviewToFront:sub];
}

- (void)refresh {
    if (!self.browser || !self.bar) return;
    BOOL showBar = BCBoolDefault(@"bottomTabBar", YES);
    self.bar.hidden = !showBar || BCFeatureOn(@"fullscreen")
        || self.pwaStandalone || self.barsHiddenByScroll;
    NSString *text = [self currentAddress];
    BOOL home = [text isEqualToString:@"home://page"];
    if (!self.addressField.isFirstResponder) {
        NSString *display = @"";
        if (!home && text.length
            && ![text isEqualToString:@"about:blank"]
            && ![text hasPrefix:@"moz-extension://"]) {
            NSURL *url = [NSURL URLWithString:text];
            display = url.host.length
                ? (url.port ? [NSString stringWithFormat:@"%@:%@",
                        url.host, url.port] : url.host)
                : text;
        }
        if (![self.addressField.text isEqualToString:display])
            self.addressField.text = display;
    }
    self.lastAddress = text;
    UIButton *tabsButton = [self.bar viewWithTag:104];
    UILabel *badge = [tabsButton viewWithTag:106];
    badge.text = [NSString stringWithFormat:@"%lu",
        (unsigned long)[self.browser tabEntries].count];
    badge.hidden = tabsButton.hidden || !BCFeatureOn(@"tabCountBadge");
    [self updateStoreButtonForAddress:home ? @"" : text];
    [self layoutOverlay];
}

- (void)focusAddress {
    NSString *text = [self currentAddress];
    self.addressField.text = [text isEqualToString:@"home://page"] ? @"" : text;
    [self.addressField becomeFirstResponder];
    [self.addressField selectAll:nil];
}

- (BOOL)textFieldShouldBeginEditing:(UITextField *)textField {
    if (textField == self.findField) return YES;
    textField.textAlignment = NSTextAlignmentLeft;
    NSString *text = [self currentAddress];
    textField.text = [text isEqualToString:@"home://page"] ? @"" : text;
    dispatch_async(dispatch_get_main_queue(), ^{
        [textField selectAll:nil];
    });
    return YES;
}

- (BOOL)textFieldShouldReturn:(UITextField *)textField {
    if ([textField.accessibilityIdentifier isEqualToString:@"splitAddress"]) {
        NSString *input = textField.text ?: @"";
        [textField resignFirstResponder];
        if (input.length) {
            NSString *url = [input containsString:@"://"]
                ? input : [@"https://" stringByAppendingString:input];
            UIView *panel = textField.superview;
            NSUInteger idx = [self.splitExtraPanels indexOfObject:panel];
            BCEngineSession *session = idx == NSNotFound
                ? self.splitSession : self.splitExtraSessions[idx];
            [session loadURLString:url];
        }
        return YES;
    }
    if (textField == self.findField) {
        [self runFindForward:YES];
        return YES;
    }
    NSString *input = textField.text;
    [textField resignFirstResponder];
    if (input.length) [self handleInputURLString:input];
    else [self refresh];
    return YES;
}

- (void)textFieldDidEndEditing:(UITextField *)textField {
    if (textField != self.findField
        && ![textField.accessibilityIdentifier isEqualToString:@"splitAddress"]) {
        textField.textAlignment = NSTextAlignmentCenter;
        [self refresh];
    }
}

- (void)syncDim {
    UIView *host = self.browser.view;
    BOOL needed = self.sidebarOpen;
    if (needed) {
        if (self.dim.superview != host) [host addSubview:self.dim];
        self.dim.hidden = NO;
        self.dim.alpha = 1;
    } else {
        [self.dim removeFromSuperview];
    }
}

- (void)scrollSidebarToAnchor {
    UIScrollView *scroll = [self.sidebar viewWithTag:200];
    if (!scroll) return;
    if (![self.sidebarSection isEqualToString:@"tabs"]) {
        scroll.contentOffset = CGPointZero;
        return;
    }
    CGFloat maxOffset = MAX(0,
        scroll.contentSize.height - scroll.bounds.size.height);
    scroll.contentOffset = CGPointMake(0, BCBarOnTop() ? 0 : maxOffset);
}

- (void)setSidebarOpen:(BOOL)open animated:(BOOL)animated {
    self.sidebarOpen = open;
    if (open) {
        if (self.sidebar.superview != self.browser.view)
            [self.browser.view addSubview:self.sidebar];
        self.sidebar.hidden = NO;
        [self layoutOverlay];
        [self rebuildSidebar];
        [self scrollSidebarToAnchor];
    }
    [self syncDim];
    void (^block)(void) = ^{ [self layoutOverlay]; };
    void (^done)(BOOL) = ^(BOOL finished) {
        if (!self.sidebarOpen) self.sidebar.hidden = YES;
        else [self scrollSidebarToAnchor];
    };
    if (animated) [UIView animateWithDuration:0.26 animations:block completion:done];
    else { block(); done(YES); }
}

- (void)sidebarTapped {
    if (self.sidebarOpen) [self setSidebarOpen:NO animated:YES];
    else [self openSidebarSection:self.sidebarSection ?: @"tabs"];
}
- (void)backTapped { [self callBrowser:@"goBackKeyCommand:"]; }
- (void)forwardTapped { [self callBrowser:@"goForwardKeyCommand:"]; }
- (void)addressTapped { [self focusAddress]; }
- (void)tabsTapped { [self openSidebarSection:@"tabs"]; }
- (void)dimTapped {
    [self.addressField resignFirstResponder];
    [self.findField resignFirstResponder];
    [self setSidebarOpen:NO animated:YES];
}
- (void)outsideTapped {
    [self.addressField resignFirstResponder];
    [self.findField resignFirstResponder];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr
    shouldReceiveTouch:(UITouch *)touch {
    if (gr != self.outsideTap) return YES;
    if (!self.addressField.isFirstResponder
        && !self.findField.isFirstResponder) return NO;
    for (UIView *view = touch.view; view; view = view.superview) {
        if (view == self.bar || view == self.findBar
            || view == self.sidebar) return NO;
    }
    return YES;
}
- (void)reloadTapped { [self.browser reloadPage]; }
- (void)tabsLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state == UIGestureRecognizerStateBegan) [self.browser newTab];
}
- (void)runGestureAction:(NSString *)action {
    if ([action isEqualToString:@"back"]) [self.browser goBack];
    else if ([action isEqualToString:@"forward"]) [self.browser goForward];
    else if ([action isEqualToString:@"sidebar"])
        [self setSidebarOpen:!self.sidebarOpen animated:YES];
    else if ([action isEqualToString:@"tabs"]) [self showTabs];
    else if ([action isEqualToString:@"newTab"]) [self.browser newTab];
    else if ([action isEqualToString:@"closeTab"])
        [self.browser closeCurrentTab];
    else if ([action isEqualToString:@"reload"]) [self.browser reloadPage];
    else if ([action isEqualToString:@"settings"]) [self showSettings];
    else if ([action hasPrefix:@"feature:"]) {
        NSDictionary *f = BCFeatureForKey([action substringFromIndex:8]);
        if (f) [self runFeatureAction:f];
    }
}
- (void)edgeGesture:(UIScreenEdgePanGestureRecognizer *)gr
    zone:(NSString *)zone dir:(NSString *)dir {
    if (gr.state != UIGestureRecognizerStateEnded) return;
    CGPoint t = [gr translationInView:gr.view];
    if (fabs(t.x) < 24 && fabs(t.y) < 24) return;
    CGPoint loc = [gr locationInView:gr.view];
    CGSize size = gr.view.bounds.size;
    NSString *sub = zone;
    if ([zone isEqualToString:@"left"] || [zone isEqualToString:@"right"])
        sub = [zone stringByAppendingString:
            loc.y < size.height / 2 ? @"Upper" : @"Lower"];
    else if ([zone isEqualToString:@"top"]
        || [zone isEqualToString:@"bottom"])
        sub = [zone stringByAppendingString:
            loc.x < size.width / 2 ? @"Left" : @"Right"];
    NSString *action = BCGestureStored(sub, dir);
    if (![action isEqualToString:@"none"]) {
        [self runGestureAction:action];
        if (BCFeatureOn(@"gestureVibration")) BCHaptic();
    }
}
- (void)rightEdgePan:(UIScreenEdgePanGestureRecognizer *)gr {
    [self edgeGesture:gr zone:@"right" dir:@"left"];
}
- (void)topEdgePan:(UIScreenEdgePanGestureRecognizer *)gr {
    [self edgeGesture:gr zone:@"top" dir:@"down"];
}
- (void)bottomEdgePan:(UIScreenEdgePanGestureRecognizer *)gr {
    [self edgeGesture:gr zone:@"bottom" dir:@"up"];
}
- (void)centerPan:(UIPanGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateEnded) return;
    CGPoint t = [gr translationInView:gr.view];
    if (fabs(t.x) < 40 && fabs(t.y) < 40) return;
    NSString *dir = fabs(t.x) > fabs(t.y)
        ? (t.x > 0 ? @"right" : @"left")
        : (t.y > 0 ? @"down" : @"up");
    NSString *action = BCGestureStored(@"center", dir);
    if (![action isEqualToString:@"none"]) {
        [self runGestureAction:action];
        if (BCFeatureOn(@"gestureVibration")) BCHaptic();
    }
}

- (void)buildFindBarOn:(UIView *)host {
    if (self.findBar) return;
    self.findBar = [[UIView alloc] init];
    self.findBar.backgroundColor = BCPanelC();
    self.findBar.layer.cornerRadius = 22;
    self.findBar.layer.borderWidth = 0.5;
    self.findBar.layer.borderColor =
        [BCMutedC() colorWithAlphaComponent:0.35].CGColor;
    self.findBar.hidden = YES;
    self.findField = [[UITextField alloc] init];
    self.findField.font = [UIFont systemFontOfSize:15];
    self.findField.textColor = BCTextC();
    self.findField.returnKeyType = UIReturnKeySearch;
    self.findField.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.findField.autocorrectionType = UITextAutocorrectionTypeNo;
    self.findField.delegate = self;
    [self.findBar addSubview:self.findField];
    self.findCount = [[UILabel alloc] init];
    self.findCount.font = [UIFont systemFontOfSize:13];
    self.findCount.textColor = BCMutedC();
    self.findCount.textAlignment = NSTextAlignmentRight;
    [self.findBar addSubview:self.findCount];
    NSArray *buttons = @[
        @[@"chevron.up", @"findPrevTapped"],
        @[@"chevron.down", @"findNextTapped"],
        @[@"xmark", @"findCloseTapped"],
    ];
    for (NSUInteger i = 0; i < buttons.count; i++) {
        UIButton *b = BCIconButton(buttons[i][0], self,
            NSSelectorFromString(buttons[i][1]));
        b.tag = 300 + (NSInteger)i;
        [self.findBar addSubview:b];
    }
    [host addSubview:self.findBar];
}

- (void)layoutFindBar {
    if (!self.findBar) return;
    CGFloat width = self.findBar.bounds.size.width;
    self.findField.frame = CGRectMake(12, 0, MAX(0, width - 12 - 150), 44);
    self.findCount.frame = CGRectMake(width - 150, 0, 42, 44);
    for (NSInteger i = 0; i < 3; i++) {
        UIView *b = [self.findBar viewWithTag:300 + i];
        b.frame = CGRectMake(width - 108 + i * 36, 4, 36, 36);
    }
}

- (void)openFind {
    [self buildFindBarOn:self.browser.view];
    self.findBar.hidden = NO;
    [self.browser.view bringSubviewToFront:self.findBar];
    [self layoutOverlay];
    [self layoutFindBar];
    [self.findField becomeFirstResponder];
}

- (void)closeFind {
    self.findBar.hidden = YES;
    [self.findField resignFirstResponder];
    [[self.browser currentSession] clearFind];
}

- (void)runFindForward:(BOOL)forward {
    NSString *query = self.findField.text ?: @"";
    if (!query.length) return;
    __weak BCOverlay *weak = self;
    [[self.browser currentSession] findInPage:query forward:forward
        completion:^(NSInteger count, BOOL found) {
            weak.findCount.text = count > 0
                ? [NSString stringWithFormat:@"%ld件", (long)count] : @"0件";
        }];
}

- (void)findPrevTapped { [self runFindForward:NO]; }
- (void)findNextTapped { [self runFindForward:YES]; }
- (void)findCloseTapped { [self closeFind]; }

- (UIButton *)sidebarRowTitle:(NSString *)title detail:(NSString *)detail
    icon:(NSString *)icon action:(NSString *)action width:(CGFloat)width {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.frame = CGRectMake(0, 0, width, detail.length ? 52 : 44);
    b.accessibilityIdentifier = action;
    [b addTarget:self action:@selector(sidebarRowTapped:)
        forControlEvents:UIControlEventTouchUpInside];
    CGFloat textX = 16;
    if (icon.length) {
        UIImageView *iv = [[UIImageView alloc]
            initWithFrame:CGRectMake(16, (b.frame.size.height - 26) / 2, 26, 26)];
        iv.image = BCItemIcon(icon, 22);
        iv.tintColor = BCAccentC();
        iv.contentMode = UIViewContentModeCenter;
        iv.userInteractionEnabled = NO;
        [b addSubview:iv];
        textX = 54;
    }
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectMake(textX,
        detail.length ? 7 : 12, width - textX - 28, 20)];
    label.text = title;
    label.textColor = BCTextC();
    label.font = [UIFont systemFontOfSize:15];
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    label.userInteractionEnabled = NO;
    [b addSubview:label];
    if (detail.length) {
        UILabel *sub = [[UILabel alloc] initWithFrame:CGRectMake(textX, 28,
            width - textX - 28, 16)];
        sub.text = detail;
        sub.textColor = BCMutedC();
        sub.font = [UIFont systemFontOfSize:12];
        sub.lineBreakMode = NSLineBreakByTruncatingMiddle;
        sub.userInteractionEnabled = NO;
        [b addSubview:sub];
    }
    UIImageView *chevron = [[UIImageView alloc]
        initWithFrame:CGRectMake(width - 24, (b.frame.size.height - 14) / 2, 14, 14)];
    chevron.image = BCIcon(@"chevron.right", 12);
    chevron.tintColor = BCMutedC();
    chevron.contentMode = UIViewContentModeCenter;
    chevron.userInteractionEnabled = NO;
    [b addSubview:chevron];
    return b;
}

- (UIView *)sidebarCardRows:(NSArray<UIButton *> *)rows width:(CGFloat)width {
    CGFloat total = 0;
    for (UIButton *row in rows) total += row.frame.size.height;
    if (rows.count > 1) total += (rows.count - 1) * 0.5;
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, total)];
    card.backgroundColor = BCPanelC();
    card.layer.cornerRadius = 12;
    card.clipsToBounds = YES;
    CGFloat y = 0;
    for (NSUInteger i = 0; i < rows.count; i++) {
        UIButton *row = rows[i];
        CGRect frame = row.frame;
        frame.origin.y = y;
        row.frame = frame;
        [card addSubview:row];
        y += frame.size.height;
        if (i + 1 < rows.count) {
            UIView *line = [[UIView alloc]
                initWithFrame:CGRectMake(54, y, width - 54, 0.5)];
            line.backgroundColor = [BCMutedC() colorWithAlphaComponent:0.25];
            [card addSubview:line];
            y += 0.5;
        }
    }
    return card;
}

- (UILabel *)sidebarEmptyLabel:(NSString *)text width:(CGFloat)width {
    UILabel *label = [[UILabel alloc]
        initWithFrame:CGRectMake(0, 0, width, 72)];
    label.text = text;
    label.textAlignment = NSTextAlignmentCenter;
    label.textColor = BCMutedC();
    label.font = [UIFont systemFontOfSize:14];
    return label;
}

- (void)loadFaviconForHost:(NSString *)host imageView:(UIImageView *)imageView {
    [self loadFaviconURLString:nil host:host imageView:imageView];
}
- (void)loadFaviconURLString:(NSString *)faviconURL
    host:(NSString *)host imageView:(UIImageView *)imageView {
    if (!host.length && !faviconURL.length) {
        imageView.image = BCIcon(@"globe", 20);
        imageView.tintColor = BCMutedC();
        return;
    }
    NSString *key = host.length ? host : faviconURL;
    imageView.accessibilityIdentifier = key;
    UIImage *cached = BCFaviconCache()[key];
    if (cached) {
        imageView.image = cached;
        return;
    }
    NSMutableArray<NSString *> *candidates = [NSMutableArray array];
    if (faviconURL.length) [candidates addObject:faviconURL];
    if (host.length) {
        [candidates addObject:[NSString stringWithFormat:
            @"https://%@/favicon.ico", host]];
        [candidates addObject:[NSString stringWithFormat:
            @"https://%@/apple-touch-icon.png", host]];
        [candidates addObject:[NSString stringWithFormat:
            @"https://www.google.com/s2/favicons?domain=%@&sz=128", host]];
        [candidates addObject:[NSString stringWithFormat:
            @"http://%@/favicon.ico", host]];
    }
    __weak UIImageView *weakImage = imageView;
    __block void (^load)(NSUInteger) = nil;
    __block __weak void (^weakLoad)(NSUInteger) = nil;
    load = ^(NSUInteger index) {
        if (index >= candidates.count) return;
        NSURL *url = [NSURL URLWithString:candidates[index]];
        if (!url) { if (weakLoad) weakLoad(index + 1); return; }
        NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
            : [NSURLSession sharedSession];
        NSMutableURLRequest *req = [NSMutableURLRequest requestWithURL:url];
        req.timeoutInterval = 10;
        [[session dataTaskWithRequest:req
            completionHandler:^(NSData *data, NSURLResponse *response,
                                NSError *error) {
                NSInteger status = [response
                    isKindOfClass:[NSHTTPURLResponse class]]
                    ? [(NSHTTPURLResponse *)response statusCode] : 200;
                UIImage *image = (!error && status < 400)
                    ? BCFaviconImageFromData(data) : nil;
                if (!image) {
                    if (weakLoad) weakLoad(index + 1);
                    return;
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    if (BCFaviconCache().count > 128)
                        [BCFaviconCache() removeAllObjects];
                    BCFaviconCache()[key] = image;
                    if ([weakImage.accessibilityIdentifier
                            isEqualToString:key])
                        weakImage.image = image;
                });
            }] resume];
    };
    weakLoad = load;
    load(0);
}

- (UIButton *)tabCardForEntry:(NSDictionary *)tab width:(CGFloat)width {
    UIButton *card = [UIButton buttonWithType:UIButtonTypeSystem];
    card.frame = CGRectMake(0, 0, width, 44);
    NSString *url = tab[@"url"] ?: @"";
    NSString *host = BCHostOfUrl(url);
    BOOL current = [tab[@"current"] boolValue];
    BOOL home = [url isEqualToString:@"home://page"];
    BOOL suspended = [self tabEntrySuspended:tab];
    card.backgroundColor = ([tab[@"private"] boolValue]
            && BCFeatureOn(@"privateTabColor"))
        ? [BCAccentC() colorWithAlphaComponent:0.18] : BCPanelC();
    if (BCFeatureOn(@"duplicateTab")) {
        UILongPressGestureRecognizer *dup =
            [[UILongPressGestureRecognizer alloc] initWithTarget:self
                action:@selector(tabCardDuplicate:)];
        [card addGestureRecognizer:dup];
    }
    card.layer.cornerRadius = 12;
    card.layer.borderWidth = current ? 2 : 0.5;
    card.layer.borderColor = current ? BCAccentC().CGColor
        : [BCMutedC() colorWithAlphaComponent:0.3].CGColor;
    if (suspended) card.alpha = 0.55;
    objc_setAssociatedObject(card, &BCTabEntryKey, tab,
        OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [card addTarget:self action:@selector(tabCardTapped:)
        forControlEvents:UIControlEventTouchUpInside];
    UIView *iconBox = [[UIView alloc] initWithFrame:CGRectMake(10, 9, 26, 26)];
    iconBox.backgroundColor = BCIsDarkTheme()
        ? [UIColor colorWithWhite:1 alpha:0.10]
        : [UIColor colorWithWhite:0 alpha:0.06];
    iconBox.layer.cornerRadius = 8;
    iconBox.clipsToBounds = YES;
    iconBox.userInteractionEnabled = NO;
    NSString *titleText = home ? @"Home Page"
        : ([tab[@"title"] length] ? tab[@"title"] : @"新しいタブ");
    UILabel *letter = [[UILabel alloc] initWithFrame:iconBox.bounds];
    letter.text = home ? @""
        : (titleText.length ? [[titleText substringToIndex:1] uppercaseString]
                            : @"b");
    letter.textAlignment = NSTextAlignmentCenter;
    letter.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    letter.textColor = BCMutedC();
    [iconBox addSubview:letter];
    UIImageView *favicon = [[UIImageView alloc]
        initWithFrame:CGRectMake(3, 3, 20, 20)];
    favicon.contentMode = UIViewContentModeScaleAspectFit;
    [iconBox addSubview:favicon];
    [card addSubview:iconBox];
    if (home) {
        letter.hidden = YES;
        iconBox.backgroundColor = [UIColor whiteColor];
        favicon.frame = iconBox.bounds;
        favicon.contentMode = UIViewContentModeScaleAspectFill;
        NSString *iconPath = [[NSBundle mainBundle].bundlePath
            stringByAppendingPathComponent:@"AppIconWhite60x60@3x.png"];
        favicon.image = [UIImage imageWithContentsOfFile:iconPath]
            ?: [UIImage imageNamed:@"AppIconWhite60x60@3x"];
    } else if ([url hasPrefix:@"http://"] || [url hasPrefix:@"https://"])
        [self loadFaviconURLString:tab[@"favicon"] host:host
            imageView:favicon];
    CGFloat badgeW = suspended ? 42 : 0;
    UILabel *title = [[UILabel alloc] initWithFrame:
        CGRectMake(46, 4, width - 46 - 34 - badgeW, 19)];
    title.text = titleText;
    title.textColor = BCTextC();
    title.font = [UIFont systemFontOfSize:14
        weight:current ? UIFontWeightSemibold : UIFontWeightRegular];
    title.lineBreakMode = NSLineBreakByTruncatingTail;
    title.userInteractionEnabled = NO;
    [card addSubview:title];
    UILabel *detail = [[UILabel alloc] initWithFrame:
        CGRectMake(46, 23, width - 46 - 34 - badgeW, 15)];
    detail.text = home ? @"home://page" : ([url isEqualToString:@"about:blank"] ? @"" : url);
    detail.textColor = BCMutedC();
    detail.font = [UIFont systemFontOfSize:11];
    detail.lineBreakMode = NSLineBreakByTruncatingMiddle;
    detail.userInteractionEnabled = NO;
    [card addSubview:detail];
    if (suspended) {
        UILabel *badge = [[UILabel alloc] initWithFrame:
            CGRectMake(width - 34 - badgeW, 14, badgeW, 16)];
        badge.text = @"停止中";
        badge.textColor = BCMutedC();
        badge.font = [UIFont systemFontOfSize:11];
        badge.userInteractionEnabled = NO;
        [card addSubview:badge];
    }
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.frame = CGRectMake(width - 34, 7, 30, 30);
    [close setImage:BCIcon(@"xmark", 14) forState:UIControlStateNormal];
    close.tintColor = BCMutedC();
    objc_setAssociatedObject(close, &BCTabEntryKey, tab,
        OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [close addTarget:self action:@selector(tabCardCloseTapped:)
        forControlEvents:UIControlEventTouchUpInside];
    [card addSubview:close];
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(tabCardPan:)];
    pan.delegate = self;
    pan.cancelsTouchesInView = YES;
    [card addGestureRecognizer:pan];
    return card;
}

- (void)tabCardDuplicate:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    NSDictionary *tab = objc_getAssociatedObject(gr.view, &BCTabEntryKey);
    if (tab[@"url"])
        [self.browser openURLString:tab[@"url"] inNewTab:YES
            private:[tab[@"private"] boolValue]];
}
- (void)tabCardTapped:(UIButton *)sender {
    NSDictionary *tab = objc_getAssociatedObject(sender, &BCTabEntryKey);
    BOOL suspended = [self tabEntrySuspended:tab];
    if (tab) [self setSidebarOpen:NO animated:YES];
    if (tab) [self selectTabEntry:tab];
    if (suspended) {
        __weak BCOverlay *weak = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
            (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [weak callBrowser:@"reloadPageKeyCommand:"];
            });
    }
}

- (void)tabCardCloseTapped:(UIButton *)sender {
    NSDictionary *tab = objc_getAssociatedObject(sender, &BCTabEntryKey);
    if (!tab) return;
    [self closeTabEntry:tab];
    __weak BCOverlay *weak = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [weak rebuildSidebar];
            [weak scrollSidebarToAnchor];
            [weak refresh];
        });
}

- (void)tabCardPan:(UIPanGestureRecognizer *)gr {
    if (!BCFeatureOn(@"swipeCloseTab")
        && gr.state == UIGestureRecognizerStateEnded) {
        UIView *view = gr.view;
        view.transform = CGAffineTransformIdentity;
        return;
    }
    UIView *card = gr.view;
    if (!card) return;
    CGPoint translation = [gr translationInView:card];
    CGFloat dx = MAX(-card.bounds.size.width,
        MIN(card.bounds.size.width, translation.x));
    if (gr.state == UIGestureRecognizerStateChanged) {
        card.transform = CGAffineTransformMakeTranslation(dx, 0);
        card.alpha = 1 - MIN(0.5, fabs(dx) / MAX(1, card.bounds.size.width) * 0.5);
        return;
    }
    if (gr.state == UIGestureRecognizerStateEnded) {
        CGFloat velocity = [gr velocityInView:card].x;
        BOOL shouldAct = fabs(dx) >= 72
            || (fabs(dx) >= 40 && fabs(velocity) >= 900);
        if (shouldAct) {
            NSDictionary *tab = objc_getAssociatedObject(card, &BCTabEntryKey);
            BOOL close = dx < 0;
            CGFloat target = (dx < 0 ? -1 : 1) * (card.bounds.size.width + 24);
            __weak BCOverlay *weak = self;
            [UIView animateWithDuration:0.18 animations:^{
                card.transform = CGAffineTransformMakeTranslation(target, 0);
                card.alpha = 0;
            } completion:^(BOOL finished) {
                if (tab && close) [weak closeTabEntry:tab];
                else if (tab) [weak suspendTabEntry:tab];
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
                    (int64_t)(0.3 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                        [weak rebuildSidebar];
                        [weak scrollSidebarToAnchor];
                        [weak refresh];
                    });
            }];
            return;
        }
    }
    if (gr.state == UIGestureRecognizerStateEnded
        || gr.state == UIGestureRecognizerStateCancelled
        || gr.state == UIGestureRecognizerStateFailed) {
        [UIView animateWithDuration:0.2 animations:^{
            card.transform = CGAffineTransformIdentity;
            card.alpha = 1;
        }];
    }
}

- (NSArray<UIView *> *)sidebarBlocksWithWidth:(CGFloat)width {
    NSString *section = self.sidebarSection ?: @"tabs";
    NSMutableArray<UIView *> *blocks = [NSMutableArray array];
    if ([section isEqualToString:@"tabs"]) {
        NSArray *tabs = [self.browser tabEntries];
        NSMutableArray<UIView *> *cards = [NSMutableArray array];
        for (NSUInteger i = 0; i < tabs.count; i++) {
            NSUInteger index = BCBarOnTop() ? i : tabs.count - 1 - i;
            [cards addObject:[self tabCardForEntry:tabs[index] width:width]];
        }
        CGFloat total = cards.count * 44
            + (cards.count > 1 ? (cards.count - 1) * 6 : 0);
        UIView *stack = [[UIView alloc]
            initWithFrame:CGRectMake(0, 0, width, total)];
        CGFloat y = 0;
        for (UIView *card in cards) {
            CGRect frame = card.frame;
            frame.origin.y = y;
            card.frame = frame;
            [stack addSubview:card];
            y += 50;
        }
        [blocks addObject:stack];
        UIButton *newTab = [self sidebarRowTitle:@"新しいタブ" detail:nil
            icon:@"plus" action:@"newTab" width:width];
        [blocks addObject:[self sidebarCardRows:@[newTab] width:width]];
        return blocks;
    }
    if ([section isEqualToString:@"bookmarks"]
        || [section isEqualToString:@"history"]) {
        NSArray *entries = BCPlacesEntries(section, @"");
        if (!entries.count) {
            [blocks addObject:[self sidebarEmptyLabel:@"まだありません"
                width:width]];
            return blocks;
        }
        NSMutableArray<UIButton *> *rows = [NSMutableArray array];
        for (NSDictionary *entry in entries) {
            UIButton *row = [self sidebarRowTitle:entry[@"title"] ?: @""
                detail:entry[@"url"] ?: @"" icon:nil
                action:[@"open:" stringByAppendingString:entry[@"url"] ?: @""]
                width:width];
            [rows addObject:row];
        }
        [blocks addObject:[self sidebarCardRows:rows width:width]];
        if ([section isEqualToString:@"history"]) {
            UIButton *clear = [self sidebarRowTitle:@"履歴を消す" detail:nil
                icon:@"trash" action:@"clearHistory" width:width];
            [blocks addObject:[self sidebarCardRows:@[clear] width:width]];
        }
        return blocks;
    }
    if ([section isEqualToString:@"extensions"]) {
        NSArray *items = BCInstalledExtensions();
        if (!items.count) {
            [blocks addObject:[self sidebarEmptyLabel:@"まだありません"
                width:width]];
        } else {
            NSMutableArray<UIButton *> *rows = [NSMutableArray array];
            for (NSDictionary *item in items) {
                NSString *detail = [NSString stringWithFormat:@"%@・%@",
                    item[@"version"] ?: @"",
                    [item[@"active"] boolValue] ? @"有効" : @"無効"];
                UIButton *row = [self sidebarRowTitle:item[@"name"] ?: @""
                    detail:detail icon:@"puzzlepiece"
                    action:[@"ext:" stringByAppendingString:item[@"id"] ?: @""]
                    width:width];
                objc_setAssociatedObject(row, &BCTabEntryKey, item,
                    OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                UILongPressGestureRecognizer *lp =
                    [[UILongPressGestureRecognizer alloc] initWithTarget:self
                        action:@selector(sidebarExtensionLongPress:)];
                [row addGestureRecognizer:lp];
                [rows addObject:row];
            }
            [blocks addObject:[self sidebarCardRows:rows width:width]];
        }
        UIButton *store = [self sidebarRowTitle:@"拡張機能ストアを開く"
            detail:@"Firefox" icon:@"bag" action:@"extStore"
            width:width];
        UIButton *file = [self sidebarRowTitle:@"ファイルから追加"
            detail:@".xpi / .crx / .zip / .baccus-ext" icon:@"doc"
            action:@"extFile" width:width];
        [blocks addObject:[self sidebarCardRows:@[store, file] width:width]];
        return blocks;
    }
    if ([section isEqualToString:@"downloads"]) {
        NSMutableArray<NSDictionary *> *files = [NSMutableArray array];
        for (NSString *dirName in @[@"BaccusDownloads", @"Download",
                                     @"BaccusPDF"]) {
            NSString *dir = BCDocumentsDir(dirName);
            for (NSString *name in [[NSFileManager defaultManager]
                    contentsOfDirectoryAtPath:dir error:nil]) {
                NSString *path = [dir stringByAppendingPathComponent:name];
                NSDictionary *attrs = [[NSFileManager defaultManager]
                    attributesOfItemAtPath:path error:nil];
                if ([attrs[NSFileType] isEqualToString:NSFileTypeDirectory])
                    continue;
                [files addObject:@{@"name": name, @"path": path,
                    @"size": attrs[NSFileSize] ?: @0,
                    @"date": attrs[NSFileModificationDate] ?: [NSDate date]}];
            }
        }
        [files sortUsingComparator:^NSComparisonResult(NSDictionary *a,
                                                        NSDictionary *b) {
            return [b[@"date"] compare:a[@"date"]];
        }];
        if (!files.count) {
            [blocks addObject:[self sidebarEmptyLabel:@"まだありません"
                width:width]];
            return blocks;
        }
        NSMutableArray<UIButton *> *rows = [NSMutableArray array];
        for (NSDictionary *file in files) {
            NSString *ext = [file[@"name"] pathExtension].lowercaseString;
            BOOL extPackage = [@[@"xpi", @"crx", @"zip", @"baccus-ext"]
                containsObject:ext];
            long long kb = MAX(1, [file[@"size"] longLongValue] / 1024);
            NSString *detail = extPackage
                ? [NSString stringWithFormat:@"%lld KB・タップで追加", kb]
                : [NSString stringWithFormat:@"%lld KB", kb];
            UIButton *row = [self sidebarRowTitle:file[@"name"]
                detail:detail icon:extPackage ? @"puzzlepiece" : @"doc"
                action:[@"file:" stringByAppendingString:file[@"path"]]
                width:width];
            [rows addObject:row];
        }
        [blocks addObject:[self sidebarCardRows:rows width:width]];
        return blocks;
    }
    if ([section isEqualToString:@"my"]) {
        NSMutableArray<NSDictionary *> *items = BCMyItems();
        if (!items.count) {
            [blocks addObject:[self sidebarEmptyLabel:@"まだありません"
                width:width]];
        } else {
            NSMutableArray<UIButton *> *rows = [NSMutableArray array];
            for (NSDictionary *raw in items) {
                NSDictionary *item = BCMyResolvedItem(raw);
                NSString *detail = item[@"detail"];
                if ([item[@"id"] isEqualToString:@"web:tor"])
                    detail = BCTorStatusText();
                else if ([item[@"id"] isEqualToString:@"web:desktop"])
                    detail = [[NSUserDefaults standardUserDefaults]
                        boolForKey:@"baccus.desktop.enabled"]
                        ? @"オン" : @"オフ";
                else if ([item[@"id"] isEqualToString:@"web:darkpage"])
                    detail = BCFeatureStr(@"darkPage");
                else if ([item[@"id"] isEqualToString:@"web:pwamanage"])
                    detail = [NSString stringWithFormat:@"%lu件",
                        (unsigned long)BCStoredList(
                            @"baccus.pwa.items").count];
                UIButton *row = [self sidebarRowTitle:item[@"name"]
                    detail:detail.length ? detail : nil
                    icon:item[@"icon"] action:@"myItem" width:width];
                objc_setAssociatedObject(row, &BCTabEntryKey, raw,
                    OBJC_ASSOCIATION_RETAIN_NONATOMIC);
                [rows addObject:row];
            }
            [blocks addObject:[self sidebarCardRows:rows width:width]];
        }
        UIButton *edit = [self sidebarRowTitle:@"Myを編集" detail:nil
            icon:@"slider.horizontal.3" action:@"myEdit" width:width];
        [blocks addObject:[self sidebarCardRows:@[edit] width:width]];
        return blocks;
    }
    [blocks addObject:[self sidebarEmptyLabel:@"まだありません"
        width:width]];
    return blocks;
}

- (void)openExtensionItem:(NSDictionary *)item {
    NSDictionary *manifest = BCExtensionManifest(item[@"file"]);
    NSString *optionsPage = manifest[@"options_ui"][@"page"]
        ?: manifest[@"options_page"];
    NSString *popupPage = manifest[@"browser_action"][@"default_popup"]
        ?: manifest[@"action"][@"default_popup"]
        ?: manifest[@"page_action"][@"default_popup"];
    NSString *sidebarPage = manifest[@"sidebar_action"][@"default_panel"];
    if (optionsPage.length) {
        [self showExtensionPage:item kind:@"options"];
    } else if (popupPage.length) {
        [self showExtensionPage:item kind:@"popup"];
    } else if (sidebarPage.length) {
        [self showExtensionPage:item kind:@"sidebar"];
    } else {
        [self showExtensionActions:item];
    }
}

- (void)showExtensionActions:(NSDictionary *)item {
    NSDictionary *manifest = BCExtensionManifest(item[@"file"]);
    BOOL active = [item[@"active"] boolValue];
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:item[@"name"] message:nil
        preferredStyle:UIAlertControllerStyleActionSheet];
    __weak BCOverlay *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"設定ページを開く"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSString *page = manifest[@"options_ui"][@"page"]
                ?: manifest[@"options_page"];
            if (page.length) [weak showExtensionPage:item kind:@"options"];
            else [weak showAlertTitle:@"設定ページがありません"
                message:[NSString stringWithFormat:
                    @"%@ には設定ページがありません", item[@"name"]]];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"ポップアップを開く"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSString *page = manifest[@"browser_action"][@"default_popup"]
                ?: manifest[@"action"][@"default_popup"];
            if (page.length) [weak showExtensionPage:item kind:@"popup"];
            else [weak showAlertTitle:@"ポップアップがありません"
                message:[NSString stringWithFormat:
                    @"%@ にはポップアップがありません", item[@"name"]]];
        }]];
    if (manifest[@"page_action"][@"default_popup"]) {
        [ac addAction:[UIAlertAction actionWithTitle:@"ページポップアップを開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak showExtensionPage:item kind:@"page"];
            }]];
    }
    if (manifest[@"sidebar_action"][@"default_panel"]) {
        [ac addAction:[UIAlertAction actionWithTitle:@"サイドバーパネルを開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak showExtensionPage:item kind:@"sidebar"];
            }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:
        active ? @"無効にする" : @"有効にする"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            if ([item[@"legacy"] boolValue]) {
                NSDictionary *manifest2 = BCExtensionManifest(item[@"file"]);
                BCInstallExtensionPackage(item[@"file"], manifest2,
                    item[@"id"], !active);
            } else {
                [[BCEngineRuntime shared] setExtensionEnabled:!active
                    extensionId:item[@"id"]];
                [[NSUserDefaults standardUserDefaults] setBool:!active
                    forKey:[@"baccus.ext.enabled."
                        stringByAppendingString:item[@"id"]]];
            }
            BCInvalidateExtensionsCache();
            BCApplyGeckoPrefs();
            [weak rebuildSidebar];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"権限"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSMutableArray *permissions = [NSMutableArray array];
            for (id perm in manifest[@"permissions"] ?: @[])
                if ([perm isKindOfClass:[NSString class]])
                    [permissions addObject:perm];
            for (id perm in manifest[@"host_permissions"] ?: @[])
                if ([perm isKindOfClass:[NSString class]])
                    [permissions addObject:perm];
            [weak showAlertTitle:@"権限"
                message:permissions.count
                    ? [permissions componentsJoinedByString:@"\n"]
                    : @"なし"];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"削除"
        style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
            [[BCEngineRuntime shared] removeExtensionId:item[@"id"]];
            [[NSFileManager defaultManager] removeItemAtPath:item[@"file"]
                error:nil];
            BCInvalidateExtensionsCache();
            BCApplyGeckoPrefs();
            [weak rebuildSidebar];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = self.sidebar;
    ac.popoverPresentationController.sourceRect = self.sidebar.bounds;
    [[self topPresenter] presentViewController:ac animated:YES completion:nil];
}

- (void)sidebarExtensionLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    NSDictionary *item = objc_getAssociatedObject(gr.view, &BCTabEntryKey);
    if (item) [self showExtensionActions:item];
}

- (void)sidebarRowTapped:(UIButton *)sender {
    NSString *action = sender.accessibilityIdentifier ?: @"";
    if ([action hasPrefix:@"ext:"]) {
        NSDictionary *item = objc_getAssociatedObject(sender, &BCTabEntryKey);
        [self setSidebarOpen:NO animated:YES];
        if (item) [self openExtensionItem:item];
        return;
    }
    if ([action isEqualToString:@"myItem"]) {
        NSDictionary *item = objc_getAssociatedObject(sender, &BCTabEntryKey);
        if (item) [self runMyItem:item];
        return;
    }
    if ([action isEqualToString:@"myEdit"]) {
        [self presentFullscreen:[[BCMyItemsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped]];
        return;
    }
    if ([action isEqualToString:@"clearHistory"]) {
        [[NSUserDefaults standardUserDefaults]
            removeObjectForKey:@"baccus.places.history"];
        [self rebuildSidebar];
        return;
    }
    [self setSidebarOpen:NO animated:YES];
    if ([action isEqualToString:@"newTab"]) {
        [self.browser newTab];
    } else if ([action isEqualToString:@"pdf"]) {
        [self pickPdf];
    } else if ([action isEqualToString:@"remote"]) {
        [self promptRemoteUrl];
    } else if ([action isEqualToString:@"extStore"]) {
        [self openURLString:@"https://addons.mozilla.org/ja/firefox/"];
    } else if ([action isEqualToString:@"extFile"]) {
        [self pickExtension];
    } else if ([action hasPrefix:@"open:"]) {
        [self handleInputURLString:[action substringFromIndex:5]];
    } else if ([action hasPrefix:@"file:"]) {
        NSString *path = [action substringFromIndex:5];
        NSString *ext = path.pathExtension.lowercaseString;
        if ([@[@"xpi", @"crx", @"zip", @"baccus-ext"] containsObject:ext]) {
            [self installExtensionFile:path];
        } else if (BCIsPdfUrl(path)) {
            [self navigateToURLString:[NSURL fileURLWithPath:path].absoluteString];
        } else {
            UIActivityViewController *share = [[UIActivityViewController alloc]
                initWithActivityItems:@[[NSURL fileURLWithPath:path]]
                applicationActivities:nil];
            share.popoverPresentationController.sourceView = self.bar;
            share.popoverPresentationController.sourceRect = self.bar.bounds;
            [[self topPresenter] presentViewController:share animated:YES
                completion:nil];
        }
    }
}

- (void)rebuildSidebar {
    if (!self.sidebar) return;
    UIScrollView *scroll = [self.sidebar viewWithTag:200];
    if (!scroll) return;
    for (UIView *sub in [self.sidebar.subviews copy])
        if (sub != scroll) [sub removeFromSuperview];
    for (UIView *sub in [scroll.subviews copy]) [sub removeFromSuperview];
    CGFloat width = self.sidebar.bounds.size.width;
    if (width < 100) {
        CGFloat hostWidth = self.browser.view.bounds.size.width;
        width = hostWidth >= 120 ? MIN(340, hostWidth * 0.92) : 320;
    }
    CGFloat height = self.sidebar.bounds.size.height;
    if (height < 100) height = self.browser.view.bounds.size.height;
    self.sidebar.backgroundColor = BCPhotoThemeOn()
        ? [BCBgC() colorWithAlphaComponent:0.72] : BCBgC();
    BCApplyPhotoBackground(self.sidebar);
    CGFloat myButtonY = MAX(80, height
        - self.browser.view.safeAreaInsets.bottom - 62);
    CGFloat railHeight = MAX(80, myButtonY - 4);
    UIScrollView *rail = [[UIScrollView alloc]
        initWithFrame:CGRectMake(0, 0, 64, railHeight)];
    rail.backgroundColor = BCPhotoThemeOn()
        ? [BCBgC() colorWithAlphaComponent:0.72] : BCBgC();
    rail.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    rail.showsVerticalScrollIndicator = NO;
    [self.sidebar addSubview:rail];
    NSMutableArray<NSDictionary *> *enabled = [NSMutableArray array];
    for (NSDictionary *item in BCSidebarItems())
        if (![item[@"id"] isEqualToString:@"my"]
            && BCSidebarItemOn(item[@"id"])) [enabled addObject:item];
    if (!self.sidebarSection.length
        || [self.sidebarSection isEqualToString:@"widgets"])
        self.sidebarSection = @"tabs";
    BOOL sectionEnabled = [self.sidebarSection isEqualToString:@"my"];
    for (NSDictionary *item in enabled)
        if ([item[@"id"] isEqualToString:self.sidebarSection])
            sectionEnabled = YES;
    if (!sectionEnabled && enabled.count)
        self.sidebarSection = enabled.firstObject[@"id"];
    BOOL top = BCBarOnTop();
    CGFloat railContentH = enabled.count * 58 + 20;
    rail.contentSize = CGSizeMake(64, MAX(railHeight, railContentH));
    CGFloat railY = top ? self.browser.view.safeAreaInsets.top + 10
        : MAX(self.browser.view.safeAreaInsets.top + 10,
            railHeight - 10 - enabled.count * 58);
    double panelIcon = BCFeatureNum(@"panel12", 40);
    CGFloat iconSize = MIN(28, MAX(16, panelIcon * 22.0 / 40.0));
    NSString *labelMode = BCFeatureStr(@"sidebarLabelShow");
    for (NSUInteger n = 0; n < enabled.count; n++) {
        NSDictionary *item = top ? enabled[n]
            : enabled[enabled.count - 1 - n];
        BOOL active = [item[@"id"] isEqualToString:self.sidebarSection];
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(6, railY + n * 58, 52, 54);
        b.backgroundColor = active
            ? (BCIsDarkTheme() ? [UIColor colorWithWhite:1 alpha:0.10]
                               : [UIColor colorWithWhite:0 alpha:0.06])
            : [UIColor clearColor];
        b.layer.cornerRadius = 12;
        b.accessibilityIdentifier = item[@"id"];
        [b addTarget:self action:@selector(sidebarItemTapped:)
            forControlEvents:UIControlEventTouchUpInside];
        UIImageView *iv = [[UIImageView alloc]
            initWithFrame:CGRectMake((52 - iconSize) / 2,
                [labelMode isEqualToString:@"アイコンのみ"] ? 16 : 6,
                iconSize, iconSize)];
        iv.image = BCItemIcon(item[@"icon"], iconSize);
        iv.tintColor = active ? BCAccentC() : BCMutedC();
        iv.contentMode = UIViewContentModeCenter;
        iv.userInteractionEnabled = NO;
        [b addSubview:iv];
        UILabel *label = [[UILabel alloc]
            initWithFrame:CGRectMake(0, 31, 52, 14)];
        label.text = item[@"name"];
        label.textAlignment = NSTextAlignmentCenter;
        label.textColor = active ? BCTextC() : BCMutedC();
        label.font = [UIFont systemFontOfSize:10
            weight:active ? UIFontWeightSemibold : UIFontWeightRegular];
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        label.userInteractionEnabled = NO;
        label.hidden = [labelMode isEqualToString:@"アイコンのみ"];
        [b addSubview:label];
        if ([labelMode isEqualToString:@"バッジ表示"]
            && [item[@"id"] isEqualToString:@"tabs"]) {
            UILabel *badge = [[UILabel alloc]
                initWithFrame:CGRectMake(34, 2, 16, 14)];
            badge.text = [NSString stringWithFormat:@"%lu",
                (unsigned long)[self.browser tabEntries].count];
            badge.font = [UIFont systemFontOfSize:10
                weight:UIFontWeightBold];
            badge.textColor = [UIColor whiteColor];
            badge.backgroundColor = BCAccentC();
            badge.textAlignment = NSTextAlignmentCenter;
            badge.layer.cornerRadius = 7;
            badge.clipsToBounds = YES;
            [b addSubview:badge];
        }
        if (BCFeatureOn(@"sidebarReorder")) {
            UILongPressGestureRecognizer *press =
                [[UILongPressGestureRecognizer alloc] initWithTarget:self
                    action:@selector(sidebarRailLongPress:)];
            [b addGestureRecognizer:press];
        }
        [rail addSubview:b];
    }
    UIView *myBase = [[UIView alloc] initWithFrame:
        CGRectMake(0, railHeight, 64, MAX(0, height - railHeight))];
    myBase.backgroundColor = BCPhotoThemeOn()
        ? [BCBgC() colorWithAlphaComponent:0.72] : BCBgC();
    [self.sidebar addSubview:myBase];
    BOOL myActive = [self.sidebarSection isEqualToString:@"my"];
    UIButton *myButton = [UIButton buttonWithType:UIButtonTypeSystem];
    myButton.frame = CGRectMake(6, myButtonY, 52, 54);
    myButton.backgroundColor = myActive
        ? (BCIsDarkTheme() ? [UIColor colorWithWhite:1 alpha:0.10]
                           : [UIColor colorWithWhite:0 alpha:0.06])
        : [UIColor clearColor];
    myButton.layer.cornerRadius = 12;
    myButton.accessibilityIdentifier = @"my";
    myButton.accessibilityLabel = @"My";
    [myButton addTarget:self action:@selector(sidebarItemTapped:)
        forControlEvents:UIControlEventTouchUpInside];
    CGFloat myIconSize = MIN(48, MAX(16,
        BCNum(@"baccus.my.iconSize", iconSize)));
    UIImageView *myIcon = [[UIImageView alloc] initWithFrame:
        CGRectMake((52 - myIconSize) / 2,
            [labelMode isEqualToString:@"アイコンのみ"] || myIconSize > 30
                ? (54 - myIconSize) / 2
                : MAX(0, (30 - myIconSize) / 2),
            myIconSize, myIconSize)];
    myIcon.image = BCMyIcon(myIconSize);
    myIcon.tintColor = myActive ? BCAccentC() : BCMutedC();
    myIcon.contentMode = UIViewContentModeCenter;
    myIcon.userInteractionEnabled = NO;
    [myButton addSubview:myIcon];
    UILabel *myLabel = [[UILabel alloc]
        initWithFrame:CGRectMake(0, 31, 52, 14)];
    myLabel.text = @"My";
    myLabel.textAlignment = NSTextAlignmentCenter;
    myLabel.textColor = myActive ? BCTextC() : BCMutedC();
    myLabel.font = [UIFont systemFontOfSize:10
        weight:myActive ? UIFontWeightSemibold : UIFontWeightRegular];
    myLabel.userInteractionEnabled = NO;
    myLabel.hidden = [labelMode isEqualToString:@"アイコンのみ"]
        || myIconSize > 30;
    [myButton addSubview:myLabel];
    [self.sidebar addSubview:myButton];
    UIView *divider = [[UIView alloc]
        initWithFrame:CGRectMake(60, 0, 8, height)];
    if (BCFeatureOn(@"sidebarDragResize")) {
        UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
            initWithTarget:self action:@selector(sidebarResizePan:)];
        [divider addGestureRecognizer:pan];
    }
    divider.backgroundColor = [UIColor clearColor];
    divider.autoresizingMask = UIViewAutoresizingFlexibleHeight;
    [self.sidebar addSubview:divider];
    CGFloat contentX = 64;
    CGFloat contentW = MAX(120, width - contentX - 24);
    NSArray<UIView *> *blocks = [self sidebarBlocksWithWidth:contentW];
    CGFloat spacing = 14;
    CGFloat total = 0;
    for (UIView *block in blocks) total += block.frame.size.height;
    if (blocks.count > 1) total += spacing * (blocks.count - 1);
    CGFloat viewportH = scroll.bounds.size.height;
    if (viewportH < 100) {
        CGFloat hostHeight = self.browser.view.bounds.size.height;
        viewportH = hostHeight >= 120
            ? hostHeight - self.browser.view.safeAreaInsets.top
                - self.browser.view.safeAreaInsets.bottom - 16
            : total + 12;
    }
    CGFloat contentH = MAX(viewportH, total + 12);
    BOOL bottomAnchor = !top;
    CGFloat y = bottomAnchor ? contentH - 6 - total : 6;
    for (UIView *block in blocks) {
        CGRect frame = block.frame;
        frame.origin = CGPointMake(contentX + 12, y);
        block.frame = frame;
        [scroll addSubview:block];
        y += frame.size.height + spacing;
    }
    scroll.contentSize = CGSizeMake(width, contentH);
    scroll.showsVerticalScrollIndicator =
        !([self.sidebarSection isEqualToString:@"tabs"]
          && [self.browser tabEntries].count <= 6);
    scroll.showsHorizontalScrollIndicator = NO;
    scroll.alwaysBounceHorizontal = NO;
}

- (void)sidebarRailLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    [self presentFullscreen:[[BCSidebarItemsVC alloc]
        initWithStyle:UITableViewStyleInsetGrouped]];
}
- (void)sidebarResizePan:(UIPanGestureRecognizer *)gr {
    CGPoint translation = [gr translationInView:self.sidebar];
    double base = BCNum(@"baccus.sidebar.width", 320);
    double next = MIN(380, MAX(240, base + translation.x));
    BCStore(@"baccus.sidebar.width", @(next));
    [gr setTranslation:CGPointZero inView:self.sidebar];
    [self layoutOverlay];
    [self rebuildSidebar];
}
- (void)openSidebarSection:(NSString *)section {
    if ([section isEqualToString:@"widgets"]) section = @"my";
    if (BCSidebarItemOn(section)) self.sidebarSection = section;
    [self setSidebarOpen:YES animated:YES];
}

- (void)sidebarItemTapped:(UIButton *)sender {
    NSString *action = sender.accessibilityIdentifier;
    if ([action hasPrefix:@"web:"]) {
        [self setSidebarOpen:NO animated:YES];
        [self runWebAction:[action substringFromIndex:4]];
        return;
    }
    if ([action isEqualToString:@"settings"]) {
        [self setSidebarOpen:NO animated:YES];
        [self showSettings];
        return;
    }
    BOOL sameSection = [self.sidebarSection isEqualToString:action];
    UIScrollView *scroll = [self.sidebar viewWithTag:200];
    CGFloat keptOffset = sameSection ? scroll.contentOffset.y : 0;
    self.sidebarSection = action;
    [self rebuildSidebar];
    if (sameSection && scroll) {
        CGFloat maxOffset = MAX(0,
            scroll.contentSize.height - scroll.bounds.size.height);
        scroll.contentOffset = CGPointMake(0,
            MIN(MAX(0, keptOffset), maxOffset));
    } else {
        [self scrollSidebarToAnchor];
    }
}

- (void)edgePan:(UIScreenEdgePanGestureRecognizer *)gr {
    [self edgeGesture:gr zone:@"left" dir:@"right"];
}

- (BOOL)tabSwipeEnabled {
    id swipe = BCGet(@"tabBarSwipe");
    if ([swipe isKindOfClass:[NSString class]]
        && [swipe isEqualToString:@"オフ"]) return NO;
    if ([swipe isKindOfClass:[NSNumber class]] && ![swipe boolValue]) return NO;
    return YES;
}

- (void)addressPan:(UIPanGestureRecognizer *)gr {
    CGPoint translation = [gr translationInView:self.addressField];
    CGFloat dx = translation.x;
    if (gr.state == UIGestureRecognizerStateChanged) {
        CGFloat clamped = MAX(-90, MIN(90, dx * 0.35));
        self.addressField.transform =
            CGAffineTransformMakeTranslation(clamped, 0);
        return;
    }
    if (gr.state != UIGestureRecognizerStateEnded
        && gr.state != UIGestureRecognizerStateCancelled
        && gr.state != UIGestureRecognizerStateFailed) return;
    [UIView animateWithDuration:0.2 animations:^{
        self.addressField.transform = CGAffineTransformIdentity;
    }];
    if (gr.state != UIGestureRecognizerStateEnded) return;
    if (![self tabSwipeEnabled]) {
        if (fabs(dx) < 56) [self addressTapped];
        return;
    }
    if (dx < -180) {
        [self.browser newTab];
    } else if (dx <= -56) {
        NSArray *tabs = [self.browser tabEntries];
        NSInteger current = -1;
        for (NSDictionary *tab in tabs)
            if ([tab[@"current"] boolValue])
                current = [tab[@"index"] integerValue];
        if (current >= 0 && current + 1 < (NSInteger)tabs.count)
            [self.browser selectTabAtIndex:current + 1];
        else [self.browser newTab];
    } else if (dx >= 56) {
        NSArray *tabs = [self.browser tabEntries];
        for (NSDictionary *tab in tabs)
            if ([tab[@"current"] boolValue]
                && [tab[@"index"] integerValue] > 0)
                [self.browser selectTabAtIndex:
                    [tab[@"index"] integerValue] - 1];
    } else {
        [self addressTapped];
    }
    __weak BCOverlay *weak = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [weak refresh];
        });
}

- (void)barLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state == UIGestureRecognizerStateBegan)
        [self callBrowser:@"newTabKeyCommand:"];
}

- (void)featureTick {
    double reloadMinutes = BCFeatureNum(@"auto04", 0);
    static NSTimeInterval lastReload = 0;
    NSTimeInterval now = [[NSDate date] timeIntervalSince1970];
    if (reloadMinutes > 0
        && now - lastReload >= reloadMinutes * 60) {
        lastReload = now;
        [self.browser reloadPage];
    }
    double historyDays = BCFeatureNum(@"auto08", 90);
    if (historyDays > 0) {
        NSMutableArray *history = [[[NSUserDefaults standardUserDefaults]
            arrayForKey:@"baccus.places.history"] mutableCopy];
        BOOL changed = NO;
        for (NSInteger i = (NSInteger)history.count - 1; i >= 0; i--) {
            double date = [history[i][@"date"] doubleValue];
            if (date > 0 && now - date > historyDays * 86400) {
                [history removeObjectAtIndex:i];
                changed = YES;
            }
        }
        if (changed)
            [[NSUserDefaults standardUserDefaults] setObject:history
                forKey:@"baccus.places.history"];
    }
    NSString *autoDelete = BCFeatureStr(@"auto09");
    static NSTimeInterval lastAutoDelete = 0;
    if (![autoDelete isEqualToString:@"オフ"]
        && now - lastAutoDelete > 86400) {
        lastAutoDelete = now;
        BCClearWebsiteData([autoDelete isEqualToString:@"両方"]
            || [autoDelete isEqualToString:@"Cookie"], nil);
    }
    if (BCFeatureOn(@"auto13")) {
        [UIDevice currentDevice].batteryMonitoringEnabled = YES;
        float level = [UIDevice currentDevice].batteryLevel;
        if (level >= 0 && level < 0.2 && !BCFeatureOn(@"liteMode")) {
            BCSet(@"liteMode", @YES);
            BCApplyFeatureSideEffect(@"liteMode", @YES);
            BCNotifyUser(@"軽量モード", @"バッテリー低下のため有効化");
        }
    }
    if (BCFeatureOn(@"auto14")) [self.browser trimLiveTabs];
    if (BCFeatureOn(@"auto16")) {
        NSMutableSet *seen = [NSMutableSet set];
        for (NSDictionary *tab in [self.browser tabEntries]) {
            NSString *url = tab[@"url"] ?: @"";
            if ([seen containsObject:url]
                && [url hasPrefix:@"http"]) {
                [self showAlertTitle:@"重複タブがあります" message:url];
                break;
            }
            [seen addObject:url];
        }
    }
    if (BCFeatureOn(@"auto05") || BCFeatureOn(@"auto07")) {
        NSMutableArray *bookmarks = [[[NSUserDefaults
            standardUserDefaults]
            arrayForKey:@"baccus.places.bookmarks"] mutableCopy];
        [bookmarks sortUsingComparator:
            ^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
                return [[NSURL URLWithString:a[@"url"] ?: @""].host ?: @""
                    compare:[NSURL URLWithString:b[@"url"] ?: @""].host
                        ?: @""];
            }];
        [[NSUserDefaults standardUserDefaults] setObject:bookmarks
            forKey:@"baccus.places.bookmarks"];
    }
    NSString *backupMode = BCFeatureStr(@"sync01");
    double backupHours = BCFeatureNum(@"sync11", 24);
    double lastBackup = [[NSUserDefaults standardUserDefaults]
        doubleForKey:@"baccus.backup.last"];
    if (![backupMode isEqualToString:@"オフ"] && backupHours > 0
        && now - lastBackup >= backupHours * 3600) {
        [[NSUserDefaults standardUserDefaults] setDouble:now
            forKey:@"baccus.backup.last"];
        NSMutableDictionary *bundle = [NSMutableDictionary dictionary];
        if ([backupMode isEqualToString:@"ブックマーク"]
            || [backupMode isEqualToString:@"両方"])
            bundle[@"bookmarks"] = BCPlacesEntries(@"bookmarks", @"");
        if ([backupMode isEqualToString:@"履歴"]
            || [backupMode isEqualToString:@"両方"])
            bundle[@"history"] = BCPlacesEntries(@"history", @"");
        NSData *data = [NSJSONSerialization dataWithJSONObject:bundle
            options:0 error:nil];
        NSString *path = [BCDocumentsDir(@"BaccusBackup")
            stringByAppendingPathComponent:
                [NSString stringWithFormat:@"auto-%lld.json",
                    (long long)now]];
        [data writeToFile:path atomically:YES];
        NSArray *files = [[[NSFileManager defaultManager]
            contentsOfDirectoryAtPath:BCDocumentsDir(@"BaccusBackup")
            error:nil] sortedArrayUsingSelector:
                @selector(localizedCaseInsensitiveCompare:)];
        NSInteger generations = (NSInteger)BCFeatureNum(@"sync10", 7);
        while ((NSInteger)files.count > generations && files.count) {
            [[NSFileManager defaultManager] removeItemAtPath:
                [BCDocumentsDir(@"BaccusBackup")
                    stringByAppendingPathComponent:files.firstObject]
                error:nil];
            files = [files subarrayWithRange:
                NSMakeRange(1, files.count - 1)];
        }
    }
    if ([BCFeatureStr(@"panel19") isEqualToString:@"時計表示"]
        || BCFeatureOn(@"memoryMeter"))
        [self applyStyle];
    if ([BCFeatureStr(@"macro06") isEqualToString:@"定時"]
        && BCStoredList(@"baccus.macro.steps").count) {
        for (NSDictionary *step in BCStoredList(@"baccus.macro.steps"))
            [self runWebAction:step[@"title"]];
    }
}
- (void)installOn:(BCBrowserVC *)browser {
    if (!browser) return;
    if (self.browser == browser && self.bar.superview == browser.view) {
        [self refresh];
        return;
    }
    self.browser = browser;
    UIView *host = browser.view;
    if (!self.bar) {
        self.bar = [[UIView alloc] init];
        UIButton *sidebar = BCIconButton(@"sidebar.left", self, @selector(sidebarTapped));
        sidebar.tag = 100;
        UIButton *back = BCIconButton(@"chevron.left", self, @selector(backTapped));
        back.tag = 101;
        UIButton *forward = BCIconButton(@"chevron.right", self, @selector(forwardTapped));
        forward.tag = 102;
        self.addressField = [[BCCaretField alloc] init];
        self.addressField.font = [UIFont systemFontOfSize:15];
        self.addressField.textAlignment = NSTextAlignmentCenter;
        self.addressField.delegate = self;
        self.addressField.keyboardType = UIKeyboardTypeDefault;
        self.addressField.autocapitalizationType = UITextAutocapitalizationTypeNone;
        self.addressField.autocorrectionType = UITextAutocorrectionTypeNo;
        self.addressField.spellCheckingType = UITextSpellCheckingTypeNo;
        self.addressField.returnKeyType = UIReturnKeyGo;
        self.addressField.clearButtonMode = UITextFieldViewModeWhileEditing;
        self.addressField.clipsToBounds = YES;
        self.addressField.enabled = YES;
        self.addressField.userInteractionEnabled = YES;
        UIButton *reload = BCIconButton(@"arrow.clockwise", self,
            @selector(reloadTapped));
        reload.tag = 103;
        reload.tintColor = BCButtonC();
        UIButton *tabs = BCIconButton(@"square.on.square", self, @selector(tabsTapped));
        tabs.tag = 104;
        UILabel *badge = [[UILabel alloc] initWithFrame:CGRectMake(24, 2, 16, 14)];
        badge.tag = 106;
        badge.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        badge.textColor = BCTextC();
        badge.textAlignment = NSTextAlignmentCenter;
        badge.userInteractionEnabled = NO;
        [tabs addSubview:badge];
        [tabs addGestureRecognizer:[[UILongPressGestureRecognizer alloc]
            initWithTarget:self action:@selector(tabsLongPress:)]];
        NSMutableArray<UIButton *> *pinnedButtons = [NSMutableArray array];
        for (NSNumber *tag in @[@105, @107, @108, @109]) {
            UIButton *pinned = [UIButton buttonWithType:UIButtonTypeSystem];
            pinned.tag = tag.integerValue;
            pinned.tintColor = BCButtonC();
            pinned.titleLabel.font = [UIFont systemFontOfSize:16
                weight:UIFontWeightSemibold];
            [pinned addTarget:self action:@selector(pinnedTapped:)
                forControlEvents:UIControlEventTouchUpInside];
            [pinned addGestureRecognizer:[[UILongPressGestureRecognizer alloc]
                initWithTarget:self action:@selector(pinnedLongPress:)]];
            [pinnedButtons addObject:pinned];
        }
        for (UIView *v in @[sidebar, back, forward, self.addressField,
                             reload, tabs])
            [self.bar addSubview:v];
        for (UIButton *pinned in pinnedButtons)
            [self.bar addSubview:pinned];
        CGFloat screenWidth = [UIScreen mainScreen].bounds.size.width;
        CGFloat barHeight = BCBarHeight();
        CGFloat barMargin = BCBarMargin();
        CGFloat barWidth = MAX(200, screenWidth - barMargin * 2);
        CGFloat buttonSize = MIN(44, MAX(32, barHeight - 6));
        CGFloat buttonY = (barHeight - buttonSize) / 2;
        self.bar.frame = CGRectMake(barMargin, 0, barWidth, barHeight);
        sidebar.frame = CGRectMake(4, buttonY, buttonSize, buttonSize);
        back.frame = CGRectMake(4 + buttonSize, buttonY, buttonSize, buttonSize);
        forward.frame = CGRectMake(4 + buttonSize * 2, buttonY,
            buttonSize, buttonSize);
        NSUInteger pinnedCount = BCPinnedVisible()
            ? MIN((NSUInteger)4, BCPinnedItems().count) : 0;
        for (NSUInteger i = 0; i < pinnedButtons.count; i++) {
            UIButton *pinned = pinnedButtons[i];
            pinned.hidden = i >= pinnedCount;
            pinned.frame = CGRectMake(
                barWidth - 4 - buttonSize * (pinnedCount - i),
                buttonY, buttonSize, buttonSize);
        }
        tabs.frame = CGRectMake(
            barWidth - 4 - buttonSize * (pinnedCount + 1), buttonY,
            buttonSize, buttonSize);
        tabs.hidden = !BCToolbarTabsButtonOn();
        CGFloat fieldX = 4 + buttonSize * 3 + 2;
        CGFloat fieldRight = barWidth - 4
            - buttonSize * pinnedCount
            - (tabs.hidden ? 0 : buttonSize);
        self.addressField.frame = CGRectMake(fieldX, 6,
            MAX(0, fieldRight - fieldX - 4), MAX(28, barHeight - 12));
        self.progressBar = [[UIView alloc] init];
        self.progressBar.backgroundColor = BCAccentC();
        self.progressBar.hidden = YES;
        self.progressBar.userInteractionEnabled = NO;
        [self.bar addSubview:self.progressBar];
        self.addressPan = [[UIPanGestureRecognizer alloc]
            initWithTarget:self action:@selector(addressPan:)];
        self.addressPan.delegate = self;
        self.addressPan.cancelsTouchesInView = YES;
        self.addressPan.maximumNumberOfTouches = 1;
        [self.addressField addGestureRecognizer:self.addressPan];
        self.addressTap = [[UITapGestureRecognizer alloc]
            initWithTarget:self action:@selector(addressFieldTapped)];
        self.addressTap.delegate = self;
        self.addressTap.cancelsTouchesInView = NO;
        self.addressTap.delaysTouchesBegan = NO;
        self.addressTap.delaysTouchesEnded = NO;
        [self.addressField addGestureRecognizer:self.addressTap];
        self.sidebarSection = @"tabs";
    }
    if (!self.dim) {
        self.dim = [[UIView alloc] init];
        self.dim.backgroundColor = [UIColor colorWithWhite:0 alpha:0.32];
        [self.dim addGestureRecognizer:[[UITapGestureRecognizer alloc]
            initWithTarget:self action:@selector(dimTapped)]];
    }
    if (!self.sidebar) {
        self.sidebar = [[UIView alloc] init];
        self.sidebar.hidden = YES;
        UIScrollView *scroll = [[UIScrollView alloc] init];
        scroll.tag = 200;
        [self.sidebar addSubview:scroll];
    }
    [host addSubview:self.sidebar];
    [host addSubview:self.bar];
    if (!self.outsideTap) {
        self.outsideTap = [[UITapGestureRecognizer alloc]
            initWithTarget:self action:@selector(outsideTapped)];
        self.outsideTap.delegate = self;
        self.outsideTap.cancelsTouchesInView = NO;
        [host addGestureRecognizer:self.outsideTap];
    }
    BOOL hasEdge = NO;
    for (UIGestureRecognizer *gr in host.gestureRecognizers) {
        if ([gr isKindOfClass:[UIScreenEdgePanGestureRecognizer class]]
            && gr.delegate == self) hasEdge = YES;
    }
    if (!hasEdge) {
        UIScreenEdgePanGestureRecognizer *edge = [[UIScreenEdgePanGestureRecognizer alloc]
            initWithTarget:self action:@selector(edgePan:)];
        edge.edges = UIRectEdgeLeft;
        edge.delegate = self;
        [host addGestureRecognizer:edge];
        UIScreenEdgePanGestureRecognizer *rightEdge =
            [[UIScreenEdgePanGestureRecognizer alloc]
                initWithTarget:self action:@selector(rightEdgePan:)];
        rightEdge.edges = UIRectEdgeRight;
        rightEdge.delegate = self;
        [host addGestureRecognizer:rightEdge];
        UIScreenEdgePanGestureRecognizer *topEdge =
            [[UIScreenEdgePanGestureRecognizer alloc]
                initWithTarget:self action:@selector(topEdgePan:)];
        topEdge.edges = UIRectEdgeTop;
        topEdge.delegate = self;
        [host addGestureRecognizer:topEdge];
        UIScreenEdgePanGestureRecognizer *bottomEdge =
            [[UIScreenEdgePanGestureRecognizer alloc]
                initWithTarget:self action:@selector(bottomEdgePan:)];
        bottomEdge.edges = UIRectEdgeBottom;
        bottomEdge.delegate = self;
        [host addGestureRecognizer:bottomEdge];
        UIPanGestureRecognizer *centerPan = [[UIPanGestureRecognizer alloc]
            initWithTarget:self action:@selector(centerPan:)];
        centerPan.minimumNumberOfTouches = 2;
        centerPan.maximumNumberOfTouches = 2;
        centerPan.cancelsTouchesInView = NO;
        [host addGestureRecognizer:centerPan];
    }
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(keyboardWillChange:)
        name:UIKeyboardWillChangeFrameNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(keyboardWillHide:)
        name:UIKeyboardWillHideNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(extensionsChanged:)
        name:@"BaccusExtensionsChanged" object:nil];
    [self applyStyle];
    [self refresh];
    if (!self.featureTimer) {
        __weak BCOverlay *weakTimer = self;
        self.featureTimer = [NSTimer
            scheduledTimerWithTimeInterval:30 repeats:YES
            block:^(NSTimer *timer) {
                [weakTimer featureTick];
            }];
    }
    for (NSString *folder in @[@"BaccusDownloads", @"Download",
            @"BaccusExtensions", @"BaccusPDF"])
        BCDocumentsDir(folder);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(1.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            BCTorStartIfEnabled();
        });
    [self showWelcomeIfFirstLaunch];
    [[BCSyncManager shared] start];
    BCRegisterCredentialIdentities();
}

- (void)extensionsChanged:(NSNotification *)note {
    BCInvalidateExtensionsCache();
    if (self.sidebarOpen) [self rebuildSidebar];
    [self refresh];
}

- (void)keyboardWillChange:(NSNotification *)note {
    CGRect frame = [note.userInfo[UIKeyboardFrameEndUserInfoKey] CGRectValue];
    CGFloat height = MAX(0, self.browser.view.bounds.size.height - frame.origin.y
        - self.browser.view.safeAreaInsets.bottom);
    self.keyboardHeight = height;
    [UIView animateWithDuration:0.25 animations:^{ [self layoutOverlay]; }
        completion:^(BOOL finished) {
            if (self.sidebarOpen
                && [self.sidebarSection isEqualToString:@"tabs"])
                [self scrollSidebarToAnchor];
        }];
}

- (void)keyboardWillHide:(NSNotification *)note {
    self.keyboardHeight = 0;
    [UIView animateWithDuration:0.25 animations:^{ [self layoutOverlay]; }
        completion:^(BOOL finished) {
            if (self.sidebarOpen
                && [self.sidebarSection isEqualToString:@"tabs"])
                [self scrollSidebarToAnchor];
        }];
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)gr {
    if ([gr isKindOfClass:[UIPanGestureRecognizer class]]
        && (gr == self.addressPan
            || [gr.view isKindOfClass:[UIButton class]])) {
        if (gr == self.addressPan
            && (self.addressField.isFirstResponder
                || ![self tabSwipeEnabled]))
            return NO;
        CGPoint translation = [(UIPanGestureRecognizer *)gr
            translationInView:gr.view];
        return fabs(translation.x) >= 6
            && fabs(translation.x) > fabs(translation.y) * 1.4;
    }
    return YES;
}

- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr
    shouldRecognizeSimultaneouslyWithGestureRecognizer:(UIGestureRecognizer *)other {
    if (gr == self.addressTap || other == self.addressTap) return YES;
    if (gr == self.addressPan || other == self.addressPan) return NO;
    if ([gr isKindOfClass:[UIPanGestureRecognizer class]]
        && [gr.view isKindOfClass:[UIButton class]]) return NO;
    if ([other isKindOfClass:[UIPanGestureRecognizer class]]
        && [other.view isKindOfClass:[UIButton class]]) return NO;
    return YES;
}

@end

@interface BCWelcomeVC () <UIGestureRecognizerDelegate,
    BCEngineSessionDelegate>
@property (nonatomic) BOOL fallbackShown;
@property (nonatomic) BOOL pageFinished;
@property (nonatomic) BOOL finished;
@property (nonatomic, strong) BCEngineSession *session;
- (void)startTapped;
@end

@implementation BCWelcomeVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    BOOL loaded = NO;
    if ([BCEngineRuntime shared].geckoAvailable && !BCGeckoDisabled()
        && !BCStartupSessionHeld() && self.welcomePath.length
        && [[NSFileManager defaultManager] fileExistsAtPath:self.welcomePath]) {
        self.session = [[BCEngineRuntime shared] createSessionPrivate:NO
            delegate:self];
        UIView *content = self.session.contentView;
        content.frame = self.view.bounds;
        content.autoresizingMask = UIViewAutoresizingFlexibleWidth
            | UIViewAutoresizingFlexibleHeight;
        content.backgroundColor = [UIColor whiteColor];
        [self.view addSubview:content];
        [self.session loadURLString:
            [NSURL fileURLWithPath:self.welcomePath].absoluteString];
        loaded = YES;
        __weak BCWelcomeVC *weak = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
            (int64_t)(8.0 * NSEC_PER_SEC)),
            dispatch_get_main_queue(), ^{
                if (!weak.pageFinished) {
                    [weak.session.contentView removeFromSuperview];
                    [weak showFallbackOnce];
                }
            });
    }
    if (!loaded) [self showFallbackOnce];
}

- (void)showFallbackOnce {
    if (self.fallbackShown || self.pageFinished || self.finished)
        return;
    self.fallbackShown = YES;
    [self.session.contentView removeFromSuperview];
    [self.session close];
    self.session = nil;
    [self showFallback];
}

- (void)engineSessionDidFinishLoad:(BCEngineSession *)session {
    self.pageFinished = YES;
}

- (void)engineSession:(BCEngineSession *)session
    didFailWithError:(NSError *)error {
    NSString *failing = error.userInfo[NSURLErrorFailingURLStringErrorKey];
    if ([failing hasPrefix:@"baccus://start"]) {
        [self startTapped];
        return;
    }
    if (!self.pageFinished) [self showFallbackOnce];
}

- (void)engineSession:(BCEngineSession *)session
    didReceiveScriptMessageWithName:(NSString *)name body:(id)body {
    if ([name isEqualToString:@"baccusStart"]) [self startTapped];
}

- (void)showFallback {
    NSString *iconPath = [[NSBundle mainBundle].bundlePath
        stringByAppendingPathComponent:@"welcome/icon.png"];
    UIImageView *icon = [[UIImageView alloc] initWithFrame:
        CGRectMake((self.view.bounds.size.width - 88) / 2,
                   self.view.bounds.size.height * 0.3, 88, 88)];
    icon.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin
        | UIViewAutoresizingFlexibleRightMargin;
    if ([[NSFileManager defaultManager] fileExistsAtPath:iconPath])
        icon.image = [UIImage imageWithContentsOfFile:iconPath];
    [self.view addSubview:icon];
    UILabel *name = [[UILabel alloc] initWithFrame:
        CGRectMake(24, self.view.bounds.size.height * 0.3 + 104,
                   self.view.bounds.size.width - 48, 36)];
    name.text = @"Baccus";
    name.textAlignment = NSTextAlignmentCenter;
    name.font = [UIFont systemFontOfSize:28 weight:UIFontWeightBold];
    name.textColor = BCHex(@"#15141a");
    name.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:name];
    UIButton *start = [UIButton buttonWithType:UIButtonTypeSystem];
    start.frame = CGRectMake((self.view.bounds.size.width - 160) / 2,
        self.view.bounds.size.height * 0.3 + 168, 160, 44);
    start.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin
        | UIViewAutoresizingFlexibleRightMargin;
    [start setTitle:@"始める！" forState:UIControlStateNormal];
    [start setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    start.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    start.backgroundColor = BCHex(@"#0060df");
    start.layer.cornerRadius = 8;
    [start addTarget:self action:@selector(startTapped)
        forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:start];
}

- (void)closeTapped {
    if (self.finished) return;
    self.finished = YES;
    [self.session close];
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (void)startTapped {
    if (self.finished) return;
    self.finished = YES;
    [self.session close];
    [self dismissViewControllerAnimated:YES completion:^{
        [BCSharedOverlay() welcomeFinished];
    }];
}

- (BOOL)engineSession:(BCEngineSession *)session
    shouldLoadURLString:(NSString *)urlString isNewWindow:(BOOL)isNewWindow {
    if ([urlString hasPrefix:@"baccus://start"]) {
        [self startTapped];
        return NO;
    }
    if ([urlString hasPrefix:@"baccus://"]) return NO;
    if ([urlString hasPrefix:@"file://"]
        || [urlString hasPrefix:@"about:"]) return YES;
    if (urlString.length) {
        NSString *target = urlString;
        [self dismissViewControllerAnimated:YES completion:^{
            [BCSharedOverlay() openURLString:target];
        }];
        return NO;
    }
    return YES;
}

@end

@implementation BCChoiceVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.choiceTitle;
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.options.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *option = self.options[indexPath.row];
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    cell.textLabel.text = option[@"name"];
    if (option[@"detail"]) cell.detailTextLabel.text = option[@"detail"];
    NSString *current = BCStr(self.defaultsKey, @"");
    cell.accessoryType = [current isEqualToString:option[@"id"]]
        ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    if (option[@"swatch"]) {
        UIView *swatch = [[UIView alloc] initWithFrame:CGRectMake(0, 0, 26, 26)];
        swatch.backgroundColor = BCHex(option[@"swatch"]);
        swatch.layer.cornerRadius = 13;
        swatch.layer.borderWidth = 0.5;
        swatch.layer.borderColor = [BCMutedC() colorWithAlphaComponent:0.5].CGColor;
        cell.accessoryView = swatch;
        if ([current isEqualToString:option[@"id"]])
            cell.detailTextLabel.text = @"選択中";
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSString *value = self.options[indexPath.row][@"id"];
    if (self.defaultsKey) BCStore(self.defaultsKey, value);
    if (self.onPick) self.onPick(value);
    [BCSharedOverlay() applyStyle];
    [self.tableView reloadData];
}

@end

@implementation BCListVC

- (instancetype)initWithKind:(NSString *)kind {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _kind = [kind copy];
        _entries = @[];
        _query = @"";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = [self.kind isEqualToString:@"bookmarks"] ? @"ブックマーク"
        : [self.kind isEqualToString:@"downloads"] ? @"ダウンロード" : @"履歴";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(closeTapped)];
    UISearchBar *search = [[UISearchBar alloc]
        initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 52)];
    search.placeholder = @"検索";
    search.delegate = self;
    search.barTintColor = BCBgC();
    self.tableView.tableHeaderView = search;
    [self reloadEntries];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)reloadEntries {
    NSString *kind = self.kind;
    NSString *query = self.query;
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray *entries = BCPlacesEntries(kind, query);
        dispatch_async(dispatch_get_main_queue(), ^{
            self.entries = entries;
            [self.tableView reloadData];
        });
    });
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    self.query = searchText ?: @"";
    [self reloadEntries];
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return MAX(1, (NSInteger)self.entries.count);
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    if (!self.entries.count) {
        cell.textLabel.text = @"まだありません";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *entry = self.entries[indexPath.row];
    cell.textLabel.text = entry[@"title"];
    cell.detailTextLabel.text = entry[@"url"];
    cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    return cell;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!self.entries.count) return;
    NSString *url = self.entries[indexPath.row][@"url"];
    [self dismissViewControllerAnimated:YES completion:^{
        [BCSharedOverlay() openURLString:url];
    }];
}

@end

@implementation BCTabsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"タブ一覧";
    BCApplyThemeToVC(self);
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(closeTapped)];
    UICollectionViewFlowLayout *layout = [[UICollectionViewFlowLayout alloc] init];
    layout.sectionInset = UIEdgeInsetsMake(12, 12, 76, 12);
    self.collection = [[UICollectionView alloc]
        initWithFrame:self.view.bounds
        collectionViewLayout:layout];
    self.collection.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleHeight;
    self.collection.backgroundColor = BCBgC();
    self.collection.dataSource = self;
    self.collection.delegate = self;
    [self.collection registerClass:[UICollectionViewCell class]
        forCellWithReuseIdentifier:@"tab"];
    [self.view addSubview:self.collection];
    UIButton *newTab = [UIButton buttonWithType:UIButtonTypeSystem];
    CGFloat w = self.view.bounds.size.width;
    CGFloat h = self.view.bounds.size.height;
    newTab.frame = CGRectMake(12, h - 64, w - 24, 48);
    newTab.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleTopMargin;
    newTab.backgroundColor = BCPanelC();
    newTab.layer.cornerRadius = 12;
    [newTab setTitle:@"新しいタブ" forState:UIControlStateNormal];
    [newTab setTitleColor:BCTextC() forState:UIControlStateNormal];
    [newTab setImage:BCIcon(@"plus", 22) forState:UIControlStateNormal];
    newTab.tintColor = BCAccentC();
    newTab.titleLabel.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
    [newTab addTarget:self action:@selector(newTabTapped)
        forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:newTab];
    [self reloadTabs];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)newTabTapped {
    [self dismissViewControllerAnimated:YES completion:^{
        [BCSharedOverlay().browser newTab];
    }];
}

- (void)reloadTabs {
    NSArray *tabs = [BCSharedOverlay().browser tabEntries];
    self.tabs = tabs;
    [self.collection reloadData];
}

- (NSInteger)collectionView:(UICollectionView *)collectionView
    numberOfItemsInSection:(NSInteger)section {
    return (NSInteger)self.tabs.count;
}

- (CGSize)collectionView:(UICollectionView *)collectionView
    layout:(UICollectionViewLayout *)layout
    sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    return CGSizeMake(collectionView.bounds.size.width - 24, 44);
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView
    cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    UICollectionViewCell *cell = [collectionView
        dequeueReusableCellWithReuseIdentifier:@"tab" forIndexPath:indexPath];
    for (UIView *sub in [cell.contentView.subviews copy]) [sub removeFromSuperview];
    for (UIGestureRecognizer *gr in [cell.contentView.gestureRecognizers copy])
        [cell.contentView removeGestureRecognizer:gr];
    NSDictionary *tab = self.tabs[indexPath.row];
    BOOL suspended = [tab[@"suspended"] boolValue];
    cell.contentView.backgroundColor = BCPanelC();
    cell.contentView.layer.cornerRadius = 12;
    BOOL current = [tab[@"current"] boolValue];
    cell.contentView.layer.borderWidth = current ? 2 : 0.5;
    cell.contentView.layer.borderColor = current ? BCAccentC().CGColor
        : [BCMutedC() colorWithAlphaComponent:0.3].CGColor;
    cell.contentView.clipsToBounds = YES;
    cell.contentView.alpha = suspended ? 0.55 : 1;
    cell.contentView.tag = indexPath.item;
    NSString *host = BCHostOfUrl(tab[@"url"]);
    UIView *faviconBox = [[UIView alloc]
        initWithFrame:CGRectMake(10, 9, 26, 26)];
    faviconBox.backgroundColor = [BCMutedC() colorWithAlphaComponent:0.12];
    faviconBox.layer.cornerRadius = 8;
    [cell.contentView addSubview:faviconBox];
    UILabel *fallback = [[UILabel alloc] initWithFrame:faviconBox.bounds];
    fallback.text = [tab[@"url"] isEqualToString:@"home://page"] ? @""
        : ([tab[@"title"] length]
            ? [[tab[@"title"] substringToIndex:1] uppercaseString] : @"新");
    fallback.textAlignment = NSTextAlignmentCenter;
    fallback.textColor = BCMutedC();
    fallback.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    [faviconBox addSubview:fallback];
    UIImageView *favicon = [[UIImageView alloc]
        initWithFrame:CGRectMake(3, 3, 20, 20)];
    favicon.tintColor = BCMutedC();
    favicon.contentMode = UIViewContentModeScaleAspectFit;
    [faviconBox addSubview:favicon];
    if ([tab[@"url"] isEqualToString:@"home://page"]) {
        fallback.hidden = YES;
        faviconBox.backgroundColor = [UIColor whiteColor];
        faviconBox.clipsToBounds = YES;
        favicon.frame = faviconBox.bounds;
        favicon.contentMode = UIViewContentModeScaleAspectFill;
        NSString *iconPath = [[NSBundle mainBundle].bundlePath
            stringByAppendingPathComponent:@"AppIconWhite60x60@3x.png"];
        favicon.image = [UIImage imageWithContentsOfFile:iconPath]
            ?: [UIImage imageNamed:@"AppIconWhite60x60@3x"];
    } else if (host.length) [BCSharedOverlay()
        loadFaviconURLString:tab[@"favicon"] host:host
        imageView:favicon];
    UILabel *title = [[UILabel alloc] initWithFrame:
        CGRectMake(46, 4, cell.bounds.size.width - 46 - 40, 19)];
    title.text = [tab[@"url"] isEqualToString:@"home://page"] ? @"Home Page"
        : ([tab[@"title"] length] ? tab[@"title"] : @"新しいタブ");
    title.textColor = BCTextC();
    title.font = [UIFont systemFontOfSize:14 weight:current ? UIFontWeightSemibold : UIFontWeightMedium];
    title.lineBreakMode = NSLineBreakByTruncatingTail;
    [cell.contentView addSubview:title];
    UILabel *url = [[UILabel alloc] initWithFrame:
        CGRectMake(46, 23, cell.bounds.size.width - 46 - 40, 15)];
    url.text = [tab[@"url"] isEqualToString:@"home://page"]
        ? @"home://page"
        : ([tab[@"url"] isEqualToString:@"about:blank"] ? @""
           : tab[@"url"]);
    url.textColor = BCMutedC();
    url.font = [UIFont systemFontOfSize:11];
    url.lineBreakMode = NSLineBreakByTruncatingMiddle;
    [cell.contentView addSubview:url];
    UIButton *close = [UIButton buttonWithType:UIButtonTypeSystem];
    close.frame = CGRectMake(cell.bounds.size.width - 38, 6, 32, 32);
    [close setImage:BCIcon(@"xmark", 14) forState:UIControlStateNormal];
    close.tintColor = BCMutedC();
    close.tag = indexPath.item;
    [close addTarget:self action:@selector(closeTabTapped:)
        forControlEvents:UIControlEventTouchUpInside];
    [cell.contentView addSubview:close];
    if (suspended) {
        UILabel *badge = [[UILabel alloc] initWithFrame:
            CGRectMake(cell.bounds.size.width - 82, 13, 40, 18)];
        badge.text = @"停止中";
        badge.textAlignment = NSTextAlignmentCenter;
        badge.textColor = BCMutedC();
        badge.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        badge.backgroundColor = [BCMutedC() colorWithAlphaComponent:0.14];
        badge.layer.cornerRadius = 9;
        badge.clipsToBounds = YES;
        [cell.contentView addSubview:badge];
    }
    UIPanGestureRecognizer *pan = [[UIPanGestureRecognizer alloc]
        initWithTarget:self action:@selector(tabCellPan:)];
    [cell.contentView addGestureRecognizer:pan];
    return cell;
}

- (void)tabCellPan:(UIPanGestureRecognizer *)gr {
    UIView *view = gr.view;
    if (!view) return;
    CGFloat dx = [gr translationInView:view].x;
    if (gr.state == UIGestureRecognizerStateChanged) {
        view.transform = CGAffineTransformMakeTranslation(dx, 0);
        return;
    }
    if (gr.state == UIGestureRecognizerStateEnded
        && fabs(dx) >= 72 && view.tag < (NSInteger)self.tabs.count) {
        NSDictionary *tab = self.tabs[view.tag];
        if (dx < 0) [BCSharedOverlay() closeTabEntry:tab];
        else [BCSharedOverlay() suspendTabEntry:tab];
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
            (int64_t)(0.4 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [self reloadTabs];
            });
    }
    [UIView animateWithDuration:0.2 animations:^{
        view.transform = CGAffineTransformIdentity;
    }];
}

- (void)closeTabTapped:(UIButton *)sender {
    if (sender.tag >= (NSInteger)self.tabs.count) return;
    [BCSharedOverlay() closeTabEntry:self.tabs[sender.tag]];
    [self reloadTabs];
}

- (void)collectionView:(UICollectionView *)collectionView
    didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *tab = self.tabs[indexPath.item];
    [self dismissViewControllerAnimated:YES completion:^{
        [BCSharedOverlay() selectTabEntry:tab];
    }];
}

@end

@implementation BCExtensionsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"拡張機能";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    if (self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithBarButtonSystemItem:UIBarButtonSystemItemDone
            target:self action:@selector(closeTapped)];
    }
    UILongPressGestureRecognizer *lp = [[UILongPressGestureRecognizer alloc]
        initWithTarget:self action:@selector(rowLongPress:)];
    [self.tableView addGestureRecognizer:lp];
    [self reloadItems];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadItems];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)reloadItems {
    BCInvalidateExtensionsCache();
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSArray *items = BCInstalledExtensions();
        dispatch_async(dispatch_get_main_queue(), ^{
            self.items = items;
            [self.tableView reloadData];
        });
    });
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 2; }

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? MAX(1, (NSInteger)self.items.count) : 2;
}

- (NSString *)tableView:(UITableView *)tableView
    titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? @"インストール済み" : @"追加";
}

- (NSString *)tableView:(UITableView *)tableView
    titleForFooterInSection:(NSInteger)section {
    return section == 0
        ? @"Geckoプロファイルへ配置し、有効化します。"
          @"タップで設定ページ、長押しで管理を開きます。"
        : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    if (indexPath.section == 1) {
        cell.textLabel.text = indexPath.row == 0
            ? @"拡張機能ストアを開く" : @"ファイルから追加";
        cell.detailTextLabel.text = indexPath.row == 0
            ? @"Firefox" : @".xpi / .crx / .zip / .baccus-ext";
        cell.imageView.image = BCIcon(indexPath.row == 0 ? @"bag" : @"doc", 22);
        cell.imageView.tintColor = BCAccentC();
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    if (!self.items.count) {
        cell.textLabel.text = @"まだありません";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *item = self.items[indexPath.row];
    cell.textLabel.text = item[@"name"];
    NSString *extError = [[NSUserDefaults standardUserDefaults]
        stringForKey:[@"baccus.ext.error." stringByAppendingString:item[@"id"]]];
    cell.detailTextLabel.text = extError.length
        ? [NSString stringWithFormat:@"エラー: %@", extError]
        : [NSString stringWithFormat:@"%@・%@・タップで設定、長押しで管理",
              item[@"version"] ?: @"",
              [item[@"active"] boolValue] ? @"有効" : @"無効"];
    cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    UIImage *extIcon = BCExtensionIconImage(item);
    cell.imageView.image = extIcon ?: BCIcon(@"puzzlepiece", 22);
    cell.imageView.tintColor = extIcon ? nil : BCAccentC();
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)rowLongPress:(UILongPressGestureRecognizer *)gr {
    if (gr.state != UIGestureRecognizerStateBegan) return;
    CGPoint point = [gr locationInView:self.tableView];
    NSIndexPath *indexPath = [self.tableView indexPathForRowAtPoint:point];
    if (!indexPath || indexPath.section != 0
        || indexPath.row >= (NSInteger)self.items.count) return;
    [BCSharedOverlay() showExtensionActions:self.items[indexPath.row]];
}

- (BOOL)tableView:(UITableView *)tableView
    canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return indexPath.section == 0 && self.items.count > 0;
}

- (void)tableView:(UITableView *)tableView
    commitEditingStyle:(UITableViewCellEditingStyle)editingStyle
    forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete) return;
    NSDictionary *item = self.items[indexPath.row];
    [[BCEngineRuntime shared] removeExtensionId:item[@"id"]];
    [[NSFileManager defaultManager] removeItemAtPath:item[@"file"]
        error:nil];
    BCInvalidateExtensionsCache();
    BCApplyGeckoPrefs();
    [self reloadItems];
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 1) {
        if (indexPath.row == 0) {
            [self dismissViewControllerAnimated:YES completion:^{
                [BCSharedOverlay() openURLString:
                    @"https://addons.mozilla.org/ja/firefox/"];
            }];
        } else {
            UIDocumentPickerViewController *picker =
                [[UIDocumentPickerViewController alloc]
                    initWithDocumentTypes:@[@"public.zip-archive",
                        @"public.data"]
                    inMode:UIDocumentPickerModeImport];
            picker.delegate = self;
            picker.allowsMultipleSelection = YES;
            [self presentViewController:picker animated:YES completion:nil];
        }
        return;
    }
    if (indexPath.row >= (NSInteger)self.items.count) return;
    [BCSharedOverlay() openExtensionItem:self.items[indexPath.row]];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller
    didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    for (NSURL *source in urls) {
        NSString *dir = BCDocumentsDir(@"BaccusExtensions");
        NSString *name = source.lastPathComponent.length
            ? source.lastPathComponent : @"extension.xpi";
        NSString *dest = BCUniquePath(dir, name);
        BOOL scoped = [source startAccessingSecurityScopedResource];
        BOOL copied = [[NSFileManager defaultManager]
            copyItemAtPath:source.path toPath:dest error:nil];
        if (scoped) [source stopAccessingSecurityScopedResource];
        if (copied) {
            [BCSharedOverlay() installExtensionFile:dest];
        }
    }
    [self reloadItems];
}

@end

@implementation BCScriptEditVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.fileName;
    BCApplyThemeToVC(self);
    self.editor = [[UITextView alloc] initWithFrame:self.view.bounds];
    self.editor.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleHeight;
    self.editor.backgroundColor = BCPanelC();
    self.editor.textColor = BCTextC();
    self.editor.font = [UIFont monospacedSystemFontOfSize:13
        weight:UIFontWeightRegular];
    self.editor.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.editor.autocorrectionType = UITextAutocorrectionTypeNo;
    self.editor.text = [NSString stringWithContentsOfFile:
        BCUserscriptPath(self.fileName) encoding:NSUTF8StringEncoding error:nil] ?: @"";
    [self.view addSubview:self.editor];
    self.navigationItem.rightBarButtonItems = @[
        [[UIBarButtonItem alloc] initWithTitle:@"保存"
            style:UIBarButtonItemStyleDone target:self action:@selector(saveTapped)],
        [[UIBarButtonItem alloc] initWithTitle:@"実行"
            style:UIBarButtonItemStylePlain target:self action:@selector(runTapped)],
    ];
}

- (void)saveTapped {
    [self.editor.text writeToFile:BCUserscriptPath(self.fileName) atomically:YES
        encoding:NSUTF8StringEncoding error:nil];
    [self.navigationController popViewControllerAnimated:YES];
}

- (void)runTapped {
    [self.editor.text writeToFile:BCUserscriptPath(self.fileName) atomically:YES
        encoding:NSUTF8StringEncoding error:nil];
    NSString *address = [BCSharedOverlay() currentAddress];
    [self dismissViewControllerAnimated:YES completion:^{
        [BCSharedOverlay() runUserscriptsForAddress:address manual:YES];
    }];
}

@end

@implementation BCUserscriptsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"ユーザースクリプト";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    if (self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithBarButtonSystemItem:UIBarButtonSystemItemDone
            target:self action:@selector(closeTapped)];
    }
    [self reloadFiles];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadFiles];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)reloadFiles {
    self.files = BCUserscriptFiles();
    [self.tableView reloadData];
}

- (NSArray<NSDictionary *> *)templateScripts {
    NSString *path = [[NSBundle mainBundle].bundlePath
        stringByAppendingPathComponent:@"templates/index.json"];
    NSData *data = [NSData dataWithContentsOfFile:path];
    id obj = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    NSArray *scripts = [obj isKindOfClass:[NSDictionary class]]
        ? obj[@"userscripts"] : nil;
    return [scripts isKindOfClass:[NSArray class]] ? scripts : @[];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 3; }

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return MAX(1, (NSInteger)self.files.count);
    if (section == 1) return 2;
    return (NSInteger)[self templateScripts].count;
}

- (NSString *)tableView:(UITableView *)tableView
    titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? @"インストール済み"
        : section == 1 ? @"追加" : @"テンプレート";
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    if (indexPath.section == 1) {
        NSArray *rows = @[@"新規作成", @"ファイルから追加"];
        cell.textLabel.text = rows[indexPath.row];
        cell.detailTextLabel.text = indexPath.row == 1
            ? @".user.js / .js" : nil;
        cell.imageView.image = BCIcon(indexPath.row == 0 ? @"plus" : @"doc", 22);
        cell.imageView.tintColor = BCAccentC();
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    if (indexPath.section == 2) {
        NSDictionary *template = [self templateScripts][indexPath.row];
        cell.textLabel.text = template[@"name"];
        cell.detailTextLabel.text = @"追加";
        cell.imageView.image = BCIcon(
            @"chevron.left.forwardslash.chevron.right", 22);
        cell.imageView.tintColor = BCAccentC();
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    if (!self.files.count) {
        cell.textLabel.text = @"まだありません";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSString *file = self.files[indexPath.row];
    NSString *code = [NSString stringWithContentsOfFile:BCUserscriptPath(file)
        encoding:NSUTF8StringEncoding error:nil] ?: @"";
    cell.textLabel.text = BCUserscriptMeta(code, @"name") ?: file;
    cell.detailTextLabel.text =
        BCUserscriptMatches(code).firstObject ?: file;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    UISwitch *sw = [[UISwitch alloc] init];
    sw.onTintColor = BCAccentC();
    sw.on = BCUserscriptOn(file);
    sw.tag = indexPath.row;
    [sw addTarget:self action:@selector(scriptSwitchChanged:)
        forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)scriptSwitchChanged:(UISwitch *)sender {
    if (sender.tag >= (NSInteger)self.files.count) return;
    BCStore([@"baccus.userscript." stringByAppendingString:self.files[sender.tag]],
        @(sender.on));
}

- (BOOL)tableView:(UITableView *)tableView
    canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return indexPath.section == 0 && self.files.count > 0;
}

- (void)tableView:(UITableView *)tableView
    commitEditingStyle:(UITableViewCellEditingStyle)editingStyle
    forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete) return;
    [[NSFileManager defaultManager]
        removeItemAtPath:BCUserscriptPath(self.files[indexPath.row]) error:nil];
    [self reloadFiles];
}

- (void)createScriptNamed:(NSString *)name code:(NSString *)code {
    NSString *file = [name stringByAppendingString:@".user.js"];
    NSString *path = BCUniquePath(BCDocumentsDir(@"BaccusUserscripts"), file);
    [code writeToFile:path atomically:YES encoding:NSUTF8StringEncoding error:nil];
    [self reloadFiles];
    BCScriptEditVC *vc = [[BCScriptEditVC alloc] init];
    vc.fileName = path.lastPathComponent;
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (!self.files.count) return;
        BCScriptEditVC *vc = [[BCScriptEditVC alloc] init];
        vc.fileName = self.files[indexPath.row];
        [self.navigationController pushViewController:vc animated:YES];
        return;
    }
    if (indexPath.section == 2) {
        NSDictionary *template = [self templateScripts][indexPath.row];
        NSString *path = [[[NSBundle mainBundle].bundlePath
            stringByAppendingPathComponent:@"templates"]
            stringByAppendingPathComponent:template[@"file"] ?: @""];
        NSString *code = [NSString stringWithContentsOfFile:path
            encoding:NSUTF8StringEncoding error:nil];
        if (code.length) [self createScriptNamed:template[@"name"] code:code];
        return;
    }
    if (indexPath.row == 0) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"新規作成" message:nil
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = @"名前";
        }];
        __weak BCUserscriptsVC *weak = self;
        [ac addAction:[UIAlertAction actionWithTitle:@"作成"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *name = ac.textFields.firstObject.text;
                if (!name.length) name = @"script";
                NSString *code = [NSString stringWithFormat:
                    @"// ==UserScript==\n// @name %@\n// @match *://*/*\n"
                    @"// ==/UserScript==\n(function () {\n})();\n", name];
                [weak createScriptNamed:name code:code];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (indexPath.row == 1) {
        UIDocumentPickerViewController *picker =
            [[UIDocumentPickerViewController alloc]
                initWithDocumentTypes:@[@"public.data", @"public.text"]
                inMode:UIDocumentPickerModeImport];
        picker.delegate = self;
        picker.allowsMultipleSelection = NO;
        [self presentViewController:picker animated:YES completion:nil];
    }
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller
    didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *source = urls.firstObject;
    if (!source) return;
    NSString *name = source.lastPathComponent.length
        ? source.lastPathComponent : @"script.user.js";
    if (![name hasSuffix:@".js"]) name = [name stringByAppendingString:@".user.js"];
    NSString *dest = BCUniquePath(BCDocumentsDir(@"BaccusUserscripts"), name);
    [[NSFileManager defaultManager] copyItemAtPath:source.path toPath:dest error:nil];
    [self reloadFiles];
}

@end

@interface BCGestureFeatureVC : UITableViewController <UISearchBarDelegate>
@property (nonatomic, copy) void (^onPick)(NSDictionary *);
@property (nonatomic, strong) NSArray<NSDictionary *> *items;
@end
@implementation BCGestureFeatureVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"カスタム機能";
    self.items = BCFeatures();
    UISearchBar *search = [[UISearchBar alloc]
        initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 52)];
    search.delegate = self;
    search.placeholder = @"検索";
    self.tableView.tableHeaderView = search;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemCancel
        target:self action:@selector(closeTapped)];
}
- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)searchBar:(UISearchBar *)bar textDidChange:(NSString *)text {
    if (!text.length) self.items = BCFeatures();
    else {
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *f in BCFeatures())
            if ([f[@"title"] containsString:text]
                || [f[@"category"] containsString:text])
                [out addObject:f];
        self.items = out;
    }
    [self.tableView reloadData];
}
- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return self.items.count;
}
- (UITableViewCell *)tableView:(UITableView *)tv
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *cell = [tv dequeueReusableCellWithIdentifier:@"f"]
        ?: [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle
            reuseIdentifier:@"f"];
    NSDictionary *f = self.items[ip.row];
    cell.textLabel.text = f[@"title"];
    cell.detailTextLabel.text = f[@"category"];
    return cell;
}
- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    NSDictionary *f = self.items[ip.row];
    [self dismissViewControllerAnimated:YES completion:^{
        if (self.onPick) self.onPick(f);
    }];
}
@end

@implementation BCGestureVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"ジェスチャ";
    BCApplyThemeToVC(self);
    self.view.backgroundColor = BCBgC();
    [self buildZones];
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    for (UIView *v in [self.view.subviews copy]) [v removeFromSuperview];
    [self buildZones];
}
- (void)buildZones {
    CGRect b = self.view.bounds;
    CGFloat top = self.view.safeAreaInsets.top + 16;
    CGFloat h = b.size.height - top - self.view.safeAreaInsets.bottom - 16;
    CGFloat w = b.size.width - 32;
    CGFloat x = 16;
    CGFloat edgeW = MAX(56, w * 0.22);
    CGFloat edgeH = MAX(64, h * 0.14);
    CGFloat midH = h - edgeH * 2;
    NSArray *zones = @[
        @[@"topLeft", @"上・左", [NSValue valueWithCGRect:CGRectMake(x, top, w / 2, edgeH)]],
        @[@"topRight", @"上・右", [NSValue valueWithCGRect:CGRectMake(x + w / 2, top, w / 2, edgeH)]],
        @[@"leftUpper", @"左・上", [NSValue valueWithCGRect:CGRectMake(x, top + edgeH, edgeW, midH / 2)]],
        @[@"leftLower", @"左・下", [NSValue valueWithCGRect:CGRectMake(x, top + edgeH + midH / 2, edgeW, midH / 2)]],
        @[@"rightUpper", @"右・上", [NSValue valueWithCGRect:CGRectMake(x + w - edgeW, top + edgeH, edgeW, midH / 2)]],
        @[@"rightLower", @"右・下", [NSValue valueWithCGRect:CGRectMake(x + w - edgeW, top + edgeH + midH / 2, edgeW, midH / 2)]],
        @[@"center", @"中央（2本指）", [NSValue valueWithCGRect:CGRectMake(x + edgeW, top + edgeH, w - edgeW * 2, midH)]],
        @[@"bottomLeft", @"下・左", [NSValue valueWithCGRect:CGRectMake(x, top + h - edgeH, w / 2, edgeH)]],
        @[@"bottomRight", @"下・右", [NSValue valueWithCGRect:CGRectMake(x + w / 2, top + h - edgeH, w / 2, edgeH)]],
    ];
    for (NSArray *zone in zones) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        button.frame = [zone[2] CGRectValue];
        button.backgroundColor = BCPanelC();
        button.layer.borderWidth = 0.5;
        button.layer.borderColor = [BCMutedC() colorWithAlphaComponent:0.4].CGColor;
        button.layer.cornerRadius = 12;
        button.accessibilityIdentifier = zone[0];
        button.titleLabel.numberOfLines = 0;
        button.titleLabel.textAlignment = NSTextAlignmentCenter;
        button.titleLabel.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        [button setTitleColor:BCTextC() forState:UIControlStateNormal];
        NSString *text = [NSString stringWithFormat:@"%@\n→ %@\n← %@\n↓ %@\n↑ %@",
            zone[1],
            BCGestureActionName(BCGestureStored(zone[0], @"right")),
            BCGestureActionName(BCGestureStored(zone[0], @"left")),
            BCGestureActionName(BCGestureStored(zone[0], @"down")),
            BCGestureActionName(BCGestureStored(zone[0], @"up"))];
        [button setTitle:text forState:UIControlStateNormal];
        [button addTarget:self action:@selector(zoneTapped:)
            forControlEvents:UIControlEventTouchUpInside];
        [self.view addSubview:button];
    }
}
- (void)zoneTapped:(UIButton *)sender {
    NSString *zone = sender.accessibilityIdentifier;
    NSDictionary *names = @{@"leftUpper": @"左・上", @"leftLower": @"左・下",
        @"rightUpper": @"右・上", @"rightLower": @"右・下",
        @"topLeft": @"上・左", @"topRight": @"上・右",
        @"bottomLeft": @"下・左", @"bottomRight": @"下・右",
        @"center": @"中央（2本指）"};
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:names[zone] message:nil
        preferredStyle:UIAlertControllerStyleActionSheet];
    __weak BCGestureVC *weak = self;
    NSArray *dirs = @[@[@"right", @"→ 右へ"], @[@"left", @"← 左へ"],
        @[@"down", @"↓ 下へ"], @[@"up", @"↑ 上へ"]];
    for (NSArray *dir in dirs) {
        NSString *title = [NSString stringWithFormat:@"%@：%@",
            dir[1], BCGestureActionName(BCGestureStored(zone, dir[0]))];
        [ac addAction:[UIAlertAction actionWithTitle:title
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                [weak pickActionForZone:zone dir:dir[0] title:dir[1]];
            }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = sender;
    ac.popoverPresentationController.sourceRect = sender.bounds;
    [self presentViewController:ac animated:YES completion:nil];
}
- (void)pickActionForZone:(NSString *)zone dir:(NSString *)dir title:(NSString *)title {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:title message:nil
        preferredStyle:UIAlertControllerStyleActionSheet];
    __weak BCGestureVC *weak = self;
    for (NSDictionary *item in BCGestureActions()) {
        [ac addAction:[UIAlertAction actionWithTitle:item[@"name"]
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *key = [NSString stringWithFormat:
                    @"baccus.gesture.%@.%@", zone, dir];
                [[NSUserDefaults standardUserDefaults]
                    setObject:item[@"id"] forKey:key];
                for (UIView *v in [weak.view.subviews copy])
                    [v removeFromSuperview];
                [weak buildZones];
            }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:@"カスタム機能…"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            [weak pickFeatureForZone:zone dir:dir];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = self.view;
    ac.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:ac animated:YES completion:nil];
}
- (void)pickFeatureForZone:(NSString *)zone dir:(NSString *)dir {
    BCGestureFeatureVC *vc = [[BCGestureFeatureVC alloc] init];
    __weak BCGestureVC *weak = self;
    vc.onPick = ^(NSDictionary *feature) {
        NSString *key = [NSString stringWithFormat:
            @"baccus.gesture.%@.%@", zone, dir];
        [[NSUserDefaults standardUserDefaults] setObject:
            [@"feature:" stringByAppendingString:feature[@"key"]]
            forKey:key];
        for (UIView *v in [weak.view.subviews copy]) [v removeFromSuperview];
        [weak buildZones];
    };
    UINavigationController *nav = [[UINavigationController alloc]
        initWithRootViewController:vc];
    [self presentViewController:nav animated:YES completion:nil];
}
@end


@implementation BCPhotoEditVC {
    UIImageView *_preview;
    NSMutableDictionary *_values;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"写真を編集";
    BCApplyThemeToVC(self);
    self.view.backgroundColor = BCBgC();
    _values = [NSMutableDictionary dictionary];
    _preview = [[UIImageView alloc] init];
    _preview.contentMode = UIViewContentModeScaleAspectFill;
    _preview.clipsToBounds = YES;
    _preview.layer.cornerRadius = 16;
    _preview.image = BCPhotoThemeImage();
    _preview.backgroundColor = BCPanelC();
    [self.view addSubview:_preview];
    NSArray *rows = @[
        @[@"拡大", @"baccus.theme.photo.scale", @50, @300, @100],
        @[@"透明度", @"baccus.theme.photo.opacity", @10, @100, @100],
        @[@"横位置", @"baccus.theme.photo.offsetX", @-200, @200, @0],
        @[@"縦位置", @"baccus.theme.photo.offsetY", @-200, @200, @0],
        @[@"回転", @"baccus.theme.photo.rotation", @-180, @180, @0],
        @[@"彩度", @"baccus.theme.photo.saturation", @0, @200, @100],
        @[@"コントラスト", @"baccus.theme.photo.contrast", @50, @150, @100],
        @[@"オーバーレイ", @"baccus.theme.photo.overlay", @0, @80, @40],
        @[@"ぼかし", @"baccus.theme.photo.blur", @0, @24, @6],
        @[@"明るさ", @"baccus.theme.photo.brightness", @-50, @50, @0],
    ];
    CGFloat y = 0;
    for (NSArray *row in rows) {
        _values[row[1]] = @(BCNum(row[1], [row[4] doubleValue]));
        UILabel *label = [[UILabel alloc] init];
        label.text = row[0];
        label.font = [UIFont systemFontOfSize:13];
        label.textColor = BCTextC();
        label.tag = 1000 + y;
        [self.view addSubview:label];
        UISlider *slider = [[UISlider alloc] init];
        slider.minimumValue = [row[2] floatValue];
        slider.maximumValue = [row[3] floatValue];
        slider.value = [_values[row[1]] floatValue];
        slider.accessibilityIdentifier = row[1];
        slider.tag = 2000 + y;
        [slider addTarget:self action:@selector(changed:)
            forControlEvents:UIControlEventValueChanged];
        [self.view addSubview:slider];
        y++;
    }
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithTitle:@"適用" style:UIBarButtonItemStyleDone
        target:self action:@selector(applyTapped)];
    [self refreshPreview];
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    CGRect b = self.view.bounds;
    CGFloat top = self.view.safeAreaInsets.top + 12;
    _preview.frame = CGRectMake(16, top, b.size.width - 32, 220);
    CGFloat y = top + 232;
    for (NSInteger i = 0; i < 10; i++) {
        UILabel *label = [self.view viewWithTag:1000 + i];
        UISlider *slider = [self.view viewWithTag:2000 + i];
        label.frame = CGRectMake(16, y, 96, 28);
        slider.frame = CGRectMake(116, y, b.size.width - 132, 28);
        y += 34;
    }
}
- (void)changed:(UISlider *)slider {
    _values[slider.accessibilityIdentifier] = @(slider.value);
    [self refreshPreview];
}
- (void)refreshPreview {
    double scale = [_values[@"baccus.theme.photo.scale"] doubleValue] / 100.0;
    double x = [_values[@"baccus.theme.photo.offsetX"] doubleValue];
    double y = [_values[@"baccus.theme.photo.offsetY"] doubleValue];
    double rot = [_values[@"baccus.theme.photo.rotation"] doubleValue]
        * M_PI / 180.0;
    _preview.transform = CGAffineTransformConcat(
        CGAffineTransformMakeScale(scale, scale),
        CGAffineTransformConcat(CGAffineTransformMakeRotation(rot),
            CGAffineTransformMakeTranslation(x, y)));
    _preview.alpha = [_values[@"baccus.theme.photo.opacity"] doubleValue]
        / 100.0;
}
- (void)applyTapped {
    for (NSString *key in _values) BCStore(key, _values[key]);
    double sat = [_values[@"baccus.theme.photo.saturation"] doubleValue]
        / 100.0;
    double con = [_values[@"baccus.theme.photo.contrast"] doubleValue]
        / 100.0;
    if ((sat != 1.0 || con != 1.0) && BCPhotoThemeImage()) {
        CIImage *input = [CIImage imageWithCGImage:
            BCPhotoThemeImage().CGImage];
        CIFilter *filter = [CIFilter filterWithName:@"CIColorControls"];
        [filter setValue:input forKey:kCIInputImageKey];
        [filter setValue:@(sat) forKey:kCIInputSaturationKey];
        [filter setValue:@(con) forKey:kCIInputContrastKey];
        CIContext *ctx = [CIContext contextWithOptions:nil];
        CGImageRef out = [ctx createCGImage:filter.outputImage
            fromRect:filter.outputImage.extent];
        if (out) {
            UIImage *image = [UIImage imageWithCGImage:out];
            [UIImageJPEGRepresentation(image, 0.88)
                writeToFile:BCPhotoThemePath() atomically:YES];
            CGImageRelease(out);
            BCStore(@"baccus.theme.photo.saturation", @100);
            BCStore(@"baccus.theme.photo.contrast", @100);
        }
    }
    BCApplyThemeToVC(self);
    [BCSharedOverlay() applyPhotoTheme];
    [self.navigationController popViewControllerAnimated:YES];
}
@end

// 同期・入力・互換・DRM・初回導線
#import <MultipeerConnectivity/MultipeerConnectivity.h>
#import <SafariServices/SafariServices.h>
#import <CommonCrypto/CommonCryptor.h>
#import <CommonCrypto/CommonKeyDerivation.h>
#import <CommonCrypto/CommonDigest.h>
extern CCCryptorStatus CCCryptorGCM(CCOperation op, CCAlgorithm alg,
    const void *key, size_t keyLength, const void *iv, size_t ivLength,
    const void *aData, size_t aDataLength, const void *dataIn,
    size_t dataInLength, void *dataOut, size_t *dataOutMoved,
    void *tag, size_t tagLength);

static NSString *BCHostOf(NSString *url) {
    NSURL *u = [NSURL URLWithString:url ?: @""];
    return u.host.lowercaseString ?: @"";
}
static NSData *BCRandomData(NSUInteger n) {
    NSMutableData *d = [NSMutableData dataWithLength:n];
    SecRandomCopyBytes(kSecRandomDefault, n, d.mutableBytes);
    return d;
}
static NSString *BCHexData(NSData *d) {
    NSMutableString *s = [NSMutableString string];
    const unsigned char *b = d.bytes;
    for (NSUInteger i = 0; i < d.length; i++) [s appendFormat:@"%02x", b[i]];
    return s;
}
static NSData *BCDataHex(NSString *s) {
    NSMutableData *d = [NSMutableData data];
    for (NSUInteger i = 0; i + 1 < s.length; i += 2) {
        unsigned int v = 0;
        [[NSScanner scannerWithString:[s substringWithRange:NSMakeRange(i, 2)]]
            scanHexInt:&v];
        unsigned char c = (unsigned char)v;
        [d appendBytes:&c length:1];
    }
    return d;
}
static NSData *BCSyncKey(NSString *secret, NSData *salt) {
    NSMutableData *key = [NSMutableData dataWithLength:32];
    CCKeyDerivationPBKDF(kCCPBKDF2, secret.UTF8String, secret.length,
        salt.bytes, salt.length, kCCPRFHmacAlgSHA256, 120000,
        key.mutableBytes, key.length);
    return key;
}
static NSData *BCSyncEncrypt(NSData *plain, NSString *secret) {
    NSData *salt = BCRandomData(16), *iv = BCRandomData(12);
    NSData *key = BCSyncKey(secret, salt);
    NSMutableData *out = [NSMutableData dataWithLength:plain.length + 16];
    size_t outLen = 0; unsigned char tag[16];
    CCCryptorStatus st = CCCryptorGCM(kCCEncrypt, kCCAlgorithmAES,
        key.bytes, key.length, iv.bytes, iv.length, NULL, 0,
        plain.bytes, plain.length, out.mutableBytes, &outLen, tag, 16);
    if (st != kCCSuccess) return nil;
    out.length = outLen;
    NSMutableData *pkg = [NSMutableData data];
    [pkg appendData:[@"BCS1" dataUsingEncoding:NSUTF8StringEncoding]];
    [pkg appendData:salt]; [pkg appendData:iv];
    [pkg appendBytes:tag length:16]; [pkg appendData:out];
    return pkg;
}
static NSData *BCSyncDecrypt(NSData *pkg, NSString *secret) {
    if (pkg.length < 4 + 16 + 12 + 16) return nil;
    if (![[pkg subdataWithRange:NSMakeRange(0, 4)]
            isEqualToData:[@"BCS1" dataUsingEncoding:NSUTF8StringEncoding]])
        return nil;
    NSData *salt = [pkg subdataWithRange:NSMakeRange(4, 16)];
    NSData *iv = [pkg subdataWithRange:NSMakeRange(20, 12)];
    NSData *tag = [pkg subdataWithRange:NSMakeRange(32, 16)];
    NSData *cipher = [pkg subdataWithRange:NSMakeRange(48, pkg.length - 48)];
    NSData *key = BCSyncKey(secret, salt);
    NSMutableData *out = [NSMutableData dataWithLength:cipher.length];
    size_t outLen = 0;
    CCCryptorStatus st = CCCryptorGCM(kCCDecrypt, kCCAlgorithmAES,
        key.bytes, key.length, iv.bytes, iv.length, NULL, 0,
        cipher.bytes, cipher.length, out.mutableBytes, &outLen,
        (void *)tag.bytes, 16);
    if (st != kCCSuccess) return nil;
    out.length = outLen;
    return out;
}
static NSString *BCSyncSecret(BOOL create) {
    NSDictionary *q = @{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"app.kyrokage-ame.baccus.sync",
        (__bridge id)kSecAttrAccount: @"pairing",
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne};
    CFTypeRef r = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &r) == errSecSuccess && r) {
        NSData *d = (__bridge_transfer NSData *)r;
        return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
    }
    if (!create) return nil;
    NSString *secret = BCHexData(BCRandomData(24));
    NSMutableDictionary *add = [q mutableCopy];
    [add removeObjectForKey:(__bridge id)kSecReturnData];
    [add removeObjectForKey:(__bridge id)kSecMatchLimit];
    add[(__bridge id)kSecValueData] = [secret dataUsingEncoding:NSUTF8StringEncoding];
    add[(__bridge id)kSecAttrAccessible] =
        (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
    SecItemAdd((__bridge CFDictionaryRef)add, NULL);
    return secret;
}
static void BCSyncSetSecret(NSString *secret) {
    NSDictionary *q = @{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"app.kyrokage-ame.baccus.sync",
        (__bridge id)kSecAttrAccount: @"pairing"};
    SecItemDelete((__bridge CFDictionaryRef)q);
    NSMutableDictionary *add = [q mutableCopy];
    add[(__bridge id)kSecValueData] = [secret dataUsingEncoding:NSUTF8StringEncoding];
    add[(__bridge id)kSecAttrAccessible] =
        (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
    SecItemAdd((__bridge CFDictionaryRef)add, NULL);
}
static BOOL BCSyncOn(NSString *key) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    id v = [d objectForKey:[@"baccus.sync." stringByAppendingString:key]];
    return v ? [v boolValue] : YES;
}
static NSDictionary *BCSyncPayload(void) {
    NSMutableDictionary *p = [NSMutableDictionary dictionary];
    p[@"kind"] = @"baccus-sync"; p[@"version"] = @1;
    p[@"time"] = @([[NSDate date] timeIntervalSince1970]);
    p[@"device"] = [UIDevice currentDevice].name ?: @"Baccus";
    if (BCSyncOn(@"bookmarks")) p[@"bookmarks"] = BCPlacesEntries(@"bookmarks", @"");
    if (BCSyncOn(@"history")) p[@"history"] = BCPlacesEntries(@"history", @"");
    if (BCSyncOn(@"tabs")) {
        NSMutableArray *tabs = [NSMutableArray array];
        for (NSDictionary *t in [BCSharedOverlay().browser tabEntries] ?: @[])
            if ([t[@"url"] length]) [tabs addObject:@{@"title": t[@"title"] ?: @"",
                @"url": t[@"url"]}];
        p[@"tabs"] = tabs;
    }
    if (BCSyncOn(@"passwords")) p[@"passwords"] = BCPasswords();
    if (BCSyncOn(@"settings")) {
        NSMutableDictionary *defaults = [NSMutableDictionary dictionary];
        NSDictionary *all = [[NSUserDefaults standardUserDefaults]
            dictionaryRepresentation];
        for (NSString *key in all)
            if (([key hasPrefix:@"baccus."] || [key hasPrefix:@"rf.f."])
                && ![key hasPrefix:@"baccus.sync."]
                && ![key hasPrefix:@"baccus.migration."]
                && ![key isEqualToString:@"baccus.passwords.fallback"]
                && ![key hasPrefix:@"baccus.tor.httpsProxy"]
                && ![key isEqualToString:@"baccus.lock.until"]
                && ![key isEqualToString:@"baccus.backup.last"]
                && ![key hasPrefix:@"baccus.ext.error."])
                if ([NSJSONSerialization isValidJSONObject:@{@"v": all[key]}])
                    defaults[key] = all[key];
        p[@"settings"] = defaults;
        NSData *photo = [NSData dataWithContentsOfFile:BCPhotoThemePath()];
        if (photo) p[@"themePhoto"] =
            [photo base64EncodedStringWithOptions:0];
    }
    return p;
}
static void BCSyncMergePlaces(NSString *kind, NSArray *incoming) {
    if (![incoming isKindOfClass:[NSArray class]]) return;
    NSString *key = [@"baccus.places." stringByAppendingString:kind];
    NSMutableArray *cur = [[[NSUserDefaults standardUserDefaults]
        arrayForKey:key] mutableCopy] ?: [NSMutableArray array];
    NSMutableSet *urls = [NSMutableSet set];
    for (NSDictionary *e in cur) if (e[@"url"]) [urls addObject:e[@"url"]];
    for (NSDictionary *e in incoming)
        if ([e isKindOfClass:[NSDictionary class]] && [e[@"url"] length]
            && ![urls containsObject:e[@"url"]]) {
            [cur addObject:e]; [urls addObject:e[@"url"]];
        }
    [[NSUserDefaults standardUserDefaults] setObject:cur forKey:key];
}
static void BCSyncApply(NSDictionary *p) {
    if (![p[@"kind"] isEqualToString:@"baccus-sync"]) return;
    BCSyncMergePlaces(@"bookmarks", p[@"bookmarks"]);
    BCSyncMergePlaces(@"history", p[@"history"]);
    if ([p[@"passwords"] isKindOfClass:[NSArray class]]) {
        NSMutableArray *cur = BCPasswords();
        NSMutableSet *seen = [NSMutableSet set];
        for (NSDictionary *e in cur)
            [seen addObject:[NSString stringWithFormat:@"%@|%@",
                e[@"host"] ?: e[@"url"] ?: @"", e[@"username"] ?: e[@"user"] ?: @""]];
        for (NSDictionary *e in p[@"passwords"]) {
            NSString *id = [NSString stringWithFormat:@"%@|%@",
                e[@"host"] ?: e[@"url"] ?: @"", e[@"username"] ?: e[@"user"] ?: @""];
            if (![seen containsObject:id]) { [cur addObject:e]; [seen addObject:id]; }
        }
        BCSavePasswords(cur);
    }
    double remoteTime = [p[@"time"] doubleValue];
    double localTime = [[NSUserDefaults standardUserDefaults]
        doubleForKey:@"baccus.sync.settingsTime"];
    if ([p[@"settings"] isKindOfClass:[NSDictionary class]]
        && remoteTime >= localTime) {
        for (NSString *key in p[@"settings"])
            if (([key hasPrefix:@"baccus."] || [key hasPrefix:@"rf.f."])
                && ![key hasPrefix:@"baccus.sync."]
                && ![key hasPrefix:@"baccus.migration."]
                && ![key isEqualToString:@"baccus.passwords.fallback"]
                && ![key hasPrefix:@"baccus.tor.httpsProxy"])
                [[NSUserDefaults standardUserDefaults]
                    setObject:p[@"settings"][key] forKey:key];
        [[NSUserDefaults standardUserDefaults] setDouble:remoteTime
            forKey:@"baccus.sync.settingsTime"];
        if ([p[@"themePhoto"] isKindOfClass:[NSString class]]) {
            NSData *photo = [[NSData alloc] initWithBase64EncodedString:
                p[@"themePhoto"] options:0];
            if (photo) [photo writeToFile:BCPhotoThemePath() atomically:YES];
        }
        BCApplyGeckoPrefs();
        [BCSharedOverlay() applyStyle];
        [BCSharedOverlay() applyPhotoTheme];
    }
    if ([p[@"tabs"] isKindOfClass:[NSArray class]])
        [[NSUserDefaults standardUserDefaults] setObject:p[@"tabs"]
            forKey:@"baccus.sync.remoteTabs"];
    [[NSUserDefaults standardUserDefaults] setDouble:
        [[NSDate date] timeIntervalSince1970] forKey:@"baccus.sync.lastTime"];
    BCStore(@"baccus.sync.lastDevice", p[@"device"] ?: @"");
}

@interface BCSyncManager () <MCSessionDelegate,
    MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate>
@property (nonatomic, strong) MCSession *session;
@property (nonatomic, strong) MCNearbyServiceAdvertiser *advertiser;
@property (nonatomic, strong) MCNearbyServiceBrowser *browser;
@property (nonatomic, strong) NSTimer *timer;
+ (instancetype)shared;
- (void)start;
- (void)stop;
- (void)sendNow;
- (NSString *)statusText;
@end
@implementation BCSyncManager
+ (instancetype)shared {
    static BCSyncManager *s = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [[BCSyncManager alloc] init]; });
    return s;
}
- (void)start {
    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"baccus.sync.enabled"])
        return;
    if (self.session) return;
    NSString *name = [UIDevice currentDevice].name ?: @"Baccus";
    if (name.length > 40) name = [name substringToIndex:40];
    MCPeerID *peer = [[MCPeerID alloc] initWithDisplayName:name];
    self.session = [[MCSession alloc] initWithPeer:peer
        securityIdentity:nil encryptionPreference:MCEncryptionRequired];
    self.session.delegate = self;
    self.advertiser = [[MCNearbyServiceAdvertiser alloc] initWithPeer:peer
        discoveryInfo:@{@"app": @"baccus"} serviceType:@"baccus-sync"];
    self.advertiser.delegate = self;
    [self.advertiser startAdvertisingPeer];
    self.browser = [[MCNearbyServiceBrowser alloc] initWithPeer:peer
        serviceType:@"baccus-sync"];
    self.browser.delegate = self;
    [self.browser startBrowsingForPeers];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:60 repeats:YES
        block:^(NSTimer *t) { [[BCSyncManager shared] sendNow]; }];
}
- (void)stop {
    [self.timer invalidate]; self.timer = nil;
    [self.advertiser stopAdvertisingPeer];
    [self.browser stopBrowsingForPeers];
    [self.session disconnect];
    self.advertiser = nil; self.browser = nil; self.session = nil;
}
- (void)sendNow {
    if (!self.session.connectedPeers.count) return;
    NSString *secret = BCSyncSecret(NO);
    if (!secret.length) return;
    NSData *json = [NSJSONSerialization dataWithJSONObject:BCSyncPayload()
        options:0 error:nil];
    NSData *pkg = json ? BCSyncEncrypt(json, secret) : nil;
    if (!pkg) return;
    [self.session sendData:pkg toPeers:self.session.connectedPeers
        withMode:MCSessionSendDataReliable error:nil];
}
- (NSString *)statusText {
    if (![[NSUserDefaults standardUserDefaults] boolForKey:@"baccus.sync.enabled"])
        return @"オフ";
    if (self.session.connectedPeers.count)
        return [NSString stringWithFormat:@"接続中 %lu台",
            (unsigned long)self.session.connectedPeers.count];
    return @"待機中";
}
- (void)session:(MCSession *)session peer:(MCPeerID *)peerID
    didChangeState:(MCSessionState)state {
    if (state == MCSessionStateConnected)
        dispatch_async(dispatch_get_main_queue(), ^{ [self sendNow]; });
}
- (void)session:(MCSession *)session didReceiveData:(NSData *)data
    fromPeer:(MCPeerID *)peerID {
    NSString *secret = BCSyncSecret(NO);
    NSData *json = secret.length ? BCSyncDecrypt(data, secret) : nil;
    if (!json) return;
    id obj = [NSJSONSerialization JSONObjectWithData:json options:0 error:nil];
    if ([obj isKindOfClass:[NSDictionary class]])
        dispatch_async(dispatch_get_main_queue(), ^{ BCSyncApply(obj); });
}
- (void)session:(MCSession *)s didReceiveStream:(NSInputStream *)stream
    withName:(NSString *)name fromPeer:(MCPeerID *)peer {}
- (void)session:(MCSession *)s didStartReceivingResourceWithName:(NSString *)name
    fromPeer:(MCPeerID *)peer withProgress:(NSProgress *)progress {}
- (void)session:(MCSession *)s didFinishReceivingResourceWithName:(NSString *)name
    fromPeer:(MCPeerID *)peer atURL:(NSURL *)url withError:(NSError *)error {}
- (void)advertiser:(MCNearbyServiceAdvertiser *)advertiser
    didReceiveInvitationFromPeer:(MCPeerID *)peerID
    withContext:(NSData *)context
    invitationHandler:(void (^)(BOOL, MCSession *))handler {
    handler(YES, self.session);
}
- (void)browser:(MCNearbyServiceBrowser *)browser foundPeer:(MCPeerID *)peerID
    withDiscoveryInfo:(NSDictionary *)info {
    [browser invitePeer:peerID toSession:self.session withContext:nil timeout:20];
}
- (void)browser:(MCNearbyServiceBrowser *)browser lostPeer:(MCPeerID *)peerID {}
@end

static void BCBiometricGate(NSString *reason, void (^done)(BOOL)) {
    if (![[NSUserDefaults standardUserDefaults]
            boolForKey:@"baccus.password.biometric"]) { done(YES); return; }
    LAContext *ctx = [[LAContext alloc] init];
    NSError *err = nil;
    if (![ctx canEvaluatePolicy:LAPolicyDeviceOwnerAuthentication
            error:&err]) { done(YES); return; }
    [ctx evaluatePolicy:LAPolicyDeviceOwnerAuthentication
        localizedReason:reason ?: @"Baccus" reply:^(BOOL ok, NSError *e) {
            dispatch_async(dispatch_get_main_queue(), ^{ done(ok); });
        }];
}
static NSMutableArray<NSDictionary *> *BCCards(void) {
    NSDictionary *q = @{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"app.kyrokage-ame.baccus.cards",
        (__bridge id)kSecAttrAccount: @"vault",
        (__bridge id)kSecReturnData: @YES,
        (__bridge id)kSecMatchLimit: (__bridge id)kSecMatchLimitOne};
    CFTypeRef r = NULL;
    if (SecItemCopyMatching((__bridge CFDictionaryRef)q, &r) == errSecSuccess && r) {
        NSData *d = (__bridge_transfer NSData *)r;
        id obj = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
        if ([obj isKindOfClass:[NSArray class]]) return [obj mutableCopy];
    }
    return [NSMutableArray array];
}
static void BCSaveCards(NSArray *items) {
    NSData *data = [NSJSONSerialization dataWithJSONObject:items ?: @[]
        options:0 error:nil];
    if (!data) return;
    NSDictionary *q = @{(__bridge id)kSecClass: (__bridge id)kSecClassGenericPassword,
        (__bridge id)kSecAttrService: @"app.kyrokage-ame.baccus.cards",
        (__bridge id)kSecAttrAccount: @"vault"};
    SecItemDelete((__bridge CFDictionaryRef)q);
    NSMutableDictionary *add = [q mutableCopy];
    add[(__bridge id)kSecValueData] = data;
    add[(__bridge id)kSecAttrAccessible] =
        (__bridge id)kSecAttrAccessibleWhenUnlockedThisDeviceOnly;
    SecItemAdd((__bridge CFDictionaryRef)add, NULL);
}
static void BCRegisterCredentialIdentities(void) {
    Class storeClass = NSClassFromString(@"ASCredentialIdentityStore");
    Class identityClass = NSClassFromString(@"ASPasswordCredentialIdentity");
    Class serviceClass = NSClassFromString(@"ASCredentialServiceIdentifier");
    if (!storeClass || !identityClass || !serviceClass) return;
    id store = [storeClass performSelector:@selector(sharedStore)];
    NSMutableArray *ids = [NSMutableArray array];
    for (NSDictionary *e in BCPasswords()) {
        NSString *host = e[@"host"] ?: BCHostOf(e[@"url"]);
        if (!host.length || ![e[@"username"] length]) continue;
        id service = ((id (*)(id, SEL, id, NSInteger))objc_msgSend)(
            [serviceClass alloc],
            NSSelectorFromString(@"initWithIdentifier:type:"), host, 0);
        id identity = ((id (*)(id, SEL, id, id, id))objc_msgSend)(
            [identityClass alloc],
            NSSelectorFromString(
                @"initWithServiceIdentifier:user:recordIdentifier:"),
            service, e[@"username"], e[@"id"] ?: host);
        if (identity) [ids addObject:identity];
    }
    SEL sel = NSSelectorFromString(@"replaceCredentialIdentities:completion:");
    if ([store respondsToSelector:sel]) {
        void (^completion)(BOOL, NSError *) = ^(BOOL ok, NSError *err) {};
        ((void (*)(id, SEL, id, id))objc_msgSend)(store, sel, ids, completion);
    }
}
static NSString *BCAutofillJS(NSDictionary *entry, NSDictionary *card) {
    NSString *user = BCJSEscape(entry[@"username"] ?: @"");
    NSString *pass = BCJSEscape(entry[@"password"] ?: @"");
    NSString *num = BCJSEscape(card[@"number"] ?: @"");
    NSString *exp = BCJSEscape(card[@"expiry"] ?: @"");
    NSString *cvc = BCJSEscape(card[@"cvc"] ?: @"");
    NSString *name = BCJSEscape(card[@"name"] ?: @"");
    return [NSString stringWithFormat:
        @"(function(){function set(el,v){if(!el||!v)return;"
        @"el.focus();el.value=v;"
        @"el.dispatchEvent(new Event('input',{bubbles:true}));"
        @"el.dispatchEvent(new Event('change',{bubbles:true}));}"
        @"var pw=document.querySelector('input[type=password]');"
        @"var forms=pw?[pw.form||document]:[document];"
        @"forms.forEach(function(f){"
        @"set(f.querySelector('input[autocomplete=username],"
        @"input[type=email],input[name*=user i],input[name*=mail i],"
        @"input[id*=user i],input[id*=mail i]'),'%@');"
        @"set(f.querySelector('input[type=password]'),'%@');});"
        @"set(document.querySelector('input[autocomplete=cc-number],"
        @"input[name*=card i],input[name*=ccnum i]'),'%@');"
        @"set(document.querySelector('input[autocomplete=cc-exp],"
        @"input[name*=expir i]'),'%@');"
        @"set(document.querySelector('input[autocomplete=cc-csc],"
        @"input[name*=cvc i],input[name*=cvv i]'),'%@');"
        @"set(document.querySelector('input[autocomplete=cc-name],"
        @"input[name*=cardname i]'),'%@');})();",
        user, pass, num, exp, cvc, name];
}
static BOOL BCHostMatches(NSString *host, NSString *domain) {
    return [host isEqualToString:domain]
        || [host hasSuffix:[@"." stringByAppendingString:domain]];
}
static NSDictionary *BCDrmService(NSString *address, NSString *host) {
    NSURL *url = [NSURL URLWithString:address ?: @""];
    NSString *path = url.path.lowercaseString ?: @"";
    NSArray *rows = @[
        @[@"netflix", @"Netflix", @"netflix.com"],
        @[@"primevideo", @"Prime Video", @"primevideo.com"],
        @[@"disneyplus", @"Disney+", @"disneyplus.com"],
        @[@"tver", @"TVer", @"tver.jp"],
        @[@"hulu", @"Hulu", @"hulu.jp"],
        @[@"unext", @"U-NEXT", @"u-next.jp"],
        @[@"abema", @"ABEMA", @"abema.tv"],
        @[@"spotify", @"Spotify", @"spotify.com"],
        @[@"dazn", @"DAZN", @"dazn.com"],
        @[@"wowow", @"WOWOW", @"wowow.co.jp"],
        @[@"lemino", @"Lemino", @"lemino.docomo.ne.jp"],
        @[@"fod", @"FOD", @"fod.fujitv.co.jp"],
        @[@"paravi", @"Paravi", @"paravi.jp"],
        @[@"hulu", @"Hulu", @"hulu.com"],
        @[@"max", @"Max", @"max.com"],
        @[@"paramountplus", @"Paramount+", @"paramountplus.com"],
        @[@"peacock", @"Peacock", @"peacocktv.com"],
    ];
    for (NSArray *row in rows)
        if (BCHostMatches(host, row[2]))
            return @{@"id": row[0], @"name": row[1]};
    BOOL amazon = BCHostMatches(host, @"amazon.co.jp")
        || BCHostMatches(host, @"amazon.com");
    BOOL videoPath = [path containsString:@"/gp/video"]
        || [path containsString:@"/gp/primevideo"]
        || [path containsString:@"/primevideo"]
        || [path containsString:@"/video/detail"]
        || [path containsString:@"/video/"];
    if (amazon && videoPath)
        return @{@"id": @"primevideo", @"name": @"Prime Video"};
    return nil;
}
static NSString *BCCompatJS(void) {
    return @"(function(){if(window.__baccusCompat)return;"
        @"window.__baccusCompat=1;"
        @"try{Object.defineProperty(navigator,'userAgentData',"
        @"{get:function(){return{brands:[{brand:'Firefox',version:'162'},"
        @"{brand:'Baccus',version:'1'}],mobile:true,platform:'iOS',"
        @"getHighEntropyValues:function(){return Promise.resolve({"
        @"architecture:'arm',bitness:'64',mobile:true,model:'iPhone',"
        @"platform:'iOS',platformVersion:'18.7',uaFullVersion:'162.0'});}};}});"
        @"}catch(e){}"
        @"try{Object.defineProperty(navigator,'platform',"
        @"{get:function(){return'iPhone';}});}catch(e){}"
        @"try{Object.defineProperty(navigator,'maxTouchPoints',"
        @"{get:function(){return 5;}});}catch(e){}"
        @"try{if(!window.MediaKeys||!navigator.requestMediaKeySystemAccess){"
        @"window.__baccusNoEme=1;}}catch(e){}"
        @"})();";
}

@interface BCSyncVC : UITableViewController <AVCaptureMetadataOutputObjectsDelegate>
@property (nonatomic, strong) AVCaptureSession *capture;
@end
@interface BCPasswordVC : UITableViewController
@end
@interface BCGuideVC : UITableViewController
@end
@interface BCSettingsSearchVC : UITableViewController <UISearchResultsUpdating>
@property (nonatomic, strong) NSArray<NSDictionary *> *all;
@property (nonatomic, strong) NSArray<NSDictionary *> *shown;
@end

@implementation BCSyncVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"同期";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
}
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.tableView reloadData];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 3; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    return s == 0 ? 2 : s == 1 ? 6 : 5;
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return @[@"Wi-Fi / Bluetooth", @"同期するもの", @"ペアリング"][s];
}
- (UITableViewCell *)tableView:(UITableView *)t
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (ip.section == 0 && ip.row == 0) {
        UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
        cell.textLabel.text = @"自動同期";
        cell.detailTextLabel.text = @"同じWi-Fi内 / Bluetooth";
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = [d boolForKey:@"baccus.sync.enabled"];
        sw.onTintColor = BCAccentC();
        [sw addTarget:self action:@selector(syncSwitch:)
            forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    if (ip.section == 0)
        return [self rowCell:@"状態"
            detail:[BCSyncManager shared].statusText icon:nil];
    if (ip.section == 1) {
        NSArray *rows = @[@[@"ブックマーク", @"bookmarks"],
            @[@"履歴", @"history"], @[@"開いているタブ", @"tabs"],
            @[@"パスワード", @"passwords"], @[@"設定", @"settings"],
            @[@"テーマ", @"settings"]];
        UITableViewCell *cell = BCBaseCell(UITableViewCellStyleDefault);
        cell.textLabel.text = rows[ip.row][0];
        UISwitch *sw = [[UISwitch alloc] init];
        sw.on = BCSyncOn(rows[ip.row][1]);
        sw.onTintColor = BCAccentC();
        sw.accessibilityIdentifier = rows[ip.row][1];
        [sw addTarget:self action:@selector(categorySwitch:)
            forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSArray *rows = @[@"QRコードを表示", @"QRコードを読み取る",
        @"コードを入力", @"今すぐ同期", @"相手のタブ"];
    NSString *detail = ip.row == 4
        ? [NSString stringWithFormat:@"%lu件",
            (unsigned long)[d arrayForKey:@"baccus.sync.remoteTabs"].count]
        : nil;
    return [self rowCell:rows[ip.row] detail:detail icon:nil];
}
- (UITableViewCell *)rowCell:(NSString *)title detail:(NSString *)detail
    icon:(NSString *)icon {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleValue1);
    cell.textLabel.text = title;
    cell.detailTextLabel.text = detail;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}
- (void)syncSwitch:(UISwitch *)sw {
    [[NSUserDefaults standardUserDefaults] setBool:sw.on
        forKey:@"baccus.sync.enabled"];
    if (sw.on) { BCSyncSecret(YES); [[BCSyncManager shared] start]; }
    else [[BCSyncManager shared] stop];
    [self.tableView reloadData];
}
- (void)categorySwitch:(UISwitch *)sw {
    [[NSUserDefaults standardUserDefaults] setBool:sw.on
        forKey:[@"baccus.sync." stringByAppendingString:
            sw.accessibilityIdentifier]];
}
- (void)showPairingQR {
    NSString *secret = BCSyncSecret(YES);
    NSString *text = [NSString stringWithFormat:
        @"baccus-sync://pair?code=%@", secret];
    NSData *data = [text dataUsingEncoding:NSISOLatin1StringEncoding];
    CIFilter *filter = [CIFilter filterWithName:@"CIQRCodeGenerator"];
    [filter setValue:data forKey:@"inputMessage"];
    [filter setValue:@"M" forKey:@"inputCorrectionLevel"];
    CIImage *image = [filter outputImage];
    UIViewController *vc = [[UIViewController alloc] init];
    vc.title = @"ペアリング";
    vc.view.backgroundColor = [UIColor whiteColor];
    UIImageView *iv = [[UIImageView alloc] initWithFrame:
        CGRectMake(40, 140, self.view.bounds.size.width - 80,
            self.view.bounds.size.width - 80)];
    iv.image = [UIImage imageWithCIImage:
        [image imageByApplyingTransform:CGAffineTransformMakeScale(10, 10)]];
    iv.contentMode = UIViewContentModeScaleAspectFit;
    [vc.view addSubview:iv];
    UILabel *label = [[UILabel alloc] initWithFrame:
        CGRectMake(20, CGRectGetMaxY(iv.frame) + 16,
            self.view.bounds.size.width - 40, 60)];
    label.numberOfLines = 0;
    label.textAlignment = NSTextAlignmentCenter;
    label.text = @"相手のBaccusで読み取る";
    [vc.view addSubview:label];
    [self.navigationController pushViewController:vc animated:YES];
}
- (void)scanPairingQR {
    AVCaptureDevice *device = [AVCaptureDevice
        defaultDeviceWithMediaType:AVMediaTypeVideo];
    if (!device) return;
    NSError *err = nil;
    AVCaptureDeviceInput *input = [AVCaptureDeviceInput
        deviceInputWithDevice:device error:&err];
    if (!input) return;
    self.capture = [[AVCaptureSession alloc] init];
    [self.capture addInput:input];
    AVCaptureMetadataOutput *output = [[AVCaptureMetadataOutput alloc] init];
    [self.capture addOutput:output];
    [output setMetadataObjectsDelegate:self queue:dispatch_get_main_queue()];
    output.metadataObjectTypes = @[AVMetadataObjectTypeQRCode];
    UIViewController *vc = [[UIViewController alloc] init];
    vc.title = @"QRコード";
    AVCaptureVideoPreviewLayer *layer = [AVCaptureVideoPreviewLayer
        layerWithSession:self.capture];
    layer.frame = vc.view.bounds;
    layer.videoGravity = AVLayerVideoGravityResizeAspectFill;
    [vc.view.layer addSublayer:layer];
    [self.navigationController pushViewController:vc animated:YES];
    [self.capture startRunning];
}
- (void)captureOutput:(AVCaptureOutput *)output
    didOutputMetadataObjects:(NSArray *)objects
    fromConnection:(AVCaptureConnection *)connection {
    for (AVMetadataMachineReadableCodeObject *obj in objects) {
        NSString *value = obj.stringValue ?: @"";
        NSRange r = [value rangeOfString:@"code="];
        if (r.location == NSNotFound) continue;
        NSString *code = [value substringFromIndex:r.location + 5];
        code = [code componentsSeparatedByString:@"&"].firstObject;
        if (code.length < 16) continue;
        [self.capture stopRunning];
        BCSyncSetSecret(code);
        [[NSUserDefaults standardUserDefaults] setBool:YES
            forKey:@"baccus.sync.enabled"];
        [[BCSyncManager shared] stop];
        [[BCSyncManager shared] start];
        [self.navigationController popViewControllerAnimated:YES];
        [self.tableView reloadData];
        return;
    }
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.section != 2) return;
    if (ip.row == 0) [self showPairingQR];
    else if (ip.row == 1) [self scanPairingQR];
    else if (ip.row == 2) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"コードを入力" message:nil
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *f) {
            f.autocapitalizationType = UITextAutocapitalizationTypeNone;
            f.autocorrectionType = UITextAutocorrectionTypeNo;
        }];
        __weak BCSyncVC *weak = self;
        [ac addAction:[UIAlertAction actionWithTitle:@"保存"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *code = ac.textFields.firstObject.text ?: @"";
                if (code.length < 16) return;
                BCSyncSetSecret(code);
                [[NSUserDefaults standardUserDefaults] setBool:YES
                    forKey:@"baccus.sync.enabled"];
                [[BCSyncManager shared] stop];
                [[BCSyncManager shared] start];
                [weak.tableView reloadData];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (ip.row == 3) {
        [[BCSyncManager shared] start];
        [[BCSyncManager shared] sendNow];
        [self.tableView reloadData];
    } else if (ip.row == 4) {
        NSArray *tabs = [[NSUserDefaults standardUserDefaults]
            arrayForKey:@"baccus.sync.remoteTabs"] ?: @[];
        [BCSharedOverlay() showGenericListTitle:@"相手のタブ" items:tabs
            onSelect:^(NSDictionary *item) {
                [BCSharedOverlay() openURLString:item[@"url"]];
            } onDelete:nil];
    }
}
@end

@implementation BCPasswordVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"パスワード";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
        target:self action:@selector(addTapped)];
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 4; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    if (s == 0) return MAX(1, (NSInteger)BCPasswords().count);
    if (s == 1) return MAX(1, (NSInteger)BCCards().count);
    return s == 2 ? 3 : 3;
}
- (NSString *)tableView:(UITableView *)t titleForHeaderInSection:(NSInteger)s {
    return @[@"保存済み", @"カード", @"自動入力", @"外部マネージャー"][s];
}
- (UITableViewCell *)tableView:(UITableView *)t
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (ip.section == 0) {
        NSArray *items = BCPasswords();
        if (!items.count) {
            UITableViewCell *c = BCBaseCell(UITableViewCellStyleDefault);
            c.textLabel.text = @"なし";
            return c;
        }
        NSDictionary *e = items[ip.row];
        UITableViewCell *c = BCBaseCell(UITableViewCellStyleSubtitle);
        c.textLabel.text = e[@"host"] ?: BCHostOf(e[@"url"]);
        c.detailTextLabel.text = e[@"username"] ?: e[@"user"] ?: @"";
        return c;
    }
    if (ip.section == 1) {
        NSArray *items = BCCards();
        if (!items.count) {
            UITableViewCell *c = BCBaseCell(UITableViewCellStyleDefault);
            c.textLabel.text = @"カードを追加";
            return c;
        }
        NSDictionary *e = items[ip.row];
        NSString *num = e[@"number"] ?: @"";
        UITableViewCell *c = BCBaseCell(UITableViewCellStyleSubtitle);
        c.textLabel.text = num.length > 4
            ? [@"•••• " stringByAppendingString:
                [num substringFromIndex:num.length - 4]] : @"カード";
        c.detailTextLabel.text = e[@"expiry"] ?: @"";
        return c;
    }
    if (ip.section == 2) {
        NSArray *rows = @[@[@"自動入力", @"baccus.password.autofill"],
            @[@"生体認証で保護", @"baccus.password.biometric"],
            @[@"キーチェーンに登録", @""]];
        UITableViewCell *c = BCBaseCell(UITableViewCellStyleDefault);
        c.textLabel.text = rows[ip.row][0];
        if (ip.row < 2) {
            UISwitch *sw = [[UISwitch alloc] init];
            sw.on = [d objectForKey:rows[ip.row][1]]
                ? [d boolForKey:rows[ip.row][1]] : YES;
            sw.onTintColor = BCAccentC();
            sw.accessibilityIdentifier = rows[ip.row][1];
            [sw addTarget:self action:@selector(switchChanged:)
                forControlEvents:UIControlEventValueChanged];
            c.accessoryView = sw;
            c.selectionStyle = UITableViewCellSelectionStyleNone;
        } else c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return c;
    }
    NSArray *rows = @[@"Bitwardenを開く", @"1Passwordを開く",
        @"iOSのパスワードを開く"];
    UITableViewCell *c = BCBaseCell(UITableViewCellStyleDefault);
    c.textLabel.text = rows[ip.row];
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return c;
}
- (void)switchChanged:(UISwitch *)sw {
    [[NSUserDefaults standardUserDefaults] setBool:sw.on
        forKey:sw.accessibilityIdentifier];
}
- (void)addTapped {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"パスワードを追加" message:nil
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = @"サイト"; f.keyboardType = UIKeyboardTypeURL;
        f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = @"ユーザー名";
        f.autocapitalizationType = UITextAutocapitalizationTypeNone;
    }];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *f) {
        f.placeholder = @"パスワード"; f.secureTextEntry = YES;
    }];
    __weak BCPasswordVC *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"保存"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSMutableArray *items = BCPasswords();
            NSString *host = BCHostOf(ac.textFields[0].text);
            if (!host.length) host = ac.textFields[0].text ?: @"";
            [items addObject:@{@"id": [NSUUID UUID].UUIDString,
                @"host": host, @"username": ac.textFields[1].text ?: @"",
                @"password": ac.textFields[2].text ?: @""}];
            BCSavePasswords(items);
            BCRegisterCredentialIdentities();
            [weak.tableView reloadData];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}
- (void)addCard {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"カードを追加" message:nil
        preferredStyle:UIAlertControllerStyleAlert];
    for (NSString *ph in @[@"番号", @"有効期限 MM/YY", @"CVC", @"名前"])
        [ac addTextFieldWithConfigurationHandler:^(UITextField *f) {
            f.placeholder = ph;
            f.keyboardType = UIKeyboardTypeNumberPad;
        }];
    __weak BCPasswordVC *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"保存"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSMutableArray *items = BCCards();
            [items addObject:@{@"number": ac.textFields[0].text ?: @"",
                @"expiry": ac.textFields[1].text ?: @"",
                @"cvc": ac.textFields[2].text ?: @"",
                @"name": ac.textFields[3].text ?: @""}];
            BCSaveCards(items);
            [weak.tableView reloadData];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}
- (BOOL)tableView:(UITableView *)t canEditRowAtIndexPath:(NSIndexPath *)ip {
    return ip.section < 2;
}
- (void)tableView:(UITableView *)t commitEditingStyle:(UITableViewCellEditingStyle)s
    forRowAtIndexPath:(NSIndexPath *)ip {
    if (s != UITableViewCellEditingStyleDelete) return;
    if (ip.section == 0) {
        NSMutableArray *items = BCPasswords();
        if (ip.row < (NSInteger)items.count) [items removeObjectAtIndex:ip.row];
        BCSavePasswords(items);
        BCRegisterCredentialIdentities();
    } else {
        NSMutableArray *items = BCCards();
        if (ip.row < (NSInteger)items.count) [items removeObjectAtIndex:ip.row];
        BCSaveCards(items);
    }
    [t reloadData];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    if (ip.section == 0 && BCPasswords().count) {
        NSDictionary *e = BCPasswords()[ip.row];
        BCBiometricGate(@"パスワードを表示", ^(BOOL ok) {
            if (!ok) return;
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:e[@"host"] message:e[@"username"]
                preferredStyle:UIAlertControllerStyleActionSheet];
            [ac addAction:[UIAlertAction actionWithTitle:@"入力する"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    BCEngineSession *session =
                        [BCSharedOverlay().browser currentSession];
                    [session evaluateJavaScript:
                        BCAutofillJS(e, BCCards().firstObject) completion:nil];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"コピー"
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [UIPasteboard generalPasteboard].string = e[@"password"];
                }]];
            [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
                style:UIAlertActionStyleCancel handler:nil]];
            ac.popoverPresentationController.sourceView = self.view;
            ac.popoverPresentationController.sourceRect = self.view.bounds;
            [self presentViewController:ac animated:YES completion:nil];
        });
    } else if (ip.section == 1) {
        if (!BCCards().count) [self addCard];
        else {
            NSDictionary *card = BCCards()[ip.row];
            BCBiometricGate(@"カードを入力", ^(BOOL ok) {
                if (!ok) return;
                BCEngineSession *session =
                    [BCSharedOverlay().browser currentSession];
                [session evaluateJavaScript:BCAutofillJS(nil, card)
                    completion:nil];
            });
        }
    } else if (ip.section == 2 && ip.row == 2) {
        BCRegisterCredentialIdentities();
    } else if (ip.section == 3) {
        NSArray *urls = @[@"bitwarden://", @"onepassword://",
            @"App-Prefs:PASSWORDS"];
        NSURL *url = [NSURL URLWithString:urls[ip.row]];
        [[UIApplication sharedApplication] openURL:url options:@{}
            completionHandler:^(BOOL ok) {
                if (!ok && ip.row < 2) {
                    NSString *web = ip.row == 0
                        ? @"https://vault.bitwarden.com/"
                        : @"https://my.1password.com/";
                    [BCSharedOverlay() openURLString:web];
                }
            }];
    }
}
@end

@implementation BCGuideVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"使い方";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
}
- (NSArray<NSArray<NSString *> *> *)rows {
    return @[
        @[@"検索・アドレス", @"下のバーをタップ"],
        @[@"タブ", @"サイドバー、または検索部分をスワイプ"],
        @[@"よく使う機能", @"サイドバー一番下のMy"],
        @[@"設定を探す", @"設定の検索"],
        @[@"同期", @"設定＞同期"],
        @[@"パスワード", @"設定＞パスワード"],
        @[@"拡張機能", @"設定＞拡張機能"],
        @[@"ジェスチャ", @"設定＞見た目＞ジェスチャ"],
        @[@"画面分割・PiP", @"Myから追加"],
        @[@"Tor", @"設定＞プライバシー"],
        @[@"動画サービス", @"公式アプリで開く"],
    ];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    return (NSInteger)[self rows].count;
}
- (UITableViewCell *)tableView:(UITableView *)t
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = BCBaseCell(UITableViewCellStyleSubtitle);
    c.textLabel.text = [self rows][ip.row][0];
    c.detailTextLabel.text = [self rows][ip.row][1];
    c.selectionStyle = UITableViewCellSelectionStyleNone;
    return c;
}
@end

@implementation BCSettingsSearchVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"設定を検索";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    NSMutableArray *all = [NSMutableArray array];
    NSArray *base = @[
        @[@"同期", @"sync"], @[@"パスワード", @"password"],
        @[@"使い方", @"guide"], @[@"拡張機能", @"extensions"],
        @[@"カスタム機能", @"custom"], @[@"ジェスチャ", @"gesture"],
        @[@"テーマ", @"theme"], @[@"Tor", @"tor"],
        @[@"ホームページ", @"home"], @[@"ユーザースクリプト", @"scripts"],
    ];
    for (NSArray *r in base)
        [all addObject:@{@"title": r[0], @"action": r[1]}];
    for (NSDictionary *f in BCFeatures())
        if ([f[@"title"] length])
            [all addObject:@{@"title": f[@"title"],
                @"detail": f[@"genre"] ?: @"", @"action": @"custom"}];
    self.all = all;
    self.shown = all;
    UISearchController *search = [[UISearchController alloc]
        initWithSearchResultsController:nil];
    search.searchResultsUpdater = self;
    search.obscuresBackgroundDuringPresentation = NO;
    search.searchBar.placeholder = @"検索";
    self.navigationItem.searchController = search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
}
- (void)updateSearchResultsForSearchController:(UISearchController *)sc {
    NSString *q = sc.searchBar.text ?: @"";
    if (!q.length) self.shown = self.all;
    else {
        NSMutableArray *out = [NSMutableArray array];
        for (NSDictionary *e in self.all)
            if ([e[@"title"] localizedCaseInsensitiveContainsString:q]
                || [e[@"detail"] localizedCaseInsensitiveContainsString:q])
                [out addObject:e];
        self.shown = out;
    }
    [self.tableView reloadData];
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    return (NSInteger)self.shown.count;
}
- (UITableViewCell *)tableView:(UITableView *)t
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    NSDictionary *e = self.shown[ip.row];
    UITableViewCell *c = BCBaseCell(UITableViewCellStyleSubtitle);
    c.textLabel.text = e[@"title"];
    c.detailTextLabel.text = e[@"detail"];
    c.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    NSString *action = self.shown[ip.row][@"action"];
    UIViewController *vc = nil;
    if ([action isEqualToString:@"sync"])
        vc = [[BCSyncVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    else if ([action isEqualToString:@"password"])
        vc = [[BCPasswordVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    else if ([action isEqualToString:@"guide"])
        vc = [[BCGuideVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    else if ([action isEqualToString:@"extensions"])
        vc = [[BCExtensionsVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    else if ([action isEqualToString:@"custom"])
        vc = [[BCCustomVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    else if ([action isEqualToString:@"gesture"])
        vc = [[BCGestureVC alloc] init];
    else if ([action isEqualToString:@"home"])
        vc = [[BCHomeWidgetsVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    else if ([action isEqualToString:@"scripts"])
        vc = [[BCUserscriptsVC alloc] initWithStyle:UITableViewStyleInsetGrouped];
    if (vc) [self.navigationController pushViewController:vc animated:YES];
    else [self.navigationController popViewControllerAnimated:YES];
}
@end

static void BCCompatCheck(NSString *address, UIViewController *presenter) {
    NSString *host = BCHostOf(address);
    if (!host.length) return;
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    BCEngineSession *session = [BCSharedOverlay().browser currentSession];
    if ([d boolForKey:@"baccus.compat.enabled"])
        [session evaluateJavaScript:BCCompatJS() completion:nil];
    if ([d boolForKey:@"baccus.password.autofill"]) {
        for (NSDictionary *e in BCPasswords()) {
            NSString *eh = e[@"host"] ?: BCHostOf(e[@"url"]);
            if (eh.length && BCHostMatches(host, eh)) {
                BCBiometricGate(@"自動入力", ^(BOOL ok) {
                    if (ok) [session evaluateJavaScript:
                        BCAutofillJS(e, nil) completion:nil];
                });
                break;
            }
        }
    }
    NSDictionary *service = BCDrmService(address, host);
    if (!service) return;
    if (![d objectForKey:@"baccus.drm.webtab"]
        || [d boolForKey:@"baccus.drm.webtab"]) {
        if (![d boolForKey:@"baccus.tor.enabled"]) return;
    }
    NSString *key = [@"baccus.drm.notice."
        stringByAppendingString:service[@"id"]];
    if ([d boolForKey:key]) return;
    static BOOL presenting = NO;
    if (presenting) return;
    UIViewController *top = presenter;
    while (top.presentedViewController)
        top = top.presentedViewController;
    if (!top || !top.view.window || top.isBeingPresented
        || top.isBeingDismissed
        || [top isKindOfClass:[UIAlertController class]])
        return;
    presenting = YES;
    [d setBool:YES forKey:key];
    NSString *message = @"保護付き動画はDRM再生タブで開けます。"
        @"Torがオンの間はDRM再生タブへ自動で切り替えません。";
    if ([d boolForKey:@"baccus.tor.enabled"])
        message = [message stringByAppendingString:
            @"Torがオンのため、このページは地域判定で開けない場合が"
            @"あります。アプリやSafariで開くとTor経由になりません。"];
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:service[@"name"]
        message:message
        preferredStyle:UIAlertControllerStyleAlert];
    UIAlertAction *appAction = [UIAlertAction
        actionWithTitle:@"アプリで開く"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            presenting = NO;
            NSURL *url = [NSURL URLWithString:address];
            [[UIApplication sharedApplication] openURL:url
                options:@{UIApplicationOpenURLOptionUniversalLinksOnly: @YES}
                completionHandler:^(BOOL ok) {
                    if (ok) return;
                    UIViewController *host2 = presenter;
                    while (host2.presentedViewController)
                        host2 = host2.presentedViewController;
                    if (!host2.view.window) return;
                    UIAlertController *fail = [UIAlertController
                        alertControllerWithTitle:service[@"name"]
                        message:@"アプリが見つかりませんでした。"
                        preferredStyle:UIAlertControllerStyleAlert];
                    [fail addAction:[UIAlertAction
                        actionWithTitle:@"Safariで開く"
                        style:UIAlertActionStyleDefault
                        handler:^(UIAlertAction *a2) {
                            SFSafariViewController *sf =
                                [[SFSafariViewController alloc]
                                    initWithURL:url];
                            [host2 presentViewController:sf animated:YES
                                completion:nil];
                        }]];
                    [fail addAction:[UIAlertAction actionWithTitle:@"閉じる"
                        style:UIAlertActionStyleCancel handler:nil]];
                    [host2 presentViewController:fail animated:YES
                        completion:nil];
                }];
        }];
    [ac addAction:appAction];
    ac.preferredAction = appAction;
    [ac addAction:[UIAlertAction actionWithTitle:@"Safariで開く"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            presenting = NO;
            SFSafariViewController *sf = [[SFSafariViewController alloc]
                initWithURL:[NSURL URLWithString:address]];
            [top presentViewController:sf animated:YES completion:nil];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"このまま見る"
        style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
            presenting = NO;
        }]];
    [top presentViewController:ac animated:YES completion:nil];
}


// アップデート・バグ報告（サーバーなし、GitHubのみ）
static NSString *BCUpdateDir(void) {
    NSString *dir = [NSSearchPathForDirectoriesInDomains(
        NSDocumentDirectory, NSUserDomainMask, YES).firstObject
        stringByAppendingPathComponent:@"BaccusUpdates"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}
static NSString *BCSHA256File(NSString *path) {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data) return @"";
    unsigned char digest[CC_SHA256_DIGEST_LENGTH];
    CC_SHA256(data.bytes, (CC_LONG)data.length, digest);
    NSMutableString *hex = [NSMutableString string];
    for (int i = 0; i < CC_SHA256_DIGEST_LENGTH; i++)
        [hex appendFormat:@"%02x", digest[i]];
    return hex;
}
static NSString *BCAnonReport(void) {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    NSInteger features = 0;
    for (NSString *k in d.dictionaryRepresentation.allKeys)
        if ([k hasPrefix:@"rf.f."] || [k hasPrefix:@"baccus.feature."])
            features++;
    NSString *extDir = [NSSearchPathForDirectoriesInDomains(
        NSDocumentDirectory, NSUserDomainMask, YES).firstObject
        stringByAppendingPathComponent:@"BaccusExtensions"];
    NSInteger exts = [[NSFileManager defaultManager]
        contentsOfDirectoryAtPath:extDir error:nil].count;
    return [NSString stringWithFormat:
        @"Baccus 1.0 (Gecko 162.0)\n"
        @"iOS %@ / %@\n"
        @"Tor: %@ / JITオフ: %@\n"
        @"互換モード: %@ / 同期: %@\n"
        @"カスタム機能キー: %ld / 拡張機能: %ld\n"
        @"アップデート: %@",
        UIDevice.currentDevice.systemVersion,
        UIDevice.currentDevice.model,
        [d boolForKey:@"baccus.tor.enabled"] ? @"オン" : @"オフ",
        [d boolForKey:@"baccus.jit.off"] ? @"オン" : @"オフ",
        [d boolForKey:@"baccus.compat.enabled"] ? @"オン" : @"オフ",
        [d boolForKey:@"baccus.sync.enabled"] ? @"オン" : @"オフ",
        (long)features, (long)exts,
        [d stringForKey:@"baccus.update.mode"] ?: @"manual"];
}

@interface BCUpdateVC : UITableViewController
@property (nonatomic, copy) NSString *status;
@property (nonatomic, copy) NSString *assetURL;
@property (nonatomic, copy) NSString *assetName;
@property (nonatomic, copy) NSString *assetDigest;
@end
@implementation BCUpdateVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"アップデート";
    self.status = @"未確認";
}
- (NSInteger)numberOfSectionsInTableView:(UITableView *)t { return 2; }
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    return s == 0 ? 4 : 3;
}
- (UITableViewCell *)tableView:(UITableView *)t
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc]
        initWithStyle:UITableViewCellStyleValue1 reuseIdentifier:nil];
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (ip.section == 0) {
        NSArray *rows = @[
            @[@"現在", @"1.0 / Gecko 162.0"],
            @[@"更新方法",
              @{@"off": @"オフ", @"manual": @"手動確認のみ",
                @"notify": @"通知のみ", @"auto": @"自動更新"}[
                [d stringForKey:@"baccus.update.mode"] ?: @"manual"]],
            @[@"通知",
              [d boolForKey:@"baccus.update.notify"] ? @"オン" : @"オフ"],
            @[@"状態", self.status ?: @""]];
        c.textLabel.text = rows[ip.row][0];
        c.detailTextLabel.text = rows[ip.row][1];
    } else {
        c.textLabel.text = @[@"アップデートを確認", @"ダウンロードして適用",
            @"前版に戻す（ロールバック）"][ip.row];
    }
    return c;
}
- (void)check {
    self.status = @"確認中";
    [self.tableView reloadData];
    NSString *api =
        @"https://api.github.com/repos/kyrokage-ame/Baccus/releases/latest";
    NSMutableURLRequest *req = [NSMutableURLRequest
        requestWithURL:[NSURL URLWithString:api]];
    [req setValue:@"application/vnd.github+json"
        forHTTPHeaderField:@"Accept"];
    __weak BCUpdateVC *weak = self;
    [[[NSURLSession sharedSession] dataTaskWithRequest:req
        completionHandler:^(NSData *data, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            NSInteger httpStatus = [resp
                isKindOfClass:[NSHTTPURLResponse class]]
                ? [(NSHTTPURLResponse *)resp statusCode] : 0;
            if (err || !data || httpStatus >= 400) {
                weak.status = @"確認できませんでした";
                [weak.tableView reloadData];
                NSInteger code = 3020;
                NSString *message = @"The update check failed.";
                if (httpStatus >= 400) {
                    code = httpStatus;
                    message = BCHTTPErrorMessage(httpStatus);
                } else if (err) {
                    BCClassifyNSError(err, &code, &message);
                }
                BCShowErrorGame(weak, code, message,
                    ^{ [weak check]; });
                return;
            }
            id json = [NSJSONSerialization JSONObjectWithData:data
                options:0 error:nil];
            NSDictionary *rel = [json isKindOfClass:[NSArray class]]
                ? [json firstObject] : json;
            NSString *tag = rel[@"tag_name"] ?: @"";
            weak.assetURL = nil;
            for (NSDictionary *a in rel[@"assets"] ?: @[]) {
                NSString *name = a[@"name"] ?: @"";
                if ([name containsString:@"ios"] &&
                    [name hasSuffix:@".ipa"]) {
                    weak.assetName = name;
                    weak.assetURL = a[@"browser_download_url"];
                    weak.assetDigest = a[@"digest"];
                    break;
                }
            }
            weak.status = weak.assetURL
                ? [NSString stringWithFormat:@"%@: %@", tag, weak.assetName]
                : [NSString stringWithFormat:@"%@（iOS用なし）", tag];
            NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
            [d setObject:tag forKey:@"baccus.update.lastTag"];
            NSString *mode = [d stringForKey:@"baccus.update.mode"]
                ?: @"manual";
            if (weak.assetURL && [mode isEqualToString:@"auto"])
                [weak downloadAndApply];
            else if (weak.assetURL && [d boolForKey:@"baccus.update.notify"]
                && ![mode isEqualToString:@"off"]) {
                UIAlertController *ac = [UIAlertController
                    alertControllerWithTitle:@"アップデート"
                    message:weak.status
                    preferredStyle:UIAlertControllerStyleAlert];
                [ac addAction:[UIAlertAction actionWithTitle:@"閉じる"
                    style:UIAlertActionStyleCancel handler:nil]];
                [weak presentViewController:ac animated:YES completion:nil];
            }
            [weak.tableView reloadData];
        });
    }] resume];
}
- (void)downloadAndApply {
    if (!self.assetURL) { [self check]; return; }
    self.status = @"ダウンロード中";
    [self.tableView reloadData];
    __weak BCUpdateVC *weak = self;
    [[[NSURLSession sharedSession]
        downloadTaskWithURL:[NSURL URLWithString:self.assetURL]
        completionHandler:^(NSURL *loc, NSURLResponse *resp, NSError *err) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (err || !loc) {
                weak.status = @"ダウンロード失敗";
                [weak.tableView reloadData];
                NSInteger code = 3019;
                NSString *message = @"The download failed.";
                if (err) BCClassifyNSError(err, &code, &message);
                BCShowErrorGame(weak, code, message,
                    ^{ [weak downloadAndApply]; });
                return;
            }
            NSString *dest = [BCUpdateDir()
                stringByAppendingPathComponent:weak.assetName];
            NSString *prev = [BCUpdateDir()
                stringByAppendingPathComponent:@"previous.ipa"];
            NSFileManager *fm = NSFileManager.defaultManager;
            if ([fm fileExistsAtPath:dest]) {
                [fm removeItemAtPath:prev error:nil];
                [fm copyItemAtPath:dest toPath:prev error:nil];
            }
            [fm removeItemAtPath:dest error:nil];
            [fm copyItemAtPath:loc.path toPath:dest error:nil];
            NSString *sha = BCSHA256File(dest);
            NSString *want = [weak.assetDigest
                stringByReplacingOccurrencesOfString:@"sha256:" withString:@""];
            if (want.length && ![want isEqualToString:sha]) {
                weak.status = @"署名検証失敗（sha256不一致）";
                [fm removeItemAtPath:dest error:nil];
                [weak.tableView reloadData];
                BCShowErrorGame(weak, 3021,
                    @"Signature verification failed.",
                    ^{ [weak downloadAndApply]; });
                return;
            }
            weak.status = [NSString stringWithFormat:
                @"取得済み sha256 %@", [sha substringToIndex:12]];
            [weak.tableView reloadData];
            UIActivityViewController *share =
                [[UIActivityViewController alloc]
                    initWithActivityItems:@[[NSURL fileURLWithPath:dest]]
                    applicationActivities:nil];
            [weak presentViewController:share animated:YES completion:nil];
        });
    }] resume];
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if (ip.section == 0 && ip.row == 1) {
        NSArray *modes = @[@"manual", @"notify", @"auto", @"off"];
        NSString *cur = [d stringForKey:@"baccus.update.mode"] ?: @"manual";
        NSUInteger i = [modes indexOfObject:cur];
        [d setObject:modes[(i + 1) % modes.count]
            forKey:@"baccus.update.mode"];
        [self.tableView reloadData];
    } else if (ip.section == 0 && ip.row == 2) {
        [d setBool:![d boolForKey:@"baccus.update.notify"]
            forKey:@"baccus.update.notify"];
        [self.tableView reloadData];
    } else if (ip.section == 1 && ip.row == 0) {
        [self check];
    } else if (ip.section == 1 && ip.row == 1) {
        [self downloadAndApply];
    } else if (ip.section == 1 && ip.row == 2) {
        NSString *prev = [BCUpdateDir()
            stringByAppendingPathComponent:@"previous.ipa"];
        if (![[NSFileManager defaultManager] fileExistsAtPath:prev]) {
            self.status = @"前版がありません";
            [self.tableView reloadData];
            return;
        }
        UIActivityViewController *share =
            [[UIActivityViewController alloc]
                initWithActivityItems:@[[NSURL fileURLWithPath:prev]]
                applicationActivities:nil];
        [self presentViewController:share animated:YES completion:nil];
    }
}
@end

@interface BCBugReportVC : UITableViewController
@end
@implementation BCBugReportVC
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"バグ報告";
}
- (NSInteger)tableView:(UITableView *)t numberOfRowsInSection:(NSInteger)s {
    return 4;
}
- (UITableViewCell *)tableView:(UITableView *)t
    cellForRowAtIndexPath:(NSIndexPath *)ip {
    UITableViewCell *c = [[UITableViewCell alloc]
        initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    NSArray *rows = @[
        @[@"GitHub Issueで報告", @"匿名化した環境情報付き"],
        @[@"環境情報をコピー", @"個人情報・URL・履歴は含みません"],
        @[@"ログをコピー", @"既存のログ機構（変更なし）"],
        @[@"再現情報をコピー", @"Tor/JIT/互換/機能数/拡張数"]];
    c.textLabel.text = rows[ip.row][0];
    c.detailTextLabel.text = rows[ip.row][1];
    return c;
}
- (void)tableView:(UITableView *)t didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [t deselectRowAtIndexPath:ip animated:YES];
    NSString *report = BCAnonReport();
    if (ip.row == 0) {
        NSString *body = [NSString stringWithFormat:
            @"## 症状\n\n## 再現手順\n\n## 環境\n```\n%@\n```", report];
        NSString *url = [NSString stringWithFormat:
            @"https://github.com/kyrokage-ame/Baccus/issues/new?title=%@&body=%@",
            [@"[Bug] " stringByAddingPercentEncodingWithAllowedCharacters:
                NSCharacterSet.URLQueryAllowedCharacterSet],
            [body stringByAddingPercentEncodingWithAllowedCharacters:
                NSCharacterSet.URLQueryAllowedCharacterSet]];
        [[UIApplication sharedApplication] openURL:[NSURL URLWithString:url]
            options:@{} completionHandler:nil];
    } else if (ip.row == 2) {
        [UIPasteboard generalPasteboard].string = BCLogReport();
    } else {
        [UIPasteboard generalPasteboard].string = report;
    }
}
@end


@interface BCAdFreeVC ()
@property (nonatomic, strong) UITextField *nameField;
@property (nonatomic, strong) UITextField *secretField;
@property (nonatomic, strong) UILabel *statusLabel;
@end

@implementation BCAdFreeVC

- (UITextField *)fieldAtY:(CGFloat)y placeholder:(NSString *)placeholder
                    secure:(BOOL)secure {
    UITextField *field = [[UITextField alloc] initWithFrame:
        CGRectMake(20, y, self.view.bounds.size.width - 40, 44)];
    field.placeholder = placeholder;
    field.secureTextEntry = secure;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.borderStyle = UITextBorderStyleRoundedRect;
    field.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:field];
    return field;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"広告を消す";
    self.view.backgroundColor = BCBgC();
    CGFloat top = 110;
    self.nameField = [self fieldAtY:top placeholder:@"名前" secure:NO];
    self.secretField = [self fieldAtY:top + 56 placeholder:@"シークレット"
        secure:YES];
    UIButton *ok = [UIButton buttonWithType:UIButtonTypeSystem];
    ok.frame = CGRectMake(20, top + 116,
        self.view.bounds.size.width - 40, 46);
    ok.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [ok setTitle:@"OK" forState:UIControlStateNormal];
    [ok setTitleColor:[UIColor whiteColor] forState:UIControlStateNormal];
    ok.titleLabel.font = [UIFont systemFontOfSize:16
        weight:UIFontWeightSemibold];
    ok.backgroundColor = BCAccentC();
    ok.layer.cornerRadius = 10;
    [ok addTarget:self action:@selector(okTapped)
        forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:ok];
    UIButton *clear = [UIButton buttonWithType:UIButtonTypeSystem];
    clear.frame = CGRectMake(20, top + 172,
        self.view.bounds.size.width - 40, 44);
    clear.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [clear setTitle:@"解除する" forState:UIControlStateNormal];
    [clear addTarget:self action:@selector(clearTapped)
        forControlEvents:UIControlEventTouchUpInside];
    [self.view addSubview:clear];
    self.statusLabel = [[UILabel alloc] initWithFrame:
        CGRectMake(20, top + 226, self.view.bounds.size.width - 40, 60)];
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.textAlignment = NSTextAlignmentCenter;
    self.statusLabel.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [self.view addSubview:self.statusLabel];
    [self refreshStatus];
}

- (void)refreshStatus {
    NSString *name = [[NSUserDefaults standardUserDefaults]
        stringForKey:@"baccus.adfree.name"];
    if (BCAdFreeActive()) {
        self.statusLabel.text = [NSString stringWithFormat:
            @"有効（%@）", name ?: @""];
        if (name.length) self.nameField.text = name;
    } else {
        self.statusLabel.text = @"無効";
    }
}

- (void)okTapped {
    NSString *name = [self.nameField.text
        stringByTrimmingCharactersInSet:
            NSCharacterSet.whitespaceAndNewlineCharacterSet];
    NSString *secret = [self.secretField.text
        stringByTrimmingCharactersInSet:
            NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (!name.length || !secret.length) {
        self.statusLabel.text = @"名前とシークレットを入力してください";
        return;
    }
    self.statusLabel.text = @"確認中…";
    __weak BCAdFreeVC *weak = self;
    BCAdKeyVerify(name, secret, ^(BOOL ok, BOOL fetched) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!fetched) {
                weak.statusLabel.text = @"確認できませんでした（取得失敗）";
                return;
            }
            if (!ok) {
                weak.statusLabel.text = @"合っていません";
                return;
            }
            BCAdKeySave(name, secret);
            [[NSUserDefaults standardUserDefaults] setBool:YES
                forKey:@"baccus.adfree.active"];
            weak.secretField.text = @"";
            [weak refreshStatus];
        });
    });
}

- (void)clearTapped {
    BCAdKeyClear();
    self.secretField.text = @"";
    [self refreshStatus];
}

@end

@implementation BCSettingsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = BCSettingsTitle();
    self.openSections = [NSMutableSet setWithObject:@0];
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(closeTapped)];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    [self.tableView reloadData];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)exportSettingsZip {
    NSMutableDictionary *defaults = [NSMutableDictionary dictionary];
    NSDictionary *all = [[NSUserDefaults standardUserDefaults]
        dictionaryRepresentation];
    for (NSString *key in all) {
        if ([key hasPrefix:@"baccus."] || [key hasPrefix:@"rf.f."]) {
            id value = all[key];
            if ([NSJSONSerialization isValidJSONObject:@{@"v": value}])
                defaults[key] = value;
        }
    }
    NSMutableDictionary *entries = [NSMutableDictionary dictionary];
    NSDictionary *meta = @{@"app": @"Baccus", @"version": @"1.0",
        @"kind": @"settings", @"defaults": defaults};
    NSData *json = [NSJSONSerialization dataWithJSONObject:meta
        options:NSJSONWritingPrettyPrinted error:nil];
    if (json) entries[@"settings.json"] = json;
    NSData *photo = [NSData dataWithContentsOfFile:BCPhotoThemePath()];
    if (photo) entries[@"theme-photo.jpg"] = photo;
    NSData *myIcon = [NSData dataWithContentsOfFile:BCMyIconPath()];
    if (myIcon) entries[@"my-icon.png"] = myIcon;
    NSString *scriptsDir = BCDocumentsDir(@"BaccusUserscripts");
    for (NSString *file in [[NSFileManager defaultManager]
            contentsOfDirectoryAtPath:scriptsDir error:nil] ?: @[]) {
        NSData *data = [NSData dataWithContentsOfFile:
            [scriptsDir stringByAppendingPathComponent:file]];
        if (data) entries[[@"userscripts/"
            stringByAppendingString:file]] = data;
    }
    NSString *dest = [BCDocumentsDir(@"BaccusDownloads")
        stringByAppendingPathComponent:@"baccus-settings.zip"];
    if (!BCWriteStoredZip(entries, dest)) return;
    UIActivityViewController *share = [[UIActivityViewController alloc]
        initWithActivityItems:@[[NSURL fileURLWithPath:dest]]
        applicationActivities:nil];
    share.popoverPresentationController.sourceView = self.view;
    share.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:share animated:YES completion:nil];
}
- (void)documentPicker:(UIDocumentPickerViewController *)controller
    didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url) return;
    BOOL scoped = [url startAccessingSecurityScopedResource];
    NSData *jsonData = BCZipEntry(url.path, @"settings.json");
    NSDictionary *meta = jsonData
        ? [NSJSONSerialization JSONObjectWithData:jsonData
            options:0 error:nil] : nil;
    NSDictionary *defaults = [meta[@"defaults"]
        isKindOfClass:[NSDictionary class]] ? meta[@"defaults"] : nil;
    if (!defaults) {
        if (scoped) [url stopAccessingSecurityScopedResource];
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"読み込めませんでした" message:nil
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"OK"
            style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
        return;
    }
    for (NSString *key in defaults) {
        if ([key hasPrefix:@"baccus."] || [key hasPrefix:@"rf.f."])
            [[NSUserDefaults standardUserDefaults]
                setObject:defaults[key] forKey:key];
    }
    if (!defaults[@"baccus.migration.blurThemeStandard"]) {
        [[NSUserDefaults standardUserDefaults]
            removeObjectForKey:@"baccus.migration.blurThemeStandard"];
        BCMigrateBlurTheme();
    }
    NSData *photo = BCZipEntry(url.path, @"theme-photo.jpg");
    if (photo) [photo writeToFile:BCPhotoThemePath() atomically:YES];
    NSData *myIcon = BCZipEntry(url.path, @"my-icon.png");
    if (myIcon) [myIcon writeToFile:BCMyIconPath() atomically:YES];
    for (NSString *name in BCZipEntryNames(url.path)) {
        if ([name hasPrefix:@"userscripts/"]
            && ![name containsString:@"../"]) {
            NSData *data = BCZipEntry(url.path, name);
            NSString *file = name.lastPathComponent;
            if (data && file.length)
                [data writeToFile:[BCDocumentsDir(@"BaccusUserscripts")
                    stringByAppendingPathComponent:file] atomically:YES];
        }
    }
    if (scoped) [url stopAccessingSecurityScopedResource];
    BCApplyGeckoPrefs();
    BCApplyThemeToVC(self);
    [BCSharedOverlay() applyPhotoTheme];
    [BCSharedOverlay() applyStyle];
    [self.tableView reloadData];
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"読み込みました" message:nil
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)githubTapped {
    [self dismissViewControllerAnimated:YES completion:^{
        [BCSharedOverlay() openURLString:@"https://github.com/kyrokage-ame/Baccus"];
    }];
}

- (NSArray<NSString *> *)sectionTitles {
    return BCSettingsSectionTitles();
}

- (NSInteger)logicalSection:(NSInteger)section {
    NSArray<NSNumber *> *order = @[@4, @7, @8, @0, @5, @11, @3, @2,
                                   @1, @9, @6, @10, @12];
    if (section < 0 || section >= (NSInteger)order.count) return section;
    return order[section].integerValue;
}

- (NSInteger)logicalRow:(NSInteger)row section:(NSInteger)section {
    NSArray<NSNumber *> *order = nil;
    if (section == 7)
        order = @[@21, @35, @37, @36, @22, @3, @0, @1, @2, @15, @23, @38,
                  @4, @5, @11, @24, @6, @25, @26, @7, @8, @9, @10, @28,
                  @27, @12, @13, @14, @29, @30, @31, @16, @32, @17, @18,
                  @19, @20, @33, @34];
    else if (section == 11)
        order = @[@2, @3, @0, @1, @5, @4, @6, @7];
    if (!order || row < 0 || row >= (NSInteger)order.count) return row;
    return order[row].integerValue;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)[self sectionTitles].count;
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    if (![self.openSections containsObject:@(section)]) return 0;
    switch ([self logicalSection:section]) {
        case 0: return 5;
        case 1: return 5;
        case 2: return 1;
        case 3: return 7;
        case 4: return 9;
        case 5: return 1;
        case 6: return 1;
        case 7: return 39;
        case 8: return 1;
        case 9: return 1;
        case 10: return 6;
        case 11: return 8;
        default: return 4;
    }
}

- (CGFloat)tableView:(UITableView *)tableView
    heightForHeaderInSection:(NSInteger)section {
    return 46;
}

- (UIView *)tableView:(UITableView *)tableView
    viewForHeaderInSection:(NSInteger)section {
    BOOL open = [self.openSections containsObject:@(section)];
    UIView *header = [[UIView alloc] initWithFrame:
        CGRectMake(0, 0, tableView.bounds.size.width, 46)];
    header.backgroundColor = [UIColor clearColor];
    header.tag = section;
    UILabel *title = [[UILabel alloc] initWithFrame:
        CGRectMake(20, 8, tableView.bounds.size.width - 80, 30)];
    title.text = [self sectionTitles][section];
    title.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    title.textColor = BCTextC();
    title.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [header addSubview:title];
    UILabel *chevron = [[UILabel alloc] initWithFrame:
        CGRectMake(tableView.bounds.size.width - 52, 8, 32, 30)];
    chevron.text = open ? @"⌄" : @"›";
    chevron.font = [UIFont systemFontOfSize:20];
    chevron.textAlignment = NSTextAlignmentCenter;
    chevron.textColor = BCMutedC();
    chevron.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin;
    [header addSubview:chevron];
    UIButton *tapArea = [UIButton buttonWithType:UIButtonTypeCustom];
    tapArea.frame = header.bounds;
    tapArea.tag = section;
    tapArea.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleHeight;
    tapArea.accessibilityLabel = [self sectionTitles][section];
    [tapArea addTarget:self action:@selector(sectionHeaderButton:)
        forControlEvents:UIControlEventTouchUpInside];
    [header addSubview:tapArea];
    return header;
}

- (void)sectionHeaderButton:(UIButton *)sender {
    NSNumber *section = @(sender.tag);
    if ([self.openSections containsObject:section])
        [self.openSections removeObject:section];
    else
        [self.openSections addObject:section];
    [self.tableView reloadSections:
        [NSIndexSet indexSetWithIndex:(NSUInteger)sender.tag]
        withRowAnimation:UITableViewRowAnimationAutomatic];
}

- (NSString *)tableView:(UITableView *)tableView
    titleForFooterInSection:(NSInteger)section {
    if (![self.openSections containsObject:@(section)]) return nil;
    section = [self logicalSection:section];
    if (section == 0)
        return @"Tor本体を同梱し、ONでSOCKS5（127.0.0.1:9050）が起動します。"
            @"Geckoのプロキシ設定でページ通信と.onion表示も"
            @"Tor経由になります。";
    if (section == 1)
        return @"GeckoのDNS設定（network.trr）に反映します。";
    if (section == 10)
        return [NSString stringWithFormat:@"Web表示はGeckoです（%@）。",
            [BCEngineRuntime shared].statusText];
    return nil;
}

- (UITableViewCell *)switchCell:(NSString *)title key:(NSString *)key
    detail:(NSString *)detail {
    return [self switchCell:title key:key detail:detail defaultOn:NO];
}

- (UITableViewCell *)switchCell:(NSString *)title key:(NSString *)key
    detail:(NSString *)detail defaultOn:(BOOL)defaultOn {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    cell.textLabel.text = title;
    cell.detailTextLabel.text = detail;
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UISwitch *sw = [[UISwitch alloc] init];
    sw.onTintColor = BCAccentC();
    id stored = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    sw.on = stored ? [stored boolValue] : defaultOn;
    sw.accessibilityIdentifier = key;
    [sw addTarget:self action:@selector(switchChanged:)
        forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)switchChanged:(UISwitch *)sender {
    [[NSUserDefaults standardUserDefaults] setBool:sender.on
        forKey:sender.accessibilityIdentifier];
    if ([sender.accessibilityIdentifier isEqualToString:@"baccus.tor.enabled"]) {
        if (sender.on) BCTorStart();
        else BCTorStop();
        BCApplyGeckoPrefs();
    }
    if ([sender.accessibilityIdentifier hasPrefix:@"baccus.dns."]
        || [sender.accessibilityIdentifier isEqualToString:@"baccus.pdf.scripting"])
        BCApplyGeckoPrefs();
    if ([sender.accessibilityIdentifier hasPrefix:@"baccus.perf."])
        [BCSharedOverlay().browser applyPerformanceSettings];
    if ([sender.accessibilityIdentifier
            isEqualToString:@"baccus.perf.cacheLight"] && sender.on)
        BCClearWebsiteData(NO, nil);
    if ([sender.accessibilityIdentifier
            isEqualToString:@"baccus.perf.imageLight"] && sender.on) {
        BCEngineSession *session =
            [BCSharedOverlay().browser currentSession];
        BCInjectFeatures(session);
    }
    [BCSharedOverlay() applyStyle];
    [self.tableView reloadData];
}

- (UITableViewCell *)sliderCell:(NSString *)title key:(NSString *)key
    min:(float)min max:(float)max value:(double)value format:(NSString *)format {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleValue1);
    cell.textLabel.text = title;
    cell.detailTextLabel.text = [NSString stringWithFormat:format, value];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UISlider *slider = [[UISlider alloc] initWithFrame:CGRectMake(0, 0, 140, 32)];
    slider.minimumValue = min;
    slider.maximumValue = max;
    slider.value = (float)value;
    slider.minimumTrackTintColor = BCAccentC();
    slider.accessibilityIdentifier = key;
    [slider addTarget:self action:@selector(styleSliderChanged:)
        forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = slider;
    return cell;
}

- (void)styleSliderChanged:(UISlider *)sender {
    if ([sender.accessibilityIdentifier hasPrefix:@"feature:"]) {
        NSString *key = [sender.accessibilityIdentifier substringFromIndex:8];
        BCSet(key, @(sender.value));
        BCApplyFeatureSideEffect(key, @(sender.value));
    } else {
        BCStore(sender.accessibilityIdentifier, @(sender.value));
    }
    UIView *view = sender.superview;
    while (view && ![view isKindOfClass:[UITableViewCell class]])
        view = view.superview;
    UITableViewCell *cell = (UITableViewCell *)view;
    if ([sender.accessibilityIdentifier
            isEqualToString:@"baccus.style.opacity"])
        cell.detailTextLabel.text =
            [NSString stringWithFormat:@"%.2f", sender.value];
    else
        cell.detailTextLabel.text =
            [NSString stringWithFormat:@"%.0f", sender.value];
    if ([sender.accessibilityIdentifier
            hasPrefix:@"baccus.theme.photo."]) {
        BCApplyThemeToVC(self);
        [BCSharedOverlay() applyPhotoTheme];
    }
    [BCSharedOverlay() applyStyle];
}

- (NSString *)nameForId:(NSString *)value in:(NSArray<NSDictionary *> *)options {
    for (NSDictionary *option in options)
        if ([option[@"id"] isEqualToString:value]) return option[@"name"];
    return value ?: @"";
}

- (UITableViewCell *)rowCell:(NSString *)title detail:(NSString *)detail
    icon:(NSString *)icon {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleValue1);
    cell.textLabel.text = title;
    cell.detailTextLabel.text = detail;
    cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    if (icon.length) {
        cell.imageView.image = BCItemIcon(icon, 22);
        cell.imageView.tintColor = BCAccentC();
    }
    return cell;
}

- (UITableViewCell *)featureCellForKey:(NSString *)key {
    NSDictionary *f = BCFeatureForKey(key);
    if (!f) return [self rowCell:key detail:@"" icon:nil];
    NSString *type = f[@"type"] ?: @"b";
    id value = BCFeatureValue(f);
    if ([type isEqualToString:@"b"]) {
        UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
        cell.textLabel.text = f[@"title"];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UISwitch *sw = [[UISwitch alloc] init];
        sw.onTintColor = BCAccentC();
        sw.on = [value boolValue];
        sw.accessibilityIdentifier = [@"feature:" stringByAppendingString:key];
        [sw addTarget:self action:@selector(featureSwitchChanged:)
            forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }
    if ([type isEqualToString:@"s"]) {
        return [self sliderCell:f[@"title"]
            key:[@"feature:" stringByAppendingString:key]
            min:[f[@"min"] floatValue] max:[f[@"max"] floatValue]
            value:[value doubleValue] format:@"%.0f"];
    }
    if ([type isEqualToString:@"c"])
        return [self rowCell:f[@"title"]
            detail:[NSString stringWithFormat:@"%@", value ?: @""] icon:nil];
    return [self rowCell:f[@"title"] detail:nil icon:nil];
}

- (void)featureSwitchChanged:(UISwitch *)sender {
    NSString *key = [sender.accessibilityIdentifier substringFromIndex:8];
    BCSet(key, @(sender.on));
    BCApplyFeatureSideEffect(key, @(sender.on));
    [self.tableView reloadData];
}

- (void)featureChoiceSelected:(NSString *)key {
    NSDictionary *f = BCFeatureForKey(key);
    if (!f) return;
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:f[@"title"] message:nil
        preferredStyle:UIAlertControllerStyleActionSheet];
    __weak BCSettingsVC *weak = self;
    for (NSString *option in f[@"options"] ?: @[]) {
        [ac addAction:[UIAlertAction actionWithTitle:option
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                BCSet(key, option);
                BCApplyFeatureSideEffect(key, option);
                [weak.tableView reloadData];
            }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = self.view;
    ac.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:ac animated:YES completion:nil];
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    @try {
        return [self settingsCellForRowAtIndexPath:indexPath];
    } @catch (NSException *e) {
        UITableViewCell *cell = BCBaseCell(UITableViewCellStyleValue1);
        cell.textLabel.text = @"表示できません";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
}

- (UITableViewCell *)settingsCellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSInteger section = [self logicalSection:indexPath.section];
    NSInteger row = [self logicalRow:indexPath.row section:section];
    if (section == 0) {
        if (row == 0) {
            UITableViewCell *cell = [self switchCell:@"Tor"
                key:@"baccus.tor.enabled" detail:BCTorStatusText()];
            cell.imageView.image = BCIcon(@"network", 22);
            cell.imageView.tintColor = BCAccentC();
            return cell;
        }
        if (row == 1) {
            UITableViewCell *cell = [self switchCell:@"JITオフ"
                key:@"baccus.jit.off"
                detail:@"ONでsm-nojit、OFFで通常JIT（TrollStore/デバッガ接続を自動判定・再起動後に反映）"];
            cell.imageView.image = BCIcon(@"bolt.slash", 22);
            cell.imageView.tintColor = BCAccentC();
            return cell;
        }
        if (row == 2)
            return [self rowCell:@"JIT状態" detail:BCJitStatusText()
                icon:nil];
        if (row == 3)
            return [self rowCell:@"Tor状態" detail:BCTorStatusText() icon:nil];
        return [self switchCell:@"DRM再生タブ"
            key:@"baccus.drm.webtab"
            detail:@"保護付き動画をOSの再生経路で開く（Tor ON時は無効）"
            defaultOn:YES];
    }
    if (section == 1) {
        BOOL torOn = [[NSUserDefaults standardUserDefaults]
            boolForKey:@"baccus.tor.enabled"];
        NSArray *rows = @[
            @[@"DNSの方式", torOn ? @"Tor ONのためDNSはTor経由（この設定は無効）"
                                  : BCDnsModeName()],
            @[@"DNS over HTTPSプロバイダ",
              [BCDnsProvider()[0] isEqualToString:@"custom"]
                  ? BCDnsProvider()[1]
                  : [NSString stringWithFormat:@"%@・%@",
                        BCDnsProvider()[1], BCDnsProvider()[2]]],
            @[@"カスタムDoH URL",
              [[NSUserDefaults standardUserDefaults]
                  stringForKey:@"baccus.dns.customUrl"].length
                  ? [[NSUserDefaults standardUserDefaults]
                        stringForKey:@"baccus.dns.customUrl"] : @"未設定"],
            @[@"DNS over TLS",
              BCDnsProvider()[3].length
                  ? [BCDnsProvider()[3]
                        stringByAppendingString:@"（iOSの設定で設定）"]
                  : @"このプロバイダのDoTホスト名は未登録"],
            @[@"DNSキャッシュをクリア", @"ネットワークキャッシュも消去します"],
        ];
        return [self rowCell:rows[row][0] detail:rows[row][1] icon:nil];
    }
    if (section == 2) {
        return [self switchCell:@"PDFフォームのスクリプト"
            key:@"baccus.pdf.scripting" detail:@"フォーム入力用"
            defaultOn:YES];
    }
    if (section == 3) {
        switch (row) {
            case 0: {
                UITableViewCell *cell = [self switchCell:@"ハードウェア描画"
                    key:@"baccus.perf.hwaccel"
                    detail:@"スクロールを滑らかにする" defaultOn:YES];
                cell.imageView.image = BCIcon(@"eye", 22);
                cell.imageView.tintColor = BCAccentC();
                return cell;
            }
            case 1: return [self featureCellForKey:@"liteMode"];
            case 2: return [self featureCellForKey:@"tabFreezeMinutes"];
            case 3: return [self featureCellForKey:@"mediaAutoplayLimit"];
            case 4: return [self switchCell:@"裏タブ解放"
                key:@"baccus.perf.tabUnload"
                detail:@"メモリ不足時に裏タブを解放" defaultOn:YES];
            case 5: return [self switchCell:@"画像メモリ軽量化"
                key:@"baccus.perf.imageLight"
                detail:@"デコード済み画像の保持量を制限"];
            default: return [self switchCell:@"キャッシュ軽量化"
                key:@"baccus.perf.cacheLight" detail:@"メモリキャッシュを制限"];
        }
    }
    if (section == 4) {
        NSArray *keys = @[@"searchEngine", @"desktopSite", @"darkPage",
            @"trackerBlock", @"addressBarPosition", @"clearOnExit",
            @"clearCache"];
        if (row < 7) return [self featureCellForKey:keys[row]];
        if (row == 7)
            return [self rowCell:@"カスタム検索エンジン"
                detail:BCStr(@"baccus.search.customTemplate", @"") icon:@"magnifyingglass"];
        return [self rowCell:@"言語"
            detail:[NSString stringWithFormat:@"%@・Web %@",
                BCLanguageName(BCUILanguage()),
                BCWebLanguage().length
                    ? BCLanguageName(BCWebLanguage()) : @"表示言語と同じ"]
            icon:@"globe"];
    }
    if (section == 5) {
        NSUInteger count = BCInstalledExtensions().count;
        return [self rowCell:@"拡張機能"
            detail:count ? [NSString stringWithFormat:@"%lu件",
                                (unsigned long)count]
                         : @"まだありません"
            icon:@"puzzlepiece"];
    }
    if (section == 6) {
        return [self rowCell:@"カスタム機能" detail:@"ジャンル別に全機能を設定"
            icon:@"square.grid.2x2"];
    }
    if (section == 7) {
        switch (row) {
            case 0:
                return [self rowCell:@"スタイル"
                    detail:[self nameForId:BCStyleId() in:BCStylePresets()]
                    icon:@"paintbrush"];
            case 1:
                return [self rowCell:@"テーマ"
                    detail:BCPhotoThemeOn() ? @"カスタム写真"
                        : [self nameForId:BCStr(@"baccus.theme", @"white")
                            in:BCThemes()] icon:@"paintbrush"];
            case 2: {
                NSString *icon = [UIApplication sharedApplication]
                    .alternateIconName;
                NSDictionary *names = @{@"Blue": @"ブルー", @"Dark": @"ダーク",
                    @"Mono": @"モノクロ", @"Black": @"ブラック"};
                return [self rowCell:@"アプリアイコン"
                    detail:icon.length ? (names[icon] ?: icon) : @"ホワイト"
                    icon:@"square.grid.2x2"];
            }
            case 3:
                return [self rowCell:@"サイドバー項目" detail:@"表示と並び順"
                    icon:@"sidebar.left"];
            case 4:
                return [self rowCell:@"スタイルテンプレート"
                    detail:@"テンプレートから選ぶ" icon:@"paintpalette"];
            case 5: {
                NSString *choice = BCBarOnTop() ? @"上"
                    : (BCBarMargin() > 0 ? @"フローティング" : @"下");
                return [self rowCell:@"バー位置" detail:choice icon:nil];
            }
            case 6:
                return [self sliderCell:@"バー高さ" key:@"baccus.style.height"
                    min:38 max:56 value:BCBarHeight() format:@"%.0f"];
            case 7:
                return [self sliderCell:@"角丸" key:@"baccus.style.radius"
                    min:0 max:28 value:BCBarRadius() format:@"%.0f"];
            case 8:
                return [self sliderCell:@"余白" key:@"baccus.style.margin"
                    min:0 max:20 value:BCBarMargin() format:@"%.0f"];
            case 9:
                return [self sliderCell:@"不透明度" key:@"baccus.style.opacity"
                    min:0.6 max:1.0 value:BCBarOpacity() format:@"%.2f"];
            case 10:
                return [self switchCell:@"バーの枠線"
                    key:@"baccus.style.border" detail:nil
                    defaultOn:BCBarBorder()];
            case 11:
                return [self switchCell:@"タブ一覧ボタン"
                    key:@"baccus.toolbar.tabsButton"
                    detail:@"バーに表示（既定はサイドバーに集約）"];
            case 12:
                return [self sliderCell:@"アイコンサイズ"
                    key:@"baccus.style.iconSize" min:18 max:28
                    value:BCBarIconSize() format:@"%.0f"];
            case 13:
                return [self rowCell:@"アイコンの線"
                    detail:[self nameForId:
                        BCStr(@"baccus.style.iconStroke", @"standard")
                        in:@[@{@"id": @"thin", @"name": @"細い"},
                             @{@"id": @"standard", @"name": @"標準"},
                             @{@"id": @"bold", @"name": @"太い"}]] icon:nil];
            case 14:
                return [self rowCell:@"密度"
                    detail:[self nameForId:
                        BCStr(@"baccus.style.density", @"standard")
                        in:@[@{@"id": @"compact", @"name": @"コンパクト"},
                             @{@"id": @"standard", @"name": @"標準"},
                             @{@"id": @"roomy", @"name": @"大きめ"}]] icon:nil];
            case 16:
                return [self rowCell:@"カスタム写真"
                    detail:BCPhotoThemeOn() ? @"使用中" : @"写真を選ぶ"
                    icon:@"photo"];
            case 17:
                return [self sliderCell:@"オーバーレイ"
                    key:@"baccus.theme.photo.overlay"
                    min:0 max:80
                    value:BCNum(@"baccus.theme.photo.overlay", 40)
                    format:@"%.0f"];
            case 18:
                return [self sliderCell:@"ぼかし"
                    key:@"baccus.theme.photo.blur"
                    min:0 max:24
                    value:BCNum(@"baccus.theme.photo.blur", 6)
                    format:@"%.0f"];
            case 19:
                return [self sliderCell:@"明るさ"
                    key:@"baccus.theme.photo.brightness"
                    min:-50 max:50
                    value:BCNum(@"baccus.theme.photo.brightness", 0)
                    format:@"%.0f"];
            case 20:
                return [self rowCell:@"カスタム写真を削除"
                    detail:BCPhotoThemeOn() ? @"" : @"未設定"
                    icon:@"trash"];
            case 21:
                return [self rowCell:@"My"
                    detail:[NSString stringWithFormat:@"%lu件・追加・削除・並び替え",
                        (unsigned long)BCMyItems().count]
                    icon:@"my"];
            case 22: {
                NSArray<NSDictionary *> *pinned = BCPinnedItems();
                return [self rowCell:@"固定ボタン"
                    detail:!BCPinnedVisible() ? @"非表示"
                        : [NSString stringWithFormat:@"%lu件・最大4件",
                              (unsigned long)pinned.count]
                    icon:@"pin"];
            }
            case 23: {
                NSString *color = [[NSUserDefaults standardUserDefaults]
                    stringForKey:@"baccus.style.buttonColor"];
                return [self rowCell:@"ボタン色"
                    detail:color.length ? color : @"灰色" icon:nil];
            }
            case 24:
                return [self rowCell:@"ジェスチャ" detail:@"画面の部分ごとに割り当て"
                    icon:@"hand.draw"];
            case 25:
                return [self sliderCell:@"バー幅" key:@"baccus.style.width"
                    min:50 max:100
                    value:BCNum(@"baccus.style.width", 100) format:@"%.0f"];
            case 26:
                return [self rowCell:@"バー形"
                    detail:BCStr(@"baccus.style.shape", @"丸") icon:nil];
            case 27:
                return [self sliderCell:@"バーの影" key:@"baccus.style.shadow"
                    min:0 max:20
                    value:BCNum(@"baccus.style.shadow", 0) format:@"%.0f"];
            case 28:
                return [self sliderCell:@"枠線の太さ"
                    key:@"baccus.style.borderWidth" min:0 max:4
                    value:BCNum(@"baccus.style.borderWidth", 0.5)
                    format:@"%.0f"];
            case 29:
                return [self sliderCell:@"サイドバー幅"
                    key:@"baccus.sidebar.width" min:240 max:380
                    value:BCNum(@"baccus.sidebar.width", 300) format:@"%.0f"];
            case 30:
                return [self sliderCell:@"サイドバー角丸"
                    key:@"baccus.sidebar.radius" min:0 max:32
                    value:BCNum(@"baccus.sidebar.radius", 0) format:@"%.0f"];
            case 31:
                return [self sliderCell:@"サイドバー不透明度"
                    key:@"baccus.sidebar.opacity" min:30 max:100
                    value:BCNum(@"baccus.sidebar.opacity", 100)
                    format:@"%.0f"];
            case 32:
                return [self rowCell:@"写真を編集"
                    detail:BCPhotoThemeOn() ? @"拡大・透明度・位置・色"
                        : @"写真未設定" icon:@"slider.horizontal.3"];
            case 33:
                return [self rowCell:@"設定をzipで書き出す"
                    detail:@"設定・テーマ・写真" icon:@"square.and.arrow.up"];
            case 34:
                return [self rowCell:@"設定zipを読み込む"
                    detail:@"zipを選ぶ" icon:@"square.and.arrow.down"];
            case 35:
                return [self rowCell:@"Myボタン画像"
                    detail:BCMyCustomIcon() ? @"設定済み" : @"写真を選ぶ"
                    icon:@"photo"];
            case 36:
                return [self rowCell:@"Myボタン画像を削除"
                    detail:BCMyCustomIcon() ? @"" : @"未設定"
                    icon:@"trash"];
            case 37:
                return [self sliderCell:@"Myボタン画像サイズ"
                    key:@"baccus.my.iconSize" min:16 max:48
                    value:BCNum(@"baccus.my.iconSize", 22)
                    format:@"%.0f"];
            case 38:
                return [self rowCell:@"カーソル"
                    detail:BCCursorHex().length ? BCCursorHex()
                        : @"アクセントカラー" icon:nil];
            default: {
                NSString *accent = [[NSUserDefaults standardUserDefaults]
                    stringForKey:@"baccus.style.accent"];
                NSDictionary *names = @{@"#007aff": @"青", @"#111114": @"黒",
                    @"#34c759": @"緑", @"#ff9500": @"オレンジ",
                    @"#af52de": @"紫", @"#ff2d55": @"ピンク",
                    @"#ff3b30": @"赤"};
                return [self rowCell:@"アクセントカラー"
                    detail:accent.length ? (names[accent] ?: accent)
                                         : @"テーマ標準" icon:nil];
            }
        }
    }
    if (section == 8) {
        NSArray *widgets = [[NSUserDefaults standardUserDefaults]
            arrayForKey:@"baccus.home.widgets"];
        return [self rowCell:@"ホームページ"
            detail:widgets.count
                ? [NSString stringWithFormat:@"ウィジェット%lu件",
                      (unsigned long)widgets.count]
                : @"ウィジェットなし" icon:@"house"];
    }
    if (section == 9) {
        return [self rowCell:@"ユーザースクリプト"
            detail:[NSString stringWithFormat:@"%lu件",
                (unsigned long)BCUserscriptFiles().count]
            icon:@"chevron.left.forwardslash.chevron.right"];
    }
    if (section == 10) {
        NSArray *rows = @[
            @[@"Web表示", [NSString stringWithFormat:@"Gecko（%@）",
                [BCEngineRuntime shared].statusText]],
            @[@"バージョン", @"1.0"],
            @[@"Tor", BCTorStatusText()],
            @[@"dynamic-codesigning", BCEntitlement(@"dynamic-codesigning")],
            @[@"get-task-allow", BCEntitlement(@"get-task-allow")],
            @[@"メモリ上限拡張",
              BCEntitlement(@"com.apple.developer.kernel.increased-memory-limit")],
        ];
        UITableViewCell *cell = [self rowCell:rows[row][0]
            detail:rows[row][1] icon:nil];
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        cell.accessoryType = UITableViewCellAccessoryNone;
        return cell;
    }
    if (section == 11) {
        NSArray *rows = @[
            @[@"同期", [BCSyncManager shared].statusText],
            @[@"パスワード", @"自動入力・カード"],
            @[@"設定を検索", @""],
            @[@"使い方", @""],
            @[@"互換モード", [[NSUserDefaults standardUserDefaults]
                boolForKey:@"baccus.compat.enabled"] ? @"オン" : @"オフ"],
            @[@"アップデート", @"GitHub Releases"],
            @[@"バグ報告", @"GitHub Issue"],
            @[@"動画サービスの案内", @"再表示する"],
        ];
        return [self rowCell:rows[row][0] detail:rows[row][1] icon:nil];
    }
    if (row == 0)
        return [self rowCell:@"About Baccus" detail:@"Welcomeページを表示"
            icon:@"globe"];
    if (row == 1)
        return [self rowCell:@"GitHub" detail:nil icon:@"globe"];
    if (row == 2)
        return [self rowCell:@"広告を消す"
            detail:BCAdFreeActive() ? @"有効" : @"無効" icon:@"eye.slash"];
    return [self rowCell:@"ログをコピー" detail:nil icon:@"doc.on.doc"];
}

- (void)pushChoice:(NSString *)title options:(NSArray<NSDictionary *> *)options
    key:(NSString *)key onPick:(void (^)(NSString *))onPick {
    BCChoiceVC *vc = [[BCChoiceVC alloc]
        initWithStyle:UITableViewStyleInsetGrouped];
    vc.choiceTitle = title;
    vc.options = options;
    vc.defaultsKey = key;
    __weak BCSettingsVC *weak = self;
    vc.onPick = ^(NSString *value) {
        if (onPick) onPick(value);
        BCApplyThemeToVC(weak);
        weak.tableView.backgroundColor = BCBgC();
        [weak.tableView reloadData];
    };
    [self.navigationController pushViewController:vc animated:YES];
}

- (NSArray<NSDictionary *> *)styleTemplates {
    NSString *path = [[NSBundle mainBundle].bundlePath
        stringByAppendingPathComponent:@"templates/index.json"];
    NSData *data = [NSData dataWithContentsOfFile:path];
    id obj = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    NSArray *styles = [obj isKindOfClass:[NSDictionary class]] ? obj[@"styles"] : nil;
    return [styles isKindOfClass:[NSArray class]] ? styles : @[];
}

- (void)applyStyleTemplate:(NSDictionary *)template {
    NSString *path = [[[NSBundle mainBundle].bundlePath
        stringByAppendingPathComponent:@"templates"]
        stringByAppendingPathComponent:template[@"file"] ?: @""];
    NSData *data = [NSData dataWithContentsOfFile:path];
    id obj = data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:nil] : nil;
    if (![obj isKindOfClass:[NSDictionary class]]) return;
    NSDictionary *style = obj;
    if ([style[@"accent"] isKindOfClass:[NSString class]])
        BCStore(@"baccus.style.accent", style[@"accent"]);
    if ([style[@"cornerRadius"] isKindOfClass:[NSNumber class]])
        BCStore(@"baccus.style.radius", style[@"cornerRadius"]);
    if ([style[@"dark"] isKindOfClass:[NSNumber class]])
        BCStore(@"baccus.theme", [style[@"dark"] boolValue] ? @"dark" : @"white");
    NSString *position = style[@"addressBarPosition"];
    if ([position isEqualToString:@"上"]) {
        BCStore(@"baccus.style.position", @"top");
        BCSet(@"addressBarPosition", @"上");
    } else if ([position isEqualToString:@"下"]) {
        BCStore(@"baccus.style.position", @"bottom");
        BCSet(@"addressBarPosition", @"下");
    }
    if ([style[@"spacing"] isKindOfClass:[NSNumber class]]) {
        double spacing = [style[@"spacing"] doubleValue];
        BCStore(@"baccus.style.density",
            spacing <= 4 ? @"compact" : spacing >= 12 ? @"roomy" : @"standard");
    }
    [BCSharedOverlay() applyStyle];
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    [self.tableView reloadData];
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSInteger section = [self logicalSection:indexPath.section];
    NSInteger row = [self logicalRow:indexPath.row section:section];
    __weak BCSettingsVC *weak = self;
    if (section == 0 && row == 3) {
        if ([[NSUserDefaults standardUserDefaults]
                boolForKey:@"baccus.tor.enabled"]) BCTorStart();
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
            (int64_t)(3.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                [weak.tableView reloadData];
            });
        [self.tableView reloadData];
    } else if (section == 1) {
        [self dnsRowSelected:row];
    } else if (section == 2) {
        return;
    } else if (section == 4 && row < 7) {
        NSArray *keys = @[@"searchEngine", @"desktopSite", @"darkPage",
            @"trackerBlock", @"addressBarPosition", @"clearOnExit",
            @"clearCache"];
        NSString *key = keys[row];
        NSDictionary *f = BCFeatureForKey(key);
        if ([f[@"type"] isEqualToString:@"c"]) {
            [self featureChoiceSelected:key];
        } else if ([key isEqualToString:@"clearCache"]) {
            BCClearWebsiteData(NO, ^{
                UIAlertController *ac = [UIAlertController
                    alertControllerWithTitle:@"クリアしました" message:nil
                    preferredStyle:UIAlertControllerStyleAlert];
                [ac addAction:[UIAlertAction actionWithTitle:@"OK"
                    style:UIAlertActionStyleDefault handler:nil]];
                [weak presentViewController:ac animated:YES completion:nil];
            });
        }
    } else if (section == 4 && row == 7) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"カスタム検索エンジン"
            message:@"https://example.com/search?q=%s"
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.text = BCStr(@"baccus.search.customTemplate", @"");
            field.keyboardType = UIKeyboardTypeDefault;
        }];
        [ac addAction:[UIAlertAction actionWithTitle:@"保存"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                BCStore(@"baccus.search.customTemplate",
                    ac.textFields.firstObject.text ?: @"");
                BCApplyGeckoPrefs();
                [weak.tableView reloadData];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (section == 4 && row == 8) {
        BCLanguageVC *vc = [[BCLanguageVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 7 && row == 38) {
        BCCursorVC *vc = [[BCCursorVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 5) {
        BCExtensionsVC *vc = [[BCExtensionsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 6) {
        BCCustomVC *vc = [[BCCustomVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 7 && row == 0) {
        [self pushChoice:@"スタイル" options:BCStylePresets()
            key:@"baccus.style.preset"
            onPick:^(NSString *value) { BCApplyStylePreset(value); }];
    } else if (section == 7 && row == 1) {
        NSMutableArray *options = [NSMutableArray array];
        for (NSDictionary *theme in BCThemes()) {
            NSString *swatch = [theme[@"panel"] length]
                ? theme[@"panel"] : @"#f2f2f7";
            [options addObject:@{@"id": theme[@"id"], @"name": theme[@"name"],
                                 @"swatch": swatch}];
        }
        [self pushChoice:@"テーマ" options:options key:@"baccus.theme"
            onPick:nil];
    } else if (section == 7 && row == 2) {
        [self pickAlternateIcon];
    } else if (section == 7 && row == 3) {
        [self pickSidebarItems];
    } else if (section == 7 && row == 21) {
        BCMyItemsVC *vc = [[BCMyItemsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 7 && row == 22) {
        BCPinnedVC *vc = [[BCPinnedVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 7 && row == 4) {
        NSArray *templates = [self styleTemplates];
        if (!templates.count) return;
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"スタイルテンプレート" message:nil
            preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSDictionary *template in templates) {
            [ac addAction:[UIAlertAction actionWithTitle:template[@"name"]
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [weak applyStyleTemplate:template];
                }]];
        }
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.view;
        ac.popoverPresentationController.sourceRect = self.view.bounds;
        [self presentViewController:ac animated:YES completion:nil];
    } else if (section == 7 && row == 5) {
        [self featureChoiceSelected:@"addressBarPosition"];
    } else if (section == 7 && row == 13) {
        [self pushChoice:@"アイコンの線"
            options:@[@{@"id": @"thin", @"name": @"細い"},
                      @{@"id": @"standard", @"name": @"標準"},
                      @{@"id": @"bold", @"name": @"太い"}]
            key:@"baccus.style.iconStroke" onPick:nil];
    } else if (section == 7 && row == 14) {
        [self pushChoice:@"密度"
            options:@[@{@"id": @"compact", @"name": @"コンパクト"},
                      @{@"id": @"standard", @"name": @"標準"},
                      @{@"id": @"roomy", @"name": @"大きめ"}]
            key:@"baccus.style.density"
            onPick:^(NSString *value) { BCStore(@"baccus.style.height", nil); }];
    } else if (section == 7 && row == 35) {
        self.pickingMyIcon = YES;
        UIImagePickerController *picker =
            [[UIImagePickerController alloc] init];
        picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
        picker.allowsEditing = YES;
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    } else if (section == 7 && row == 36) {
        [[NSFileManager defaultManager]
            removeItemAtPath:BCMyIconPath() error:nil];
        [BCSharedOverlay() applyStyle];
        [self.tableView reloadData];
    } else if (section == 7 && row == 16) {
        self.pickingMyIcon = NO;
        UIImagePickerController *picker =
            [[UIImagePickerController alloc] init];
        picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    } else if (section == 7 && row == 20) {
        [[NSFileManager defaultManager]
            removeItemAtPath:BCPhotoThemePath() error:nil];
        [[NSUserDefaults standardUserDefaults] setBool:NO
            forKey:@"baccus.theme.photo.enabled"];
        BCApplyThemeToVC(self);
        [BCSharedOverlay() applyPhotoTheme];
        [self.tableView reloadData];
    } else if (section == 7 && row == 15) {
        [self pushChoice:@"アクセントカラー"
            options:@[
                @{@"id": @"", @"name": @"テーマ標準",
                  @"swatch": BCTheme()[@"accent"]},
                @{@"id": @"#007aff", @"name": @"青", @"swatch": @"#007aff"},
                @{@"id": @"#111114", @"name": @"黒", @"swatch": @"#111114"},
                @{@"id": @"#34c759", @"name": @"緑", @"swatch": @"#34c759"},
                @{@"id": @"#ff9500", @"name": @"オレンジ",
                  @"swatch": @"#ff9500"},
                @{@"id": @"#af52de", @"name": @"紫", @"swatch": @"#af52de"},
                @{@"id": @"#ff2d55", @"name": @"ピンク", @"swatch": @"#ff2d55"},
                @{@"id": @"#ff3b30", @"name": @"赤", @"swatch": @"#ff3b30"},
            ]
            key:@"baccus.style.accent" onPick:nil];
    } else if (section == 7 && row == 23) {
        [self pushChoice:@"ボタン色"
            options:@[
                @{@"id": @"", @"name": @"灰色", @"swatch": @"#8e8e93"},
                @{@"id": @"#111114", @"name": @"黒", @"swatch": @"#111114"},
                @{@"id": @"#007aff", @"name": @"青", @"swatch": @"#007aff"},
                @{@"id": @"#34c759", @"name": @"緑", @"swatch": @"#34c759"},
                @{@"id": @"#ff9500", @"name": @"オレンジ", @"swatch": @"#ff9500"},
                @{@"id": @"#af52de", @"name": @"紫", @"swatch": @"#af52de"},
                @{@"id": @"#ff2d55", @"name": @"ピンク", @"swatch": @"#ff2d55"},
                @{@"id": @"#ff3b30", @"name": @"赤", @"swatch": @"#ff3b30"},
            ]
            key:@"baccus.style.buttonColor" onPick:nil];
    } else if (section == 7 && row == 24) {
        [self.navigationController pushViewController:
            [[BCGestureVC alloc] init] animated:YES];
    } else if (section == 7 && row == 26) {
        [self pushChoice:@"バー形"
            options:@[@{@ "id": @"丸", @"name": @"丸"},
                      @{@"id": @"ピル", @"name": @"ピル"},
                      @{@"id": @"四角", @"name": @"四角"},
                      @{@"id": @"直角", @"name": @"直角"}]
            key:@"baccus.style.shape" onPick:nil];
    } else if (section == 7 && row == 32) {
        [self.navigationController pushViewController:
            [[BCPhotoEditVC alloc] init] animated:YES];
    } else if (section == 7 && row == 33) {
        [self exportSettingsZip];
    } else if (section == 7 && row == 34) {
        UIDocumentPickerViewController *picker =
            [[UIDocumentPickerViewController alloc]
                initWithDocumentTypes:@[@"public.zip-archive", @"public.data"]
                inMode:UIDocumentPickerModeImport];
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    } else if (section == 8) {
        BCHomeWidgetsVC *vc = [[BCHomeWidgetsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 9) {
        BCUserscriptsVC *vc = [[BCUserscriptsVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 11) {
        UIViewController *vc = nil;
        if (row == 0) vc = [[BCSyncVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        else if (row == 1) vc = [[BCPasswordVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        else if (row == 2) vc = [[BCSettingsSearchVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        else if (row == 3) vc = [[BCGuideVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        else if (row == 5) vc = [[BCUpdateVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        else if (row == 6) vc = [[BCBugReportVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        else if (row == 7) {
            NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
            for (NSString *k in d.dictionaryRepresentation.allKeys)
                if ([k hasPrefix:@"baccus.drm.notice."])
                    [d removeObjectForKey:k];
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"動画サービスの案内"
                message:@"次回から再表示します。"
                preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:@"OK"
                style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:ac animated:YES completion:nil];
        } else {
            NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
            BOOL on = ![d boolForKey:@"baccus.compat.enabled"];
            [d setBool:on forKey:@"baccus.compat.enabled"];
            BCApplyGeckoPrefs();
            [self.tableView reloadData];
        }
        if (vc) [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 12 && row == 3) {
        [UIPasteboard generalPasteboard].string = BCLogReport();
        BCStartupLog(@"log copied from settings");
    } else if (section == 12 && row == 2) {
        BCAdFreeVC *vc = [[BCAdFreeVC alloc] init];
        [self.navigationController pushViewController:vc animated:YES];
    } else if (section == 12 && row == 1) {
        [self githubTapped];
    } else if (section == 12 && row == 0) {
        [self dismissViewControllerAnimated:YES completion:^{
            [BCSharedOverlay() showWelcome];
        }];
    }
}

- (void)imagePickerController:(UIImagePickerController *)picker
    didFinishPickingMediaWithInfo:(NSDictionary *)info {
    UIImage *image = info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (!image) return;
    if (self.pickingMyIcon) {
        self.pickingMyIcon = NO;
        UIImage *edited = info[UIImagePickerControllerEditedImage];
        UIImage *source = edited ?: image;
        CGFloat side = MIN(512, MIN(source.size.width,
            source.size.height));
        UIGraphicsBeginImageContextWithOptions(
            CGSizeMake(side, side), NO, 1);
        [[UIBezierPath bezierPathWithOvalInRect:
            CGRectMake(0, 0, side, side)] addClip];
        CGFloat scale = MAX(side / source.size.width,
            side / source.size.height);
        CGSize draw = CGSizeMake(source.size.width * scale,
            source.size.height * scale);
        [source drawInRect:CGRectMake((side - draw.width) / 2,
            (side - draw.height) / 2, draw.width, draw.height)];
        UIImage *round = UIGraphicsGetImageFromCurrentImageContext();
        UIGraphicsEndImageContext();
        [UIImagePNGRepresentation(round ?: source)
            writeToFile:BCMyIconPath() atomically:YES];
        [BCSharedOverlay() applyStyle];
        [self.tableView reloadData];
        return;
    }
    CGFloat maxSide = 828;
    CGFloat scale = MIN(1.0, maxSide / MAX(image.size.width,
        image.size.height));
    CGSize size = CGSizeMake(MAX(1, image.size.width * scale),
        MAX(1, image.size.height * scale));
    UIGraphicsBeginImageContextWithOptions(size, YES, 1);
    [image drawInRect:CGRectMake(0, 0, size.width, size.height)];
    UIImage *resized = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    NSData *data = UIImageJPEGRepresentation(resized ?: image, 0.82);
    [data writeToFile:BCPhotoThemePath() atomically:YES];
    [[NSUserDefaults standardUserDefaults] setBool:YES
        forKey:@"baccus.theme.photo.enabled"];
    BCApplyThemeToVC(self);
    [BCSharedOverlay() applyPhotoTheme];
    [self.tableView reloadData];
}
- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    self.pickingMyIcon = NO;
    [picker dismissViewControllerAnimated:YES completion:nil];
}
- (void)pickAlternateIcon {
    if (![UIApplication sharedApplication].supportsAlternateIcons) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"アプリアイコンを変更できません" message:nil
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"OK"
            style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
        return;
    }
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"アプリアイコン" message:nil
        preferredStyle:UIAlertControllerStyleActionSheet];
    NSArray *icons = @[
        @[@"ホワイト", @"White"],
        @[@"ブルー", @"Blue"],
        @[@"ダーク", @"Dark"],
        @[@"モノクロ", @"Mono"],
        @[@"ブラック", @"Black"],
    ];
    __weak BCSettingsVC *weak = self;
    for (NSArray *icon in icons) {
        [ac addAction:[UIAlertAction actionWithTitle:icon[0]
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *name = icon[1] == [NSNull null] ? nil : icon[1];
                [[UIApplication sharedApplication]
                    setAlternateIconName:name completionHandler:^(NSError *error) {
                        dispatch_async(dispatch_get_main_queue(), ^{
                            [weak.tableView reloadData];
                        });
                    }];
            }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    ac.popoverPresentationController.sourceView = self.view;
    ac.popoverPresentationController.sourceRect = self.view.bounds;
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)pickSidebarItems {
    BCSidebarItemsVC *vc = [[BCSidebarItemsVC alloc]
        initWithStyle:UITableViewStyleInsetGrouped];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)dnsRowSelected:(NSInteger)row {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (row == 0) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"DNSの方式" message:nil
            preferredStyle:UIAlertControllerStyleActionSheet];
        NSArray *modes = @[
            @[@"system", @"システムDNS"],
            @[@"doh-first", @"DNS over HTTPS（優先）"],
            @[@"doh-only", @"DNS over HTTPS（のみ）"],
        ];
        for (NSArray *mode in modes) {
            [ac addAction:[UIAlertAction actionWithTitle:mode[1]
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [defaults setObject:mode[0] forKey:@"baccus.dns.mode"];
                    BCApplyGeckoPrefs();
                    [self.tableView reloadData];
                }]];
        }
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.view;
        ac.popoverPresentationController.sourceRect = self.view.bounds;
        [self presentViewController:ac animated:YES completion:nil];
    } else if (row == 1) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"DNS over HTTPSプロバイダ" message:nil
            preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSArray *provider in BCDnsProviders()) {
            [ac addAction:[UIAlertAction actionWithTitle:provider[1]
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    [defaults setObject:provider[0]
                        forKey:@"baccus.dns.provider"];
                    BCApplyGeckoPrefs();
                    [self.tableView reloadData];
                }]];
        }
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.view;
        ac.popoverPresentationController.sourceRect = self.view.bounds;
        [self presentViewController:ac animated:YES completion:nil];
    } else if (row == 2) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"カスタムDoH URL" message:nil
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = @"https://example.com/dns-query";
            field.text = [defaults stringForKey:@"baccus.dns.customUrl"];
            field.keyboardType = UIKeyboardTypeDefault;
            field.autocapitalizationType = UITextAutocapitalizationTypeNone;
            field.autocorrectionType = UITextAutocorrectionTypeNo;
        }];
        [ac addAction:[UIAlertAction actionWithTitle:@"保存"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *value = ac.textFields.firstObject.text ?: @"";
                if (![value hasPrefix:@"https://"]) return;
                [defaults setObject:value forKey:@"baccus.dns.customUrl"];
                [defaults setObject:@"custom" forKey:@"baccus.dns.provider"];
                BCApplyGeckoPrefs();
                [self.tableView reloadData];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (row == 3) {
        NSString *host = BCDnsProvider()[3];
        if (host.length) [UIPasteboard generalPasteboard].string = host;
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"DNS over TLS"
            message:host.length
                ? [NSString stringWithFormat:
                    @"DoTホスト名 %@ をコピーしました。iOSの設定でDNSプロファイル等から設定してください。", host]
                : @"このプロバイダのDoTホスト名は未登録です。"
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"iOS設定を開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSURL *url = [NSURL URLWithString:
                    UIApplicationOpenSettingsURLString];
                [[UIApplication sharedApplication] openURL:url options:@{}
                    completionHandler:nil];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"閉じる"
            style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    } else if (row == 4) {
        __weak BCSettingsVC *weak = self;
        BCClearWebsiteData(NO, ^{
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"クリアしました" message:nil
                preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:@"OK"
                style:UIAlertActionStyleDefault handler:nil]];
            [weak presentViewController:ac animated:YES completion:nil];
            [weak.tableView reloadData];
        });
    }
}

@end

@implementation BCCursorVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"カーソル";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    CGFloat hue = 0, sat = 0, bright = 0, alpha = 0;
    [BCCursorC() getHue:&hue saturation:&sat brightness:&bright
        alpha:&alpha];
    self.hue = hue * 360;
    self.saturation = sat * 100;
    self.brightness = bright * 100;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return section == 0 ? 1 : section == 1 ? 4 : 2;
}

- (NSString *)tableView:(UITableView *)tableView
    titleForHeaderInSection:(NSInteger)section {
    return section == 0 ? @"プレビュー"
        : section == 1 ? @"色と太さ" : @"カラーコード";
}

- (NSString *)hexString {
    UIColor *color = [UIColor colorWithHue:self.hue / 360.0
        saturation:self.saturation / 100.0
        brightness:self.brightness / 100.0 alpha:1];
    CGFloat r = 0, g = 0, b = 0, a = 0;
    [color getRed:&r green:&g blue:&b alpha:&a];
    return [NSString stringWithFormat:@"#%02x%02x%02x",
        (int)round(r * 255), (int)round(g * 255), (int)round(b * 255)];
}

- (void)applyCursor {
    BCStore(@"baccus.cursor.color", [self hexString]);
    self.preview.tintColor = BCCursorC();
    [self.preview refreshCaret];
    [BCSharedOverlay() applyStyle];
}

- (UITableViewCell *)sliderCell:(NSString *)title tag:(NSInteger)tag
    min:(float)min max:(float)max value:(double)value
    format:(NSString *)format {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleValue1);
    cell.textLabel.text = title;
    cell.detailTextLabel.text = [NSString stringWithFormat:format, value];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UISlider *slider = [[UISlider alloc]
        initWithFrame:CGRectMake(0, 0, 150, 32)];
    slider.minimumValue = min;
    slider.maximumValue = max;
    slider.value = (float)value;
    slider.tag = tag;
    slider.minimumTrackTintColor = BCCursorC();
    [slider addTarget:self action:@selector(cursorSliderChanged:)
        forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = slider;
    return cell;
}

- (void)cursorSliderChanged:(UISlider *)sender {
    if (sender.tag == 0) self.hue = sender.value;
    else if (sender.tag == 1) self.saturation = sender.value;
    else if (sender.tag == 2) self.brightness = sender.value;
    else BCStore(@"baccus.cursor.width", @(sender.value));
    UIView *view = sender.superview;
    while (view && ![view isKindOfClass:[UITableViewCell class]])
        view = view.superview;
    UITableViewCell *cell = (UITableViewCell *)view;
    cell.detailTextLabel.text = sender.tag == 3
        ? [NSString stringWithFormat:@"%.1f", sender.value]
        : [NSString stringWithFormat:@"%.0f", sender.value];
    [self applyCursor];
    self.hexLabel.text = [self hexString];
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0) {
        UITableViewCell *cell = BCBaseCell(UITableViewCellStyleDefault);
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        if (!self.preview) {
            self.preview = [[BCCaretField alloc] initWithFrame:
                CGRectMake(16, 4, tableView.bounds.size.width - 32, 36)];
            self.preview.text = @"カーソル";
            self.preview.font = [UIFont systemFontOfSize:17];
            self.preview.textColor = BCTextC();
            self.preview.autoresizingMask =
                UIViewAutoresizingFlexibleWidth;
        }
        self.preview.tintColor = BCCursorC();
        [cell.contentView addSubview:self.preview];
        return cell;
    }
    if (indexPath.section == 1) {
        switch (indexPath.row) {
            case 0:
                return [self sliderCell:@"色相" tag:0 min:0 max:360
                    value:self.hue format:@"%.0f"];
            case 1:
                return [self sliderCell:@"鮮やかさ" tag:1 min:0 max:100
                    value:self.saturation format:@"%.0f"];
            case 2:
                return [self sliderCell:@"明るさ" tag:2 min:0 max:100
                    value:self.brightness format:@"%.0f"];
            default:
                return [self sliderCell:@"太さ" tag:3 min:1 max:8
                    value:BCNum(@"baccus.cursor.width", 2)
                    format:@"%.1f"];
        }
    }
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleValue1);
    if (indexPath.row == 0) {
        cell.textLabel.text = @"カラーコード";
        cell.detailTextLabel.text = BCCursorHex().length
            ? BCCursorHex() : [self hexString];
        self.hexLabel = cell.detailTextLabel;
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    } else {
        cell.textLabel.text = @"標準に戻す";
        cell.detailTextLabel.text = @"アクセントカラー・太さ2";
    }
    return cell;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section != 2) return;
    if (indexPath.row == 1) {
        BCStore(@"baccus.cursor.color", nil);
        BCStore(@"baccus.cursor.width", nil);
        [BCSharedOverlay() applyStyle];
        [self viewDidLoad];
        [self.tableView reloadData];
        return;
    }
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"カラーコード"
        message:@"#rrggbb の形で入力"
        preferredStyle:UIAlertControllerStyleAlert];
    __weak BCCursorVC *weak = self;
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = BCCursorHex().length ? BCCursorHex() : [weak hexString];
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"保存"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSString *value = [ac.textFields.firstObject.text
                stringByTrimmingCharactersInSet:
                    NSCharacterSet.whitespaceAndNewlineCharacterSet];
            if (!BCValidHexColor(value)) return;
            if (![value hasPrefix:@"#"]) value = [@"#" stringByAppendingString:value];
            BCStore(@"baccus.cursor.color", value.lowercaseString);
            [weak viewDidLoad];
            [BCSharedOverlay() applyStyle];
            [weak.tableView reloadData];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

@end

@implementation BCLanguageVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.mode == 1 ? @"表示言語"
        : self.mode == 2 ? @"Web言語" : @"言語";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.query = @"";
    if (self.mode) {
        UISearchBar *search = [[UISearchBar alloc]
            initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 52)];
        search.placeholder = @"検索";
        search.delegate = self;
        search.searchBarStyle = UISearchBarStyleMinimal;
        search.barTintColor = BCBgC();
        search.tintColor = BCAccentC();
        search.backgroundColor = BCBgC();
        self.tableView.tableHeaderView = search;
    }
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
    self.query = text ?: @"";
    [self.tableView reloadData];
}

- (NSArray<NSArray<NSString *> *> *)visibleLanguages {
    if (!self.query.length) return BCLanguages();
    NSMutableArray *out = [NSMutableArray array];
    for (NSArray<NSString *> *row in BCLanguages())
        if ([row[0] localizedCaseInsensitiveContainsString:self.query]
            || [row[1] localizedCaseInsensitiveContainsString:self.query]
            || [row[2] localizedCaseInsensitiveContainsString:self.query])
            [out addObject:row];
    return out;
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    if (!self.mode) return 3;
    return (NSInteger)[self visibleLanguages].count + 1;
}

- (NSString *)tableView:(UITableView *)tableView
    titleForFooterInSection:(NSInteger)section {
    if (self.mode == 1)
        return @"表示言語はアプリの再起動後に全体へ反映されます。"
            @"Web言語を未設定の場合は表示言語をサイトにも使います。";
    if (self.mode == 2)
        return @"サイトへ送る言語（Accept-Language）と"
            @"翻訳先言語に使います。";
    return nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if (!self.mode) {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        if (indexPath.row == 0) {
            cell.textLabel.text = @"表示言語";
            NSString *stored = [defaults stringForKey:@"baccus.language.ui"];
            cell.detailTextLabel.text = stored.length
                ? [NSString stringWithFormat:@"%@（%@）",
                    BCLanguageName(stored), stored]
                : [NSString stringWithFormat:@"システム（%@）",
                    BCUILanguage()];
        } else if (indexPath.row == 1) {
            cell.textLabel.text = @"Web言語";
            NSString *stored = [defaults stringForKey:@"baccus.language.web"];
            cell.detailTextLabel.text = stored.length
                ? [NSString stringWithFormat:@"%@（%@）",
                    BCLanguageName(stored), stored]
                : @"表示言語と同じ";
        } else {
            cell.textLabel.text = @"サイトへ送る言語";
            cell.detailTextLabel.text = BCAcceptLanguages();
            cell.accessoryType = UITableViewCellAccessoryNone;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        }
        return cell;
    }
    NSString *key = self.mode == 1
        ? @"baccus.language.ui" : @"baccus.language.web";
    NSString *stored = [defaults stringForKey:key] ?: @"";
    if (indexPath.row == 0) {
        cell.textLabel.text = self.mode == 1 ? @"システム" : @"表示言語と同じ";
        cell.detailTextLabel.text = self.mode == 1
            ? [NSLocale preferredLanguages].firstObject : BCUILanguage();
        cell.accessoryType = stored.length
            ? UITableViewCellAccessoryNone : UITableViewCellAccessoryCheckmark;
        return cell;
    }
    NSArray<NSString *> *row =
        [self visibleLanguages][indexPath.row - 1];
    cell.textLabel.text = row[2];
    cell.detailTextLabel.text =
        [NSString stringWithFormat:@"%@・%@", row[1], row[0]];
    cell.accessoryType = [stored isEqualToString:row[0]]
        ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (!self.mode) {
        if (indexPath.row > 1) return;
        BCLanguageVC *vc = [[BCLanguageVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        vc.mode = indexPath.row + 1;
        [self.navigationController pushViewController:vc animated:YES];
        return;
    }
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    NSString *key = self.mode == 1
        ? @"baccus.language.ui" : @"baccus.language.web";
    if (indexPath.row == 0) {
        [defaults removeObjectForKey:key];
        if (self.mode == 1) [defaults removeObjectForKey:@"AppleLanguages"];
    } else {
        NSString *code = [self visibleLanguages][indexPath.row - 1][0];
        [defaults setObject:code forKey:key];
        if (self.mode == 1)
            [defaults setObject:@[code] forKey:@"AppleLanguages"];
    }
    BCApplyGeckoPrefs();
    [self.tableView reloadData];
}

@end

@implementation BCSidebarItemsVC

- (NSArray<NSDictionary *> *)items {
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    for (NSDictionary *item in BCSidebarItems())
        if (![item[@"id"] isEqualToString:@"my"]) [out addObject:item];
    return out;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"サイドバー項目";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.navigationItem.rightBarButtonItem = self.editButtonItem;
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)[self items].count;
}

- (NSString *)tableView:(UITableView *)tableView
    titleForFooterInSection:(NSInteger)section {
    return @"Myはサイドバーの一番下に固定です。固定ボタンの長押しで固定ボタンの設定を開けます。";
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *item = [self items][indexPath.row];
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleDefault);
    cell.textLabel.text = item[@"name"];
    cell.imageView.image = BCItemIcon(item[@"icon"], 22);
    cell.imageView.tintColor = BCAccentC();
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    cell.showsReorderControl = YES;
    UISwitch *sw = [[UISwitch alloc] init];
    sw.onTintColor = BCAccentC();
    sw.on = BCSidebarItemOn(item[@"id"]);
    sw.accessibilityIdentifier = item[@"id"];
    [sw addTarget:self action:@selector(itemSwitchChanged:)
        forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = sw;
    return cell;
}

- (void)itemSwitchChanged:(UISwitch *)sender {
    BCStore([@"baccus.sidebar."
        stringByAppendingString:sender.accessibilityIdentifier],
        @(sender.on));
    [BCSharedOverlay() applyStyle];
}

- (BOOL)tableView:(UITableView *)tableView
    canMoveRowAtIndexPath:(NSIndexPath *)indexPath {
    return YES;
}

- (void)tableView:(UITableView *)tableView
    moveRowAtIndexPath:(NSIndexPath *)source
    toIndexPath:(NSIndexPath *)destination {
    NSMutableArray *order = [NSMutableArray array];
    for (NSDictionary *item in [self items]) [order addObject:item[@"id"]];
    NSString *moved = order[source.row];
    [order removeObjectAtIndex:source.row];
    [order insertObject:moved atIndex:destination.row];
    [[NSUserDefaults standardUserDefaults] setObject:order
        forKey:@"baccus.sidebar.order"];
    [BCSharedOverlay() applyStyle];
    [self.tableView reloadData];
}

@end

@implementation BCMyCatalogVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"機能を選ぶ";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.query = @"";
    UISearchBar *search = [[UISearchBar alloc]
        initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 52)];
    search.placeholder = @"検索";
    search.delegate = self;
    search.searchBarStyle = UISearchBarStyleMinimal;
    search.barTintColor = BCBgC();
    search.tintColor = BCAccentC();
    search.backgroundColor = BCBgC();
    self.tableView.tableHeaderView = search;
}

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)text {
    self.query = text ?: @"";
    [self.tableView reloadData];
}

- (NSArray<NSDictionary *> *)visibleItems {
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    for (NSDictionary *item in BCMyCatalog()) {
        if (self.excludeMy && [item[@"id"] isEqualToString:@"my"]) continue;
        if (self.query.length
            && ![item[@"name"] localizedCaseInsensitiveContainsString:self.query]
            && ![item[@"detail"] localizedCaseInsensitiveContainsString:self.query]
            && ![item[@"id"] localizedCaseInsensitiveContainsString:self.query])
            continue;
        [out addObject:item];
    }
    return out;
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)[self visibleItems].count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *item = [self visibleItems][indexPath.row];
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    cell.textLabel.text = item[@"name"];
    cell.detailTextLabel.text = item[@"detail"];
    cell.imageView.image = BCItemIcon(item[@"icon"], 22);
    cell.imageView.tintColor = BCAccentC();
    BOOL selected = NO;
    if (self.excludeMy) {
        for (NSDictionary *saved in BCMyItems())
            if ([saved[@"id"] isEqualToString:item[@"id"]]) selected = YES;
    } else {
        for (NSDictionary *saved in BCPinnedItems())
            if ([saved[@"id"] isEqualToString:item[@"id"]]) selected = YES;
    }
    cell.accessoryType = selected
        ? UITableViewCellAccessoryCheckmark
        : UITableViewCellAccessoryNone;
    return cell;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *item = [self visibleItems][indexPath.row];
    if (self.onPick) self.onPick(@{@"id": item[@"id"]});
    [self.navigationController popViewControllerAnimated:YES];
}

@end

@implementation BCMyItemsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.pinnedMode ? @"固定ボタン" : @"My";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.items = self.pinnedMode ? BCPinnedItems() : BCMyItems();
    self.navigationItem.rightBarButtonItem = self.editButtonItem;
    if (self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.leftBarButtonItem = [[UIBarButtonItem alloc]
            initWithBarButtonSystemItem:UIBarButtonSystemItemDone
            target:self action:@selector(closeTapped)];
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.items = self.pinnedMode ? BCPinnedItems() : BCMyItems();
    [self.tableView reloadData];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)save {
    if (self.pinnedMode) BCSavePinnedItems(self.items);
    else BCSaveMyItems(self.items);
    [BCSharedOverlay() applyStyle];
    [self.tableView reloadData];
}

- (void)pinnedVisibleChanged:(UISwitch *)sender {
    BCSavePinnedVisible(sender.on);
    [BCSharedOverlay() applyStyle];
    [self.tableView reloadData];
}

- (BOOL)canAddItem {
    if (!self.pinnedMode || self.items.count < 4) return YES;
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"固定ボタンは4件までです" message:nil
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
    return NO;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return self.pinnedMode ? 3 : 2;
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    if (self.pinnedMode && section == 0) return 1;
    NSInteger itemsSection = self.pinnedMode ? 1 : 0;
    return section == itemsSection
        ? MAX(1, (NSInteger)self.items.count) : 4;
}

- (NSString *)tableView:(UITableView *)tableView
    titleForHeaderInSection:(NSInteger)section {
    if (self.pinnedMode && section == 0) return @"固定ボタン";
    NSInteger itemsSection = self.pinnedMode ? 1 : 0;
    if (section == itemsSection)
        return self.pinnedMode ? @"バーの固定ボタン（最大4件）" : nil;
    return @"追加";
}

- (NSString *)tableView:(UITableView *)tableView
    titleForFooterInSection:(NSInteger)section {
    NSInteger itemsSection = self.pinnedMode ? 1 : 0;
    return section == itemsSection
        ? @"タップで名前を変更できます。編集で削除と並び替えができます。"
        : nil;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    if (self.pinnedMode && indexPath.section == 0) {
        cell.textLabel.text = @"固定ボタンを表示";
        cell.detailTextLabel.text = @"オフでバーの固定ボタンを全部隠す";
        cell.imageView.image = BCMyIcon(22);
        cell.imageView.tintColor = BCAccentC();
        UISwitch *toggle = [[UISwitch alloc] init];
        toggle.on = BCPinnedVisible();
        [toggle addTarget:self action:@selector(pinnedVisibleChanged:)
            forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = toggle;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSInteger itemsSection = self.pinnedMode ? 1 : 0;
    if (indexPath.section != itemsSection) {
        NSArray *rows = @[
            @[@"機能を追加", @"bolt"],
            @[@"サイトを追加", @"globe"],
            @[@"RSSを追加", @"dot.radiowaves.left.and.right"],
            @[@"初期状態に戻す", @"arrow.counterclockwise"],
        ];
        cell.textLabel.text = rows[indexPath.row][0];
        cell.imageView.image = BCIcon(rows[indexPath.row][1], 22);
        cell.imageView.tintColor = BCAccentC();
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    if (!self.items.count) {
        cell.textLabel.text = self.pinnedMode ? @"固定ボタン" : @"My";
        cell.detailTextLabel.text = @"まだありません";
        cell.imageView.image = BCMyIcon(22);
        cell.imageView.tintColor = BCAccentC();
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *item = BCMyResolvedItem(self.items[indexPath.row]);
    cell.textLabel.text = item[@"name"];
    cell.detailTextLabel.text = item[@"detail"];
    cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    cell.imageView.image = BCItemIcon(item[@"icon"], 22);
    cell.imageView.tintColor = BCAccentC();
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.showsReorderControl = YES;
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView
    canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    NSInteger itemsSection = self.pinnedMode ? 1 : 0;
    return indexPath.section == itemsSection && self.items.count > 0;
}

- (BOOL)tableView:(UITableView *)tableView
    canMoveRowAtIndexPath:(NSIndexPath *)indexPath {
    NSInteger itemsSection = self.pinnedMode ? 1 : 0;
    return indexPath.section == itemsSection && self.items.count > 0;
}

- (void)tableView:(UITableView *)tableView
    moveRowAtIndexPath:(NSIndexPath *)source
    toIndexPath:(NSIndexPath *)destination {
    NSDictionary *item = self.items[source.row];
    [self.items removeObjectAtIndex:source.row];
    NSInteger to = MIN(destination.row, (NSInteger)self.items.count);
    [self.items insertObject:item atIndex:MAX(0, to)];
    [self save];
}

- (void)tableView:(UITableView *)tableView
    commitEditingStyle:(UITableViewCellEditingStyle)editingStyle
    forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete) return;
    [self.items removeObjectAtIndex:indexPath.row];
    [self save];
}

- (NSIndexPath *)tableView:(UITableView *)tableView
    targetIndexPathForMoveFromRowAtIndexPath:(NSIndexPath *)source
    toProposedIndexPath:(NSIndexPath *)proposed {
    NSInteger itemsSection = self.pinnedMode ? 1 : 0;
    if (proposed.section != itemsSection) return source;
    return proposed;
}

- (void)editItemAtIndex:(NSInteger)index {
    NSDictionary *raw = self.items[index];
    NSDictionary *item = BCMyResolvedItem(raw);
    BOOL hasUrl = [raw[@"id"] isEqualToString:@"site"]
        || [raw[@"id"] isEqualToString:@"rss"];
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:item[@"name"] message:nil
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"名前";
        field.text = item[@"name"];
    }];
    if (hasUrl) {
        [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = @"URL";
            field.text = raw[@"url"];
            field.keyboardType = UIKeyboardTypeDefault;
            field.autocapitalizationType = UITextAutocapitalizationTypeNone;
            field.autocorrectionType = UITextAutocorrectionTypeNo;
        }];
    }
    __weak BCMyItemsVC *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"保存"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSMutableDictionary *next = [raw mutableCopy];
            NSString *name = [ac.textFields[0].text
                stringByTrimmingCharactersInSet:
                    NSCharacterSet.whitespaceCharacterSet];
            if (name.length) next[@"title"] = name;
            else [next removeObjectForKey:@"title"];
            if (hasUrl) {
                NSString *url = [ac.textFields[1].text
                    stringByTrimmingCharactersInSet:
                        NSCharacterSet.whitespaceCharacterSet] ?: @"";
                if (!url.length) return;
                if (![url containsString:@"://"])
                    url = [@"https://" stringByAppendingString:url];
                next[@"url"] = url;
            }
            weak.items[index] = next;
            [weak save];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"削除"
        style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
            [weak.items removeObjectAtIndex:index];
            [weak save];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)addUrlItem:(NSString *)kind {
    BOOL rss = [kind isEqualToString:@"rss"];
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:rss ? @"RSSを追加" : @"サイトを追加"
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"名前";
    }];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = rss ? @"RSSフィードURL" : @"サイトURL";
        field.keyboardType = UIKeyboardTypeDefault;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    __weak BCMyItemsVC *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"追加"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSString *url = [ac.textFields[1].text
                stringByTrimmingCharactersInSet:
                    NSCharacterSet.whitespaceCharacterSet] ?: @"";
            if (!url.length) return;
            if (![url containsString:@"://"])
                url = [@"https://" stringByAppendingString:url];
            NSString *name = [ac.textFields[0].text
                stringByTrimmingCharactersInSet:
                    NSCharacterSet.whitespaceCharacterSet];
            if (weak.pinnedMode && weak.items.count >= 4) return;
            [weak.items addObject:@{@"id": kind,
                @"title": name.length ? name : (rss ? @"RSS" : @"サイト"),
                @"url": url}];
            [weak save];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSInteger itemsSection = self.pinnedMode ? 1 : 0;
    if (indexPath.section == itemsSection) {
        if (self.items.count) [self editItemAtIndex:indexPath.row];
        return;
    }
    if (self.pinnedMode && indexPath.section == 0) return;
    if (indexPath.row < 3 && ![self canAddItem]) return;
    __weak BCMyItemsVC *weak = self;
    if (indexPath.row == 0) {
        BCMyCatalogVC *vc = [[BCMyCatalogVC alloc]
            initWithStyle:UITableViewStyleInsetGrouped];
        vc.excludeMy = !weak.pinnedMode;
        vc.onPick = ^(NSDictionary *item) {
            if (weak.pinnedMode && weak.items.count >= 4) return;
            for (NSDictionary *saved in weak.items)
                if ([saved[@"id"] isEqualToString:item[@"id"]]
                    && ![item[@"id"] isEqualToString:@"site"]
                    && ![item[@"id"] isEqualToString:@"rss"]) return;
            [weak.items addObject:item];
            [weak save];
        };
        [self.navigationController pushViewController:vc animated:YES];
    } else if (indexPath.row == 1) {
        [self addUrlItem:@"site"];
    } else if (indexPath.row == 2) {
        [self addUrlItem:@"rss"];
    } else {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"初期状態に戻しますか？" message:nil
            preferredStyle:UIAlertControllerStyleAlert];
        [ac addAction:[UIAlertAction actionWithTitle:@"戻す"
            style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
                if (weak.pinnedMode) {
                    [[NSUserDefaults standardUserDefaults]
                        removeObjectForKey:@"baccus.toolbar.pinned"];
                    [[NSUserDefaults standardUserDefaults]
                        removeObjectForKey:@"baccus.toolbar.pinnedVisible"];
                    weak.items = BCPinnedItems();
                } else {
                    [[NSUserDefaults standardUserDefaults]
                        removeObjectForKey:@"baccus.my.items"];
                    weak.items = BCMyItems();
                }
                [BCSharedOverlay() applyStyle];
                [weak.tableView reloadData];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    }
}

@end

@implementation BCPinnedVC

- (instancetype)initWithStyle:(UITableViewStyle)style {
    self = [super initWithStyle:style];
    if (self) self.pinnedMode = YES;
    return self;
}

@end

@implementation BCRssVC

- (instancetype)initWithTitle:(NSString *)title url:(NSString *)url {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _feedTitle = [title copy];
        _feedUrl = [url copy];
        _entries = [NSMutableArray array];
        _statusText = @"読み込み中…";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = self.feedTitle.length ? self.feedTitle : @"RSS";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(closeTapped)];
    [self loadFeed];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)loadFeed {
    NSURL *url = [NSURL URLWithString:self.feedUrl ?: @""];
    if (!url) {
        self.statusText = @"URLが正しくありません";
        [self.tableView reloadData];
        return;
    }
    NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
        : [NSURLSession sharedSession];
    __weak BCRssVC *weak = self;
    [[session dataTaskWithURL:url
        completionHandler:^(NSData *data, NSURLResponse *response,
                            NSError *error) {
            NSString *status = nil;
            if (error || !data.length) {
                status = @"読み込めませんでした";
            } else if (data.length > 4 * 1024 * 1024) {
                status = @"フィードが大きすぎます";
            } else {
                NSXMLParser *parser = [[NSXMLParser alloc] initWithData:data];
                parser.delegate = weak;
                [parser parse];
                status = weak.entries.count
                    ? [NSString stringWithFormat:@"%lu件",
                        (unsigned long)weak.entries.count]
                    : @"記事がありません";
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                weak.statusText = status;
                [weak.tableView reloadData];
            });
        }] resume];
}

- (void)parser:(NSXMLParser *)parser
    didStartElement:(NSString *)elementName
    namespaceURI:(NSString *)namespaceURI
    qualifiedName:(NSString *)qName
    attributes:(NSDictionary<NSString *, NSString *> *)attributeDict {
    NSString *name = elementName.lowercaseString;
    if ([name isEqualToString:@"item"] || [name isEqualToString:@"entry"]) {
        self.inEntry = YES;
        self.currentEntry = [NSMutableDictionary dictionary];
        self.currentElement = nil;
        return;
    }
    if (!self.inEntry) return;
    if ([name isEqualToString:@"title"] || [name isEqualToString:@"link"]) {
        self.currentElement = name;
        self.currentText = [NSMutableString string];
        if ([name isEqualToString:@"link"]) {
            NSString *href = attributeDict[@"href"];
            NSString *rel = attributeDict[@"rel"];
            if (href.length && (!rel.length
                    || [rel isEqualToString:@"alternate"]))
                self.currentEntry[@"link"] = href;
        }
    }
}

- (void)parser:(NSXMLParser *)parser foundCharacters:(NSString *)string {
    if (self.inEntry && self.currentElement && string)
        [self.currentText appendString:string];
}

- (void)parser:(NSXMLParser *)parser
    didEndElement:(NSString *)elementName
    namespaceURI:(NSString *)namespaceURI
    qualifiedName:(NSString *)qName {
    NSString *name = elementName.lowercaseString;
    if ([name isEqualToString:@"item"] || [name isEqualToString:@"entry"]) {
        if (self.currentEntry[@"title"] || self.currentEntry[@"link"])
            [self.entries addObject:[self.currentEntry copy]];
        self.inEntry = NO;
        self.currentEntry = nil;
        self.currentElement = nil;
        if (self.entries.count >= 100) [parser abortParsing];
        return;
    }
    if (!self.inEntry || ![name isEqualToString:self.currentElement]) return;
    NSString *value = [self.currentText
        stringByTrimmingCharactersInSet:
            NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if (value.length && !self.currentEntry[name])
        self.currentEntry[name] = value;
    self.currentElement = nil;
    self.currentText = nil;
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.entries.count + 1;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    if (indexPath.row == 0) {
        cell.textLabel.text = self.statusText;
        cell.detailTextLabel.text = self.feedUrl;
        cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *entry = self.entries[indexPath.row - 1];
    cell.textLabel.text = entry[@"title"] ?: entry[@"link"] ?: @"";
    cell.textLabel.numberOfLines = 2;
    cell.detailTextLabel.text = entry[@"link"];
    cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row == 0) return;
    NSString *link = self.entries[indexPath.row - 1][@"link"];
    if (!link.length) return;
    NSURL *resolved = [NSURL URLWithString:link
        relativeToURL:[NSURL URLWithString:self.feedUrl ?: @""]];
    NSString *target = resolved.absoluteString ?: link;
    [self dismissViewControllerAnimated:YES completion:^{
        [BCSharedOverlay() handleInputURLString:target];
    }];
}

@end

@interface BCCustomHeaderView : UIView
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) UIImageView *chevron;
@property (nonatomic, strong) UIButton *button;
@end

@implementation BCCustomHeaderView
- (void)layoutSubviews {
    [super layoutSubviews];
    UIView *table = self.superview;
    while (table && ![table isKindOfClass:[UITableView class]])
        table = table.superview;
    CGFloat tableWidth = table
        ? table.bounds.size.width : self.bounds.size.width;
    CGFloat originX = table
        ? [self convertRect:self.bounds toView:table].origin.x
        : self.frame.origin.x;
    self.label.frame = CGRectMake(32 - originX, 8,
        MAX(0, tableWidth - 112), 22);
    self.chevron.frame = CGRectMake(tableWidth - 36 - originX, 11, 16, 16);
    self.button.frame = self.bounds;
}
@end

@implementation BCCustomVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"カスタム機能";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    if (self.navigationController.viewControllers.firstObject == self) {
        self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
            initWithBarButtonSystemItem:UIBarButtonSystemItemDone
            target:self action:@selector(closeTapped)];
    }
    NSMutableDictionary *byCategory = [NSMutableDictionary dictionary];
    NSMutableArray *categories = [NSMutableArray array];
    for (NSDictionary *f in BCFeatures()) {
        NSString *cat = f[@"category"] ?: @"その他";
        if (!byCategory[cat]) {
            byCategory[cat] = [NSMutableArray array];
            [categories addObject:cat];
        }
        [byCategory[cat] addObject:f];
    }
    self.categories = categories;
    self.byCategory = byCategory;
    self.openCategories = [NSMutableSet set];
    self.openGroups = [NSMutableSet set];
    self.query = @"";
    self.tableView.rowHeight = 44;
    self.tableView.separatorColor =
        [BCMutedC() colorWithAlphaComponent:0.25];
    self.tableView.separatorInset = UIEdgeInsetsMake(0, 16, 0, 0);
    UISearchBar *search = [[UISearchBar alloc]
        initWithFrame:CGRectMake(0, 0, self.view.bounds.size.width, 52)];
    search.placeholder = @"検索";
    search.delegate = self;
    search.searchBarStyle = UISearchBarStyleMinimal;
    search.barTintColor = BCBgC();
    search.tintColor = BCAccentC();
    search.backgroundColor = BCBgC();
    self.tableView.tableHeaderView = search;
}

- (CGFloat)tableView:(UITableView *)tableView
    heightForRowAtIndexPath:(NSIndexPath *)indexPath {
    return 44;
}

- (CGFloat)tableView:(UITableView *)tableView
    heightForFooterInSection:(NSInteger)section {
    return 6;
}

- (UIView *)tableView:(UITableView *)tableView
    viewForFooterInSection:(NSInteger)section {
    UIView *footer = [[UIView alloc] init];
    footer.backgroundColor = [UIColor clearColor];
    return footer;
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)searchBar:(UISearchBar *)searchBar textDidChange:(NSString *)searchText {
    self.query = searchText ?: @"";
    [self.tableView reloadData];
}

- (NSArray<NSDictionary *> *)visibleFeaturesIn:(NSString *)category {
    NSArray *all = self.byCategory[category] ?: @[];
    if (!self.query.length) return all;
    NSMutableArray *out = [NSMutableArray array];
    for (NSDictionary *f in all) {
        if ([f[@"title"] localizedCaseInsensitiveContainsString:self.query]
            || [f[@"key"] localizedCaseInsensitiveContainsString:self.query]
            || [category localizedCaseInsensitiveContainsString:self.query])
            [out addObject:f];
    }
    return out;
}

- (NSArray<NSString *> *)visibleCategories {
    if (!self.query.length) return self.categories;
    NSMutableArray *out = [NSMutableArray array];
    for (NSString *cat in self.categories) {
        if ([self visibleFeaturesIn:cat].count) [out addObject:cat];
    }
    return out;
}

- (NSArray<NSDictionary *> *)categoryGroups {
    NSArray<NSArray *> *defs = @[
        @[@"表示・見た目", @[@"表示", @"読書・表示", @"フォント・文字",
            @"レイアウト", @"カスタマイズ", @"アニメーション", @"画像",
            @"ウィジェット"]],
        @[@"タブ・ウィンドウ", @[@"タブ動作", @"タブ表示",
            @"ウィンドウ・分割", @"ワークスペース", @"サイドバー・パネル",
            @"スタートページ"]],
        @[@"検索・共有", @[@"検索", @"リンク・共有",
            @"ブックマーク・履歴", @"翻訳・言語"]],
        @[@"プライバシー・安全", @[@"プライバシー", @"セキュリティ",
            @"パスワード", @"ネットワーク", @"決済", @"位置情報"]],
        @[@"メディア・入力", @[@"音声・動画", @"読み上げ",
            @"入力・キーボード", @"ジェスチャ", @"カメラ",
            @"画面録画・撮影", @"ゲーム"]],
        @[@"データ・ファイル", @[@"ファイル管理", @"データ管理",
            @"同期・バックアップ", @"オフライン", @"印刷・PDF", @"PWA"]],
        @[@"通知・自動化・AI", @[@"通知", @"自動化", @"AI連携",
            @"外部連携"]],
        @[@"軽量化・開発", @[@"軽量化・アクセシビリティ", @"開発者",
            @"実験機能"]],
    ];
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    NSMutableSet<NSString *> *placed = [NSMutableSet set];
    for (NSArray *def in defs) {
        NSMutableArray<NSString *> *cats = [NSMutableArray array];
        for (NSString *cat in def[1]) {
            if ([self.categories containsObject:cat]) {
                [cats addObject:cat];
                [placed addObject:cat];
            }
        }
        if (cats.count)
            [out addObject:@{@"name": def[0], @"categories": cats}];
    }
    NSMutableArray<NSString *> *rest = [NSMutableArray array];
    for (NSString *cat in self.categories)
        if (![placed containsObject:cat]) [rest addObject:cat];
    if (rest.count)
        [out addObject:@{@"name": @"その他", @"categories": rest}];
    return out;
}

- (NSArray<NSDictionary *> *)sectionItems {
    NSMutableArray<NSDictionary *> *out = [NSMutableArray array];
    if (self.query.length) {
        for (NSString *cat in [self visibleCategories])
            [out addObject:@{@"kind": @"cat", @"name": cat}];
        return out;
    }
    for (NSDictionary *group in [self categoryGroups]) {
        [out addObject:@{@"kind": @"group", @"name": group[@"name"],
                         @"categories": group[@"categories"]}];
        if (![self.openGroups containsObject:group[@"name"]]) continue;
        for (NSString *cat in group[@"categories"])
            [out addObject:@{@"kind": @"cat", @"name": cat}];
    }
    return out;
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return MAX(1, (NSInteger)[self sectionItems].count);
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    NSArray<NSDictionary *> *items = [self sectionItems];
    if (!items.count) return 1;
    NSDictionary *item = items[section];
    if ([item[@"kind"] isEqualToString:@"group"]) return 0;
    NSString *cat = item[@"name"];
    if (!self.query.length && ![self.openCategories containsObject:cat])
        return 0;
    return (NSInteger)[self visibleFeaturesIn:cat].count;
}

- (UIView *)tableView:(UITableView *)tableView
    viewForHeaderInSection:(NSInteger)section {
    NSArray<NSDictionary *> *items = [self sectionItems];
    if (!items.count) return [[UIView alloc] init];
    NSDictionary *item = items[section];
    BOOL isGroup = [item[@"kind"] isEqualToString:@"group"];
    NSString *name = item[@"name"];
    BOOL open = isGroup ? [self.openGroups containsObject:name]
        : self.query.length > 0 || [self.openCategories containsObject:name];
    NSUInteger count = 0;
    if (isGroup) {
        for (NSString *cat in item[@"categories"])
            count += [self visibleFeaturesIn:cat].count;
    } else {
        count = [self visibleFeaturesIn:name].count;
    }
    BCCustomHeaderView *header = [[BCCustomHeaderView alloc] initWithFrame:
        CGRectMake(0, 0, tableView.bounds.size.width, 36)];
    header.backgroundColor = [UIColor clearColor];
    UILabel *label = [[UILabel alloc] init];
    label.text = [NSString stringWithFormat:@"%@  %lu", name,
        (unsigned long)count];
    label.textColor = isGroup ? BCTextC() : BCMutedC();
    label.font = [UIFont systemFontOfSize:isGroup ? 15 : 13
        weight:UIFontWeightSemibold];
    label.lineBreakMode = NSLineBreakByTruncatingTail;
    header.label = label;
    [header addSubview:label];
    UIImageView *chevron = [[UIImageView alloc] init];
    chevron.image = BCIcon(open ? @"chevron.down" : @"chevron.right", 14);
    chevron.tintColor = BCMutedC();
    chevron.contentMode = UIViewContentModeScaleAspectFit;
    header.chevron = chevron;
    [header addSubview:chevron];
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.accessibilityIdentifier = [NSString stringWithFormat:@"%@:%@",
        item[@"kind"], name];
    b.accessibilityLabel = name;
    [b addTarget:self action:@selector(headerTapped:)
        forControlEvents:UIControlEventTouchUpInside];
    header.button = b;
    [header addSubview:b];
    [header setNeedsLayout];
    return header;
}

- (CGFloat)tableView:(UITableView *)tableView
    heightForHeaderInSection:(NSInteger)section {
    return 36;
}

- (void)headerTapped:(UIButton *)sender {
    NSString *ident = sender.accessibilityIdentifier ?: @"";
    BOOL isGroup = [ident hasPrefix:@"group:"];
    NSString *name = [ident substringFromIndex:isGroup ? 6 : 4];
    NSMutableSet<NSString *> *open = isGroup
        ? self.openGroups : self.openCategories;
    if ([open containsObject:name]) [open removeObject:name];
    else [open addObject:name];
    [self.tableView reloadData];
}

- (NSDictionary *)featureAt:(NSIndexPath *)indexPath {
    NSArray<NSDictionary *> *items = [self sectionItems];
    if (indexPath.section < 0
        || indexPath.section >= (NSInteger)items.count) return nil;
    NSDictionary *item = items[indexPath.section];
    if (![item[@"kind"] isEqualToString:@"cat"]) return nil;
    NSArray<NSDictionary *> *features =
        [self visibleFeaturesIn:item[@"name"]];
    if (indexPath.row < 0 || indexPath.row >= (NSInteger)features.count)
        return nil;
    return features[indexPath.row];
}

- (id)safeValueForFeature:(NSDictionary *)f {
    id value = BCGet(f[@"key"]);
    NSString *type = f[@"type"] ?: @"b";
    if ([type isEqualToString:@"b"]) {
        if ([value isKindOfClass:[NSNumber class]]) return value;
        if ([value isKindOfClass:[NSString class]])
            return @(![value isEqualToString:@"オフ"]
                     && ![value isEqualToString:@"false"]
                     && ![value isEqualToString:@"0"]);
        return f[@"default"] ?: @NO;
    }
    if ([type isEqualToString:@"s"]) {
        if ([value isKindOfClass:[NSNumber class]]) return value;
        if ([value isKindOfClass:[NSString class]])
            return @([value doubleValue]);
        return f[@"default"] ?: @0;
    }
    if ([type isEqualToString:@"c"]) {
        NSArray *options = f[@"options"] ?: @[];
        if ([value isKindOfClass:[NSString class]]
            && [options containsObject:value]) return value;
        return f[@"default"] ?: options.firstObject ?: @"";
    }
    return value ?: f[@"default"];
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *f = [self featureAt:indexPath];
    if (!f) {
        UITableViewCell *empty = BCBaseCell(UITableViewCellStyleDefault);
        empty.textLabel.text = @"見つかりませんでした";
        empty.selectionStyle = UITableViewCellSelectionStyleNone;
        return empty;
    }
    NSString *type = f[@"type"] ?: @"b";
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleValue1);
    cell.textLabel.text = f[@"title"];
    cell.textLabel.font = [UIFont systemFontOfSize:15];
    cell.textLabel.lineBreakMode = NSLineBreakByTruncatingTail;
    cell.detailTextLabel.font = [UIFont systemFontOfSize:13];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    id value = [self safeValueForFeature:f];
    if ([type isEqualToString:@"b"]) {
        UISwitch *sw = [[UISwitch alloc] init];
        sw.onTintColor = BCAccentC();
        sw.on = [value boolValue];
        sw.accessibilityIdentifier = f[@"key"];
        [sw addTarget:self action:@selector(featureSwitchChanged:)
            forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
    } else if ([type isEqualToString:@"s"]) {
        UISlider *slider = [[UISlider alloc] initWithFrame:CGRectMake(0, 0, 120, 32)];
        slider.minimumValue = [f[@"min"] floatValue];
        slider.maximumValue = [f[@"max"] floatValue];
        if (slider.maximumValue <= slider.minimumValue)
            slider.maximumValue = slider.minimumValue + 1;
        slider.value = MIN(slider.maximumValue,
            MAX(slider.minimumValue, [value floatValue]));
        slider.minimumTrackTintColor = BCAccentC();
        slider.accessibilityIdentifier = f[@"key"];
        [slider addTarget:self action:@selector(featureSliderChanged:)
            forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = slider;
        double number = [value doubleValue];
        cell.detailTextLabel.text = number == round(number)
            ? [NSString stringWithFormat:@"%.0f", number]
            : [NSString stringWithFormat:@"%.1f", number];
    } else if ([type isEqualToString:@"c"]) {
        cell.detailTextLabel.text = [NSString stringWithFormat:@"%@", value ?: @""];
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    } else {
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        cell.selectionStyle = UITableViewCellSelectionStyleDefault;
    }
    return cell;
}

- (void)featureSwitchChanged:(UISwitch *)sender {
    BCSet(sender.accessibilityIdentifier, @(sender.on));
    BCApplyFeatureSideEffect(sender.accessibilityIdentifier, @(sender.on));
}

- (void)featureSliderChanged:(UISlider *)sender {
    BCSet(sender.accessibilityIdentifier, @(sender.value));
    static NSInteger sliderToken = 0;
    NSInteger token = ++sliderToken;
    NSString *key = sender.accessibilityIdentifier;
    NSNumber *value = @(sender.value);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (token == sliderToken)
            BCApplyFeatureSideEffect(key, value);
    });
    UIView *view = sender.superview;
    while (view && ![view isKindOfClass:[UITableViewCell class]])
        view = view.superview;
    double number = sender.value;
    [(UITableViewCell *)view detailTextLabel].text =
        number == round(number)
            ? [NSString stringWithFormat:@"%.0f", number]
            : [NSString stringWithFormat:@"%.1f", number];
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    NSDictionary *f = [self featureAt:indexPath];
    if (!f) return;
    NSString *type = f[@"type"] ?: @"b";
    if ([type isEqualToString:@"c"]) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:f[@"title"] message:nil
            preferredStyle:UIAlertControllerStyleActionSheet];
        for (NSString *option in f[@"options"] ?: @[]) {
            [ac addAction:[UIAlertAction actionWithTitle:option
                style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                    BCSet(f[@"key"], option);
                    BCApplyFeatureSideEffect(f[@"key"], option);
                    [self.tableView reloadData];
                }]];
        }
        [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
            style:UIAlertActionStyleCancel handler:nil]];
        ac.popoverPresentationController.sourceView = self.view;
        ac.popoverPresentationController.sourceRect = self.view.bounds;
        [self presentViewController:ac animated:YES completion:nil];
    } else if ([type isEqualToString:@"a"]) {
        [self dismissViewControllerAnimated:YES completion:^{
            [BCSharedOverlay() runFeatureAction:f];
        }];
    }
}

@end

@implementation BCRemoteVC

- (instancetype)initWithURLString:(NSString *)urlString {
    self = [super initWithStyle:UITableViewStyleInsetGrouped];
    if (self) {
        _urlString = [urlString copy];
        _entries = @[];
        _statusText = @"読み込み中…";
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = BCSchemeOf(self.urlString).uppercaseString ?: @"Remote";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(closeTapped)];
    [self loadURLString:self.urlString];
}

- (void)closeTapped { [self dismissViewControllerAnimated:YES completion:nil]; }

- (void)loadURLString:(NSString *)urlString {
    self.urlString = urlString;
    self.statusText = @"読み込み中…";
    self.entries = @[];
    [self.tableView reloadData];
    NSString *action = BCSchemeAction(urlString);
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSDictionary *result = [action isEqualToString:@"ftp"]
            ? BCFtpFetch(urlString) : BCGopherFetch(urlString);
        dispatch_async(dispatch_get_main_queue(), ^{
            if (result[@"error"]) {
                NSString *reason = result[@"error"];
                NSInteger code = 1019;
                NSString *message = @"The remote server returned an error.";
                if ([reason containsString:@"URL"]) {
                    code = 1011;
                    message = @"The address is not a valid URL.";
                } else if ([reason containsString:@"ログイン"]) {
                    code = 1023;
                    message = @"FTP login failed.";
                } else if ([reason containsString:@"接続"]) {
                    code = 1002;
                    message = @"Connection refused by the server.";
                } else if ([reason containsString:@"ダウンロード"]) {
                    code = 3019;
                    message = @"The download failed.";
                } else if ([reason containsString:@"フォルダ"]
                    || [reason containsString:@"開けません"]) {
                    code = 2008;
                    message = @"The file could not be opened.";
                }
                self.statusText = @"Failed open pages!";
                [self.tableView reloadData];
                __weak BCRemoteVC *weak = self;
                BCShowErrorGame(self, code, message,
                    ^{ [weak loadURLString:urlString]; });
            } else if (result[@"search"]) {
                [self promptSearchForURLString:urlString];
            } else if (result[@"text"]) {
                [self showText:result[@"text"] title:urlString];
                self.statusText = urlString;
                [self.tableView reloadData];
            } else if (result[@"file"]) {
                [self handleDownloadedFile:result[@"file"]];
            } else {
                self.entries = result[@"entries"] ?: @[];
                NSURL *parsed = [NSURL URLWithString:urlString];
                self.statusText = parsed.password.length
                    ? [urlString stringByReplacingOccurrencesOfString:
                        [NSString stringWithFormat:@":%@@",
                            parsed.password] withString:@":***@"]
                    : urlString;
                if (BCTorEnabled()
                    && [action isEqualToString:@"ftp"])
                    self.statusText = [self.statusText
                        stringByAppendingString:@"（Tor経由）"];
                [self.tableView reloadData];
            }
        });
    });
}

- (void)promptSearchForURLString:(NSString *)urlString {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"Gopher検索" message:urlString
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"検索語";
    }];
    __weak BCRemoteVC *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"検索"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSString *query = ac.textFields.firstObject.text ?: @"";
            NSString *encoded = [query
                stringByAddingPercentEncodingWithAllowedCharacters:
                    NSCharacterSet.URLQueryAllowedCharacterSet];
            [weak loadURLString:[NSString stringWithFormat:@"%@?q=%@",
                urlString, encoded]];
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)showText:(NSString *)text title:(NSString *)title {
    UIViewController *vc = [[UIViewController alloc] init];
    vc.title = title;
    vc.view.backgroundColor = BCBgC();
    UITextView *textView = [[UITextView alloc] initWithFrame:vc.view.bounds];
    textView.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleHeight;
    textView.editable = NO;
    textView.backgroundColor = BCBgC();
    textView.textColor = BCTextC();
    textView.font = [UIFont monospacedSystemFontOfSize:14
        weight:UIFontWeightRegular];
    textView.text = text;
    [vc.view addSubview:textView];
    [self.navigationController pushViewController:vc animated:YES];
}

- (void)handleDownloadedFile:(NSString *)path {
    self.statusText = [NSString stringWithFormat:@"保存しました: %@",
        path.lastPathComponent];
    [self.tableView reloadData];
    BCAddPlace(@"downloads", path.lastPathComponent, self.urlString);
    NSString *ext = path.pathExtension.lowercaseString;
    if ([@[@"txt", @"md", @"log", @"json", @"xml", @"csv", @"ini",
            @"yml", @"yaml"] containsObject:ext]) {
        NSString *text = [NSString stringWithContentsOfFile:path
            encoding:NSUTF8StringEncoding error:nil]
            ?: [NSString stringWithContentsOfFile:path
                encoding:NSShiftJISStringEncoding error:nil] ?: @"";
        [self showText:text title:path.lastPathComponent];
        return;
    }
    if (BCIsPdfUrl(path)
        || [@[@"png", @"jpg", @"jpeg", @"gif", @"webp", @"html", @"htm"]
            containsObject:ext]) {
        UIAlertController *ac = [UIAlertController
            alertControllerWithTitle:@"PDFを保存しました"
            message:path.lastPathComponent
            preferredStyle:UIAlertControllerStyleAlert];
        __weak BCRemoteVC *weak = self;
        [ac addAction:[UIAlertAction actionWithTitle:@"開く"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *fileUrl = [NSURL fileURLWithPath:path].absoluteString;
                [weak dismissViewControllerAnimated:YES completion:^{
                    if (weak.onOpenURL) weak.onOpenURL(fileUrl);
                }];
            }]];
        [ac addAction:[UIAlertAction actionWithTitle:@"閉じる"
            style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:ac animated:YES completion:nil];
    } else {
        UIActivityViewController *share = [[UIActivityViewController alloc]
            initWithActivityItems:@[[NSURL fileURLWithPath:path]]
            applicationActivities:nil];
        share.popoverPresentationController.sourceView = self.view;
        share.popoverPresentationController.sourceRect = self.view.bounds;
        [self presentViewController:share animated:YES completion:nil];
    }
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView { return 1; }

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.entries.count + 1;
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    if (indexPath.row == 0) {
        cell.textLabel.text = self.statusText;
        cell.textLabel.numberOfLines = 0;
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *entry = self.entries[indexPath.row - 1];
    cell.textLabel.text = entry[@"title"];
    cell.detailTextLabel.text = entry[@"detail"];
    cell.accessoryType = [entry[@"kind"] isEqualToString:@"info"]
        ? UITableViewCellAccessoryNone
        : UITableViewCellAccessoryDisclosureIndicator;
    return cell;
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.row == 0) return;
    NSDictionary *entry = self.entries[indexPath.row - 1];
    NSString *target = entry[@"target"];
    if (!target.length) return;
    if ([entry[@"kind"] isEqualToString:@"web"]) {
        __weak BCRemoteVC *weak = self;
        [self dismissViewControllerAnimated:YES completion:^{
            if (weak.onOpenURL) weak.onOpenURL(target);
        }];
        return;
    }
    BCRemoteVC *next = [[BCRemoteVC alloc] initWithURLString:target];
    next.onOpenURL = self.onOpenURL;
    [self.navigationController pushViewController:next animated:YES];
}

@end

@interface BCTab : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *urlString;
@property (nonatomic, copy) NSString *faviconURLString;
@property (nonatomic, strong) BCEngineSession *session;
@property (nonatomic, strong) WKWebView *drmWebView;
@property (nonatomic) BOOL drmMode;
@property (nonatomic, strong) UIImage *thumbnail;
@property (nonatomic) BOOL isPrivate;
@property (nonatomic) BOOL suspended;
@property (nonatomic, strong) NSDate *lastUsed;
@end

@implementation BCTab
- (instancetype)init {
    if ((self = [super init])) {
        _title = @"Home Page";
        _urlString = @"home://page";
        _lastUsed = [NSDate date];
    }
    return self;
}
@end

@interface BCBrowserVC () <BCEngineSessionDelegate, WKNavigationDelegate, WKUIDelegate>
@property (nonatomic, strong) NSMutableArray<BCTab *> *tabs;
@property (nonatomic) NSInteger currentIndex;
@property (nonatomic, strong) NSMutableArray<NSDictionary *> *closedTabs;
@property (nonatomic, strong) UIView *engineBanner;
@property (nonatomic, strong) UILabel *engineBannerLabel;
@property (nonatomic, strong) UIView *crashView;
@property (nonatomic) BOOL crashViewShown;
@property (nonatomic) BOOL firstTabShown;
@property (nonatomic) BOOL engineErrorGameShown;
@property (nonatomic, copy) NSString *lastHTTPErrorKey;
- (void)showCurrentTab;
- (void)showEngineBanner:(NSString *)reason;
- (void)hideEngineBanner;
- (void)loadURLString:(NSString *)url inTab:(BCTab *)tab;
- (void)applyUserAgentForTab:(BCTab *)tab urlString:(NSString *)urlString;
- (void)releaseSessionOfTab:(BCTab *)tab;
@end

static const char *BCDotGlyph(unichar c) {
    switch (c) {
        case 'A': return "01110100011000111111100011000110001";
        case 'B': return "11110100011000111110100011000111110";
        case 'C': return "01110100011000010000100001000101110";
        case 'D': return "11110100011000110001100011000111110";
        case 'E': return "11111100001000011110100001000011111";
        case 'F': return "11111100001000011110100001000010000";
        case 'G': return "01110100011000010111100011000101111";
        case 'H': return "10001100011000111111100011000110001";
        case 'I': return "01110001000010000100001000010001110";
        case 'J': return "00111000100001000010000101001001100";
        case 'K': return "10001100101010011000101001001010001";
        case 'L': return "10000100001000010000100001000011111";
        case 'M': return "10001110111010110101100011000110001";
        case 'N': return "10001110011010110011100011000110001";
        case 'O': return "01110100011000110001100011000101110";
        case 'P': return "11110100011000111110100001000010000";
        case 'Q': return "01110100011000110001101011001001101";
        case 'R': return "11110100011000111110101001001010001";
        case 'S': return "01111100001000001110000010000111110";
        case 'T': return "11111001000010000100001000010000100";
        case 'U': return "10001100011000110001100011000101110";
        case 'V': return "10001100011000110001100010101000100";
        case 'W': return "10001100011000110101101011101110001";
        case 'X': return "10001010100010000100001000101010001";
        case 'Y': return "10001100010101000100001000010000100";
        case 'Z': return "11111000010001000100010001000011111";
        case '0': return "01110100011001110101110011000101110";
        case '1': return "00100011000010000100001000010001110";
        case '2': return "01110100010000100010001000100011111";
        case '3': return "11111000100010000010000011000101110";
        case '4': return "00010001100101010010111110001000010";
        case '5': return "11111100001111000001000011000101110";
        case '6': return "00110010001000011110100011000101110";
        case '7': return "11111000010001000100010000100001000";
        case '8': return "01110100011000101110100011000101110";
        case '9': return "01110100011000101111000010001001100";
        case '!': return "00100001000010000100001000000000100";
        case '.': return "00000000000000000000000000000000100";
        case ':': return "00000001000000000000000000010000000";
        case '-': return "00000000000000011111000000000000000";
        case '/': return "00001000100001000100010000100010000";
        case '*': return "00100101010111000100011101010100100";
        case '+': return "00000001000010001110001000010000000";
        case '\'': return "00100001000100000000000000000000000";
        case '?': return "01110100010000100010001000000000100";
        case '(': return "00010001000100001000010000010000010";
        case ')': return "01000001000001000010000100001000100";
        case ',': return "00000000000000000000001000010001000";
        default: return "00000000000000000000000000000000000";
    }
}

static const char *BCDotSymbolRow(NSInteger symbol, NSInteger row) {
    static const char *rows[7][7] = {
        {"1111111", "0000011", "0000110", "0001100",
         "0011000", "0011000", "0011000"},
        {"0001000", "0011100", "0011100", "0111110",
         "0111110", "1111111", "0001000"},
        {"0000110", "0001100", "0010000", "0110011",
         "1110111", "1110111", "0110011"},
        {"1111111", "1000001", "1011101", "1011101",
         "1011101", "1000001", "1111111"},
        {"0001000", "0001000", "1111111", "0111110",
         "0011100", "0110110", "1100011"},
        {"0011100", "0100010", "1000100", "1001001",
         "0010001", "0100010", "0011100"},
        {"0001000", "0011100", "0111110", "1111111",
         "0111110", "0011100", "0001000"},
    };
    return rows[MAX(0, MIN(6, symbol))][MAX(0, MIN(6, row))];
}

@interface BCDotPen : NSObject {
    CGMutablePathRef _paths[4];
}
- (void)dotAt:(CGPoint)p radius:(CGFloat)r bucket:(NSInteger)b;
- (void)lineFrom:(CGPoint)a to:(CGPoint)b pitch:(CGFloat)pitch
    radius:(CGFloat)r bucket:(NSInteger)bucket;
- (void)borderRect:(CGRect)rect pitch:(CGFloat)pitch radius:(CGFloat)r
    bucket:(NSInteger)bucket phase:(NSInteger)phase;
- (void)borderRoundedRect:(CGRect)rect corner:(CGFloat)corner
    pitch:(CGFloat)pitch radius:(CGFloat)r bucket:(NSInteger)bucket;
- (void)fillRoundedRect:(CGRect)rect corner:(CGFloat)corner
    pitch:(CGFloat)pitch radius:(CGFloat)r bucket:(NSInteger)bucket;
- (void)borderCircle:(CGPoint)center radius:(CGFloat)radius
    pitch:(CGFloat)pitch dot:(CGFloat)r bucket:(NSInteger)bucket;
- (void)fillCircle:(CGPoint)center radius:(CGFloat)radius
    pitch:(CGFloat)pitch dot:(CGFloat)r bucket:(NSInteger)bucket;
- (CGFloat)textWidth:(NSString *)text pitch:(CGFloat)pitch;
- (void)text:(NSString *)text center:(CGPoint)center pitch:(CGFloat)pitch
    bucket:(NSInteger)bucket;
- (void)text:(NSString *)text center:(CGPoint)center pitch:(CGFloat)pitch
    bucket:(NSInteger)bucket dotScale:(CGFloat)dotScale;
- (void)symbol:(NSInteger)symbol center:(CGPoint)center pitch:(CGFloat)pitch
    bucket:(NSInteger)bucket clip:(CGRect)clip;
- (void)symbol:(NSInteger)symbol center:(CGPoint)center pitch:(CGFloat)pitch
    bucket:(NSInteger)bucket clip:(CGRect)clip dotScale:(CGFloat)dotScale;
- (void)flush:(CGContextRef)ctx inverted:(BOOL)inverted;
@end

@implementation BCDotPen
- (instancetype)init {
    if ((self = [super init]))
        for (NSInteger i = 0; i < 4; i++) _paths[i] = CGPathCreateMutable();
    return self;
}
- (void)dealloc {
    for (NSInteger i = 0; i < 4; i++) CGPathRelease(_paths[i]);
}
- (void)dotAt:(CGPoint)p radius:(CGFloat)r bucket:(NSInteger)b {
    CGPathAddEllipseInRect(_paths[MAX(0, MIN(3, b))],
        NULL, CGRectMake(p.x - r, p.y - r, r * 2, r * 2));
}
- (void)lineFrom:(CGPoint)a to:(CGPoint)b pitch:(CGFloat)pitch
    radius:(CGFloat)r bucket:(NSInteger)bucket {
    CGFloat dx = b.x - a.x;
    CGFloat dy = b.y - a.y;
    CGFloat length = sqrt(dx * dx + dy * dy);
    NSInteger steps = MAX(1, (NSInteger)ceil(length / pitch));
    for (NSInteger i = 0; i <= steps; i++) {
        CGFloat t = (CGFloat)i / steps;
        [self dotAt:CGPointMake(a.x + dx * t, a.y + dy * t)
            radius:r bucket:bucket];
    }
}
- (void)borderRect:(CGRect)rect pitch:(CGFloat)pitch radius:(CGFloat)r
    bucket:(NSInteger)bucket phase:(NSInteger)phase {
    CGFloat w = rect.size.width;
    CGFloat h = rect.size.height;
    NSInteger nx = MAX(1, (NSInteger)round(w / pitch));
    NSInteger ny = MAX(1, (NSInteger)round(h / pitch));
    NSInteger index = 0;
    for (NSInteger i = 0; i <= nx; i++, index++) {
        CGFloat x = rect.origin.x + w * i / nx;
        NSInteger b = phase < 0 ? bucket
            : ((index + phase) % 3 == 0 ? 0 : 2);
        [self dotAt:CGPointMake(x, rect.origin.y) radius:r bucket:b];
        [self dotAt:CGPointMake(x, rect.origin.y + h) radius:r bucket:b];
    }
    for (NSInteger i = 1; i < ny; i++, index++) {
        CGFloat y = rect.origin.y + h * i / ny;
        NSInteger b = phase < 0 ? bucket
            : ((index + phase) % 3 == 0 ? 0 : 2);
        [self dotAt:CGPointMake(rect.origin.x, y) radius:r bucket:b];
        [self dotAt:CGPointMake(rect.origin.x + w, y) radius:r bucket:b];
    }
}
- (BOOL)insideRoundedRect:(CGPoint)p rect:(CGRect)rect
    corner:(CGFloat)corner {
    if (!CGRectContainsPoint(rect, p)) return NO;
    CGFloat cx = MIN(MAX(p.x, rect.origin.x + corner),
        rect.origin.x + rect.size.width - corner);
    CGFloat cy = MIN(MAX(p.y, rect.origin.y + corner),
        rect.origin.y + rect.size.height - corner);
    CGFloat dx = p.x - cx;
    CGFloat dy = p.y - cy;
    return dx * dx + dy * dy <= corner * corner;
}
- (void)borderRoundedRect:(CGRect)rect corner:(CGFloat)corner
    pitch:(CGFloat)pitch radius:(CGFloat)r bucket:(NSInteger)bucket {
    CGFloat x0 = rect.origin.x;
    CGFloat y0 = rect.origin.y;
    CGFloat x1 = x0 + rect.size.width;
    CGFloat y1 = y0 + rect.size.height;
    [self lineFrom:CGPointMake(x0 + corner, y0)
        to:CGPointMake(x1 - corner, y0) pitch:pitch radius:r bucket:bucket];
    [self lineFrom:CGPointMake(x0 + corner, y1)
        to:CGPointMake(x1 - corner, y1) pitch:pitch radius:r bucket:bucket];
    [self lineFrom:CGPointMake(x0, y0 + corner)
        to:CGPointMake(x0, y1 - corner) pitch:pitch radius:r bucket:bucket];
    [self lineFrom:CGPointMake(x1, y0 + corner)
        to:CGPointMake(x1, y1 - corner) pitch:pitch radius:r bucket:bucket];
    CGPoint centers[4] = {
        CGPointMake(x0 + corner, y0 + corner),
        CGPointMake(x1 - corner, y0 + corner),
        CGPointMake(x1 - corner, y1 - corner),
        CGPointMake(x0 + corner, y1 - corner),
    };
    CGFloat starts[4] = {M_PI, -M_PI / 2, 0, M_PI / 2};
    NSInteger steps = MAX(2, (NSInteger)round(corner * M_PI / 2 / pitch));
    for (NSInteger c = 0; c < 4; c++)
        for (NSInteger i = 0; i <= steps; i++) {
            CGFloat a = starts[c] + (M_PI / 2) * i / steps;
            [self dotAt:CGPointMake(centers[c].x + cos(a) * corner,
                centers[c].y + sin(a) * corner) radius:r bucket:bucket];
        }
}
- (void)fillRoundedRect:(CGRect)rect corner:(CGFloat)corner
    pitch:(CGFloat)pitch radius:(CGFloat)r bucket:(NSInteger)bucket {
    for (CGFloat y = rect.origin.y + pitch / 2;
         y < rect.origin.y + rect.size.height; y += pitch)
        for (CGFloat x = rect.origin.x + pitch / 2;
             x < rect.origin.x + rect.size.width; x += pitch)
            if ([self insideRoundedRect:CGPointMake(x, y) rect:rect
                corner:corner])
                [self dotAt:CGPointMake(x, y) radius:r bucket:bucket];
}
- (void)borderCircle:(CGPoint)center radius:(CGFloat)radius
    pitch:(CGFloat)pitch dot:(CGFloat)r bucket:(NSInteger)bucket {
    NSInteger steps = MAX(8,
        (NSInteger)round(2 * M_PI * radius / pitch));
    for (NSInteger i = 0; i < steps; i++) {
        CGFloat a = 2 * M_PI * i / steps;
        [self dotAt:CGPointMake(center.x + cos(a) * radius,
            center.y + sin(a) * radius) radius:r bucket:bucket];
    }
}
- (void)fillCircle:(CGPoint)center radius:(CGFloat)radius
    pitch:(CGFloat)pitch dot:(CGFloat)r bucket:(NSInteger)bucket {
    for (CGFloat y = center.y - radius; y <= center.y + radius; y += pitch)
        for (CGFloat x = center.x - radius; x <= center.x + radius;
             x += pitch) {
            CGFloat dx = x - center.x;
            CGFloat dy = y - center.y;
            if (dx * dx + dy * dy <= radius * radius)
                [self dotAt:CGPointMake(x, y) radius:r bucket:bucket];
        }
}
- (CGFloat)textWidth:(NSString *)text pitch:(CGFloat)pitch {
    if (!text.length) return 0;
    return text.length * 6 * pitch - pitch;
}
- (void)text:(NSString *)text center:(CGPoint)center pitch:(CGFloat)pitch
    bucket:(NSInteger)bucket {
    [self text:text center:center pitch:pitch bucket:bucket dotScale:0.42];
}
- (void)text:(NSString *)text center:(CGPoint)center pitch:(CGFloat)pitch
    bucket:(NSInteger)bucket dotScale:(CGFloat)dotScale {
    CGFloat x = center.x - [self textWidth:text pitch:pitch] / 2;
    CGFloat y = center.y - 3 * pitch;
    for (NSUInteger i = 0; i < text.length; i++) {
        unichar ch = [text characterAtIndex:i];
        if (ch >= 'a' && ch <= 'z') ch -= 'a' - 'A';
        const char *glyph = BCDotGlyph(ch);
        for (NSInteger row = 0; row < 7; row++)
            for (NSInteger col = 0; col < 5; col++)
                if (glyph[row * 5 + col] == '1')
                    [self dotAt:CGPointMake(x + col * pitch,
                        y + row * pitch) radius:pitch * dotScale bucket:bucket];
        x += 6 * pitch;
    }
}
- (void)symbol:(NSInteger)symbol center:(CGPoint)center pitch:(CGFloat)pitch
    bucket:(NSInteger)bucket clip:(CGRect)clip {
    [self symbol:symbol center:center pitch:pitch bucket:bucket
        clip:clip dotScale:0.44];
}
- (void)symbol:(NSInteger)symbol center:(CGPoint)center pitch:(CGFloat)pitch
    bucket:(NSInteger)bucket clip:(CGRect)clip dotScale:(CGFloat)dotScale {
    for (NSInteger row = 0; row < 7; row++) {
        const char *line = BCDotSymbolRow(symbol, row);
        for (NSInteger col = 0; col < 7; col++) {
            if (line[col] != '1') continue;
            CGPoint p = CGPointMake(center.x + (col - 3) * pitch,
                center.y + (row - 3) * pitch);
            if (!CGRectContainsPoint(CGRectInset(clip, -2, -2), p)) continue;
            [self dotAt:p radius:pitch * dotScale bucket:bucket];
        }
    }
}
- (void)flush:(CGContextRef)ctx inverted:(BOOL)inverted {
    CGFloat grays[4];
    grays[0] = inverted ? 0.0 : 1.0;
    grays[1] = inverted ? 0.45 : 0.55;
    grays[2] = inverted ? 0.78 : 0.22;
    grays[3] = inverted ? 1.0 : 0.0;
    for (NSInteger i = 0; i < 4; i++) {
        CGContextSetGrayFillColor(ctx, grays[i], 1.0);
        CGContextAddPath(ctx, _paths[i]);
        CGContextFillPath(ctx);
    }
}
@end

@interface BCDotMachineView : UIView {
    double _pos[3];
    double _speed[3];
    double _stopFrom[3];
    double _stopTo[3];
    double _stopT[3];
    double _reelFlashUntil[3];
    NSInteger _reelState[3];
    NSInteger _target[3];
    double _time;
    double _bonusUntil;
    double _shakeUntil;
    double _leverUntil;
    double _lampFlashUntil;
    NSInteger _plays;
    NSInteger _wins;
    NSInteger _bonus;
    NSInteger _flag;
    NSInteger _role;
    NSInteger _credit;
    NSInteger _payout;
    NSInteger _payoutShown;
    NSInteger _pressed;
    NSInteger _whyStage;
    BOOL _lampOn;
    BOOL _lampPre;
    NSString *_status;
    NSMutableArray<NSMutableDictionary *> *_particles;
    NSTimer *_timer;
}
@property (nonatomic) NSInteger errorCode;
@property (nonatomic, copy) NSString *errorMessage;
@property (nonatomic, copy) void (^onRetry)(void);
@property (nonatomic, copy) void (^onClose)(void);
- (void)stopTimer;
@end

static const NSInteger BCReelStrip[3][21] = {
    {2, 1, 6, 5, 1, 2, 4, 6, 5, 1, 0, 6, 2, 5, 1, 6, 3, 5, 2, 1, 6},
    {6, 5, 1, 2, 6, 4, 5, 1, 6, 2, 5, 0, 6, 1, 5, 2, 6, 3, 5, 1, 6},
    {5, 6, 1, 4, 2, 6, 5, 1, 6, 2, 5, 6, 1, 0, 5, 6, 2, 3, 1, 5, 6},
};

@implementation BCDotMachineView
- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = [UIColor blackColor];
        self.contentMode = UIViewContentModeRedraw;
        self.multipleTouchEnabled = NO;
        _pos[0] = 10;
        _pos[1] = 11;
        _pos[2] = 13;
        _status = @"PAGE ERROR";
        _credit = 50;
        _target[0] = _target[1] = _target[2] = -1;
        _particles = [NSMutableArray array];
        self.isAccessibilityElement = YES;
        self.accessibilityLabel = @"LUCKY SEVEN. PAGE ERROR.";
        self.accessibilityCustomActions = @[
            [[UIAccessibilityCustomAction alloc] initWithName:@"WHY"
                target:self selector:@selector(accessibilityWhy)],
            [[UIAccessibilityCustomAction alloc] initWithName:@"SPIN"
                target:self selector:@selector(accessibilitySpin)],
            [[UIAccessibilityCustomAction alloc] initWithName:@"STOP 1"
                target:self selector:@selector(accessibilityStop0)],
            [[UIAccessibilityCustomAction alloc] initWithName:@"STOP 2"
                target:self selector:@selector(accessibilityStop1)],
            [[UIAccessibilityCustomAction alloc] initWithName:@"STOP 3"
                target:self selector:@selector(accessibilityStop2)],
            [[UIAccessibilityCustomAction alloc] initWithName:@"RETRY"
                target:self selector:@selector(accessibilityRetry)],
            [[UIAccessibilityCustomAction alloc] initWithName:@"CLOSE"
                target:self selector:@selector(accessibilityClose)],
        ];
    }
    return self;
}
- (void)didMoveToWindow {
    [super didMoveToWindow];
    if (self.window && !_timer)
        _timer = [NSTimer scheduledTimerWithTimeInterval:1.0 / 30.0
            target:self selector:@selector(tick) userInfo:nil repeats:YES];
    if (!self.window) [self stopTimer];
}
- (void)stopTimer {
    [_timer invalidate];
    _timer = nil;
}
- (BOOL)allStopped {
    return _reelState[0] == 0 && _reelState[1] == 0 && _reelState[2] == 0;
}
- (void)haptic:(NSInteger)style {
    if (@available(iOS 10.0, *)) {
        UIImpactFeedbackGenerator *generator =
            [[UIImpactFeedbackGenerator alloc]
                initWithStyle:(UIImpactFeedbackStyle)style];
        [generator prepare];
        [generator impactOccurred];
    }
}
- (NSInteger)symbolAt:(NSInteger)reel position:(NSInteger)position {
    NSInteger k = ((position % 21) + 21) % 21;
    return BCReelStrip[reel][k];
}
- (NSInteger)centerSymbol:(NSInteger)index {
    return [self symbolAt:index position:(NSInteger)llround(_pos[index])];
}
- (void)drawLottery {
    _role = 0;
    if (_flag) return;
    NSInteger roll = arc4random_uniform(1000);
    if (roll < 4) _flag = 1;
    else if (roll < 10) _flag = 2;
    else if (roll < 90) _role = 2;
    else if (roll < 210) _role = 5;
    else if (roll < 330) _role = 6;
    else if (roll < 390) _role = 1;
    else if (roll < 420) _role = 4;
    _lampPre = _flag && arc4random_uniform(2) == 0;
}
- (void)spin {
    if (![self allStopped]) return;
    if (_credit < 3) _credit += 50;
    _credit -= 3;
    _payout = 0;
    _payoutShown = 0;
    _bonus = 0;
    [self drawLottery];
    _lampOn = _flag && _lampPre;
    _status = _lampOn ? @"BONUS CHANCE" : @"GOOD LUCK";
    _plays += 1;
    _leverUntil = _time + 0.35;
    [_particles removeAllObjects];
    double base[3] = {10.5, 11.5, 12.5};
    for (NSInteger i = 0; i < 3; i++) {
        _reelState[i] = 1;
        _target[i] = -1;
        _speed[i] = base[i] + arc4random_uniform(60) / 100.0;
    }
    [self haptic:1];
    [self setNeedsDisplay];
}
- (NSInteger)desiredSymbol:(NSInteger)index {
    if (_flag == 1) return 0;
    if (_flag == 2) return 3;
    if (_role == 2) return index == 0 ? 2 : -1;
    if (_role) return _role;
    return -1;
}
- (void)stopReel:(NSInteger)index {
    if (_reelState[index] != 1) return;
    NSInteger base = (NSInteger)ceil(_pos[index] + 0.2);
    NSInteger want = [self desiredSymbol:index];
    NSInteger chosen = -1;
    if (want >= 0) {
        for (NSInteger slip = 0; slip <= 4; slip++) {
            if ([self symbolAt:index position:base + slip] == want) {
                chosen = base + slip;
                break;
            }
        }
    }
    if (chosen < 0) {
        chosen = base;
        NSInteger avoid = -1;
        if (!_flag && !_role && index == 0) avoid = 2;
        if (!_flag && index == 2 && _reelState[0] == 0
            && _reelState[1] == 0
            && [self centerSymbol:0] == [self centerSymbol:1])
            avoid = [self centerSymbol:0];
        if (avoid >= 0) {
            for (NSInteger slip = 0; slip <= 4; slip++) {
                if ([self symbolAt:index position:base + slip] != avoid) {
                    chosen = base + slip;
                    break;
                }
            }
        }
    }
    _target[index] = chosen;
    _reelState[index] = 2;
    _stopFrom[index] = _pos[index];
    _stopTo[index] = chosen;
    _stopT[index] = 0;
    _reelFlashUntil[index] = _time + 0.3;
    [self haptic:0];
    [self setNeedsDisplay];
}
- (void)spawnParticles:(NSInteger)count {
    for (NSInteger i = 0; i < count; i++) {
        [_particles addObject:[@{
            @"x": @(20 + arc4random_uniform(315)),
            @"y": @(-(double)arc4random_uniform(220)),
            @"vx": @((arc4random_uniform(41) - 20) / 10.0),
            @"vy": @(90 + arc4random_uniform(130)),
            @"kind": @(arc4random_uniform(2)),
        } mutableCopy]];
    }
}
- (void)finish {
    NSInteger a = [self centerSymbol:0];
    NSInteger b = [self centerSymbol:1];
    NSInteger c = [self centerSymbol:2];
    _bonus = 0;
    if (a == 0 && b == 0 && c == 0) {
        _bonus = 3;
        _payout = 300;
        _status = @"BIG BONUS!";
    } else if (a == 3 && b == 3 && c == 3) {
        _bonus = 2;
        _payout = 120;
        _status = @"REG BONUS!";
    } else if (a == b && b == c && a == 1) {
        _bonus = 1;
        _payout = 14;
        _status = @"BELL BONUS";
    } else if (a == b && b == c && a == 4) {
        _bonus = 1;
        _payout = 20;
        _status = @"STAR BONUS";
    } else if (a == b && b == c && a == 6) {
        _bonus = 1;
        _payout = 8;
        _status = @"GRAPE BONUS";
    } else if (a == b && b == c && a == 5) {
        _bonus = 1;
        _payout = 3;
        _status = @"REPLAY";
    } else if (a == 2) {
        _bonus = 1;
        _payout = 4;
        _status = @"CHERRY BONUS";
    } else if (_flag) {
        _status = @"BONUS CHANCE";
    } else {
        _status = @"TRY AGAIN";
    }
    if (_bonus >= 2) {
        _flag = 0;
        _lampOn = YES;
        _lampFlashUntil = _time + 4.5;
    } else if (_flag && !_lampOn) {
        _lampOn = YES;
        _lampFlashUntil = _time + 1.2;
    }
    if (_bonus > 0) {
        _wins += 1;
        _credit += _payout;
        _bonusUntil = _time + (_bonus == 1 ? 2.6 : 4.5);
        [self spawnParticles:_bonus == 3 ? 90 : _bonus == 2 ? 60 : 32];
        if (_bonus >= 2) _shakeUntil = _time + 0.5;
        [self haptic:2];
        __weak BCDotMachineView *weak = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
            (int64_t)(0.28 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            [weak haptic:2];
        });
    }
    self.accessibilityLabel =
        [NSString stringWithFormat:@"LUCKY SEVEN. %@.", _status];
}
- (void)tick {
    double dt = 1.0 / 30.0;
    _time += dt;
    BOOL finished = NO;
    for (NSInteger i = 0; i < 3; i++) {
        if (_reelState[i] == 1) {
            _pos[i] += _speed[i] * dt;
            if (_pos[i] > 2100) _pos[i] -= 2100;
        } else if (_reelState[i] == 2) {
            _stopT[i] += dt / 0.38;
            if (_stopT[i] >= 1) {
                _pos[i] = _stopTo[i];
                _reelState[i] = 0;
                finished = YES;
            } else {
                double t = _stopT[i] - 1;
                double ease = 1 + 2.2 * t * t * t + 1.2 * t * t;
                _pos[i] = _stopFrom[i]
                    + (_stopTo[i] - _stopFrom[i]) * ease;
            }
        }
    }
    if (finished && [self allStopped]) [self finish];
    if (_payoutShown < _payout && [self allStopped])
        _payoutShown = MIN(_payout, _payoutShown + 2);
    NSMutableArray *dead = [NSMutableArray array];
    for (NSMutableDictionary *p in _particles) {
        p[@"x"] = @([p[@"x"] doubleValue] + [p[@"vx"] doubleValue] * dt);
        p[@"y"] = @([p[@"y"] doubleValue] + [p[@"vy"] doubleValue] * dt);
        if ([p[@"y"] doubleValue] > 650) [dead addObject:p];
    }
    [_particles removeObjectsInArray:dead];
    if (_bonus > 0 && _time > _bonusUntil) _bonus = 0;
    [self setNeedsDisplay];
}
- (CGRect)reelRect:(NSInteger)index {
    return CGRectMake(36 + index * 98, 216, 87, 172);
}
- (CGPoint)stopCenter:(NSInteger)index {
    return CGPointMake(79.5 + index * 98, 434);
}
- (CGRect)spinRect {
    return CGRectMake(78, 470, 199, 44);
}
- (CGRect)retryRect {
    return CGRectMake(36, 576, 138, 44);
}
- (CGRect)closeRect {
    return CGRectMake(181, 576, 138, 44);
}
- (NSString *)errorSuffix {
    if (_whyStage == 1)
        return [NSString stringWithFormat:@"%ld", (long)self.errorCode];
    if (_whyStage == 2) return self.errorMessage ?: @"Unknown error.";
    return @"Why?";
}
- (NSArray<NSString *> *)errorLines {
    NSString *full = [@"Failed open pages! "
        stringByAppendingString:[self errorSuffix]];
    if (_whyStage != 2) return @[full];
    NSMutableArray<NSString *> *lines = [NSMutableArray array];
    NSString *line = @"";
    for (NSString *word in [full componentsSeparatedByString:@" "]) {
        NSString *next = line.length
            ? [line stringByAppendingFormat:@" %@", word] : word;
        if (next.length > 27 && line.length) {
            [lines addObject:line];
            line = word;
        } else line = next;
    }
    if (line.length) [lines addObject:line];
    while (lines.count > 3) [lines removeLastObject];
    return lines;
}
- (void)drawErrorLine:(BCDotPen *)pen {
    NSArray<NSString *> *lines = [self errorLines];
    if (lines.count == 1) {
        [pen text:lines[0] center:CGPointMake(177.5, 552)
            pitch:2.05 bucket:0];
        return;
    }
    CGFloat y = 552 - (lines.count - 1) * 7;
    for (NSString *line in lines) {
        [pen text:line center:CGPointMake(177.5, y)
            pitch:1.75 bucket:0];
        y += 14;
    }
}
- (CGRect)whyRect {
    if (_whyStage == 2) return CGRectMake(28, 530, 299, 42);
    NSString *full = [self errorLines][0];
    BCDotPen *pen = [[BCDotPen alloc] init];
    CGFloat width = [pen textWidth:full pitch:2.05];
    CGFloat prefix = [pen textWidth:@"Failed open pages! " pitch:2.05];
    CGFloat x = 177.5 - width / 2 + prefix;
    CGFloat suffix = MAX(44, width - prefix + 12);
    return CGRectMake(x - 6, 536, suffix, 32);
}
- (void)advanceWhy {
    if (_whyStage == 0) {
        _whyStage = 1;
    } else if (_whyStage == 1) {
        _whyStage = 2;
    } else {
        [UIPasteboard generalPasteboard].string =
            [NSString stringWithFormat:@"%ld %@",
                (long)self.errorCode,
                self.errorMessage ?: @"Unknown error."];
        _whyStage = 0;
    }
    [self haptic:0];
    [self setNeedsDisplay];
}
- (void)drawRect:(CGRect)rect {
    BOOL bonusActive = _bonus > 0 && _time < _bonusUntil;
    BOOL inverted = bonusActive && _bonus >= 2
        && _time < _bonusUntil - 3.3
        && (NSInteger)(_time * 7) % 2 == 0;
    CGContextRef ctx = UIGraphicsGetCurrentContext();
    CGContextSetGrayFillColor(ctx, inverted ? 1.0 : 0.0, 1.0);
    CGContextFillRect(ctx, rect);
    CGFloat scale = MIN(rect.size.width / 355.0, rect.size.height / 640.0);
    CGContextTranslateCTM(ctx,
        (rect.size.width - 355 * scale) / 2,
        (rect.size.height - 640 * scale) / 2);
    CGContextScaleCTM(ctx, scale, scale);
    if (_time < _shakeUntil) {
        double decay = (_shakeUntil - _time) / 0.5;
        CGContextTranslateCTM(ctx, sin(_time * 95) * 3.5 * decay,
            cos(_time * 83) * 2.0 * decay);
    }
    BCDotPen *pen = [[BCDotPen alloc] init];
    BOOL spinning = ![self allStopped];
    NSInteger chaseSpeed = bonusActive ? 14 : spinning ? 8 : 3;
    NSInteger phase = (NSInteger)(_time * chaseSpeed);
    [pen borderRect:CGRectMake(8, 8, 339, 624) pitch:9 radius:2.7
        bucket:0 phase:-1];
    [pen borderRect:CGRectMake(17, 17, 321, 606) pitch:9 radius:2.2
        bucket:2 phase:phase];
    [pen borderRect:CGRectMake(28, 28, 299, 46) pitch:8 radius:2.3
        bucket:0 phase:-1];
    [pen text:@"* LUCKY SEVEN *" center:CGPointMake(177.5, 51)
        pitch:3.0 bucket:0];
    BOOL lampLit = _lampOn;
    if (_time < _lampFlashUntil)
        lampLit = (NSInteger)(_time * 10) % 2 == 0;
    else if (bonusActive)
        lampLit = (NSInteger)(_time * (_bonus == 1 ? 4 : 8)) % 2 == 0;
    else if (_flag && spinning)
        lampLit = (NSInteger)(_time * 2) % 2 == 0;
    CGRect lamp = CGRectMake(63, 84, 229, 84);
    if (lampLit) {
        [pen fillRoundedRect:CGRectMake(63, 84, 229, 58) corner:18
            pitch:6 radius:3.0 bucket:0];
        [pen borderRoundedRect:lamp corner:20 pitch:7 radius:2.4 bucket:0];
        [pen text:@"Let's Go!!" center:CGPointMake(177.5, 113)
            pitch:3.6 bucket:3 dotScale:0.66];
        [pen text:@"CHANCE" center:CGPointMake(177.5, 155)
            pitch:2.6 bucket:0];
        for (NSInteger i = 0; i < 12; i++) {
            CGFloat a = M_PI * 2 * i / 12 + _time * 2.5;
            CGPoint inner = CGPointMake(177.5 + cos(a) * 128,
                126 + sin(a) * 52);
            CGPoint outer = CGPointMake(177.5 + cos(a) * 146,
                126 + sin(a) * 62);
            if (outer.x > 24 && outer.x < 331
                && outer.y > 78 && outer.y < 176)
                [pen lineFrom:inner to:outer pitch:7 radius:2.4 bucket:0];
        }
    } else {
        NSInteger bucket = (NSInteger)(_time * 1.5) % 2 == 0 ? 1 : 2;
        [pen borderRoundedRect:lamp corner:20 pitch:7 radius:2.4
            bucket:bucket];
        [pen text:@"Let's Go!!" center:CGPointMake(177.5, 113)
            pitch:3.6 bucket:bucket];
        [pen text:@"CHANCE" center:CGPointMake(177.5, 155)
            pitch:2.6 bucket:2];
    }
    NSString *status = _status;
    if (spinning) {
        NSInteger dots = (NSInteger)(_time * 3) % 4;
        status = [_status stringByAppendingString:
            [@"" stringByPaddingToLength:dots withString:@"."
                startingAtIndex:0]];
    }
    NSInteger statusBucket = bonusActive
        && (NSInteger)(_time * 5) % 2 == 1 ? 1 : 0;
    [pen text:status center:CGPointMake(177.5, 189) pitch:3.3
        bucket:statusBucket];
    [pen borderRect:CGRectMake(28, 208, 299, 188) pitch:8 radius:2.4
        bucket:0 phase:bonusActive ? phase : -1];
    [pen lineFrom:CGPointMake(32, 302) to:CGPointMake(323, 302)
        pitch:9 radius:1.5 bucket:2];
    [pen dotAt:CGPointMake(28, 302) radius:4.2 bucket:0];
    [pen dotAt:CGPointMake(327, 302) radius:4.2 bucket:0];
    [pen dotAt:CGPointMake(37, 302) radius:2.6 bucket:0];
    [pen dotAt:CGPointMake(318, 302) radius:2.6 bucket:0];
    for (NSInteger i = 0; i < 3; i++) {
        CGRect reel = [self reelRect:i];
        BOOL flash = _time < _reelFlashUntil[i];
        [pen borderRect:reel pitch:8 radius:flash ? 2.8 : 1.8
            bucket:flash ? 0 : 2 phase:-1];
        if (flash)
            [pen borderRect:CGRectInset(reel, 6, 6) pitch:8 radius:2.0
                bucket:0 phase:-1];
        NSInteger center = [self centerSymbol:i];
        BOOL winning = bonusActive && _reelState[i] == 0
            && ((_bonus >= 2 && center == [self centerSymbol:0])
                || (_bonus == 1 && (center == [self centerSymbol:0]
                    || (i == 0 && center == 2))));
        if (winning && (NSInteger)(_time * 6) % 2 == 0)
            [pen fillRoundedRect:CGRectMake(reel.origin.x + 8, 262, 71, 80)
                corner:10 pitch:6 radius:3.0 bucket:0];
        NSInteger base = (NSInteger)floor(_pos[i]);
        for (NSInteger k = base - 2; k <= base + 2; k++) {
            CGFloat y = 302 + (_pos[i] - k) * 76;
            if (fabs(y - 302) > 112) continue;
            NSInteger symbol = [self symbolAt:i position:k];
            BOOL isCenter = k == (NSInteger)llround(_pos[i]);
            NSInteger bucket = 1;
            if (isCenter && _reelState[i] != 1) bucket = 0;
            if (winning && isCenter
                && (NSInteger)(_time * 6) % 2 == 0) bucket = 3;
            CGPoint centerPoint = CGPointMake(
                reel.origin.x + reel.size.width / 2, y);
            if (_reelState[i] == 1) {
                [pen symbol:symbol
                    center:CGPointMake(centerPoint.x, y - 17) pitch:9.5
                    bucket:2 clip:reel];
                [pen symbol:symbol
                    center:CGPointMake(centerPoint.x, y + 17) pitch:9.5
                    bucket:2 clip:reel];
            }
            [pen symbol:symbol center:centerPoint pitch:9.5
                bucket:bucket clip:reel
                dotScale:bucket == 3 ? 0.62 : 0.44];
            if (symbol == 3 && y > reel.origin.y + 30
                && y < reel.origin.y + reel.size.height - 30)
                [pen text:@"BAR" center:centerPoint pitch:2.8
                    bucket:bucket];
        }
    }
    for (NSInteger i = 0; i < 3; i++) {
        CGPoint center = [self stopCenter:i];
        BOOL enabled = _reelState[i] == 1;
        BOOL pressed = _pressed == i + 1;
        if (enabled && (NSInteger)(_time * 4) % 2 == 0)
            [pen borderCircle:center radius:36 pitch:8 dot:2.2 bucket:1];
        if (pressed)
            [pen fillCircle:center radius:30 pitch:7 dot:3.4 bucket:0];
        [pen borderCircle:center radius:30 pitch:7 dot:2.5
            bucket:enabled || pressed ? 0 : 2];
        [pen text:@"STOP" center:center pitch:2.3
            bucket:pressed ? 3 : enabled ? 0 : 1
            dotScale:pressed ? 0.62 : 0.42];
        if (enabled)
            [pen dotAt:CGPointMake(center.x, center.y - 42) radius:3.2
                bucket:(NSInteger)(_time * 5) % 2 == 0 ? 0 : 2];
    }
    BOOL spinEnabled = [self allStopped];
    BOOL spinPressed = _pressed == 4;
    CGFloat knobY = _time < _leverUntil ? 522 : 490;
    [pen lineFrom:CGPointMake(48, 526) to:CGPointMake(48, knobY)
        pitch:7 radius:2.2 bucket:spinEnabled ? 0 : 2];
    [pen borderCircle:CGPointMake(48, 530) radius:6 pitch:6 dot:2.0
        bucket:spinEnabled ? 0 : 2];
    if (spinPressed || _time < _leverUntil)
        [pen fillCircle:CGPointMake(48, knobY) radius:12 pitch:6
            dot:3.0 bucket:0];
    [pen borderCircle:CGPointMake(48, knobY) radius:12 pitch:6.5 dot:2.4
        bucket:spinEnabled ? 0 : 2];
    if (spinPressed)
        [pen fillRoundedRect:[self spinRect] corner:14 pitch:7 radius:3.4
            bucket:0];
    [pen borderRoundedRect:[self spinRect] corner:14 pitch:7 radius:2.5
        bucket:spinEnabled ? 0 : 2];
    [pen text:@"SPIN" center:CGPointMake(177.5, 492) pitch:4.2
        bucket:spinPressed ? 3 : spinEnabled ? 0 : 2
        dotScale:spinPressed ? 0.62 : 0.42];
    [pen borderRect:CGRectMake(302, 476, 20, 36) pitch:7 radius:1.9
        bucket:1 phase:-1];
    [pen lineFrom:CGPointMake(312, 484) to:CGPointMake(312, 496)
        pitch:5 radius:2.0 bucket:0];
    [pen text:@"3" center:CGPointMake(312, 506) pitch:2.0 bucket:1];
    NSString *credit = [NSString stringWithFormat:
        @"CREDIT %03ld  PAY %03ld  WIN %03ld",
        (long)_credit, (long)_payoutShown, (long)_wins];
    [pen text:credit center:CGPointMake(188, 530) pitch:1.65 bucket:1];
    [self drawErrorLine:pen];
    NSArray<NSString *> *labels = @[@"RETRY", @"CLOSE"];
    for (NSInteger i = 0; i < 2; i++) {
        CGRect button = i == 0 ? [self retryRect] : [self closeRect];
        BOOL pressed = _pressed == 5 + i;
        if (pressed)
            [pen fillRoundedRect:button corner:12 pitch:7 radius:3.4
                bucket:0];
        [pen borderRoundedRect:button corner:12 pitch:7 radius:2.4
            bucket:0];
        [pen text:labels[i]
            center:CGPointMake(button.origin.x + button.size.width / 2,
                button.origin.y + button.size.height / 2)
            pitch:3.0 bucket:pressed ? 3 : 0
            dotScale:pressed ? 0.62 : 0.42];
    }
    for (NSMutableDictionary *p in _particles) {
        CGFloat x = [p[@"x"] doubleValue];
        CGFloat y = [p[@"y"] doubleValue];
        if ([p[@"kind"] integerValue] == 0) {
            [pen borderCircle:CGPointMake(x, y) radius:6 pitch:5 dot:2.0
                bucket:0];
            [pen dotAt:CGPointMake(x, y) radius:1.8 bucket:1];
        } else {
            [pen dotAt:CGPointMake(x, y) radius:2.6 bucket:0];
            [pen dotAt:CGPointMake(x - 6, y) radius:1.9 bucket:1];
            [pen dotAt:CGPointMake(x + 6, y) radius:1.9 bucket:1];
            [pen dotAt:CGPointMake(x, y - 6) radius:1.9 bucket:1];
            [pen dotAt:CGPointMake(x, y + 6) radius:1.9 bucket:1];
        }
    }
    [pen flush:ctx inverted:inverted];
}
- (CGPoint)designPoint:(UITouch *)touch {
    CGPoint p = [touch locationInView:self];
    CGFloat scale = MIN(self.bounds.size.width / 355.0,
        self.bounds.size.height / 640.0);
    return CGPointMake(
        (p.x - (self.bounds.size.width - 355 * scale) / 2) / scale,
        (p.y - (self.bounds.size.height - 640 * scale) / 2) / scale);
}
- (NSInteger)hitCode:(CGPoint)p {
    if (CGRectContainsPoint([self whyRect], p)) return 7;
    for (NSInteger i = 0; i < 3; i++) {
        CGPoint center = [self stopCenter:i];
        CGFloat dx = p.x - center.x;
        CGFloat dy = p.y - center.y;
        if (dx * dx + dy * dy <= 40 * 40 && _reelState[i] == 1)
            return i + 1;
    }
    if (CGRectContainsPoint(CGRectInset([self spinRect], -6, -6), p)
        && [self allStopped]) return 4;
    if (CGRectContainsPoint(CGRectInset([self retryRect], -4, -4), p))
        return 5;
    if (CGRectContainsPoint(CGRectInset([self closeRect], -4, -4), p))
        return 6;
    return 0;
}
- (void)performCode:(NSInteger)code {
    if (code >= 1 && code <= 3) [self stopReel:code - 1];
    else if (code == 4) [self spin];
    else if (code == 5) { if (self.onRetry) self.onRetry(); }
    else if (code == 6) { if (self.onClose) self.onClose(); }
    else if (code == 7) [self advanceWhy];
}
- (void)touchesBegan:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    _pressed = [self hitCode:[self designPoint:touches.anyObject]];
    [self setNeedsDisplay];
}
- (void)touchesMoved:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    if (_pressed
        && [self hitCode:[self designPoint:touches.anyObject]] != _pressed)
        _pressed = 0;
    [self setNeedsDisplay];
}
- (void)touchesEnded:(NSSet<UITouch *> *)touches withEvent:(UIEvent *)event {
    NSInteger code = _pressed;
    _pressed = 0;
    if (code && [self hitCode:[self designPoint:touches.anyObject]] == code)
        [self performCode:code];
    [self setNeedsDisplay];
}
- (void)touchesCancelled:(NSSet<UITouch *> *)touches
    withEvent:(UIEvent *)event {
    _pressed = 0;
    [self setNeedsDisplay];
}
- (BOOL)accessibilityWhy { [self advanceWhy]; return YES; }
- (BOOL)accessibilitySpin { [self spin]; return YES; }
- (BOOL)accessibilityStop0 { [self stopReel:0]; return YES; }
- (BOOL)accessibilityStop1 { [self stopReel:1]; return YES; }
- (BOOL)accessibilityStop2 { [self stopReel:2]; return YES; }
- (BOOL)accessibilityRetry { [self performCode:5]; return YES; }
- (BOOL)accessibilityClose { [self performCode:6]; return YES; }
@end

static void BCSetErrorInfo(NSInteger code, NSString *message,
    NSInteger *outCode, NSString **outMessage) {
    if (outCode) *outCode = code;
    if (outMessage) *outMessage = message;
}

static NSString *BCHTTPErrorMessage(NSInteger status) {
    NSDictionary<NSNumber *, NSString *> *reasons = @{
        @400: @"Bad Request.", @401: @"Unauthorized.",
        @402: @"Payment Required.", @403: @"Forbidden.",
        @404: @"Not Found.", @405: @"Method Not Allowed.",
        @406: @"Not Acceptable.", @407: @"Proxy Authentication Required.",
        @408: @"Request Timeout.", @409: @"Conflict.",
        @410: @"Gone.", @411: @"Length Required.",
        @412: @"Precondition Failed.", @413: @"Content Too Large.",
        @414: @"URI Too Long.", @415: @"Unsupported Media Type.",
        @416: @"Range Not Satisfiable.",
        @417: @"Expectation Failed.", @418: @"I am a teapot.",
        @421: @"Misdirected Request.",
        @422: @"Unprocessable Content.", @423: @"Locked.",
        @424: @"Failed Dependency.", @425: @"Too Early.",
        @426: @"Upgrade Required.", @428: @"Precondition Required.",
        @429: @"Too Many Requests.",
        @431: @"Request Header Fields Too Large.",
        @451: @"Unavailable For Legal Reasons.",
        @500: @"Internal Server Error.", @501: @"Not Implemented.",
        @502: @"Bad Gateway.", @503: @"Service Unavailable.",
        @504: @"Gateway Timeout.", @505: @"HTTP Version Not Supported.",
        @507: @"Insufficient Storage.", @508: @"Loop Detected.",
        @511: @"Network Authentication Required.",
    };
    return reasons[@(status)]
        ?: @"The server returned an HTTP error response.";
}

static void BCClassifyGeckoError(unsigned long long result,
    NSInteger errorClass, NSInteger *outCode, NSString **outMessage) {
    unsigned long long module = (result >> 16) & 0x7FFF;
    unsigned long long detail = result & 0xFFFF;
    if (module == 0x4B) {
        switch (detail) {
            case 0x0A:
                BCSetErrorInfo(1011,
                    @"The address is not a valid URL.", outCode, outMessage);
                return;
            case 0x0C:
                BCSetErrorInfo(1018,
                    @"The connection does not exist.", outCode, outMessage);
                return;
            case 0x0D:
                BCSetErrorInfo(1002,
                    @"Connection refused by the server.",
                    outCode, outMessage);
                return;
            case 0x0E:
                BCSetErrorInfo(1003,
                    @"The connection timed out.", outCode, outMessage);
                return;
            case 0x10:
                BCSetErrorInfo(1006,
                    @"The device is offline.", outCode, outMessage);
                return;
            case 0x12:
                BCSetErrorInfo(1010,
                    @"Unknown protocol in the address.",
                    outCode, outMessage);
                return;
            case 0x13:
                BCSetErrorInfo(1014,
                    @"The port is blocked.", outCode, outMessage);
                return;
            case 0x14:
                BCSetErrorInfo(1007,
                    @"The connection was reset by the server.",
                    outCode, outMessage);
                return;
            case 0x15: case 0x16: case 0x17: case 0x18: case 0x1C:
                BCSetErrorInfo(1019,
                    @"The FTP server returned an error.",
                    outCode, outMessage);
                return;
            case 0x1B:
                BCSetErrorInfo(2003,
                    @"The page content has an invalid encoding.",
                    outCode, outMessage);
                return;
            case 0x1D:
                BCSetErrorInfo(2004,
                    @"The page content was corrupted.",
                    outCode, outMessage);
                return;
            case 0x1E:
                BCSetErrorInfo(1001,
                    @"DNS error. The host name could not be resolved.",
                    outCode, outMessage);
                return;
            case 0x1F:
                BCSetErrorInfo(1009,
                    @"Too many redirects. A redirect loop was detected.",
                    outCode, outMessage);
                return;
            case 0x2A:
                BCSetErrorInfo(1012,
                    @"DNS error. The proxy host name could not be resolved.",
                    outCode, outMessage);
                return;
            case 0x33:
                BCSetErrorInfo(1017,
                    @"Unknown socket type.", outCode, outMessage);
                return;
            case 0x47:
                BCSetErrorInfo(1008,
                    @"The connection was interrupted.",
                    outCode, outMessage);
                return;
            case 0x48:
                BCSetErrorInfo(1013,
                    @"Connection refused by the proxy server.",
                    outCode, outMessage);
                return;
            case 0x56:
                BCSetErrorInfo(1015,
                    @"HTTPS-only mode could not load this page.",
                    outCode, outMessage);
                return;
            default:
                break;
        }
    }
    if (module == 0x52) {
        if (detail == 0x12) {
            BCSetErrorInfo(2001, @"The file was not found.",
                outCode, outMessage);
            return;
        }
        if (detail == 0x15) {
            BCSetErrorInfo(2002,
                @"Permission denied. The file could not be accessed.",
                outCode, outMessage);
            return;
        }
    }
    if (errorClass == 2) {
        BCSetErrorInfo(1005,
            @"The site certificate is invalid or not trusted.",
            outCode, outMessage);
        return;
    }
    if (errorClass == 1) {
        BCSetErrorInfo(1004,
            @"TLS error. The secure connection failed.",
            outCode, outMessage);
        return;
    }
    BCSetErrorInfo(9000,
        [NSString stringWithFormat:
            @"Unknown load error (0x%08llX).", result],
        outCode, outMessage);
}

static void BCClassifyNSError(NSError *error,
    NSInteger *outCode, NSString **outMessage) {
    NSDictionary *info = error.userInfo ?: @{};
    NSNumber *explicitCode = [info[@"baccus.errorCode"]
        isKindOfClass:[NSNumber class]] ? info[@"baccus.errorCode"] : nil;
    if (explicitCode) {
        NSString *explicitMessage =
            [info[@"baccus.errorMessage"] isKindOfClass:[NSString class]]
            ? info[@"baccus.errorMessage"] : @"Unknown error.";
        BCSetErrorInfo(explicitCode.integerValue, explicitMessage,
            outCode, outMessage);
        return;
    }
    NSNumber *status = [info[@"baccus.httpStatus"]
        isKindOfClass:[NSNumber class]] ? info[@"baccus.httpStatus"] : nil;
    if (status.integerValue >= 400) {
        BCSetErrorInfo(status.integerValue,
            BCHTTPErrorMessage(status.integerValue), outCode, outMessage);
        return;
    }
    NSNumber *result = [info[@"baccus.geckoResult"]
        isKindOfClass:[NSNumber class]] ? info[@"baccus.geckoResult"] : nil;
    if (result) {
        NSNumber *errorClass = [info[@"baccus.geckoErrorClass"]
            isKindOfClass:[NSNumber class]]
            ? info[@"baccus.geckoErrorClass"] : @0;
        BCClassifyGeckoError(result.unsignedLongLongValue,
            errorClass.integerValue, outCode, outMessage);
        return;
    }
    if ([error.domain isEqualToString:NSURLErrorDomain]) {
        switch (error.code) {
            case NSURLErrorTimedOut:
                BCSetErrorInfo(1003, @"The connection timed out.",
                    outCode, outMessage);
                return;
            case NSURLErrorCannotFindHost:
            case NSURLErrorDNSLookupFailed:
                BCSetErrorInfo(1001,
                    @"DNS error. The host name could not be resolved.",
                    outCode, outMessage);
                return;
            case NSURLErrorCannotConnectToHost:
                BCSetErrorInfo(1002,
                    @"Connection refused by the server.",
                    outCode, outMessage);
                return;
            case NSURLErrorNetworkConnectionLost:
                BCSetErrorInfo(1008,
                    @"The connection was interrupted.",
                    outCode, outMessage);
                return;
            case NSURLErrorHTTPTooManyRedirects:
                BCSetErrorInfo(1009,
                    @"Too many redirects. A redirect loop was detected.",
                    outCode, outMessage);
                return;
            case NSURLErrorNotConnectedToInternet:
            case NSURLErrorInternationalRoamingOff:
            case NSURLErrorCallIsActive:
            case NSURLErrorDataNotAllowed:
                BCSetErrorInfo(1006, @"The device is offline.",
                    outCode, outMessage);
                return;
            case NSURLErrorUnsupportedURL:
                BCSetErrorInfo(1010,
                    @"Unknown protocol in the address.",
                    outCode, outMessage);
                return;
            case NSURLErrorBadURL:
                BCSetErrorInfo(1011,
                    @"The address is not a valid URL.", outCode, outMessage);
                return;
            case NSURLErrorSecureConnectionFailed:
            case NSURLErrorClientCertificateRequired:
            case NSURLErrorClientCertificateRejected:
                BCSetErrorInfo(1004,
                    @"TLS error. The secure connection failed.",
                    outCode, outMessage);
                return;
            case NSURLErrorServerCertificateHasBadDate:
            case NSURLErrorServerCertificateUntrusted:
            case NSURLErrorServerCertificateHasUnknownRoot:
            case NSURLErrorServerCertificateNotYetValid:
                BCSetErrorInfo(1005,
                    @"The site certificate is invalid or not trusted.",
                    outCode, outMessage);
                return;
            case NSURLErrorFileDoesNotExist:
                BCSetErrorInfo(2001, @"The file was not found.",
                    outCode, outMessage);
                return;
            case NSURLErrorNoPermissionsToReadFile:
                BCSetErrorInfo(2002,
                    @"Permission denied. The file could not be accessed.",
                    outCode, outMessage);
                return;
            case NSURLErrorCannotDecodeContentData:
            case NSURLErrorCannotDecodeRawData:
            case NSURLErrorCannotParseResponse:
                BCSetErrorInfo(2004,
                    @"The page content was corrupted.",
                    outCode, outMessage);
                return;
            case NSURLErrorBadServerResponse:
            case NSURLErrorZeroByteResource:
                BCSetErrorInfo(1021,
                    @"The server returned an invalid response.",
                    outCode, outMessage);
                return;
            case NSURLErrorResourceUnavailable:
            case NSURLErrorRedirectToNonExistentLocation:
                BCSetErrorInfo(1022,
                    @"The requested resource is not available.",
                    outCode, outMessage);
                return;
            default:
                break;
        }
    }
    if ([error.domain isEqualToString:NSCocoaErrorDomain]) {
        if (error.code == NSFileReadNoSuchFileError
            || error.code == NSFileNoSuchFileError) {
            BCSetErrorInfo(2001, @"The file was not found.",
                outCode, outMessage);
            return;
        }
        if (error.code == NSFileReadNoPermissionError
            || error.code == NSFileWriteNoPermissionError) {
            BCSetErrorInfo(2002,
                @"Permission denied. The file could not be accessed.",
                outCode, outMessage);
            return;
        }
    }
    BCSetErrorInfo(9000, @"Unknown error.", outCode, outMessage);
}

static BOOL BCErrorInfoForAlert(NSString *title, NSString *message,
    NSInteger *outCode, NSString **outMessage) {
    if (!title.length) return NO;
    if ([title containsString:@"拡張機能"]) {
        NSRegularExpression *regex = [NSRegularExpression
            regularExpressionWithPattern:@"\\(([0-9]{3})\\)"
            options:0 error:nil];
        NSTextCheckingResult *match = message.length
            ? [regex firstMatchInString:message options:0
                range:NSMakeRange(0, message.length)] : nil;
        NSInteger status = match
            ? [message substringWithRange:[match rangeAtIndex:1]].integerValue
            : 0;
        if (status >= 400) {
            BCSetErrorInfo(status, BCHTTPErrorMessage(status),
                outCode, outMessage);
        } else {
            BCSetErrorInfo(3004,
                @"The extension could not be installed.",
                outCode, outMessage);
        }
        return YES;
    }
    struct { NSString *title; NSInteger code; NSString *message; } rows[] = {
        {@"PDFを開けませんでした", 2008,
            @"The PDF file could not be opened."},
        {@"保存できませんでした", 2009,
            @"The file could not be saved."},
        {@"撮影できませんでした", 3010,
            @"The capture failed."},
        {@"カメラを使えません", 4002,
            @"The camera is not available. Check the permission."},
        {@"開けるアプリがありません", 3012,
            @"No app can open this address."},
        {@"ページとして開けません", 1010,
            @"Unknown protocol in the address."},
        {@"このページは共有できません", 3013,
            @"This page cannot be shared."},
        {@"このページは翻訳できません", 3014,
            @"This page cannot be translated."},
        {@"ブックマークできません", 3015,
            @"The bookmark could not be added."},
        {@"追加できません", 3016,
            @"The item could not be added."},
        {@"アプリアイコンを変更できません", 3017,
            @"The app icon could not be changed."},
    };
    for (NSUInteger i = 0; i < sizeof(rows) / sizeof(rows[0]); i++) {
        if ([title isEqualToString:rows[i].title]) {
            BCSetErrorInfo(rows[i].code, rows[i].message,
                outCode, outMessage);
            return YES;
        }
    }
    if ([title containsString:@"できませんでした"]
        || [title containsString:@"できません"]
        || [title containsString:@"使えません"]
        || [title containsString:@"開けません"]
        || [title containsString:@"失敗"]) {
        BCSetErrorInfo(3018, @"The operation could not be completed.",
            outCode, outMessage);
        return YES;
    }
    return NO;
}

@interface BCErrorGameVC : UIViewController <UIGestureRecognizerDelegate>
@property (nonatomic) NSInteger errorCode;
@property (nonatomic, copy) NSString *errorMessage;
@property (nonatomic, copy) void (^onReload)(void);
@property (nonatomic, strong) BCDotMachineView *machine;
- (instancetype)initWithErrorCode:(NSInteger)code
    message:(NSString *)message;
@end

@implementation BCErrorGameVC
- (instancetype)initWithErrorCode:(NSInteger)code
    message:(NSString *)message {
    if ((self = [super init])) {
        _errorCode = code;
        _errorMessage = [message copy];
        self.modalPresentationStyle =
            UIModalPresentationOverFullScreen;
        self.modalTransitionStyle =
            UIModalTransitionStyleCrossDissolve;
    }
    return self;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor =
        [UIColor colorWithWhite:0 alpha:0.25];
    CGRect bounds = self.view.bounds;
    CGFloat cardW = MIN(bounds.size.width - 48, 360);
    CGFloat cardH = MIN(bounds.size.height - 160, 520);
    UIView *card = [[UIView alloc] initWithFrame:CGRectMake(
        (bounds.size.width - cardW) / 2,
        (bounds.size.height - cardH) / 2, cardW, cardH)];
    card.autoresizingMask = UIViewAutoresizingFlexibleLeftMargin
        | UIViewAutoresizingFlexibleRightMargin
        | UIViewAutoresizingFlexibleTopMargin
        | UIViewAutoresizingFlexibleBottomMargin;
    card.backgroundColor = [UIColor whiteColor];
    card.layer.cornerRadius = 16;
    card.layer.borderWidth = 1;
    card.layer.borderColor =
        [UIColor colorWithWhite:0.85 alpha:1].CGColor;
    card.layer.shadowColor = [UIColor blackColor].CGColor;
    card.layer.shadowOpacity = 0.18;
    card.layer.shadowRadius = 24;
    card.layer.shadowOffset = CGSizeMake(0, 8);
    card.clipsToBounds = YES;
    [self.view addSubview:card];
    UILabel *title = [[UILabel alloc] initWithFrame:CGRectMake(
        20, 16, cardW - 40, 24)];
    title.text = @"Failed open pages!";
    title.font = [UIFont systemFontOfSize:17
        weight:UIFontWeightSemibold];
    title.textColor = [UIColor blackColor];
    [card addSubview:title];
    self.machine = [[BCDotMachineView alloc] initWithFrame:
        CGRectMake(20, 48, cardW - 40, 190)];
    self.machine.layer.cornerRadius = 10;
    self.machine.clipsToBounds = YES;
    self.machine.errorCode = self.errorCode;
    self.machine.errorMessage = self.errorMessage;
    __weak BCErrorGameVC *weak = self;
    self.machine.onRetry = ^{
        void (^onReload)(void) = weak.onReload;
        [weak dismissViewControllerAnimated:YES completion:onReload];
    };
    self.machine.onClose = ^{
        [weak dismissViewControllerAnimated:YES completion:nil];
    };
    [card addSubview:self.machine];
    UILabel *detail = [[UILabel alloc] initWithFrame:CGRectMake(
        20, 250, cardW - 40, cardH - 330)];
    detail.numberOfLines = 0;
    detail.font = [UIFont systemFontOfSize:14];
    detail.textColor = [UIColor blackColor];
    detail.text = [NSString stringWithFormat:@"%ld %@",
        (long)self.errorCode, self.errorMessage ?: @""];
    [card addSubview:detail];
    NSArray *titles = @[@"コピー", @"再読み込み", @"閉じる"];
    NSArray *actions = @[@"copyTapped", @"retryTapped",
        @"closeTapped"];
    CGFloat bw = (cardW - 40 - 16) / 3;
    for (NSInteger i = 0; i < 3; i++) {
        UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
        b.frame = CGRectMake(20 + i * (bw + 8), cardH - 64, bw, 44);
        [b setTitle:titles[i] forState:UIControlStateNormal];
        [b setTitleColor:i == 1 ? [UIColor whiteColor]
            : [UIColor blackColor] forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:14
            weight:UIFontWeightSemibold];
        b.backgroundColor = i == 1 ? [UIColor blackColor]
            : [UIColor colorWithWhite:0.95 alpha:1];
        b.layer.cornerRadius = 10;
        [b addTarget:self action:NSSelectorFromString(actions[i])
            forControlEvents:UIControlEventTouchUpInside];
        [card addSubview:b];
    }
    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc]
        initWithTarget:self action:@selector(closeTapped)];
    tap.delegate = self;
    [self.view addGestureRecognizer:tap];
}
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)gr
    shouldReceiveTouch:(UITouch *)touch {
    return touch.view == self.view;
}
- (void)copyTapped {
    [UIPasteboard generalPasteboard].string =
        [NSString stringWithFormat:@"%ld %@",
            (long)self.errorCode, self.errorMessage ?: @""];
}
- (void)retryTapped {
    void (^onReload)(void) = self.onReload;
    [self dismissViewControllerAnimated:YES completion:onReload];
}
- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}
- (void)viewWillDisappear:(BOOL)animated {
    [super viewWillDisappear:animated];
    [self.machine stopTimer];
}
@end

static BOOL BCShowErrorGame(UIViewController *presenter, NSInteger code,
    NSString *message, void (^onRetry)(void)) {
    if (!presenter || !presenter.view.window) return NO;
    UIViewController *top = presenter;
    while (top.presentedViewController)
        top = top.presentedViewController;
    if ([top isKindOfClass:[BCErrorGameVC class]]) return YES;
    if ([top isKindOfClass:[UIAlertController class]]
        || top.isBeingDismissed || top.isBeingPresented) return NO;
    BCErrorGameVC *vc = [[BCErrorGameVC alloc]
        initWithErrorCode:code
        message:message.length ? message : @"Unknown error."];
    vc.onReload = onRetry;
    [top presentViewController:vc animated:YES completion:nil];
    return YES;
}

@implementation BCBrowserVC

- (BCTab *)currentTab {
    if (!_tabs.count) return nil;
    _currentIndex = MAX(0, MIN(_currentIndex, (NSInteger)_tabs.count - 1));
    return _tabs[_currentIndex];
}

- (NSString *)currentURLString {
    return [self currentTab].urlString ?: @"home://page";
}

- (BCEngineSession *)currentSession {
    return [self currentTab].session;
}

- (BCEngineSession *)sessionAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)_tabs.count) return nil;
    return _tabs[index].session;
}

- (NSArray<NSDictionary *> *)tabEntries {
    NSMutableArray *out = [NSMutableArray array];
    for (NSInteger i = 0; i < (NSInteger)_tabs.count; i++) {
        BCTab *tab = _tabs[i];
        NSMutableDictionary *entry = [NSMutableDictionary dictionaryWithDictionary:
            @{@"title": tab.title ?: @"", @"url": tab.urlString ?: @"",
              @"index": @(i), @"current": @(i == _currentIndex),
              @"suspended": @(tab.suspended),
              @"private": @(tab.isPrivate),
              @"favicon": tab.faviconURLString ?: @"",
              @"drm": @(tab.drmMode)}];
        if (tab.thumbnail) entry[@"thumbnail"] = tab.thumbnail;
        [out addObject:entry];
    }
    return out;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    BCStartupLog(@"browser viewDidLoad enter");
    self.view.backgroundColor = BCBgC();
    BCPrepareGeckoProfile();
    BCStartupLog(@"browser profile prepared");
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_UTILITY, 0), ^{
        BCMigrateLegacyExtensions();
        dispatch_async(dispatch_get_main_queue(), ^{
            BCInvalidateExtensionsCache();
            BCApplyGeckoPrefs();
        });
    });
    _tabs = [NSMutableArray array];
    _closedTabs = [NSMutableArray array];
    [[NSUserDefaults standardUserDefaults]
        removeObjectForKey:@"baccus.session"];
    NSArray *saved = BCLoadSavedTabs();
    if (saved.count) {
        for (NSDictionary *d in saved) {
            BCTab *tab = [[BCTab alloc] init];
            tab.urlString = [d[@"url"] isEqualToString:@"baccus://home"]
            ? @"home://page" : (d[@"url"] ?: @"home://page");
            tab.title = d[@"title"] ?: @"";
            tab.suspended = YES;
            [_tabs addObject:tab];
        }
    } else {
        [_tabs addObject:[[BCTab alloc] init]];
    }
    _currentIndex = 0;
    NSString *startup = BCFeatureStr(@"auto01");
    if ([startup isEqualToString:@"ホーム"]
        || [startup isEqualToString:@"スタートページ"]) {
        [_tabs removeAllObjects];
        [_tabs addObject:[[BCTab alloc] init]];
    } else if ([startup isEqualToString:@"空白"]) {
        [_tabs removeAllObjects];
        BCTab *blank = [[BCTab alloc] init];
        blank.urlString = @"about:blank";
        blank.title = @"";
        [_tabs addObject:blank];
    }
    BCStartupLog([NSString stringWithFormat:
        @"browser tabs restored count=%lu first=%@",
        (unsigned long)_tabs.count,
        _tabs.firstObject.urlString ?: @""]);
    [BCSharedOverlay() installOn:self];
    BCStartupLog(@"browser overlay installed");
    if (BCStartupModeCurrent() != BCStartupModeNormal)
        [self showEngineBanner:BCStartupModeReason()];
    __weak BCBrowserVC *weak = self;
    BCStartupLog(@"engine start enter");
    [[BCEngineRuntime shared] startWithPrefs:BCBuildGeckoPrefs()
        completion:^(BOOL started, NSError *error) {
            BCStartupLog([NSString stringWithFormat:
                @"engine start completion started=%d error=%@",
                started, error.localizedDescription ?: @""]);
            if (!started) {
                if (BCGeckoDisabled())
                    [weak showEngineBanner:BCStartupModeReason()];
                [BCSharedOverlay() refresh];
                return;
            }
            for (BCTab *tab in weak.tabs)
                if (tab.session && !tab.session.backendAttached)
                    [weak releaseSessionOfTab:tab];
            if (weak.firstTabShown) [weak showCurrentTab];
            [BCSharedOverlay() refresh];
        }];
    BCStartupLog(@"browser viewDidLoad done");
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(saveSession)
        name:UIApplicationDidEnterBackgroundNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(homeWidgetsChanged)
        name:@"baccus.home.widgets.changed" object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(memoryWarning)
        name:UIApplicationDidReceiveMemoryWarningNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(appWillResignActive)
        name:UIApplicationWillResignActiveNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(appDidBecomeActive)
        name:UIApplicationDidBecomeActiveNotification object:nil];
    [[NSNotificationCenter defaultCenter] addObserver:self
        selector:@selector(engineFailureNotified:)
        name:BCGeckoFailureNotification object:nil];
    [self becomeFirstResponder];
}

- (void)showEngineBanner:(NSString *)reason {
    if (!self.engineBanner) {
        self.engineBanner = [[UIView alloc] initWithFrame:CGRectZero];
        self.engineBanner.backgroundColor = BCHex(@"#fff4e5");
        self.engineBanner.layer.cornerRadius = 12;
        self.engineBanner.layer.borderWidth = 1;
        self.engineBanner.layer.borderColor =
            BCHex(@"#e0a800").CGColor;
        self.engineBannerLabel =
            [[UILabel alloc] initWithFrame:CGRectZero];
        self.engineBannerLabel.numberOfLines = 0;
        self.engineBannerLabel.font = [UIFont systemFontOfSize:13];
        self.engineBannerLabel.textColor = BCHex(@"#15141a");
        [self.engineBanner addSubview:self.engineBannerLabel];
        UIButton *retry = [UIButton buttonWithType:UIButtonTypeSystem];
        retry.tag = 9941;
        [retry setTitle:@"再試行" forState:UIControlStateNormal];
        [retry setTitleColor:[UIColor whiteColor]
            forState:UIControlStateNormal];
        retry.titleLabel.font =
            [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
        retry.backgroundColor = BCHex(@"#0060df");
        retry.layer.cornerRadius = 8;
        [retry addTarget:self action:@selector(engineRetryTapped)
            forControlEvents:UIControlEventTouchUpInside];
        [self.engineBanner addSubview:retry];
        UIButton *copy = [UIButton buttonWithType:UIButtonTypeSystem];
        copy.tag = 9942;
        [copy setTitle:@"ログをコピー" forState:UIControlStateNormal];
        copy.titleLabel.font =
            [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
        copy.layer.cornerRadius = 8;
        copy.layer.borderWidth = 1;
        copy.layer.borderColor = BCHex(@"#0060df").CGColor;
        [copy addTarget:self action:@selector(engineLogCopyTapped:)
            forControlEvents:UIControlEventTouchUpInside];
        [self.engineBanner addSubview:copy];
        [self.view addSubview:self.engineBanner];
    }
    NSString *text = reason.length ? reason
        : @"ページ表示を開始できませんでした。";
    self.engineBannerLabel.text = text;
    self.engineBanner.hidden = NO;
    [self.view bringSubviewToFront:self.engineBanner];
    [self.view setNeedsLayout];
    BCStartupLog([NSString stringWithFormat:
        @"engine banner shown reason=%@", text]);
    if (self.engineErrorGameShown) return;
    __weak BCBrowserVC *weak = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(0.8 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        if (!weak || weak.engineErrorGameShown
            || !weak.engineBanner || weak.engineBanner.hidden
            || !weak.view.window) return;
        BOOL crashed = [text containsString:@"クラッシュ"];
        BOOL shown = BCShowErrorGame([weak topPresenterForEngine],
            crashed ? 3001 : 3002,
            crashed ? @"The tab crashed."
                : @"The browser engine could not start.",
            ^{ [weak engineRetryTapped]; });
        if (shown) weak.engineErrorGameShown = YES;
    });
}

- (void)hideEngineBanner {
    self.engineBanner.hidden = YES;
    self.engineErrorGameShown = NO;
}

- (void)engineFailureNotified:(NSNotification *)note {
    NSString *reason = note.userInfo[@"reason"];
    [self showEngineBanner:reason];
}

- (void)engineLogCopyTapped:(UIButton *)sender {
    [UIPasteboard generalPasteboard].string = BCLogReport();
    [sender setTitle:@"コピーしました" forState:UIControlStateNormal];
    BCStartupLog(@"log copied from crash screen");
}

- (void)crashOKTapped {
    BCStartupLog(@"crash screen OK, proceed to UI");
    self.crashView.hidden = YES;
    [self hideEngineBanner];
    if (!BCGeckoDisabled() && BCStartupSessionHeld()) {
        BCStartupAllowSessionOpen();
        BCTab *tab = [self currentTab];
        if (tab) [self releaseSessionOfTab:tab];
        [self showCurrentTab];
    }
    [BCSharedOverlay() refresh];
}

- (void)showCrashScreen:(NSString *)reason {
    if (self.crashViewShown) return;
    self.crashViewShown = YES;
    if (!self.crashView) {
        self.crashView = [[UIView alloc] initWithFrame:self.view.bounds];
        self.crashView.autoresizingMask =
            UIViewAutoresizingFlexibleWidth
            | UIViewAutoresizingFlexibleHeight;
        self.crashView.tag = 9940;
        self.crashView.backgroundColor = [UIColor whiteColor];
        UILabel *title = [[UILabel alloc] init];
        title.tag = 9920;
        title.text = @"前回クラッシュしました";
        title.font = [UIFont systemFontOfSize:22
            weight:UIFontWeightBold];
        title.textAlignment = NSTextAlignmentCenter;
        [self.crashView addSubview:title];
        UILabel *body = [[UILabel alloc] init];
        body.tag = 9921;
        body.numberOfLines = 0;
        body.font = [UIFont systemFontOfSize:15];
        body.textAlignment = NSTextAlignmentCenter;
        body.textColor = [UIColor darkGrayColor];
        [self.crashView addSubview:body];
        NSArray *titles = @[@"OK", @"ログをコピー", @"再試行"];
        NSArray *actions = @[@"crashOKTapped", @"engineLogCopyTapped:",
            @"engineRetryTapped"];
        for (NSInteger i = 0; i < 3; i++) {
            UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
            b.tag = 9930 + i;
            [b setTitle:titles[i] forState:UIControlStateNormal];
            b.titleLabel.font = [UIFont systemFontOfSize:16
                weight:UIFontWeightSemibold];
            b.layer.cornerRadius = 10;
            if (i == 0) {
                b.backgroundColor = BCHex(@"#0060df");
                [b setTitleColor:[UIColor whiteColor]
                    forState:UIControlStateNormal];
            } else {
                b.layer.borderWidth = 1;
                b.layer.borderColor = BCHex(@"#0060df").CGColor;
            }
            b.enabled = YES;
            b.userInteractionEnabled = YES;
            [b addTarget:self
                action:NSSelectorFromString(actions[i])
                forControlEvents:UIControlEventTouchUpInside];
            [self.crashView addSubview:b];
        }
        [self.view addSubview:self.crashView];
    }
    UILabel *body = [self.crashView viewWithTag:9921];
    body.text = reason.length ? reason : BCStartupModeReason();
    CGRect bounds = self.view.bounds;
    self.crashView.frame = bounds;
    CGFloat w = MIN(320, bounds.size.width - 48);
    CGFloat x = (bounds.size.width - w) / 2;
    CGFloat y = bounds.size.height / 2 - 170;
    [self.crashView viewWithTag:9920].frame =
        CGRectMake(x, y, w, 32);
    body.frame = CGRectMake(x, y + 44, w, 84);
    for (NSInteger i = 0; i < 3; i++)
        [self.crashView viewWithTag:9930 + i].frame =
            CGRectMake(x, y + 144 + i * 58, w, 48);
    self.crashView.hidden = NO;
    [self.view bringSubviewToFront:self.crashView];
    BCStartupLog([NSString stringWithFormat:
        @"crash screen shown reason=%@", body.text]);
}

- (void)engineRetryTapped {
    BCStartupLog([NSString stringWithFormat:
        @"engine retry tapped mode=%ld",
        (long)BCStartupModeCurrent()]);
    if (BCGeckoDisabled()) {
        BCStartupClearGuard();
        BCStartupLog(@"engine retry restarting app");
        exit(0);
    }
    BCStartupAllowSessionOpen();
    self.crashView.hidden = YES;
    [self hideEngineBanner];
    BCTab *tab = [self currentTab];
    if (tab) [self releaseSessionOfTab:tab];
    [self showCurrentTab];
    [BCSharedOverlay() refresh];
}


- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    BCStartupLog([NSString stringWithFormat:
        @"browser viewWillAppear bounds=%@",
        NSStringFromCGRect(self.view.bounds)]);
}

- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    BCStartupLog([NSString stringWithFormat:
        @"browser viewDidAppear window=%d bounds=%@ %@",
        self.view.window != nil, NSStringFromCGRect(self.view.bounds),
        BCMonitorSummary()]);
    if (BCGeckoDisabled() || BCStartupSessionHeld())
        [self showCrashScreen:BCStartupModeReason()];
    if (self.firstTabShown) return;
    self.firstTabShown = YES;
    BCStartupMarkStage(BCStartupSessionHeld()
        ? @"session-held" : @"ui");
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(0.35 * NSEC_PER_SEC)),
        dispatch_get_main_queue(), ^{
            BCStartupLog(@"first tab show");
            @try {
                [self showCurrentTab];
            } @catch (NSException *exception) {
                BCStartupLog([NSString stringWithFormat:
                    @"first tab show exception name=%@ reason=%@",
                    exception.name, exception.reason]);
                [self showEngineBanner:
                    @"ページ表示を開始できませんでした。"];
            }
            [BCSharedOverlay() refresh];
            if (self.engineBanner && !self.engineBanner.hidden)
                [self.view bringSubviewToFront:self.engineBanner];
            BCStartupLog(@"first tab show done");
        });
}

- (CGRect)mainContentFrame {
    CGRect bounds = self.view.bounds;
    if (!BCSharedOverlay().splitPanel) return bounds;
    NSString *layout = BCFeatureStr(@"win01");
    double ratio = MIN(0.85, MAX(0.15, BCFeatureNum(@"win02", 50) / 100.0));
    if ([layout isEqualToString:@"四分割"])
        return CGRectMake(0, 0, bounds.size.width / 2,
            bounds.size.height / 2);
    if ([layout isEqualToString:@"上下分割"])
        return CGRectMake(0, 0, bounds.size.width,
            bounds.size.height * ratio);
    return CGRectMake(0, 0, bounds.size.width * ratio,
        bounds.size.height);
}
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    BCTab *layoutTab = [self currentTab];
    if (layoutTab.drmMode && layoutTab.drmWebView) {
        BCSetFrameIfNeeded(layoutTab.drmWebView,
            [self mainContentFrame]);
        CGFloat barH = BCBarHeight() + BCBarMargin();
        UIEdgeInsets safe = self.view.safeAreaInsets;
        UIEdgeInsets inset = BCBarOnTop()
            ? UIEdgeInsetsMake(safe.top + barH, 0, safe.bottom, 0)
            : UIEdgeInsetsMake(safe.top, 0, safe.bottom + barH, 0);
        layoutTab.drmWebView.scrollView.contentInset = inset;
        layoutTab.drmWebView.scrollView.scrollIndicatorInsets = inset;
    }
    BCEngineSession *session = [self currentSession];
    if (session && !layoutTab.drmMode) {
        BCSetFrameIfNeeded(session.contentView,
            [self mainContentFrame]);
        CGFloat barH = BCBarHeight() + BCBarMargin();
        UIEdgeInsets safe = self.view.safeAreaInsets;
        UIEdgeInsets inset = BCBarOnTop()
            ? UIEdgeInsetsMake(safe.top + barH, 0, safe.bottom, 0)
            : UIEdgeInsetsMake(safe.top, 0, safe.bottom + barH, 0);
        [session setContentInset:inset];
    }
    if (self.engineBanner && !self.engineBanner.hidden) {
        CGFloat top = self.view.safeAreaInsets.top + 8;
        if (BCBarOnTop()) top += BCBarHeight() + BCBarMargin();
        CGFloat width = MAX(200, self.view.bounds.size.width - 24);
        self.engineBanner.frame =
            CGRectMake(12, top, width, 76);
        self.engineBannerLabel.frame =
            CGRectMake(12, 8, width - 212, 60);
        UIView *retry = [self.engineBanner viewWithTag:9941];
        retry.frame = CGRectMake(width - 88, 18, 76, 40);
        UIView *copy = [self.engineBanner viewWithTag:9942];
        copy.frame = CGRectMake(width - 200, 18, 104, 40);
        [self.view bringSubviewToFront:self.engineBanner];
    }
    [BCSharedOverlay() refresh];
    if (self.crashView && !self.crashView.hidden) {
        CGRect bounds = self.view.bounds;
        self.crashView.frame = bounds;
        CGFloat w = MIN(320, bounds.size.width - 48);
        CGFloat x = (bounds.size.width - w) / 2;
        CGFloat y = bounds.size.height / 2 - 170;
        [self.crashView viewWithTag:9920].frame =
            CGRectMake(x, y, w, 32);
        [self.crashView viewWithTag:9921].frame =
            CGRectMake(x, y + 44, w, 84);
        for (NSInteger i = 0; i < 3; i++)
            [self.crashView viewWithTag:9930 + i].frame =
                CGRectMake(x, y + 144 + i * 58, w, 48);
        [self.view bringSubviewToFront:self.crashView];
    }
}

- (void)saveSession {
    NSMutableArray *out = [NSMutableArray array];
    for (BCTab *tab in _tabs) {
        if (tab.isPrivate) continue;
        [out addObject:@{@"url": tab.urlString ?: @"",
                         @"title": tab.title ?: @""}];
    }
    NSData *data = [NSJSONSerialization dataWithJSONObject:out
        options:0 error:nil];
    if (data) [data writeToFile:BCSessionFilePath() atomically:YES];
    [[NSUserDefaults standardUserDefaults]
        removeObjectForKey:@"baccus.session"];
    [self syncHomeWidgets];
}

- (void)homeWidgetsChanged {
    BCTab *tab = [self currentTab];
    if ([tab.urlString isEqualToString:@"home://page"] && tab.session) {
        [self releaseSessionOfTab:tab];
        [self showCurrentTab];
    }
}

- (BOOL)canBecomeFirstResponder { return YES; }
- (void)motionEnded:(UIEventSubtype)motion withEvent:(UIEvent *)event {
    if (motion != UIEventSubtypeMotionShake) return;
    NSString *action = BCFeatureStr(@"shakeAction");
    if ([action isEqualToString:@"戻す"])
        [BCSharedOverlay().browser reopenClosedTab];
    else if ([action isEqualToString:@"再読み込み"])
        [BCSharedOverlay().browser reloadPage];
    else if ([action isEqualToString:@"タブを閉じる"])
        [BCSharedOverlay().browser closeCurrentTab];
    else if ([action isEqualToString:@"メニュー"])
        [BCSharedOverlay() openSidebarSection:@"my"];
}
- (void)appWillResignActive {
    if (BCFeatureOn(@"appSwitcherBlur")) {
        UIVisualEffectView *blur = [[UIVisualEffectView alloc]
            initWithEffect:[UIBlurEffect
                effectWithStyle:UIBlurEffectStyleSystemMaterial]];
        blur.tag = 9943;
        blur.frame = self.view.bounds;
        blur.autoresizingMask = UIViewAutoresizingFlexibleWidth
            | UIViewAutoresizingFlexibleHeight;
        [self.view addSubview:blur];
    }
    if (BCFeatureOn(@"pw12")) {
        double minutes = BCFeatureNum(@"pw13", 5);
        [[NSUserDefaults standardUserDefaults] setDouble:
            [[NSDate date] timeIntervalSince1970] + minutes * 60
            forKey:@"baccus.lock.until"];
    }
}
- (void)appDidBecomeActive {
    BCHomeMaybeUpdate();
    for (UIView *sub in [self.view.subviews copy])
        if (sub.tag == 9943) [sub removeFromSuperview];
    [BCSharedOverlay() applyStyle];
}
- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    if (BCFeatureOn(@"win11"))
        return UIInterfaceOrientationMaskPortrait;
    return UIInterfaceOrientationMaskAllButUpsideDown;
}
- (void)memoryWarning {
    BCStartupLog([NSString stringWithFormat:
        @"memory warning tabs=%lu %@", (unsigned long)_tabs.count,
        BCMonitorSummary()]);
    for (BCTab *tab in _tabs)
        if (tab != [self currentTab]) [self suspendTab:tab];
    if ([[NSUserDefaults standardUserDefaults]
            boolForKey:@"baccus.perf.cacheLight"])
        BCClearWebsiteData(NO, nil);
}

- (void)applyPerformanceSettings {
    NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults boolForKey:@"baccus.perf.cacheLight"]) {
        [NSURLCache sharedURLCache].memoryCapacity = 2 * 1024 * 1024;
        [NSURLCache sharedURLCache].diskCapacity = 10 * 1024 * 1024;
    } else {
        [NSURLCache sharedURLCache].memoryCapacity = 16 * 1024 * 1024;
        [NSURLCache sharedURLCache].diskCapacity = 64 * 1024 * 1024;
    }
    BCApplyGeckoPrefs();
    [self trimLiveTabs];
}

- (NSString *)homeWidgetsJSON {
    NSArray *widgets = [[NSUserDefaults standardUserDefaults]
        arrayForKey:@"baccus.home.widgets"];
    if (!widgets) return @"[]";
    NSData *data = [NSJSONSerialization dataWithJSONObject:widgets
        options:0 error:nil];
    return data ? [[NSString alloc] initWithData:data
        encoding:NSUTF8StringEncoding] : @"[]";
}

- (void)syncHomeWidgets {
    BCTab *tab = [self currentTab];
    if (!tab.session || ![tab.urlString isEqualToString:@"home://page"])
        return;
    [tab.session evaluateJavaScript:
        @"localStorage.getItem('baccus.home.widgets')"
        completion:^(id result, NSError *error) {
            if (![result isKindOfClass:[NSString class]]) return;
            NSData *data = [result dataUsingEncoding:NSUTF8StringEncoding];
            id obj = [NSJSONSerialization JSONObjectWithData:data
                options:0 error:nil];
            if ([obj isKindOfClass:[NSArray class]])
                [[NSUserDefaults standardUserDefaults] setObject:obj
                    forKey:@"baccus.home.widgets"];
        }];
}

- (void)injectHomeWidgetsIntoTab:(BCTab *)tab {
    NSString *logoPath = [[NSBundle mainBundle].bundlePath
        stringByAppendingPathComponent:@"home/logo.png"];
    NSString *logoURL = [NSURL fileURLWithPath:logoPath].absoluteString;
    [tab.session evaluateJavaScript:[NSString stringWithFormat:
        @"(function(){var i=document.getElementById('baccus-logo');"
        @"if(i)i.src=%@;})()",
        [NSString stringWithFormat:@"'%@'", logoURL]] completion:nil];
    NSDictionary *data = @{
        @"bookmarks": BCPlacesEntries(@"bookmarks", @""),
        @"history": BCPlacesEntries(@"history", @""),
    };
    NSData *dataJSON = [NSJSONSerialization dataWithJSONObject:data
        options:0 error:nil];
    NSString *dataText = dataJSON ? [[NSString alloc]
        initWithData:dataJSON encoding:NSUTF8StringEncoding] : @"{}";
    NSString *script = [NSString stringWithFormat:
        @"window.__baccusHomeWidgets=%@;"
        @"window.__baccusHomeData=%@;"
        @"window.__baccusFeatureConfig=%@;"
        @"window.__baccusPhotoTheme=%@;"
        @"try{localStorage.setItem('baccus.home.widgets',"
        @"JSON.stringify(window.__baccusHomeWidgets));}catch(e){}"
        @"window.dispatchEvent(new CustomEvent('baccus-home-widgets',"
        @"{detail:window.__baccusHomeWidgets}));",
        [self homeWidgetsJSON], dataText, BCFeatureConfigJSON(),
        BCPhotoThemeOn() ? @"true" : @"false"];
    [tab.session evaluateJavaScript:script completion:nil];
}

- (BOOL)isStoreURLString:(NSString *)urlString {
    return [urlString containsString:@"addons.mozilla.org"]
        || [urlString containsString:@"chromewebstore.google.com"]
        || [urlString containsString:@"chrome.google.com/webstore"]
        || [urlString containsString:@"addons.opera.com"]
        || [urlString containsString:@"apps.apple.com"];
}

- (NSString *)userAgentForURLString:(NSString *)urlString {
    BOOL desktop = [[NSUserDefaults standardUserDefaults]
        boolForKey:@"baccus.desktop.enabled"];
    if (!desktop && [urlString containsString:@"addons.mozilla.org"])
        return @"Mozilla/5.0 (Android 16; Mobile; rv:162.0) "
            @"Gecko/162.0 Firefox/162.0 Baccus/1.0";
    if (desktop) return [BCEngineRuntime desktopUserAgent];
    NSString *ua = BCFeatureNamedValue(@"userAgent");
    if ([ua isEqualToString:@"Android"])
        return @"Mozilla/5.0 (Linux; Android 16; Pixel 10) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/143.0.0.0 Mobile Safari/537.36";
    if ([ua isEqualToString:@"デスクトップ"])
        return [BCEngineRuntime desktopUserAgent];
    return @"Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148 Safari/605.1.15 Firefox/162.0 Baccus/1.0";
}

- (void)applyUserAgentForTab:(BCTab *)tab urlString:(NSString *)urlString {
    tab.session.userAgentOverride =
        [self userAgentForURLString:urlString ?: @""];
}

- (BCEngineSession *)makeSessionForTab:(BCTab *)tab {
    BCEngineSession *session = [[BCEngineRuntime shared]
        createSessionPrivate:tab.isPrivate delegate:self];
    session.contentView.backgroundColor = [UIColor whiteColor];
    [self applyUserAgentForTab:tab urlString:tab.urlString];
    return session;
}

- (void)releaseDrmWebViewOfTab:(BCTab *)tab {
    if (!tab.drmWebView) return;
    [tab.drmWebView stopLoading];
    tab.drmWebView.navigationDelegate = nil;
    tab.drmWebView.UIDelegate = nil;
    [tab.drmWebView removeFromSuperview];
    tab.drmWebView = nil;
}

- (void)releaseSessionOfTab:(BCTab *)tab {
    [self releaseDrmWebViewOfTab:tab];
    if (!tab.session) return;
    [tab.session.contentView removeFromSuperview];
    [tab.session close];
    tab.session = nil;
}

- (void)suspendTab:(BCTab *)tab {
    if (tab.session) {
        [tab.session suspend];
        __weak BCTab *weakTab = tab;
        [tab.session snapshotWithCompletion:^(UIImage *image) {
            if (image) weakTab.thumbnail = image;
        }];
    }
    [self releaseSessionOfTab:tab];
    tab.suspended = YES;
}

- (void)showCurrentTab {
    BCTab *tab = [self currentTab];
    BCStartupLog([NSString stringWithFormat:
        @"showCurrentTab url=%@ hasSession=%d",
        tab.urlString ?: @"", tab.session != nil]);
    if (!tab) return;
    for (BCTab *other in _tabs)
        if (other != tab && other.session.contentView.superview == self.view)
            [other.session.contentView removeFromSuperview];
    tab.lastUsed = [NSDate date];
    tab.suspended = NO;
    if (tab.drmMode) {
        for (BCTab *other in _tabs) {
            if (other != tab && other.drmWebView.superview == self.view)
                [other.drmWebView removeFromSuperview];
            if (other.session.contentView.superview == self.view)
                [other.session.contentView removeFromSuperview];
        }
        if (!tab.drmWebView) {
            [self loadDrmURLString:tab.urlString inTab:tab];
            return;
        }
        tab.drmWebView.frame = [self mainContentFrame];
        if (tab.session.contentView.superview == self.view)
            [tab.session.contentView removeFromSuperview];
        if (tab.drmWebView.superview != self.view)
            [self.view insertSubview:tab.drmWebView atIndex:0];
        [self trimLiveTabs];
        [self.view setNeedsLayout];
        [BCSharedOverlay() refresh];
        return;
    }
    if (tab.drmWebView.superview == self.view)
        [tab.drmWebView removeFromSuperview];
    BOOL isNewSession = tab.session == nil;
    if (isNewSession) {
        BCStartupLog(@"showCurrentTab makeSession enter");
        tab.session = [self makeSessionForTab:tab];
        BCStartupLog([NSString stringWithFormat:
            @"showCurrentTab makeSession done backendAttached=%d",
            tab.session.backendAttached]);
    }
    tab.session.contentView.frame = [self mainContentFrame];
    if (tab.session.contentView.superview != self.view)
        [self.view insertSubview:tab.session.contentView atIndex:0];
    [self.view layoutIfNeeded];
    BCStartupLog([NSString stringWithFormat:
        @"showCurrentTab inserted frame=%@ window=%d",
        NSStringFromCGRect(tab.session.contentView.frame),
        tab.session.contentView.window != nil]);
    if (isNewSession) {
        [self loadURLString:tab.urlString inTab:tab];
        BCStartupLog(@"showCurrentTab load dispatched");
    } else {
        BCStartupLog(@"showCurrentTab resume enter");
        [tab.session resume];
        BCStartupLog(@"showCurrentTab resume done");
    }
    [self trimLiveTabs];
    [self.view setNeedsLayout];
    [BCSharedOverlay() refresh];
    BCStartupLog(@"showCurrentTab done");
}

- (void)trimLiveTabs {
    BOOL unload = [[NSUserDefaults standardUserDefaults]
        objectForKey:@"baccus.perf.tabUnload"]
        ? [[NSUserDefaults standardUserDefaults]
            boolForKey:@"baccus.perf.tabUnload"] : YES;
    if (!unload) return;
    NSMutableArray<BCTab *> *live = [NSMutableArray array];
    for (BCTab *tab in _tabs)
        if (tab.session && tab != [self currentTab]) [live addObject:tab];
    [live sortUsingComparator:^NSComparisonResult(BCTab *a, BCTab *b) {
        return [a.lastUsed compare:b.lastUsed];
    }];
    double freezeMinutes = [BCFeatureValue(
        BCFeatureForKey(@"tabFreezeMinutes")) doubleValue];
    if (freezeMinutes > 0) {
        for (BCTab *tab in [live copy]) {
            if ([[NSDate date] timeIntervalSinceDate:tab.lastUsed]
                    > freezeMinutes * 60) {
                [self suspendTab:tab];
                [live removeObject:tab];
            }
        }
    }
    NSUInteger limit = [BCFeatureValue(BCFeatureForKey(@"liteMode"))
        boolValue] ? 0 : 2;
    while (live.count > limit) {
        [self suspendTab:live.firstObject];
        [live removeObjectAtIndex:0];
    }
}


- (BOOL)drmWebTabEnabled {
    NSUserDefaults *d = [NSUserDefaults standardUserDefaults];
    if ([d objectForKey:@"baccus.drm.webtab"]
        && ![d boolForKey:@"baccus.drm.webtab"]) return NO;
    if ([d boolForKey:@"baccus.tor.enabled"]) return NO;
    return YES;
}

- (BOOL)isDrmURLString:(NSString *)url {
    if (![url hasPrefix:@"http://"] && ![url hasPrefix:@"https://"])
        return NO;
    return BCDrmService(url, BCHostOf(url)) != nil;
}

- (WKWebView *)makeDrmWebViewForTab:(BCTab *)tab {
    WKWebViewConfiguration *config =
        [[WKWebViewConfiguration alloc] init];
    config.allowsInlineMediaPlayback = YES;
    config.allowsAirPlayForMediaPlayback = YES;
    if (@available(iOS 14.0, *))
        config.allowsPictureInPictureMediaPlayback = YES;
    config.mediaTypesRequiringUserActionForPlayback =
        WKAudiovisualMediaTypeNone;
    config.websiteDataStore = tab.isPrivate
        ? [WKWebsiteDataStore nonPersistentDataStore]
        : [WKWebsiteDataStore defaultDataStore];
    WKWebView *webView = [[WKWebView alloc]
        initWithFrame:[self mainContentFrame] configuration:config];
    webView.navigationDelegate = self;
    webView.UIDelegate = self;
    webView.allowsBackForwardNavigationGestures = YES;
    webView.backgroundColor = [UIColor whiteColor];
    BOOL desktop = [[NSUserDefaults standardUserDefaults]
        boolForKey:@"baccus.desktop.enabled"];
    if (desktop)
        webView.customUserAgent =
            @"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
            @"AppleWebKit/605.1.15 (KHTML, like Gecko) "
            @"Version/18.7 Safari/605.1.15";
    return webView;
}

- (void)loadDrmURLString:(NSString *)url inTab:(BCTab *)tab {
    tab.drmMode = YES;
    tab.urlString = url;
    NSDictionary *service = BCDrmService(url, BCHostOf(url));
    if (service && !tab.title.length) tab.title = service[@"name"];
    if (!tab.drmWebView) tab.drmWebView = [self makeDrmWebViewForTab:tab];
    NSURL *target = [NSURL URLWithString:url];
    if (target) [tab.drmWebView loadRequest:
        [NSURLRequest requestWithURL:target]];
    if (tab == [self currentTab]) [self showCurrentTab];
    [BCSharedOverlay() refresh];
}

- (BCTab *)tabForDrmWebView:(WKWebView *)webView {
    for (BCTab *tab in _tabs)
        if (tab.drmWebView == webView) return tab;
    return nil;
}

- (void)syncDrmTab:(BCTab *)tab {
    WKWebView *webView = tab.drmWebView;
    if (!webView) return;
    NSString *url = webView.URL.absoluteString;
    if (url.length) tab.urlString = url;
    if (webView.title.length) tab.title = webView.title;
    NSString *host = BCHostOf(tab.urlString);
    if (host.length)
        tab.faviconURLString =
            [NSString stringWithFormat:@"https://%@/favicon.ico", host];
    [BCSharedOverlay() refresh];
}

- (void)webView:(WKWebView *)webView
    decidePolicyForNavigationAction:(WKNavigationAction *)action
    decisionHandler:(void (^)(WKNavigationActionPolicy))handler {
    NSURL *url = action.request.URL;
    NSString *scheme = url.scheme.lowercaseString;
    if (!scheme.length || [scheme isEqualToString:@"http"]
        || [scheme isEqualToString:@"https"]
        || [scheme isEqualToString:@"about"]
        || [scheme isEqualToString:@"data"]
        || [scheme isEqualToString:@"blob"]) {
        handler(WKNavigationActionPolicyAllow);
        return;
    }
    handler(WKNavigationActionPolicyCancel);
    if (url) [[UIApplication sharedApplication] openURL:url
        options:@{} completionHandler:nil];
}

- (WKWebView *)webView:(WKWebView *)webView
    createWebViewWithConfiguration:(WKWebViewConfiguration *)config
    forNavigationAction:(WKNavigationAction *)action
    windowFeatures:(WKWindowFeatures *)features {
    NSString *url = action.request.URL.absoluteString;
    BCTab *tab = [self tabForDrmWebView:webView];
    if (url.length)
        [self openURLString:url inNewTab:YES
            private:tab ? tab.isPrivate : NO];
    return nil;
}

- (void)webView:(WKWebView *)webView
    didCommitNavigation:(WKNavigation *)navigation {
    [self syncDrmTab:[self tabForDrmWebView:webView]];
    [self saveSession];
}

- (void)webView:(WKWebView *)webView
    didFinishNavigation:(WKNavigation *)navigation {
    BCTab *tab = [self tabForDrmWebView:webView];
    [self syncDrmTab:tab];
    if (tab && !tab.isPrivate
        && [tab.urlString hasPrefix:@"http"])
        BCAddPlace(@"history", tab.title, tab.urlString);
    [self saveSession];
}

- (void)webView:(WKWebView *)webView
    didFailNavigation:(WKNavigation *)navigation
    withError:(NSError *)error {
    if (error.code == NSURLErrorCancelled) return;
    [self syncDrmTab:[self tabForDrmWebView:webView]];
}

- (void)webView:(WKWebView *)webView
    didFailProvisionalNavigation:(WKNavigation *)navigation
    withError:(NSError *)error {
    if (error.code == NSURLErrorCancelled) return;
    [self syncDrmTab:[self tabForDrmWebView:webView]];
}

- (void)webView:(WKWebView *)webView
    runJavaScriptAlertPanelWithMessage:(NSString *)message
    initiatedByFrame:(WKFrameInfo *)frame
    completionHandler:(void (^)(void))completion {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:webView.title ?: @""
        message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault
        handler:^(UIAlertAction *a) { completion(); }]];
    [[self topPresenterForEngine] presentViewController:ac
        animated:YES completion:nil];
}

- (void)webView:(WKWebView *)webView
    runJavaScriptConfirmPanelWithMessage:(NSString *)message
    initiatedByFrame:(WKFrameInfo *)frame
    completionHandler:(void (^)(BOOL))completion {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:webView.title ?: @""
        message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel
        handler:^(UIAlertAction *a) { completion(NO); }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault
        handler:^(UIAlertAction *a) { completion(YES); }]];
    [[self topPresenterForEngine] presentViewController:ac
        animated:YES completion:nil];
}

- (void)webView:(WKWebView *)webView
    runJavaScriptTextInputPanelWithPrompt:(NSString *)prompt
    defaultText:(NSString *)defaultText
    initiatedByFrame:(WKFrameInfo *)frame
    completionHandler:(void (^)(NSString *))completion {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:webView.title ?: @""
        message:prompt
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = defaultText;
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel
        handler:^(UIAlertAction *a) { completion(nil); }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault
        handler:^(UIAlertAction *a) {
            completion(ac.textFields.firstObject.text ?: @"");
        }]];
    [[self topPresenterForEngine] presentViewController:ac
        animated:YES completion:nil];
}

- (void)loadURLString:(NSString *)url inTab:(BCTab *)tab {
    BCStartupLog([NSString stringWithFormat:
        @"loadURLString inTab url=%@ hasSession=%d",
        url ?: @"", tab.session != nil]);
    if (!url.length || [url isEqualToString:@"baccus://home"])
        url = @"home://page";
    tab.urlString = url;
    if ([self drmWebTabEnabled] && [self isDrmURLString:url]) {
        [self loadDrmURLString:url inTab:tab];
        return;
    }
    if (tab.drmMode) {
        tab.drmMode = NO;
        [self releaseDrmWebViewOfTab:tab];
    }
    if (!tab.session) tab.session = [self makeSessionForTab:tab];
    [self applyUserAgentForTab:tab urlString:url];
    BOOL pdfScripting = [[NSUserDefaults standardUserDefaults]
        objectForKey:@"baccus.pdf.scripting"]
        ? [[NSUserDefaults standardUserDefaults]
              boolForKey:@"baccus.pdf.scripting"] : YES;
    [tab.session setJavaScriptEnabled:!(BCIsPdfUrl(url) && !pdfScripting)];
    if ([url isEqualToString:@"home://page"]) {
        tab.title = @"Home Page";
        BCHomeMaybeUpdate();
        NSString *path = BCHomeDisplayPath();
        if (BCAdsHidden()
            && [[NSFileManager defaultManager] fileExistsAtPath:path]) {
            NSString *html = [NSString stringWithContentsOfFile:path
                encoding:NSUTF8StringEncoding error:nil];
            if (html.length) {
                NSRegularExpression *re = [NSRegularExpression
                    regularExpressionWithPattern:
                    @"<div class=\"ad-(card|300|bottom)\"[^>]*>.*?</iframe></div>"
                    options:NSRegularExpressionDotMatchesLineSeparators
                    error:nil];
                html = [re stringByReplacingMatchesInString:html options:0
                    range:NSMakeRange(0, html.length) withTemplate:@""];
                [tab.session loadHTMLString:html baseURLString:
                    [NSURL fileURLWithPath:
                        [path stringByDeletingLastPathComponent]]
                        .absoluteString];
            } else {
                [tab.session loadURLString:
                    [NSURL fileURLWithPath:path].absoluteString];
            }
        } else if ([[NSFileManager defaultManager] fileExistsAtPath:path]) {
            [tab.session loadURLString:
                [NSURL fileURLWithPath:path].absoluteString];
        } else {
            [tab.session loadHTMLString:@"<html><body></body></html>"
                baseURLString:@"about:blank"];
        }
        return;
    }
    if ([url isEqualToString:@"about:blank"]) {
        [tab.session loadHTMLString:@"" baseURLString:@"about:blank"];
        return;
    }
    [tab.session loadURLString:url];
}

- (void)loadURLString:(NSString *)url {
    BCTab *tab = [self currentTab];
    if (!tab) return;
    if (BCStartupSessionHeld()) {
        BCStartupAllowSessionOpen();
        [self hideEngineBanner];
        [self releaseSessionOfTab:tab];
    }
    [self syncHomeWidgets];
    tab.suspended = NO;
    [self loadURLString:url inTab:tab];
    if (tab.session.contentView.superview != self.view)
        [self showCurrentTab];
    [self saveSession];
    [BCSharedOverlay() refresh];
}

- (void)openURLString:(NSString *)url inNewTab:(BOOL)newTab
    private:(BOOL)priv {
    if (newTab) {
        BCTab *tab = [[BCTab alloc] init];
        tab.isPrivate = priv;
        tab.urlString = url;
        [_tabs addObject:tab];
        _currentIndex = (NSInteger)_tabs.count - 1;
        [self showCurrentTab];
        [self saveSession];
    } else {
        [BCSharedOverlay() handleInputURLString:url];
    }
}

- (void)newTab {
    [self openURLString:@"home://page" inNewTab:YES private:NO];
}

- (void)newPrivateTab {
    [self openURLString:@"home://page" inNewTab:YES private:YES];
}

- (void)selectTabAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)_tabs.count) return;
    [self syncHomeWidgets];
    _currentIndex = index;
    [self showCurrentTab];
    [self saveSession];
}

- (void)closeTabAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)_tabs.count) return;
    BCTab *tab = _tabs[index];
    if (!tab.isPrivate)
        [_closedTabs addObject:@{@"url": tab.urlString ?: @"",
                                 @"title": tab.title ?: @""}];
    [self releaseSessionOfTab:tab];
    [_tabs removeObjectAtIndex:index];
    if (!_tabs.count) [_tabs addObject:[[BCTab alloc] init]];
    if (_currentIndex > index) _currentIndex--;
    _currentIndex = MAX(0, MIN(_currentIndex, (NSInteger)_tabs.count - 1));
    [self showCurrentTab];
    [self saveSession];
}

- (void)closeCurrentTab {
    [self closeTabAtIndex:_currentIndex];
}

- (void)suspendTabAtIndex:(NSInteger)index {
    if (index < 0 || index >= (NSInteger)_tabs.count) return;
    BCTab *tab = _tabs[index];
    BOOL wasCurrent = index == _currentIndex;
    [self suspendTab:tab];
    if (wasCurrent && _tabs.count > 1) {
        NSInteger next = index + 1 < (NSInteger)_tabs.count ? index + 1 : index - 1;
        _currentIndex = next;
        [self showCurrentTab];
    } else if (wasCurrent) {
        tab.suspended = NO;
        [self showCurrentTab];
    }
    [BCSharedOverlay() refresh];
}

- (void)reopenClosedTab {
    NSDictionary *last = _closedTabs.lastObject;
    if (!last) return;
    [_closedTabs removeLastObject];
    [self openURLString:last[@"url"] inNewTab:YES private:NO];
}

- (void)nextTab {
    if (_tabs.count < 2) return;
    [self selectTabAtIndex:(_currentIndex + 1) % (NSInteger)_tabs.count];
}

- (void)previousTab {
    if (_tabs.count < 2) return;
    [self selectTabAtIndex:(_currentIndex - 1 + (NSInteger)_tabs.count)
        % (NSInteger)_tabs.count];
}

- (void)goBack {
    BCTab *tab = [self currentTab];
    if (tab.drmMode && tab.drmWebView.canGoBack)
        [tab.drmWebView goBack];
    else if (!tab.drmMode)
        [[self currentSession] goBack];
}

- (void)goForward {
    BCTab *tab = [self currentTab];
    if (tab.drmMode && tab.drmWebView.canGoForward)
        [tab.drmWebView goForward];
    else if (!tab.drmMode)
        [[self currentSession] goForward];
}

- (void)reloadPage {
    BCTab *tab = [self currentTab];
    if ([tab.urlString isEqualToString:@"home://page"]) {
        [self loadURLString:@"home://page" inTab:tab];
    } else if (tab.drmMode && tab.drmWebView) {
        [tab.drmWebView reload];
    } else {
        [[self currentSession] reload];
    }
    [BCSharedOverlay() refresh];
}

- (void)applyUserAgentAndReload {
    for (BCTab *tab in _tabs) {
        if (tab.session) [self applyUserAgentForTab:tab
            urlString:tab.urlString];
        if (tab.drmMode && tab.drmWebView) {
            BOOL desktop = [[NSUserDefaults standardUserDefaults]
                boolForKey:@"baccus.desktop.enabled"];
            tab.drmWebView.customUserAgent = desktop
                ? @"Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) "
                  @"AppleWebKit/605.1.15 (KHTML, like Gecko) "
                  @"Version/18.7 Safari/605.1.15"
                : nil;
        }
    }
    BCApplyGeckoPrefs();
    [self reloadPage];
}

- (UIViewController *)topPresenterForEngine {
    UIViewController *presenter = self;
    while (presenter.presentedViewController)
        presenter = presenter.presentedViewController;
    return presenter;
}

- (void)showTextPageWithTitle:(NSString *)title text:(NSString *)text
    monospaced:(BOOL)monospaced {
    UIViewController *vc = [[UIViewController alloc] init];
    vc.title = title;
    vc.view.backgroundColor = BCPanelC();
    UITextView *textView = [[UITextView alloc] initWithFrame:vc.view.bounds];
    textView.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleHeight;
    textView.editable = NO;
    textView.font = monospaced
        ? [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightRegular]
        : [UIFont systemFontOfSize:17];
    textView.textColor = BCTextC();
    textView.backgroundColor = BCPanelC();
    textView.textContainerInset = UIEdgeInsetsMake(16, 16, 16, 16);
    textView.text = text;
    [vc.view addSubview:textView];
    vc.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc]
        initWithBarButtonSystemItem:UIBarButtonSystemItemDone
        target:self action:@selector(dismissPresented)];
    UINavigationController *nav = [[UINavigationController alloc]
        initWithRootViewController:vc];
    nav.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:nav animated:YES completion:nil];
}

- (void)downloadURLString:(NSString *)urlString
    suggestedFilename:(NSString *)suggestedFilename {
    NSURL *url = [NSURL URLWithString:urlString];
    if (!url) return;
    if ([url isFileURL]) {
        NSString *dest = BCUniquePath(BCDocumentsDir(@"BaccusDownloads"),
            suggestedFilename.length ? suggestedFilename
                : url.lastPathComponent.length ? url.lastPathComponent
                : @"download");
        NSError *copyError = nil;
        if (![[NSFileManager defaultManager] copyItemAtPath:url.path
                toPath:dest error:&copyError]) {
            NSInteger code = 2008;
            NSString *message = nil;
            BCClassifyNSError(copyError, &code, &message);
            if (code == 9000) {
                code = 2008;
                message = @"The file could not be opened.";
            }
            __weak BCBrowserVC *weak = self;
            BCShowErrorGame([self topPresenterForEngine], code, message,
                ^{ [weak downloadURLString:urlString
                    suggestedFilename:suggestedFilename]; });
            return;
        }
        [self finishDownloadAtPath:dest sourceURLString:urlString];
        return;
    }
    NSURLSession *session = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
        : [NSURLSession sharedSession];
    __weak BCBrowserVC *weak = self;
    [[session dataTaskWithURL:url
        completionHandler:^(NSData *data, NSURLResponse *response,
                            NSError *error) {
            if (!data.length || error) {
                NSInteger status = [response
                    isKindOfClass:[NSHTTPURLResponse class]]
                    ? [(NSHTTPURLResponse *)response statusCode] : 0;
                NSInteger code = 3019;
                NSString *message = @"The download failed.";
                if (status >= 400) {
                    code = status;
                    message = BCHTTPErrorMessage(status);
                } else if (error) {
                    BCClassifyNSError(error, &code, &message);
                }
                dispatch_async(dispatch_get_main_queue(), ^{
                    BCShowErrorGame([weak topPresenterForEngine],
                        code, message,
                        ^{ [weak downloadURLString:urlString
                            suggestedFilename:suggestedFilename]; });
                });
                return;
            }
            NSString *name = suggestedFilename.length ? suggestedFilename
                : response.suggestedFilename.length
                    ? response.suggestedFilename
                    : url.lastPathComponent.length
                        ? url.lastPathComponent : @"download";
            NSString *dest = BCUniquePath(
                BCDocumentsDir(@"BaccusDownloads"), name);
            if (![data writeToFile:dest atomically:YES]) {
                dispatch_async(dispatch_get_main_queue(), ^{
                    BCShowErrorGame([weak topPresenterForEngine], 2009,
                        @"The file could not be saved.",
                        ^{ [weak downloadURLString:urlString
                            suggestedFilename:suggestedFilename]; });
                });
                return;
            }
            dispatch_async(dispatch_get_main_queue(), ^{
                [weak finishDownloadAtPath:dest sourceURLString:urlString];
            });
        }] resume];
}

- (void)finishDownloadAtPath:(NSString *)path
    sourceURLString:(NSString *)sourceURLString {
    NSString *ext = path.pathExtension.lowercaseString;
    if (path.length && ([ext isEqualToString:@"xpi"]
        || [ext isEqualToString:@"crx"]
        || [ext isEqualToString:@"baccus-ext"]
        || [ext isEqualToString:@"nex"]
        || ([ext isEqualToString:@"zip"] && BCExtensionManifest(path)))) {
        NSString *internal = BCUniquePath(
            BCDocumentsDir(@"BaccusExtensions"), path.lastPathComponent);
        NSFileManager *fm = [NSFileManager defaultManager];
        if (![path hasPrefix:BCDocumentsDir(@"BaccusExtensions")]) {
            [fm moveItemAtPath:path toPath:internal error:nil];
            path = internal;
        }
        [BCSharedOverlay() installExtensionFile:path];
        return;
    }
    BCAddPlace(@"downloads", path.lastPathComponent, sourceURLString);
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:@"ダウンロードしました"
        message:path.lastPathComponent
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault handler:nil]];
    [[self topPresenterForEngine] presentViewController:ac animated:YES
        completion:nil];
}

- (void)performMenuAction:(NSString *)action {
    BCEngineSession *session = [self currentSession];
    BCTab *tab = [self currentTab];
    if ([action isEqualToString:@"reload"]) {
        [self reloadPage];
    } else if ([action isEqualToString:@"newTab"]) {
        [self newTab];
    } else if ([action isEqualToString:@"private"]) {
        [self newPrivateTab];
    } else if ([action isEqualToString:@"closeTab"]) {
        [self closeCurrentTab];
    } else if ([action isEqualToString:@"reopen"]) {
        [self reopenClosedTab];
    } else if ([action isEqualToString:@"zoomIn"]) {
        session.zoomScale = session.zoomScale * 1.1;
    } else if ([action isEqualToString:@"zoomOut"]) {
        session.zoomScale = session.zoomScale / 1.1;
    } else if ([action isEqualToString:@"actualSize"]) {
        session.zoomScale = 1.0;
    } else if ([action isEqualToString:@"addBookmark"]) {
        if ([tab.urlString hasPrefix:@"http"]) {
            BCAddPlace(@"bookmarks", tab.title, tab.urlString);
            UIAlertController *ac = [UIAlertController
                alertControllerWithTitle:@"ブックマークしました"
                message:nil preferredStyle:UIAlertControllerStyleAlert];
            [ac addAction:[UIAlertAction actionWithTitle:@"OK"
                style:UIAlertActionStyleDefault handler:nil]];
            [self presentViewController:ac animated:YES completion:nil];
        }
    } else if ([action isEqualToString:@"find"]) {
        [BCSharedOverlay() openFind];
    } else if ([action isEqualToString:@"pdfsave"]) {
        NSString *address = tab.urlString ?: @"";
        NSURL *url = [NSURL URLWithString:address];
        if (url) [self downloadURLString:address
            suggestedFilename:url.lastPathComponent.length
                ? url.lastPathComponent : @"document.pdf"];
    } else if ([action isEqualToString:@"reader"]) {
        __weak BCBrowserVC *weak = self;
        [session evaluateJavaScript:
            @"(function(){var t=document.body?document.body.innerText:'';"
            @"return t.slice(0,200000);})()"
            completion:^(id result, NSError *error) {
                NSString *text = [result isKindOfClass:[NSString class]]
                    ? result : @"";
                [weak showTextPageWithTitle:tab.title text:text
                    monospaced:NO];
            }];
    } else if ([action isEqualToString:@"source"]
        || [action isEqualToString:@"images"]) {
        BOOL images = [action isEqualToString:@"images"];
        NSString *script = images
            ? @"Array.from(document.images).map(function(i){"
              @"return i.currentSrc||i.src;}).filter(Boolean)"
              @".slice(0,200).join('\\n')"
            : @"document.documentElement?document.documentElement.outerHTML:''";
        __weak BCBrowserVC *weak = self;
        [session evaluateJavaScript:script
            completion:^(id result, NSError *error) {
                NSString *text = [result isKindOfClass:[NSString class]]
                    ? result : @"";
                if (!text.length) text = images ? @"画像がありません" : @"";
                [weak showTextPageWithTitle:
                    images ? @"ページ画像一覧" : @"ページソース"
                    text:text monospaced:YES];
            }];
    } else if ([action isEqualToString:@"print"]) {
        [session snapshotWithCompletion:^(UIImage *image) {
            if (!image) return;
            UIPrintInteractionController *printer =
                [UIPrintInteractionController sharedPrintController];
            printer.printingItem = image;
            [printer presentAnimated:YES completionHandler:nil];
        }];
    }
}

- (void)dismissPresented {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (BCTab *)tabForSession:(BCEngineSession *)session {
    for (BCTab *tab in _tabs)
        if (tab.session == session) return tab;
    return nil;
}

- (BOOL)engineSession:(BCEngineSession *)session
    shouldLoadURLString:(NSString *)urlString isNewWindow:(BOOL)isNewWindow {
    NSURL *url = [NSURL URLWithString:urlString];
    NSString *scheme = url.scheme.lowercaseString;
    NSString *pathExt = url.pathExtension.lowercaseString;
    BCTab *tab = [self tabForSession:session];
    if (([scheme isEqualToString:@"http"] || [scheme isEqualToString:@"https"])
        && ([pathExt isEqualToString:@"xpi"]
            || [pathExt isEqualToString:@"crx"])) {
        [BCSharedOverlay() downloadExtensionFromURL:urlString
            name:url.lastPathComponent.stringByDeletingPathExtension];
        return NO;
    }
    if ([scheme isEqualToString:@"baccus"]
        || [scheme isEqualToString:@"home"]) {
        if ([urlString hasPrefix:@"baccus://adclick"]) {
            BCAdClicked();
        } else if ([urlString hasPrefix:@"baccus://search"]) {
            NSString *query = @"";
            for (NSURLQueryItem *item in
                 [NSURLComponents componentsWithString:urlString]
                     .queryItems)
                if ([item.name isEqualToString:@"q"])
                    query = item.value ?: @"";
            if (query.length)
                [BCSharedOverlay() handleInputURLString:query];
        } else if ([urlString hasPrefix:@"baccus://start"])
            [self loadURLString:@"home://page"];
        else if ([urlString isEqualToString:@"home://page"]
            || [urlString isEqualToString:@"baccus://home"])
            [self loadURLString:@"home://page"];
        return NO;
    }
    if ([scheme isEqualToString:@"ftp"] || [scheme isEqualToString:@"ftps"]
        || [scheme isEqualToString:@"gopher"] || [scheme isEqualToString:@"ipfs"]
        || [scheme isEqualToString:@"ipns"]) {
        [BCSharedOverlay() handleInputURLString:urlString];
        return NO;
    }
    if (scheme.length && ![scheme isEqualToString:@"http"]
        && ![scheme isEqualToString:@"https"] && ![scheme isEqualToString:@"file"]
        && ![scheme isEqualToString:@"about"] && ![scheme isEqualToString:@"data"]
        && ![scheme isEqualToString:@"blob"]
        && ![scheme isEqualToString:@"javascript"]
        && ![scheme isEqualToString:@"moz-extension"]
        && ![scheme isEqualToString:@"resource"]
        && ![scheme isEqualToString:@"chrome"]
        && ![scheme isEqualToString:@"view-source"]) {
        [[UIApplication sharedApplication] openURL:url options:@{}
            completionHandler:nil];
        return NO;
    }
    if (isNewWindow && urlString.length) {
        [self openURLString:urlString inNewTab:YES
            private:tab ? tab.isPrivate : NO];
        return NO;
    }
    if (tab && [self drmWebTabEnabled]
        && [self isDrmURLString:urlString]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self loadDrmURLString:urlString inTab:tab];
        });
        return NO;
    }
    return YES;
}

- (void)engineSessionDidStartLoad:(BCEngineSession *)session {
    if (session == [self currentSession]) {
        self.lastHTTPErrorKey = nil;
        [BCSharedOverlay() refresh];
    }
}

- (void)engineSession:(BCEngineSession *)session
    didCommitURLString:(NSString *)urlString {
    BCTab *tab = [self tabForSession:session];
    BOOL leavesHome = [urlString hasPrefix:@"http://"]
        || [urlString hasPrefix:@"https://"]
        || (![tab.urlString isEqualToString:@"home://page"]
            && ([urlString hasPrefix:@"about:"]
                || [urlString hasPrefix:@"data:"]
                || [urlString hasPrefix:@"blob:"]
                || [urlString hasPrefix:@"moz-extension:"]));
    if (tab && urlString.length && ![urlString hasPrefix:@"file://"]
        && (leavesHome
            || ![tab.urlString isEqualToString:@"home://page"]))
        tab.urlString = urlString;
    [BCSharedOverlay() refresh];
}

- (void)engineSessionDidFinishLoad:(BCEngineSession *)session {
    BCTab *tab = [self tabForSession:session];
    NSString *url = session.urlString;
    BOOL isHome = [tab.urlString isEqualToString:@"home://page"]
        && ![url hasPrefix:@"http://"] && ![url hasPrefix:@"https://"];
    if (tab && url.length && ![url hasPrefix:@"file://"] && !isHome) {
        tab.urlString = url;
        if (session.title.length) tab.title = session.title;
        if (!tab.isPrivate && [url hasPrefix:@"http"])
            BCAddPlace(@"history", tab.title, url);
    }
    [self saveSession];
    [BCSharedOverlay() refresh];
    if (tab != [self currentTab]) return;
    if (isHome) {
        [self injectHomeWidgetsIntoTab:tab];
        return;
    }
    if ([url hasPrefix:@"http://"] || [url hasPrefix:@"https://"]) {
        __weak BCBrowserVC *weakFav = self;
        [session evaluateJavaScript:
            @"(function(){var l=document.querySelector("
            @"'link[rel~=icon]');return l?l.href:'';})()"
            completion:^(id result, NSError *error) {
                if ([result isKindOfClass:[NSString class]]
                    && [result length] && tab
                    && ![result isEqualToString:tab.faviconURLString]) {
                    tab.faviconURLString = result;
                    [BCSharedOverlay() refresh];
                }
                (void)weakFav;
            }];
        BCInjectFeatures(session);
        if ([self isStoreURLString:url] && BCBundledStoreJS().length)
            [session evaluateJavaScript:BCBundledStoreJS() completion:nil];
        [BCSharedOverlay() runUserscriptsForAddress:url manual:NO];
        BCCompatCheck(url, self);
        [[BCSyncManager shared] sendNow];
        __weak BCBrowserVC *weak = self;
        [session evaluateJavaScript:
            @"(function(){try{var n=performance"
            @".getEntriesByType('navigation')[0];"
            @"return n&&n.responseStatus?n.responseStatus:0;}"
            @"catch(e){return 0;}})()"
            completion:^(id result, NSError *error) {
                NSInteger status = [result isKindOfClass:[NSNumber class]]
                    ? [result integerValue] : 0;
                if (status < 400 || !weak
                    || session != [weak currentSession]) return;
                NSString *key = [NSString stringWithFormat:
                    @"%@|%ld", url, (long)status];
                if ([weak.lastHTTPErrorKey isEqualToString:key]) return;
                weak.lastHTTPErrorKey = key;
                BCShowErrorGame([weak topPresenterForEngine], status,
                    BCHTTPErrorMessage(status),
                    ^{ [weak loadURLString:url]; });
            }];
    }
}

- (void)engineSession:(BCEngineSession *)session
    didFailWithError:(NSError *)error {
    [BCSharedOverlay() refresh];
    if (BCGeckoDisabled() || BCStartupSessionHeld()) return;
    if (!session.backendAttached) return;
    if (error.code == NSURLErrorCancelled) return;
    if (session != [self currentSession]
        && session != BCSharedOverlay().splitSession
        && session != BCSharedOverlay().pipSession) return;
    NSString *url = error.userInfo[NSURLErrorFailingURLStringErrorKey]
        ?: session.urlString;
    if ([url hasPrefix:@"about:neterror"]
        || [url hasPrefix:@"about:certerror"]) return;
    NSInteger code = 9000;
    NSString *message = nil;
    BCClassifyNSError(error, &code, &message);
    __weak BCBrowserVC *weak = self;
    BCShowErrorGame([self topPresenterForEngine], code, message, ^{
        if (!url.length) [weak reloadPage];
        else if (session == [weak currentSession])
            [weak loadURLString:url];
        else [session loadURLString:url];
    });
}

- (void)engineSession:(BCEngineSession *)session
    didChangeTitle:(NSString *)title {
    BCTab *tab = [self tabForSession:session];
    NSString *url = session.urlString ?: @"";
    BOOL leavesHome = [url hasPrefix:@"http://"]
        || [url hasPrefix:@"https://"]
        || (![tab.urlString isEqualToString:@"home://page"]
            && ([url hasPrefix:@"about:"] || [url hasPrefix:@"data:"]
                || [url hasPrefix:@"blob:"]
                || [url hasPrefix:@"moz-extension:"]));
    if (tab && title.length
        && (leavesHome
            || ![tab.urlString isEqualToString:@"home://page"]))
        tab.title = title;
    [BCSharedOverlay() refresh];
}

- (void)engineSession:(BCEngineSession *)session
    didChangeURLString:(NSString *)urlString {
    BCTab *tab = [self tabForSession:session];
    BOOL leavesHome = [urlString hasPrefix:@"http://"]
        || [urlString hasPrefix:@"https://"]
        || (![tab.urlString isEqualToString:@"home://page"]
            && ([urlString hasPrefix:@"about:"]
                || [urlString hasPrefix:@"data:"]
                || [urlString hasPrefix:@"blob:"]
                || [urlString hasPrefix:@"moz-extension:"]));
    if (tab && urlString.length && ![urlString hasPrefix:@"file://"]
        && (leavesHome
            || ![tab.urlString isEqualToString:@"home://page"]))
        tab.urlString = urlString;
    if (tab && [self isStoreURLString:urlString ?: @""]) {
        NSString *desired = [self userAgentForURLString:urlString];
        static NSString *lastStoreReloadURL = nil;
        if (![desired isEqualToString:session.userAgentOverride ?: @""]
            && ![urlString isEqualToString:lastStoreReloadURL]) {
            lastStoreReloadURL = [urlString copy];
            session.userAgentOverride = desired;
            [session reload];
        }
    } else if (tab && leavesHome && session.userAgentOverride.length) {
        NSString *desired = [self userAgentForURLString:urlString ?: @""];
        if (![desired isEqualToString:session.userAgentOverride])
            session.userAgentOverride = desired;
    }
    [BCSharedOverlay() refresh];
}

- (void)engineSession:(BCEngineSession *)session
    didChangeProgress:(double)progress {
    if (session == [self currentSession])
        [BCSharedOverlay() refresh];
}

- (void)engineSession:(BCEngineSession *)session
    didChangeFaviconURLString:(NSString *)urlString {
    BCTab *tab = [self tabForSession:session];
    if (tab) tab.faviconURLString = urlString;
    [BCSharedOverlay() refresh];
}

- (void)engineSession:(BCEngineSession *)session
    didRequestNewTabWithURLString:(NSString *)urlString {
    BCTab *tab = [self tabForSession:session];
    if (urlString.length)
        [self openURLString:urlString inNewTab:YES
            private:tab ? tab.isPrivate : NO];
}

- (void)engineSession:(BCEngineSession *)session
    didRequestDownloadURLString:(NSString *)urlString
    suggestedFilename:(NSString *)suggestedFilename {
    [self downloadURLString:urlString
        suggestedFilename:suggestedFilename];
}

- (void)engineSession:(BCEngineSession *)session
    didReceiveScriptMessageWithName:(NSString *)name body:(id)body {
    if ([name isEqualToString:@"baccusStore"]) {
        [BCSharedOverlay() handleStoreMessage:body];
        return;
    }
    BCTab *tab = [self tabForSession:session];
    if (![name isEqualToString:@"baccus"]
        || ![body isKindOfClass:[NSDictionary class]])
        return;
    if (![tab.urlString isEqualToString:@"home://page"]) {
        [BCSharedOverlay() handleFeatureMessage:body];
        return;
    }
    if ([body[@"kind"] isEqualToString:@"homeWidgets"]) {
        NSString *json = [body[@"json"] isKindOfClass:[NSString class]]
            ? body[@"json"] : nil;
        id obj = json ? [NSJSONSerialization
            JSONObjectWithData:[json dataUsingEncoding:NSUTF8StringEncoding]
            options:0 error:nil] : nil;
        if ([obj isKindOfClass:[NSArray class]])
            [[NSUserDefaults standardUserDefaults] setObject:obj
                forKey:@"baccus.home.widgets"];
        return;
    }
    if ([body[@"kind"] isEqualToString:@"adClick"]) {
        BCAdClicked();
        [session evaluateJavaScript:
            @"document.querySelectorAll('[data-baccus-ad]')"
            @".forEach(function(e){e.remove();})" completion:nil];
        return;
    }
    if (![body[@"kind"] isEqualToString:@"feed"]) return;
    NSString *rawId = [body[@"id"] isKindOfClass:[NSString class]]
        ? body[@"id"] : @"";
    NSMutableString *safeId = [NSMutableString string];
    for (NSUInteger i = 0; i < rawId.length && i < 64; i++) {
        unichar c = [rawId characterAtIndex:i];
        if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
            || (c >= '0' && c <= '9'))
            [safeId appendFormat:@"%C", c];
    }
    NSString *requestId = safeId;
    NSURL *url = [NSURL URLWithString:
        [body[@"url"] isKindOfClass:[NSString class]] ? body[@"url"] : @""];
    void (^finish)(NSString *) = ^(NSString *text) {
        NSString *payload = @"null";
        if (text.length) {
            NSData *data = [NSJSONSerialization
                dataWithJSONObject:@[text] options:0 error:nil];
            NSString *json = data ? [[NSString alloc] initWithData:data
                encoding:NSUTF8StringEncoding] : nil;
            if (json.length > 2)
                payload = [json substringWithRange:
                    NSMakeRange(1, json.length - 2)];
        }
        NSString *script = [NSString stringWithFormat:
            @"(function(){var c=window.__baccusFeedCallbacks||{};"
            @"var f=c[%@];delete c[%@];if(f)f(%@);})()",
            [NSString stringWithFormat:@"\"%@\"", BCJSEscape(requestId)],
            [NSString stringWithFormat:@"\"%@\"", BCJSEscape(requestId)],
            payload];
        dispatch_async(dispatch_get_main_queue(), ^{
            [session evaluateJavaScript:script completion:nil];
        });
    };
    if (!url || (![url.scheme isEqualToString:@"http"]
        && ![url.scheme isEqualToString:@"https"])) {
        finish(nil);
        return;
    }
    NSURLSession *urlSession = (BCTorEnabled() && [BCTorStatusText() isEqualToString:@"接続済み"]) ? BCTorSession()
        : [NSURLSession sharedSession];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 20;
    [request setValue:@"Baccus/1.0" forHTTPHeaderField:@"User-Agent"];
    [[urlSession dataTaskWithRequest:request
        completionHandler:^(NSData *data, NSURLResponse *response,
                            NSError *error) {
            if (error || !data.length || data.length > 2 * 1024 * 1024) {
                finish(nil);
                return;
            }
            NSString *text = [[NSString alloc] initWithData:data
                encoding:NSUTF8StringEncoding];
            if (!text.length)
                text = [[NSString alloc] initWithData:data
                    encoding:NSShiftJISStringEncoding];
            finish(text);
        }] resume];
}

- (void)engineSession:(BCEngineSession *)session
    runJavaScriptAlertWithMessage:(NSString *)message
    completion:(void (^)(void))completion {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:nil message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            if (completion) completion();
        }]];
    [[self topPresenterForEngine] presentViewController:ac animated:YES
        completion:nil];
}

- (void)engineSession:(BCEngineSession *)session
    runJavaScriptConfirmWithMessage:(NSString *)message
    completion:(void (^)(BOOL))completion {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:nil message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            if (completion) completion(YES);
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
            if (completion) completion(NO);
        }]];
    [[self topPresenterForEngine] presentViewController:ac animated:YES
        completion:nil];
}

- (void)engineSession:(BCEngineSession *)session
    runJavaScriptPromptWithMessage:(NSString *)message
    defaultText:(NSString *)defaultText
    completion:(void (^)(NSString *))completion {
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:nil message:message
        preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = defaultText;
    }];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            if (completion) completion(ac.textFields.firstObject.text);
        }]];
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:^(UIAlertAction *a) {
            if (completion) completion(nil);
        }]];
    [[self topPresenterForEngine] presentViewController:ac animated:YES
        completion:nil];
}

- (void)engineSessionDidCrash:(BCEngineSession *)session {
    BCTab *tab = [self tabForSession:session];
    if (!tab) return;
    BOOL wasCurrent = tab == [self currentTab];
    [self releaseSessionOfTab:tab];
    tab.suspended = YES;
    if (wasCurrent) [self showCurrentTab];
    [BCSharedOverlay() refresh];
}

@end

@implementation BCHomeWidgetsVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"ホームページ";
    BCApplyThemeToVC(self);
    self.tableView.backgroundColor = BCBgC();
    self.navigationItem.rightBarButtonItem = self.editButtonItem;
    NSArray *saved = [[NSUserDefaults standardUserDefaults]
        arrayForKey:@"baccus.home.widgets"];
    self.widgets = saved ? [saved mutableCopy] : [NSMutableArray array];
}

- (void)save {
    [[NSUserDefaults standardUserDefaults] setObject:self.widgets
        forKey:@"baccus.home.widgets"];
    [[NSNotificationCenter defaultCenter]
        postNotificationName:@"baccus.home.widgets.changed" object:nil];
    [self.tableView reloadData];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return 3;
}

- (NSInteger)tableView:(UITableView *)tableView
    numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 6;
    return section == 1 ? MAX(1, (NSInteger)self.widgets.count) : 3;
}

- (NSString *)tableView:(UITableView *)tableView
    titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"ホームページの壁紙";
    return section == 1 ? @"ウィジェット" : @"追加";
}

- (void)wallpaperSwitchChanged:(UISwitch *)sender {
    BOOL has = [[NSFileManager defaultManager]
        fileExistsAtPath:BCPhotoThemePath()];
    if (sender.on && !has) {
        sender.on = NO;
        return;
    }
    [[NSUserDefaults standardUserDefaults] setBool:sender.on
        forKey:@"baccus.theme.photo.enabled"];
    BCApplyThemeToVC(self);
    [BCSharedOverlay() applyPhotoTheme];
    [self.tableView reloadData];
}

- (void)wallpaperSliderChanged:(UISlider *)sender {
    BCStore(sender.accessibilityIdentifier, @(sender.value));
    UIView *view = sender.superview;
    while (view && ![view isKindOfClass:[UITableViewCell class]])
        view = view.superview;
    [(UITableViewCell *)view detailTextLabel].text =
        [NSString stringWithFormat:@"%.0f", sender.value];
    BCApplyThemeToVC(self);
    [BCSharedOverlay() applyPhotoTheme];
}

- (UITableViewCell *)wallpaperCellForRow:(NSInteger)row {
    BOOL has = [[NSFileManager defaultManager]
        fileExistsAtPath:BCPhotoThemePath()];
    if (row == 0) {
        UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
        cell.textLabel.text = @"写真を選ぶ";
        cell.detailTextLabel.text = has ? @"設定済み" : @"未設定";
        cell.imageView.image = BCIcon(@"photo", 22);
        cell.imageView.tintColor = BCAccentC();
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    if (row == 1) {
        UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
        cell.textLabel.text = @"壁紙を使う";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        UISwitch *sw = [[UISwitch alloc] init];
        sw.onTintColor = BCAccentC();
        sw.on = BCPhotoThemeOn();
        [sw addTarget:self action:@selector(wallpaperSwitchChanged:)
            forControlEvents:UIControlEventValueChanged];
        cell.accessoryView = sw;
        return cell;
    }
    if (row == 5) {
        UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
        cell.textLabel.text = @"壁紙を削除";
        cell.detailTextLabel.text = has ? @"" : @"未設定";
        cell.imageView.image = BCIcon(@"trash", 22);
        cell.imageView.tintColor = BCAccentC();
        return cell;
    }
    NSArray *specs = @[
        @[@"オーバーレイ", @"baccus.theme.photo.overlay", @0, @80,
          @(BCNum(@"baccus.theme.photo.overlay", 40))],
        @[@"ぼかし", @"baccus.theme.photo.blur", @0, @24,
          @(BCNum(@"baccus.theme.photo.blur", 6))],
        @[@"明るさ", @"baccus.theme.photo.brightness", @-50, @50,
          @(BCNum(@"baccus.theme.photo.brightness", 0))],
    ];
    NSArray *spec = specs[row - 2];
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleValue1);
    cell.textLabel.text = spec[0];
    cell.detailTextLabel.text =
        [NSString stringWithFormat:@"%.0f", [spec[4] doubleValue]];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;
    UISlider *slider = [[UISlider alloc]
        initWithFrame:CGRectMake(0, 0, 140, 32)];
    slider.minimumValue = [spec[2] floatValue];
    slider.maximumValue = [spec[3] floatValue];
    slider.value = [spec[4] floatValue];
    slider.minimumTrackTintColor = BCAccentC();
    slider.accessibilityIdentifier = spec[1];
    [slider addTarget:self action:@selector(wallpaperSliderChanged:)
        forControlEvents:UIControlEventValueChanged];
    cell.accessoryView = slider;
    return cell;
}

- (void)imagePickerController:(UIImagePickerController *)picker
    didFinishPickingMediaWithInfo:(NSDictionary *)info {
    UIImage *image = info[UIImagePickerControllerOriginalImage];
    [picker dismissViewControllerAnimated:YES completion:nil];
    if (!image) return;
    CGFloat maxSide = 1080;
    CGFloat scale = MIN(1.0, maxSide / MAX(image.size.width,
        image.size.height));
    CGSize size = CGSizeMake(MAX(1, image.size.width * scale),
        MAX(1, image.size.height * scale));
    UIGraphicsBeginImageContextWithOptions(size, YES, 1);
    [image drawInRect:CGRectMake(0, 0, size.width, size.height)];
    UIImage *resized = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    NSData *data = UIImageJPEGRepresentation(resized ?: image, 0.8);
    [data writeToFile:BCPhotoThemePath() atomically:YES];
    [[NSUserDefaults standardUserDefaults] setBool:YES
        forKey:@"baccus.theme.photo.enabled"];
    BCApplyThemeToVC(self);
    [BCSharedOverlay() applyPhotoTheme];
    [self.tableView reloadData];
}

- (void)imagePickerControllerDidCancel:(UIImagePickerController *)picker {
    [picker dismissViewControllerAnimated:YES completion:nil];
}

- (NSString *)typeName:(NSString *)type {
    if ([type isEqualToString:@"site"]) return @"サイト";
    if ([type isEqualToString:@"news"]) return @"ニュース";
    return @"RSS";
}

- (UITableViewCell *)tableView:(UITableView *)tableView
    cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    if (indexPath.section == 0)
        return [self wallpaperCellForRow:indexPath.row];
    UITableViewCell *cell = BCBaseCell(UITableViewCellStyleSubtitle);
    if (indexPath.section == 2) {
        NSArray *rows = @[@"サイトを追加", @"RSSを追加", @"ニュースを追加"];
        cell.textLabel.text = rows[indexPath.row];
        cell.imageView.image = BCIcon(@"plus", 22);
        cell.imageView.tintColor = BCAccentC();
        cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        return cell;
    }
    if (!self.widgets.count) {
        cell.textLabel.text = @"ウィジェット";
        cell.detailTextLabel.text = @"まだありません";
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        return cell;
    }
    NSDictionary *w = self.widgets[indexPath.row];
    NSString *type = w[@"type"];
    cell.textLabel.text = w[@"title"] ?: [self typeName:type];
    NSString *target = [type isEqualToString:@"site"] ? w[@"url"] : w[@"feed"];
    NSString *size = [w[@"size"] isEqualToString:@"wide"] ? @"横長"
        : [w[@"size"] isEqualToString:@"tall"] ? @"縦長"
        : [w[@"size"] isEqualToString:@"wide tall"] ? @"大" : @"標準";
    cell.detailTextLabel.text = [type isEqualToString:@"site"]
        ? [NSString stringWithFormat:@"%@・%@・%@",
              [self typeName:type], target ?: @"", size]
        : [NSString stringWithFormat:@"%@・%@・%ld件・%@",
              [self typeName:type], target ?: @"",
              (long)([w[@"count"] integerValue] ?: 10), size];
    cell.detailTextLabel.lineBreakMode = NSLineBreakByTruncatingMiddle;
    cell.imageView.image = BCIcon(@"square.grid.2x2", 22);
    cell.imageView.tintColor = BCAccentC();
    cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
    cell.showsReorderControl = YES;
    return cell;
}

- (BOOL)tableView:(UITableView *)tableView
    canEditRowAtIndexPath:(NSIndexPath *)indexPath {
    return indexPath.section == 1 && self.widgets.count > 0;
}

- (BOOL)tableView:(UITableView *)tableView
    canMoveRowAtIndexPath:(NSIndexPath *)indexPath {
    return indexPath.section == 1 && self.widgets.count > 0;
}

- (void)tableView:(UITableView *)tableView
    moveRowAtIndexPath:(NSIndexPath *)source
    toIndexPath:(NSIndexPath *)destination {
    NSDictionary *w = self.widgets[source.row];
    [self.widgets removeObjectAtIndex:source.row];
    [self.widgets insertObject:w atIndex:destination.row];
    [self save];
}

- (void)tableView:(UITableView *)tableView
    commitEditingStyle:(UITableViewCellEditingStyle)editingStyle
    forRowAtIndexPath:(NSIndexPath *)indexPath {
    if (editingStyle != UITableViewCellEditingStyleDelete) return;
    [self.widgets removeObjectAtIndex:indexPath.row];
    [self save];
}

- (void)editWidget:(NSDictionary *)w atIndex:(NSInteger)index {
    NSString *type = w[@"type"];
    BOOL site = [type isEqualToString:@"site"];
    UIAlertController *ac = [UIAlertController
        alertControllerWithTitle:[NSString stringWithFormat:@"%@%@",
            [self typeName:type], index < 0 ? @"を追加" : @"を編集"]
        message:nil preferredStyle:UIAlertControllerStyleAlert];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = @"タイトル";
        field.text = w[@"title"];
    }];
    [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.placeholder = site ? @"サイトURL"
            : [type isEqualToString:@"news"] ? @"ニュースのRSSフィードURL"
                                             : @"RSSフィードURL";
        field.text = site ? w[@"url"] : w[@"feed"];
        field.keyboardType = UIKeyboardTypeDefault;
        field.autocapitalizationType = UITextAutocapitalizationTypeNone;
        field.autocorrectionType = UITextAutocorrectionTypeNo;
    }];
    if (!site) {
        [ac addTextFieldWithConfigurationHandler:^(UITextField *field) {
            field.placeholder = @"表示件数";
            field.text = [NSString stringWithFormat:@"%ld",
                (long)([w[@"count"] integerValue] ?: 10)];
            field.keyboardType = UIKeyboardTypeNumberPad;
        }];
    }
    __weak BCHomeWidgetsVC *weak = self;
    [ac addAction:[UIAlertAction actionWithTitle:@"保存"
        style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
            NSString *value = [ac.textFields[1].text
                stringByTrimmingCharactersInSet:
                    NSCharacterSet.whitespaceCharacterSet] ?: @"";
            if (!value.length || [value isEqualToString:@"https://"]) {
                UIAlertController *err = [UIAlertController
                    alertControllerWithTitle:@"URLを入力してください"
                    message:nil preferredStyle:UIAlertControllerStyleAlert];
                [err addAction:[UIAlertAction actionWithTitle:@"OK"
                    style:UIAlertActionStyleDefault handler:nil]];
                [weak presentViewController:err animated:YES completion:nil];
                return;
            }
            if (![value containsString:@"://"])
                value = [@"https://" stringByAppendingString:value];
            NSMutableDictionary *next = [w mutableCopy];
            NSString *name = [ac.textFields[0].text
                stringByTrimmingCharactersInSet:
                    NSCharacterSet.whitespaceCharacterSet];
            next[@"title"] = name.length ? name : [weak typeName:type];
            next[site ? @"url" : @"feed"] = value;
            if (!site) {
                NSInteger count = [ac.textFields[2].text integerValue];
                next[@"count"] = @(MAX(1, MIN(30, count ?: 10)));
            }
            if (index < 0) [weak.widgets addObject:next];
            else weak.widgets[index] = next;
            [weak save];
        }]];
    if (index >= 0) {
        [ac addAction:[UIAlertAction actionWithTitle:@"サイズを変える"
            style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSMutableDictionary *next = [w mutableCopy];
                NSArray *sizes = @[@"", @"wide", @"tall", @"wide tall"];
                NSUInteger at = [sizes indexOfObject:w[@"size"] ?: @""];
                next[@"size"] = sizes[(at + 1) % sizes.count];
                weak.widgets[index] = next;
                [weak save];
            }]];
    }
    [ac addAction:[UIAlertAction actionWithTitle:@"キャンセル"
        style:UIAlertActionStyleCancel handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

- (void)tableView:(UITableView *)tableView
    didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if (indexPath.section == 0) {
        if (indexPath.row == 0) {
            UIImagePickerController *picker =
                [[UIImagePickerController alloc] init];
            picker.sourceType = UIImagePickerControllerSourceTypePhotoLibrary;
            picker.delegate = self;
            [self presentViewController:picker animated:YES completion:nil];
        } else if (indexPath.row == 5) {
            [[NSFileManager defaultManager]
                removeItemAtPath:BCPhotoThemePath() error:nil];
            [[NSUserDefaults standardUserDefaults] setBool:NO
                forKey:@"baccus.theme.photo.enabled"];
            BCApplyThemeToVC(self);
            [BCSharedOverlay() applyPhotoTheme];
            [self.tableView reloadData];
        }
        return;
    }
    if (indexPath.section == 1) {
        if (!self.widgets.count) return;
        [self editWidget:self.widgets[indexPath.row] atIndex:indexPath.row];
        return;
    }
    NSDictionary *w = nil;
    if (indexPath.row == 0) {
        w = @{@"type": @"site", @"title": @"サイト",
              @"url": @"https://", @"size": @""};
    } else if (indexPath.row == 1) {
        w = @{@"type": @"rss", @"title": @"RSS",
              @"feed": @"https://", @"size": @"wide", @"count": @10};
    } else {
        w = @{@"type": @"news", @"title": @"ニュース",
              @"feed": @"https://www3.nhk.or.jp/rss/news/cat0.xml",
              @"size": @"wide", @"count": @10};
    }
    [self editWidget:w atIndex:-1];
}

@end

@interface BCSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) BCBrowserVC *browser;
@end

static BOOL BCSceneConnected = NO;

@interface BCAppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation BCAppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    BCStartupLog([NSString stringWithFormat:
        @"app didFinishLaunching options=%@ state=%ld %@",
        launchOptions.allKeys, (long)application.applicationState,
        BCMonitorSummary()]);
    return YES;
}

- (void)applicationWillTerminate:(UIApplication *)application {
    BCStartupLog(@"app willTerminate");
    BCStartupMarkReady();
}

- (void)applicationDidReceiveMemoryWarning:(UIApplication *)application {
    BCStartupLog([NSString stringWithFormat:
        @"app memoryWarning %@", BCMonitorSummary()]);
}

- (UISceneConfiguration *)application:(UIApplication *)application
    configurationForConnectingSceneSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)options {
    BCStartupLog(@"app configurationForConnectingSceneSession");
    UISceneConfiguration *config = [[UISceneConfiguration alloc]
        initWithName:@"Default Configuration" sessionRole:session.role];
    config.delegateClass = [BCSceneDelegate class];
    return config;
}

@end

@implementation BCSceneDelegate

- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)connectionOptions {
    BCSceneConnected = YES;
    BCReinstallCrashLog();
    BCStartupLog([NSString stringWithFormat:
        @"scene willConnect mode=%ld role=%@ urlContexts=%lu "
        @"activities=%lu %@",
        (long)BCStartupModeCurrent(), session.role,
        (unsigned long)connectionOptions.URLContexts.count,
        (unsigned long)connectionOptions.userActivities.count,
        BCMonitorSummary()]);
    BCRegisterDefaults();
    BCStartupLog(@"scene defaults registered");
    BCPrepareGeckoProfile();
    BCStartupLog(@"scene profile prepared");
    UIWindowScene *windowScene = (UIWindowScene *)scene;
    self.window = [[UIWindow alloc] initWithWindowScene:windowScene];
    self.window.backgroundColor = [UIColor whiteColor];
    BCStartupLog([NSString stringWithFormat:
        @"scene window created bounds=%@",
        NSStringFromCGRect(self.window.bounds)]);
    BCStartupLog(@"scene browser create enter");
    self.browser = [[BCBrowserVC alloc] init];
    BCStartupLog(@"scene browser created");
    self.window.rootViewController = self.browser;
    BCStartupLog(@"scene browser root set");
    [self.window makeKeyAndVisible];
    BCStartupLog(@"scene makeKeyAndVisible done");
    BCStartupLog(@"scene willConnect done");
    for (UIOpenURLContext *context in connectionOptions.URLContexts)
        [self handleURL:context.URL];
    for (NSUserActivity *activity in connectionOptions.userActivities) {
        if (activity.webpageURL) [self handleURL:activity.webpageURL];
    }
}

- (void)scene:(UIScene *)scene
    openURLContexts:(NSSet<UIOpenURLContext *> *)URLContexts {
    for (UIOpenURLContext *context in URLContexts)
        [self handleURL:context.URL];
}

- (void)scene:(UIScene *)scene
    continueUserActivity:(NSUserActivity *)userActivity {
    if (userActivity.webpageURL) [self handleURL:userActivity.webpageURL];
}

- (void)sceneDidBecomeActive:(UIScene *)scene {
    BCStartupLog([NSString stringWithFormat:
        @"scene didBecomeActive %@", BCMonitorSummary()]);
}

- (void)sceneWillResignActive:(UIScene *)scene {
    BCStartupLog(@"scene willResignActive");
}

- (void)sceneWillEnterForeground:(UIScene *)scene {
    BCStartupLog(@"scene willEnterForeground");
}

- (void)sceneDidEnterBackground:(UIScene *)scene {
    BCStartupLog([NSString stringWithFormat:
        @"scene didEnterBackground %@", BCMonitorSummary()]);
    if (BCStartupModeCurrent() == BCStartupModeNormal)
        BCStartupMarkReady();
}

- (void)sceneDidDisconnect:(UIScene *)scene {
    BCStartupLog(@"scene didDisconnect");
    if ([BCFeatureValue(BCFeatureForKey(@"clearOnExit")) boolValue])
        BCClearWebsiteData(YES, nil);
}

- (void)handleURL:(NSURL *)url {
    NSString *s = url.absoluteString;
    if ([s hasPrefix:@"baccus://open?url="]) {
        NSString *inner = [[s substringFromIndex:@"baccus://open?url=".length]
            stringByRemovingPercentEncoding];
        if (inner.length)
            [self.browser openURLString:inner inNewTab:YES private:NO];
    } else if ([s hasPrefix:@"http://"] || [s hasPrefix:@"https://"]) {
        [self.browser openURLString:s inNewTab:YES private:NO];
    } else if ([url isFileURL]) {
        NSString *ext = url.pathExtension.lowercaseString;
        if ([ext isEqualToString:@"xpi"] || [ext isEqualToString:@"crx"]
            || [ext isEqualToString:@"zip"]
            || [ext isEqualToString:@"baccus-ext"]
            || [ext isEqualToString:@"nex"]) {
            NSString *dir = BCDocumentsDir(@"BaccusExtensions");
            NSString *dest = BCUniquePath(dir, url.lastPathComponent);
            BOOL scoped = [url startAccessingSecurityScopedResource];
            BOOL copied = [[NSFileManager defaultManager]
                copyItemAtPath:url.path toPath:dest error:nil];
            if (scoped) [url stopAccessingSecurityScopedResource];
            if (copied)
                [BCSharedOverlay() installExtensionFile:dest];
        } else {
            [self.browser openURLString:s inNewTab:YES private:NO];
        }
    }
}

@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        BCInstallCrashLog();
        NSMutableString *args = [NSMutableString string];
        for (int i = 0; i < argc; i++)
            [args appendFormat:@"%s%s", i ? " " : "", argv[i] ?: ""];
        BCStartupLog([NSString stringWithFormat:
            @"main enter argc=%d argv=%@ bundle=%@ log=%@", argc, args,
            [[NSBundle mainBundle] bundlePath],
            BCStartupLogFilePath() ?: @""]);
        BCStartupMode mode = BCStartupPrepare();
        BCStartupLog([NSString stringWithFormat:
            @"main startup mode=%ld", (long)mode]);
        BCRegisterDefaults();
        BCStartupLog(@"main defaults registered");
        BCResolveJit();
        BCPrepareGeckoProfile();
        BOOL jitOff = BCJitOff();
        NSUserDefaults *jitDefaults = [NSUserDefaults standardUserDefaults];
        BCStartupLog([NSString stringWithFormat:
            @"profile prepared jitOff=%d disable_jit=%d "
            @"main_process_disable_jit=%d other_processes_disable_jit=%d "
            @"method=%@ execProbe=%@ fallback=%d cs=%@",
            jitOff, jitOff, jitOff, jitOff,
            [jitDefaults stringForKey:@"baccus.jit.method"] ?: @"",
            [jitDefaults stringForKey:@"baccus.jit.execProbe"] ?: @"",
            [jitDefaults boolForKey:@"baccus.jit.fallback"],
            BCCodeSignFlags()]);
        if (mode == BCStartupModeGeckoDisabled) {
            BCStartupLog(@"main shell only gecko disabled");
            return UIApplicationMain(argc, argv, nil, @"BCAppDelegate");
        }
        int result = BCGeckoMain(argc, argv);
        if (!BCSceneConnected) {
            BCStartupLog([NSString stringWithFormat:
                @"Gecko main returned %d before scene, shell fallback",
                result]);
            BCStartupForceGeckoDisabled(
                @"Geckoを起動できませんでした。画面だけ表示しています。");
            return UIApplicationMain(argc, argv, nil, @"BCAppDelegate");
        }
        return result;
    }
}
