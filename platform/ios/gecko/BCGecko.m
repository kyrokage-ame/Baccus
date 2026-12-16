#import "BCGecko.h"
#import <dlfcn.h>
#import <spawn.h>
#import <sys/wait.h>
#import <unistd.h>
#import <stdlib.h>
#import <signal.h>
#import <fcntl.h>
#import <string.h>
#import <execinfo.h>
#import <mach/mach.h>

extern char **environ;

typedef int (*BCMainProcessInitFn)(int, char **, id);
typedef void (*BCChildProcessInitFn)(void *, id, id);
typedef id (*BCOpenWindowFn)(NSString *, id, NSDictionary *, BOOL);
typedef void (*BCVoidFn)(void);
typedef void (*BCReportJITFn)(int, BOOL, uint64_t, uint64_t);

static NSString *BCHostDocumentsDir(void) {
    NSString *base = @"/var/mobile/Containers/Data/Application";
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *name in [fm contentsOfDirectoryAtPath:base error:nil]) {
        NSString *dir = [base stringByAppendingPathComponent:name];
        NSString *meta = [dir stringByAppendingPathComponent:
            @".com.apple.mobile_container_manager.metadata.plist"];
        NSDictionary *info = [NSDictionary dictionaryWithContentsOfFile:meta];
        if ([info[@"MCMMetadataIdentifier"]
                isEqualToString:@"app.kyrokage-ame.baccus"])
            return [dir stringByAppendingPathComponent:@"Documents"];
    }
    return nil;
}

static NSString *BCStartupLogPath(void) {
    const char *env = getenv("MOZ_BACCUS_STARTUP_LOG");
    if (env && env[0]) return [NSString stringWithUTF8String:env];
    static NSString *cached;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *bundle = [[NSBundle mainBundle] bundlePath];
        NSString *dir = nil;
        if ([bundle.pathExtension isEqualToString:@"appex"])
            dir = BCHostDocumentsDir();
        if (!dir.length) {
            NSArray<NSString *> *dirs = NSSearchPathForDirectoriesInDomains(
                NSDocumentDirectory, NSUserDomainMask, YES);
            dir = dirs.firstObject;
        }
        if (dir.length)
            cached = [dir stringByAppendingPathComponent:
                @"baccus-startup.log"];
    });
    return cached;
}

NSString *BCStartupLogFilePath(void) {
    return BCStartupLogPath();
}

static uint64_t BCMemoryFootprint(void) {
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    kern_return_t result = task_info(mach_task_self(), TASK_VM_INFO,
        (task_info_t)&info, &count);
    if (result != KERN_SUCCESS) return 0;
    return info.phys_footprint;
}

static void BCSignalHandler(int signalNumber, siginfo_t *info, void *context) {
    const char *env = getenv("MOZ_BACCUS_STARTUP_LOG");
    if (env && env[0]) {
        int fd = open(env, O_WRONLY | O_CREAT | O_APPEND, 0644);
        if (fd >= 0) {
            char buffer[192];
            int length = snprintf(buffer, sizeof(buffer),
                "signal %d code=%d addr=%p pid=%d mem=%lluMB\n",
                signalNumber, info ? info->si_code : 0,
                info ? info->si_addr : NULL, (int)getpid(),
                (unsigned long long)(BCMemoryFootprint() / 1048576));
            if (length > 0) write(fd, buffer, (size_t)length);
            void *frames[64];
            int frameCount = backtrace(frames, 64);
            if (frameCount > 0)
                backtrace_symbols_fd(frames, frameCount, fd);
            fsync(fd);
            close(fd);
        }
    }
    signal(signalNumber, SIG_DFL);
    raise(signalNumber);
}

void BCStartupLog(NSString *message);

static void BCExceptionHandler(NSException *exception) {
    BCStartupLog([NSString stringWithFormat:
        @"uncaught exception %@ %@\n%@",
        exception.name, exception.reason,
        [exception.callStackSymbols componentsJoinedByString:@"\n"]]);
}

void BCReinstallCrashLog(void) {
    NSString *path = BCStartupLogPath();
    if (path.length)
        setenv("MOZ_BACCUS_STARTUP_LOG",
            path.fileSystemRepresentation, 1);
    NSSetUncaughtExceptionHandler(BCExceptionHandler);
    int signals[] = {SIGABRT, SIGBUS, SIGFPE, SIGILL, SIGSEGV, SIGSYS,
        SIGTRAP};
    struct sigaction action;
    memset(&action, 0, sizeof(action));
    action.sa_sigaction = BCSignalHandler;
    action.sa_flags = SA_SIGINFO;
    sigemptyset(&action.sa_mask);
    for (NSUInteger i = 0; i < sizeof(signals) / sizeof(signals[0]); i++)
        sigaction(signals[i], &action, NULL);
}

void BCInstallCrashLog(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        BCReinstallCrashLog();
    });
}

void BCStartupLog(NSString *message) {
    static NSLock *lock;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ lock = [[NSLock alloc] init]; });
    NSString *line = [NSString stringWithFormat:
        @"%@ pid=%d mem=%lluMB %@\n", [NSDate date], (int)getpid(),
        (unsigned long long)(BCMemoryFootprint() / 1048576),
        message ?: @""];
    NSLog(@"Baccus %@", message);
    NSString *path = BCStartupLogPath();
    if (!path.length) return;
    [lock lock];
    [[NSFileManager defaultManager]
        createDirectoryAtPath:path.stringByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:nil error:nil];
    int fd = open(path.fileSystemRepresentation,
        O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd >= 0) {
        NSData *data = [line dataUsingEncoding:NSUTF8StringEncoding];
        write(fd, data.bytes, data.length);
        fsync(fd);
        close(fd);
    }
    [lock unlock];
}

static NSString *BCAppBundlePath(void) {
    NSString *bundle = [[NSBundle mainBundle] bundlePath];
    if ([bundle.pathExtension isEqualToString:@"appex"]) {
        return [[bundle stringByDeletingLastPathComponent]
            stringByDeletingLastPathComponent];
    }
    return bundle;
}

static void *BCXULHandle(void) {
    static void *handle;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *path = [BCAppBundlePath()
            stringByAppendingPathComponent:@"Frameworks/XUL"];
        BCStartupLog([NSString stringWithFormat:@"dlopen %@", path]);
        handle = dlopen(path.fileSystemRepresentation, RTLD_NOW | RTLD_GLOBAL);
        if (!handle) {
            const char *error = dlerror();
            BCStartupLog([NSString stringWithFormat:
                @"dlopen failed: %s", error ?: "unknown"]);
        } else {
            BCStartupLog(@"dlopen ok");
        }
    });
    return handle;
}

static void *BCSymbol(const char *name) {
    void *handle = BCXULHandle();
    void *sym = handle ? dlsym(handle, name) : NULL;
    if (!sym) NSLog(@"Baccus Gecko symbol missing: %s", name);
    return sym;
}

NSString *BCDiagDlopenCheck(void) {
    BCInstallCrashLog();
    BCStartupLog(@"DIAG dlopen check enter");
    void *handle = BCXULHandle();
    if (!handle) {
        BCStartupLog(@"DIAG dlopen check failed");
        return @"1: dlopen失敗";
    }
    const char *names[] = {"MainProcessInit", "ChildProcessInit",
        "GeckoViewOpenWindow", "XPCConnectionFromNSXPC",
        "ReportJITStatusForChild", "KillContentProcesses"};
    NSMutableString *result = [NSMutableString stringWithString:@"1: dlopen ok"];
    for (NSUInteger i = 0; i < sizeof(names) / sizeof(names[0]); i++) {
        void *sym = dlsym(handle, names[i]);
        BCStartupLog([NSString stringWithFormat:@"DIAG symbol %s %@",
            names[i], sym ? @"ok" : @"missing"]);
        [result appendFormat:@"\n%s: %@", names[i],
            sym ? @"ok" : @"missing"];
    }
    BCStartupLog(@"DIAG dlopen check done");
    return result;
}

static NSString *BCContainerPath(void) {
    return NSHomeDirectory();
}

NSString *BCGeckoProfileDirectory(void) {
    return [BCContainerPath()
        stringByAppendingPathComponent:@"Library/Application Support/Baccus"];
}

static void BCPrepareEnvironment(void) {
    NSFileManager *fm = [NSFileManager defaultManager];
    const char *envAppData = getenv("MOZ_APP_DATA");
    const char *envLocalData = getenv("MOZ_LOCAL_APP_DATA");
    const char *envTmp = getenv("TMPDIR");
    NSString *appData = envAppData && envAppData[0]
        ? [NSString stringWithUTF8String:envAppData]
        : BCGeckoProfileDirectory();
    NSString *localData = envLocalData && envLocalData[0]
        ? [NSString stringWithUTF8String:envLocalData]
        : [BCContainerPath()
            stringByAppendingPathComponent:@"Library/Caches/Baccus"];
    NSString *tmp = envTmp && envTmp[0]
        ? [NSString stringWithUTF8String:envTmp]
        : [BCContainerPath() stringByAppendingPathComponent:@"tmp"];
    NSString *profile = [appData stringByAppendingPathComponent:@"Profile"];
    for (NSString *dir in @[appData, localData, tmp, profile]) {
        [fm createDirectoryAtPath:dir
            withIntermediateDirectories:YES attributes:nil error:nil];
    }
    NSString *profilesIni =
        [appData stringByAppendingPathComponent:@"profiles.ini"];
    if (![fm fileExistsAtPath:profilesIni]) {
        [@"[Profile0]\nName=default\nIsRelative=1\nPath=Profile\n"
            @"Default=1\n\n[General]\nStartWithLastProfile=1\nVersion=2\n"
            writeToFile:profilesIni atomically:YES
            encoding:NSUTF8StringEncoding error:nil];
    }
    setenv("MOZ_APP_DATA", appData.fileSystemRepresentation, 0);
    setenv("MOZ_LOCAL_APP_DATA", localData.fileSystemRepresentation, 0);
    if (!getenv("HOME") || !getenv("HOME")[0])
        setenv("HOME", BCContainerPath().fileSystemRepresentation, 1);
    setenv("TMPDIR", tmp.fileSystemRepresentation, 0);
    setenv("MOZ_DISABLE_CRASHREPORTER", "1", 0);
    setenv("MOZ_CRASHREPORTER_DISABLE", "1", 0);
}

@interface BCGeckoDispatcher ()
@property (nonatomic, strong) id<GeckoEventDispatcher> gecko;
@property (nonatomic, strong) NSMutableArray *queue;
@property (nonatomic, strong) NSMutableDictionary *listeners;
@end

@implementation BCGeckoDispatcher

- (instancetype)init {
    self = [super init];
    if (self) {
        _queue = [NSMutableArray array];
        _listeners = [NSMutableDictionary dictionary];
    }
    return self;
}

- (void)addListenerForType:(NSString *)type handler:(BCGeckoEventHandler)handler {
    @synchronized (self) {
        NSMutableArray *list = self.listeners[type];
        if (!list) {
            list = [NSMutableArray array];
            self.listeners[type] = list;
        }
        [list addObject:[handler copy]];
    }
}

- (NSArray *)handlersForType:(NSString *)type {
    @synchronized (self) {
        return [self.listeners[type] copy];
    }
}

- (void)deliverType:(NSString *)type
            message:(id)message
           callback:(id<EventCallback>)callback {
    NSArray *handlers = [self handlersForType:type];
    BCGeckoEventHandler wildcard = self.wildcardHandler;
    void (^run)(void) = ^{
        BOOL handled = NO;
        for (BCGeckoEventHandler handler in handlers) {
            if (handler(type, message, callback)) handled = YES;
        }
        if (!handled && wildcard) wildcard(type, message, callback);
    };
    if ([NSThread isMainThread]) run();
    else dispatch_async(dispatch_get_main_queue(), run);
}

- (void)attach:(id<GeckoEventDispatcher>)gecko {
    self.gecko = gecko;
}

- (void)dispatchToSwift:(NSString *)type
                message:(id)message
               callback:(id<EventCallback>)callback {
    [self deliverType:type message:message callback:callback];
}

- (BOOL)hasListener:(NSString *)type {
    return [self handlersForType:type].count > 0 || self.wildcardHandler != nil;
}

- (void)activate {
    BCStartupLog([NSString stringWithFormat:
        @"dispatcher activate gecko=%@ queued=%lu",
        self.gecko ? @"yes" : @"no",
        (unsigned long)self.queue.count]);
    if (!self.gecko) return;
    NSArray *pending;
    @synchronized (self) {
        pending = self.queue;
        self.queue = nil;
    }
    for (NSDictionary *item in pending) {
        id callback = item[@"callback"];
        [self.gecko dispatchToGecko:item[@"type"]
                            message:item[@"message"] == [NSNull null] ? nil : item[@"message"]
                           callback:callback == [NSNull null] ? nil : callback];
    }
}

- (void)dispatchType:(NSString *)type message:(id)message {
    [self dispatchType:type message:message callback:nil];
}

- (void)dispatchType:(NSString *)type
             message:(id)message
            callback:(id<EventCallback>)callback {
    NSArray *handlers = [self handlersForType:type];
    if (handlers.count > 0) {
        [self deliverType:type message:message callback:callback];
        return;
    }
    @synchronized (self) {
        if (self.queue) {
            [self.queue addObject:@{
                @"type": type,
                @"message": message ?: [NSNull null],
                @"callback": (id)callback ?: [NSNull null],
            }];
            return;
        }
    }
    [self.gecko dispatchToGecko:type message:message callback:callback];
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
    dispatch_once(&once, ^{
        runtime = [[BCGeckoRuntime alloc] init];
    });
    return runtime;
}

- (instancetype)init {
    self = [super init];
    if (self) {
        _runtimeDispatcherObject = [[BCGeckoDispatcher alloc] init];
        _named = [NSMutableDictionary dictionary];
    }
    return self;
}

- (id<SwiftEventDispatcher>)runtimeDispatcher {
    return self.runtimeDispatcherObject;
}

- (BCGeckoDispatcher *)dispatcherNamed:(NSString *)name {
    @synchronized (self) {
        BCGeckoDispatcher *dispatcher = self.named[name];
        if (!dispatcher) {
            dispatcher = [[BCGeckoDispatcher alloc] init];
            self.named[name] = dispatcher;
        }
        return dispatcher;
    }
}

- (id<SwiftEventDispatcher>)dispatcherByName:(const char *)name {
    return [self dispatcherNamed:[NSString stringWithUTF8String:name]];
}

- (void)childProcessDidStartWithPID:(NSNumber *)pid processType:(NSString *)processType {
    int childPid = pid.intValue;
    BCStartupLog([NSString stringWithFormat:
        @"child started pid=%d type=%@", childPid, processType]);
    [self.runtimeDispatcherObject deliverType:@"GeckoRuntime.ChildProcessDidStart"
                                      message:@{@"pid": pid ?: @0,
                                                @"processType": processType ?: @""}
                                     callback:nil];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *helper = [[[NSBundle mainBundle] bundlePath]
            stringByAppendingPathComponent:@"ts_ptrace_jit"];
        BOOL ok = NO;
        if ([[NSFileManager defaultManager] isExecutableFileAtPath:helper]) {
            char pidText[32];
            snprintf(pidText, sizeof(pidText), "%d", childPid);
            char *args[] = {(char *)helper.fileSystemRepresentation, pidText, NULL};
            pid_t spawned = 0;
            if (posix_spawn(&spawned, args[0], NULL, NULL, args, environ) == 0) {
                int status = 0;
                waitpid(spawned, &status, 0);
                ok = WIFEXITED(status) && WEXITSTATUS(status) == 0;
            }
        }
        BCStartupLog([NSString stringWithFormat:
            @"jit pid=%d ok=%d", childPid, ok]);
        BCReportJITFn report = (BCReportJITFn)BCSymbol("ReportJITStatusForChild");
        if (report) report(childPid, ok, 0, 0);
    });
}

@end

@interface BCGeckoSession ()
@property (nonatomic, strong) BCGeckoDispatcher *dispatcher;
@property (nonatomic, copy) NSString *sessionId;
@property (nonatomic, strong) id<GeckoViewWindow> window;
@property (nonatomic) BOOL privateMode;
@end

@implementation BCGeckoSession

- (instancetype)initWithPrivateMode:(BOOL)privateMode {
    self = [super init];
    if (self) {
        _privateMode = privateMode;
        _dispatcher = [[BCGeckoDispatcher alloc] init];
        _sessionId = [[NSUUID UUID].UUIDString
            stringByReplacingOccurrencesOfString:@"-" withString:@""];
        __weak BCGeckoSession *weakSelf = self;
        _dispatcher.wildcardHandler = ^BOOL(NSString *type, id message,
                                            id<EventCallback> callback) {
            BCGeckoEventHandler handler = weakSelf.eventHandler;
            if (handler && handler(type, message, callback)) return YES;
            if (!callback) return NO;
            if ([type isEqualToString:@"GeckoView:OnLoadRequest"]) {
                [callback sendSuccess:@YES];
            } else if ([type isEqualToString:@"GeckoView:OnNewSession"]) {
                [callback sendSuccess:@NO];
            } else if ([type hasPrefix:@"GeckoView:Prompt"] ||
                       [type hasSuffix:@"Permission"]) {
                [callback sendError:nil];
            } else {
                [callback sendSuccess:nil];
            }
            return YES;
        };
    }
    return self;
}

- (BOOL)isOpen {
    return self.window != nil;
}

- (UIView *)view {
    return self.window.view;
}

- (void)open {
    if (self.window) return;
    NSDictionary *settings = @{
        @"chromeUri": [NSNull null],
        @"screenId": @0,
        @"useTrackingProtection": @NO,
        @"userAgentMode": @0,
        @"userAgentOverride": [NSNull null],
        @"viewportMode": @0,
        @"displayMode": @0,
        @"suspendMediaWhenInactive": @NO,
        @"allowJavascript": @YES,
        @"fullAccessibilityTree": @NO,
        @"isPopup": @NO,
        @"sessionContextId": [NSNull null],
        @"unsafeSessionContextId": [NSNull null],
    };
    NSDictionary *modules = @{
        @"GeckoViewContent": @YES,
        @"GeckoViewProcessHangMonitor": @YES,
        @"GeckoViewNavigation": @YES,
        @"GeckoViewPermission": @YES,
        @"GeckoViewProgress": @YES,
    };
    BCOpenWindowFn openWindow = (BCOpenWindowFn)BCSymbol("GeckoViewOpenWindow");
    if (!openWindow) {
        BCStartupLog(@"GeckoViewOpenWindow missing");
        return;
    }
    BCStartupLog(@"GeckoViewOpenWindow enter");
    self.window = openWindow(self.sessionId, self.dispatcher,
                             @{@"settings": settings, @"modules": modules},
                             self.privateMode);
    BCStartupLog([NSString stringWithFormat:
        @"GeckoViewOpenWindow returned window=%@ view=%@",
        self.window ? @"yes" : @"no",
        self.window.view ? @"yes" : @"no"]);
}

- (void)close {
    [self.window close];
    self.window = nil;
}

- (void)dispatchType:(NSString *)type message:(id)message {
    [self.dispatcher dispatchType:type message:message];
}

- (void)dispatchType:(NSString *)type
             message:(id)message
            callback:(id<EventCallback>)callback {
    [self.dispatcher dispatchType:type message:message callback:callback];
}

- (void)loadURI:(NSString *)uri {
    BCStartupLog([NSString stringWithFormat:@"loadURI %@", uri ?: @""]);
    [self dispatchType:@"GeckoView:LoadUri"
               message:@{@"uri": uri ?: @"about:blank", @"flags": @0,
                         @"headerFilter": @1}];
}

- (void)reload {
    [self dispatchType:@"GeckoView:Reload" message:@{@"flags": @0}];
}

- (void)stop {
    [self dispatchType:@"GeckoView:Stop" message:nil];
}

- (void)goBack {
    [self dispatchType:@"GeckoView:GoBack" message:@{@"userInteraction": @YES}];
}

- (void)goForward {
    [self dispatchType:@"GeckoView:GoForward" message:@{@"userInteraction": @YES}];
}

- (void)setActive:(BOOL)active {
    [self dispatchType:@"GeckoView:SetActive" message:@{@"active": @(active)}];
}

@end

void BCGeckoSetDefaultPrefs(NSDictionary<NSString *, id> *prefs) {
    [[BCGeckoRuntime sharedRuntime].runtimeDispatcherObject
        dispatchType:@"GeckoView:SetDefaultPrefs" message:prefs];
}

void BCGeckoKillContentProcesses(void) {
    BCVoidFn kill = (BCVoidFn)BCSymbol("KillContentProcesses");
    if (kill) kill();
}

static NSDictionary *BCLightweightPrefs(void) {
    return @{
        @"dom.ipc.processCount": @1,
        @"dom.ipc.processCount.webIsolated": @1,
        @"dom.ipc.processCount.extension": @1,
        @"dom.ipc.processCount.file": @1,
        @"dom.ipc.processCount.privilegedabout": @1,
        @"dom.ipc.processCount.privilegedmozilla": @1,
        @"dom.ipc.processCount.inference": @1,
        @"fission.autostart": @NO,
        @"layers.gpu-process.enabled": @NO,
        @"media.rdd-process.enabled": @NO,
        @"network.process.enabled": @NO,
        @"gfx.webrender.software": @YES,
        @"gfx.webrender.all": @NO,
        @"dom.ipc.processPrelaunch.enabled": @NO,
        @"browser.sessionhistory.max_total_viewers": @2,
        @"browser.cache.memory.capacity": @32768,
        @"image.mem.max_decoded_image_kb": @32768,
        @"media.memory_cache_max_size": @16384,
        @"network.http.max-connections": @48,
        @"toolkit.telemetry.enabled": @NO,
        @"datareporting.healthreport.uploadEnabled": @NO,
        @"datareporting.policy.dataSubmissionEnabled": @NO,
        @"xpinstall.signatures.required": @NO,
        @"extensions.autoDisableScopes": @0,
        @"extensions.enabledScopes": @15,
    };
}

int BCGeckoMain(int argc, char *argv[]) {
    BCInstallCrashLog();
    BCStartupLog(@"BCGeckoMain enter");
    BCPrepareEnvironment();
    BCGeckoSetDefaultPrefs(BCLightweightPrefs());
    BCMainProcessInitFn mainInit = (BCMainProcessInitFn)BCSymbol("MainProcessInit");
    if (!mainInit) {
        BCStartupLog(@"MainProcessInit missing");
        return 255;
    }
    BCStartupLog(@"MainProcessInit enter");
    int result = mainInit(argc, argv, [BCGeckoRuntime sharedRuntime]);
    BCStartupLog([NSString stringWithFormat:
        @"MainProcessInit returned %d", result]);
    return result;
}

void *BCGeckoXPCConnectionFromNSXPC(NSXPCConnection *connection) {
    typedef void *(*BCBridgeFn)(NSXPCConnection *);
    BCBridgeFn bridge = (BCBridgeFn)BCSymbol("XPCConnectionFromNSXPC");
    if (!bridge) {
        BCStartupLog(@"XPCConnectionFromNSXPC missing");
        return NULL;
    }
    return bridge(connection);
}

void BCGeckoChildMain(BCXpcConnection connection, id<GeckoProcessExtension> process) {
    BCInstallCrashLog();
    BCStartupLog(@"BCGeckoChildMain enter");
    BCPrepareEnvironment();
    BCChildProcessInitFn childInit = (BCChildProcessInitFn)BCSymbol("ChildProcessInit");
    if (!childInit) {
        BCStartupLog(@"ChildProcessInit missing");
        return;
    }
    BCStartupLog(@"ChildProcessInit enter");
    childInit((void *)connection, process, [BCGeckoRuntime sharedRuntime]);
    BCStartupLog(@"ChildProcessInit returned");
}
