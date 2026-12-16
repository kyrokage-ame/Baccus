#import "../../platform/ios/gecko/BCGecko.h"
#import "include/BCIsimCompat.h"
#import <objc/runtime.h>
#include <unistd.h>

void sys_icache_invalidate(void *start, size_t len) {
    (void)start;
    (void)len;
}

@implementation NSURL (BCIsimCompat)
- (NSString *)password {
    return [NSURLComponents componentsWithURL:self
        resolvingAgainstBaseURL:NO].password;
}
@end

@interface BCIsimCompatLoader : NSObject
@end
@implementation BCIsimCompatLoader
+ (void)load {
    Class cls = NSClassFromString(@"NSURLSessionConfiguration");
    if (!cls) return;
    IMP getter = imp_implementationWithBlock(^NSDictionary *(id self) {
        return objc_getAssociatedObject(self,
            @selector(connectionProxyDictionary));
    });
    IMP setter = imp_implementationWithBlock(
        ^(id self, NSDictionary *value) {
            objc_setAssociatedObject(self,
                @selector(connectionProxyDictionary), value,
                OBJC_ASSOCIATION_COPY_NONATOMIC);
        });
    class_addMethod(cls, @selector(connectionProxyDictionary), getter,
        "@@:");
    class_addMethod(cls, @selector(setConnectionProxyDictionary:), setter,
        "v@:@");
}
@end

@implementation UINavigationBar (BCIsimCompat)
- (UIImage *)shadowImage {
    return objc_getAssociatedObject(self, _cmd);
}
- (void)setShadowImage:(UIImage *)value {
    objc_setAssociatedObject(self, @selector(shadowImage), value,
        OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}
@end

@implementation NSDate (BCIsimCompat)
+ (NSTimeInterval)timeIntervalSinceReferenceDate {
    return [[NSDate date] timeIntervalSinceReferenceDate];
}
@end

@implementation NSBundle (BCIsimCompat)
- (NSString *)pathForResource:(NSString *)name ofType:(NSString *)ext
    inDirectory:(NSString *)subpath {
    NSString *file = ext.length
        ? [name stringByAppendingPathExtension:ext] : name;
    NSString *path = self.bundlePath;
    if (subpath.length) path = [path stringByAppendingPathComponent:subpath];
    path = [path stringByAppendingPathComponent:file];
    return [[NSFileManager defaultManager] fileExistsAtPath:path]
        ? path : nil;
}
@end

@implementation AVSpeechSynthesizer
- (BOOL)isSpeaking { return NO; }
- (BOOL)isPaused { return NO; }
- (void)speakUtterance:(AVSpeechUtterance *)utterance { (void)utterance; }
- (BOOL)stopSpeakingAtBoundary:(NSInteger)boundary {
    (void)boundary;
    return YES;
}
- (BOOL)pauseSpeakingAtBoundary:(NSInteger)boundary {
    (void)boundary;
    return YES;
}
- (BOOL)continueSpeaking { return YES; }
@end

@implementation AVSpeechUtterance
+ (instancetype)speechUtteranceWithString:(NSString *)string {
    return [[self alloc] initWithString:string];
}
- (instancetype)initWithString:(NSString *)string {
    if ((self = [super init])) _speechString = [string copy];
    return self;
}
@end

@implementation AVSpeechSynthesisVoice
+ (instancetype)voiceWithLanguage:(NSString *)language {
    AVSpeechSynthesisVoice *voice = [[self alloc] init];
    voice->_language = [language copy];
    return voice;
}
+ (NSArray *)speechVoices { return @[]; }
- (NSString *)identifier { return self.language ?: @""; }
@end

static unsigned long long BCStubSeq = 0;
static NSDate *BCStubStart = nil;

NSString *BCAppContainerDir(void) { return NSHomeDirectory(); }
NSString *BCAppDocumentsDir(void) {
    NSString *dir = [NSHomeDirectory()
        stringByAppendingPathComponent:@"Documents"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}
NSString *BCAppSupportDir(void) {
    NSString *dir = [NSHomeDirectory()
        stringByAppendingPathComponent:@"Library/Application Support"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}
NSString *BCStartupLogFilePath(void) {
    return [BCAppDocumentsDir()
        stringByAppendingPathComponent:@"baccus-startup.txt"];
}
void BCStartupLog(NSString *message) {
    if (!BCStubStart) BCStubStart = [NSDate date];
    unsigned long long seq = ++BCStubSeq;
    long long ms = (long long)([[NSDate date]
        timeIntervalSinceDate:BCStubStart] * 1000);
    NSString *line = [NSString stringWithFormat:
        @"+%lldms seq=%llu pid=%d main=%d %@\n", ms, seq, (int)getpid(),
        [NSThread isMainThread] ? 1 : 0, message ?: @""];
    NSLog(@"%@", line);
    NSFileHandle *handle = [NSFileHandle fileHandleForWritingAtPath:
        BCStartupLogFilePath()];
    if (!handle) {
        [[NSFileManager defaultManager]
            createFileAtPath:BCStartupLogFilePath() contents:nil
            attributes:nil];
        handle = [NSFileHandle fileHandleForWritingAtPath:
            BCStartupLogFilePath()];
    }
    [handle seekToEndOfFile];
    [handle writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
    [handle closeFile];
}
NSString *BCLogReport(void) {
    return [NSString stringWithContentsOfFile:BCStartupLogFilePath()
        encoding:NSUTF8StringEncoding error:nil] ?: @"";
}
void BCInstallCrashLog(void) {
    if (!BCStubStart) BCStubStart = [NSDate date];
    BCStartupLog(@"=== launch stub ===");
}
void BCReinstallCrashLog(void) {}
NSString *BCMonitorSummary(void) { return @"stub"; }
void BCNoteFrame(void) { BCStartupLog(@"first frame rendered"); }
void BCNoteChildPID(int pid, NSString *processType) {
    (void)pid;
    (void)processType;
}
BCStartupMode BCStartupPrepare(void) { return BCStartupModeNormal; }
BCStartupMode BCStartupModeCurrent(void) { return BCStartupModeNormal; }
NSString *BCStartupModeReason(void) { return @""; }
BOOL BCGeckoDisabled(void) { return NO; }
BOOL BCStartupSessionHeld(void) { return NO; }
void BCStartupAllowSessionOpen(void) {}
void BCStartupMarkStage(NSString *stage) {
    BCStartupLog([NSString stringWithFormat:@"startup stage=%@", stage]);
}
void BCStartupMarkReady(void) { BCStartupMarkStage(@"ready"); }
void BCStartupClearGuard(void) {}
void BCStartupForceGeckoDisabled(NSString *reason) {
    BCStartupLog([NSString stringWithFormat:
        @"startup forced gecko disabled %@", reason ?: @""]);
}
NSString *const BCGeckoFailureNotification = @"baccus.gecko.failure";
void BCGeckoNotifyFailure(NSString *reason) {
    BCStartupLog([NSString stringWithFormat:
        @"gecko failure notify reason=%@", reason ?: @""]);
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter]
            postNotificationName:BCGeckoFailureNotification object:nil
            userInfo:@{@"reason": reason ?: @""}];
    });
}
void *BCGeckoXPCConnectionFromNSXPC(NSXPCConnection *connection) {
    (void)connection;
    return NULL;
}
void BCGeckoChildMain(BCXpcConnection connection,
                      id<GeckoProcessExtension> process) {
    (void)connection;
    (void)process;
}
void BCGeckoSetDefaultPrefs(NSDictionary<NSString *, id> *prefs) {
    BCStartupLog([NSString stringWithFormat:
        @"SetDefaultPrefs count=%lu", (unsigned long)prefs.count]);
}
void BCGeckoKillContentProcesses(void) {}
NSString *BCGeckoProfileDirectory(void) {
    return [BCAppSupportDir() stringByAppendingPathComponent:@"Baccus"];
}

@interface BCGeckoDispatcher ()
@property (nonatomic, strong) NSMutableDictionary *listeners;
@property (nonatomic) BOOL activated;
@property (nonatomic, copy) void (^onActivated)(void);
@end

@implementation BCGeckoDispatcher
- (instancetype)init {
    if ((self = [super init])) _listeners = [NSMutableDictionary dictionary];
    return self;
}
- (void)addListenerForType:(NSString *)type
                   handler:(BCGeckoEventHandler)handler {
    NSMutableArray *list = self.listeners[type];
    if (!list) {
        list = [NSMutableArray array];
        self.listeners[type] = list;
    }
    [list addObject:[handler copy]];
}
- (void)attach:(id<GeckoEventDispatcher>)gecko {
    BCStartupLog([NSString stringWithFormat:
        @"dispatcher attach gecko=%@", gecko ? @"yes" : @"no"]);
}
- (void)deliverType:(NSString *)type message:(id)message
           callback:(id<EventCallback>)callback {
    BCStartupLog([NSString stringWithFormat:
        @"dispatch->swift type=%@ callback=%d", type, callback != nil]);
    BOOL handled = NO;
    for (BCGeckoEventHandler handler in self.listeners[type] ?: @[]) {
        if (handler(type, message, callback)) handled = YES;
    }
    if (!handled && self.wildcardHandler)
        self.wildcardHandler(type, message, callback);
}
- (void)dispatchToSwift:(NSString *)type message:(id)message
               callback:(id<EventCallback>)callback {
    [self deliverType:type message:message callback:callback];
}
- (BOOL)hasListener:(NSString *)type {
    return [self.listeners[type] count] > 0 || self.wildcardHandler != nil;
}
- (void)activate {
    if (self.activated) return;
    self.activated = YES;
    BCStartupLog(@"dispatcher activate gecko=yes queued=0");
    if (self.onActivated) self.onActivated();
}
- (void)dispatchType:(NSString *)type message:(id)message {
    [self dispatchType:type message:message callback:nil];
}
- (void)dispatchType:(NSString *)type message:(id)message
            callback:(id<EventCallback>)callback {
    (void)message;
    (void)callback;
    BCStartupLog([NSString stringWithFormat:
        @"dispatch type=%@ handlers=0 queued=%d gecko=1", type,
        self.activated ? 0 : 1]);
}
@end

@interface BCGeckoRuntime ()
@property (nonatomic, strong) BCGeckoDispatcher *runtimeDispatcherObject;
@property (nonatomic, strong) NSMutableDictionary *named;
@end

@implementation BCGeckoRuntime
+ (instancetype)sharedRuntime {
    static BCGeckoRuntime *runtime;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ runtime = [[BCGeckoRuntime alloc] init]; });
    return runtime;
}
- (instancetype)init {
    if ((self = [super init])) {
        _runtimeDispatcherObject = [[BCGeckoDispatcher alloc] init];
        _named = [NSMutableDictionary dictionary];
    }
    return self;
}
- (id<SwiftEventDispatcher>)runtimeDispatcher {
    return self.runtimeDispatcherObject;
}
- (BCGeckoDispatcher *)dispatcherNamed:(NSString *)name {
    BCGeckoDispatcher *dispatcher = self.named[name];
    if (!dispatcher) {
        dispatcher = [[BCGeckoDispatcher alloc] init];
        self.named[name] = dispatcher;
    }
    return dispatcher;
}
- (id<SwiftEventDispatcher>)dispatcherByName:(const char *)name {
    return [self dispatcherNamed:[NSString stringWithUTF8String:name]];
}
@end

@interface BCGeckoSession ()
@property (nonatomic, strong) BCGeckoDispatcher *dispatcher;
@property (nonatomic, copy) NSString *sessionId;
@property (nonatomic, strong) UIView *stubView;
@property (nonatomic) BOOL privateMode;
@property (nonatomic) BOOL openState;
@end

@implementation BCGeckoSession
- (instancetype)initWithPrivateMode:(BOOL)privateMode {
    if ((self = [super init])) {
        _privateMode = privateMode;
        _dispatcher = [[BCGeckoDispatcher alloc] init];
        _sessionId = [[NSUUID UUID].UUIDString
            stringByReplacingOccurrencesOfString:@"-" withString:@""];
        __weak BCGeckoSession *weak = self;
        _dispatcher.wildcardHandler = ^BOOL(NSString *type, id message,
                                            id<EventCallback> callback) {
            BCGeckoEventHandler handler = weak.eventHandler;
            if (handler && handler(type, message, callback)) return YES;
            if (callback) [callback sendSuccess:nil];
            return YES;
        };
        _dispatcher.onActivated = ^{
            if (weak.onActivated) weak.onActivated();
        };
    }
    return self;
}
- (BOOL)isOpen { return self.openState; }
- (BOOL)isActivated { return self.dispatcher.activated; }
- (UIView *)view { return self.stubView; }
- (BOOL)open {
    BCStartupLog([NSString stringWithFormat:
        @"session open enter id=%@ alreadyOpen=%d private=%d mode=0",
        [self.sessionId substringToIndex:8], self.openState,
        self.privateMode]);
    if (self.openState) return YES;
    BCStartupLog(@"GeckoViewOpenWindow enter");
    UILabel *label = [[UILabel alloc] initWithFrame:CGRectZero];
    label.text = @"Baccus stub page";
    label.textAlignment = NSTextAlignmentCenter;
    label.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleHeight;
    self.stubView = [[UIView alloc] initWithFrame:CGRectZero];
    self.stubView.backgroundColor = [UIColor whiteColor];
    [self.stubView addSubview:label];
    self.openState = YES;
    BCStartupLog([NSString stringWithFormat:
        @"GeckoViewOpenWindow returned ms=0 window=yes view=yes "
        @"viewClass=%@ frame=%@",
        NSStringFromClass(self.stubView.class),
        NSStringFromCGRect(self.stubView.frame)]);
    dispatch_async(dispatch_get_main_queue(), ^{
        [self.dispatcher activate];
    });
    return YES;
}
- (void)close {
    BCStartupLog(@"session close enter");
    self.openState = NO;
    BCStartupLog(@"session close done");
}
- (void)dispatchType:(NSString *)type message:(id)message {
    [self.dispatcher dispatchType:type message:message];
}
- (void)dispatchType:(NSString *)type message:(id)message
            callback:(id<EventCallback>)callback {
    [self.dispatcher dispatchType:type message:message callback:callback];
}
- (void)loadURI:(NSString *)uri {
    BCStartupLog([NSString stringWithFormat:@"loadURI %@", uri ?: @""]);
    [self dispatchType:@"GeckoView:LoadUri"
               message:@{@"uri": uri ?: @"about:blank"}];
    NSString *url = uri ?: @"about:blank";
    if ([url hasPrefix:@"javascript:"]) return;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
        (int64_t)(0.2 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [self.dispatcher deliverType:@"GeckoView:PageStart"
            message:@{@"uri": url} callback:nil];
        [self.dispatcher deliverType:@"GeckoView:LocationChange"
            message:@{@"uri": url, @"canGoBack": @NO,
                      @"canGoForward": @NO} callback:nil];
        [self.dispatcher deliverType:@"GeckoView:PageTitleChanged"
            message:@{@"title": @"Baccus"} callback:nil];
        [self.dispatcher deliverType:@"GeckoView:ProgressChanged"
            message:@{@"progress": @100} callback:nil];
        [self.dispatcher deliverType:@"GeckoView:PageStop"
            message:@{@"uri": url} callback:nil];
    });
}
- (void)reload { [self dispatchType:@"GeckoView:Reload" message:nil]; }
- (void)stop { [self dispatchType:@"GeckoView:Stop" message:nil]; }
- (void)goBack { [self dispatchType:@"GeckoView:GoBack" message:nil]; }
- (void)goForward { [self dispatchType:@"GeckoView:GoForward" message:nil]; }
- (void)setActive:(BOOL)active {
    BCStartupLog([NSString stringWithFormat:
        @"session setActive=%d open=%d", active, self.isOpen]);
    [self dispatchType:@"GeckoView:SetActive"
               message:@{@"active": @(active)}];
}
@end

int BCGeckoMain(int argc, char *argv[]) {
    BCInstallCrashLog();
    BCStartupLog(@"BCGeckoMain enter stub");
    return UIApplicationMain(argc, argv, nil, @"BCAppDelegate");
}
