#import "BCGecko.h"
#import <dlfcn.h>
#import <spawn.h>
#import <sys/wait.h>
#import <unistd.h>
#import <stdlib.h>
#import <signal.h>
#import <fcntl.h>
#import <string.h>
#import <errno.h>
#import <time.h>
#import <pthread.h>
#import <execinfo.h>
#import <mach/mach.h>
#import <os/proc.h>
#import <sys/utsname.h>
#import <sys/statvfs.h>

extern char **environ;

extern size_t malloc_good_size(size_t size);
static size_t BCMallocGoodSize(size_t size) {
    return size < 8 ? 8 : size;
}
typedef struct {
    const void *replacement;
    const void *replacee;
} BCInterpose;
__attribute__((used, section("__DATA,__interpose")))
static const BCInterpose BCInterposers[] = {
    {(const void *)BCMallocGoodSize, (const void *)malloc_good_size},
};

typedef int (*BCMainProcessInitFn)(int, char **, id);
typedef void (*BCChildProcessInitFn)(void *, id, id);
typedef id (*BCOpenWindowFn)(NSString *, id, NSDictionary *, BOOL);
typedef void (*BCVoidFn)(void);
typedef void (*BCReportJITFn)(int, BOOL, uint64_t, uint64_t);

static struct timespec BCProcessStart;
static pthread_mutex_t BCLogMutex = PTHREAD_MUTEX_INITIALIZER;
static int BCLogFd = -1;
static NSString *BCLogFdPath = nil;
static unsigned long long BCLogSeq = 0;
static volatile unsigned long long BCFrameCount = 0;
static volatile long long BCMainProbeSentMs = 0;
static volatile long long BCMainAckMs = 0;
static volatile int BCMainProbePending = 0;

static long long BCMonotonicMs(void) {
    struct timespec now;
    clock_gettime(CLOCK_MONOTONIC, &now);
    return (long long)(now.tv_sec - BCProcessStart.tv_sec) * 1000
        + (now.tv_nsec - BCProcessStart.tv_nsec) / 1000000;
}

NSString *BCAppContainerDir(void) {
    return NSHomeDirectory();
}

NSString *BCAppDocumentsDir(void) {
    NSString *dir = [BCAppContainerDir()
        stringByAppendingPathComponent:@"Documents"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

NSString *BCAppSupportDir(void) {
    NSString *dir = [BCAppContainerDir()
        stringByAppendingPathComponent:@"Library/Application Support"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    return dir;
}

static NSString *BCStartupLogPath(void) {
    const char *env = getenv("MOZ_BACCUS_STARTUP_LOG");
    if (env && env[0]) return [NSString stringWithUTF8String:env];
    static NSString *cached;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        cached = [BCAppDocumentsDir()
            stringByAppendingPathComponent:@"baccus-startup.txt"];
    });
    return cached;
}

NSString *BCStartupLogFilePath(void) {
    return BCStartupLogPath();
}

static NSString *BCLogTail(NSString *path, NSUInteger limit) {
    NSData *data = [NSData dataWithContentsOfFile:path];
    if (!data.length) return @"";
    if (data.length > limit)
        data = [data subdataWithRange:
            NSMakeRange(data.length - limit, limit)];
    NSString *text = [[NSString alloc] initWithData:data
        encoding:NSUTF8StringEncoding];
    if (!text) {
        text = [[NSString alloc] initWithData:data
            encoding:NSISOLatin1StringEncoding] ?: @"";
    }
    NSRange nl = [text rangeOfString:@"\n"];
    if (data.length >= limit && nl.location != NSNotFound)
        text = [text substringFromIndex:nl.location + 1];
    return text;
}

NSString *BCLogReport(void) {
    struct utsname uts;
    uname(&uts);
    NSDictionary *info = [[NSBundle mainBundle] infoDictionary];
    NSMutableString *out = [NSMutableString string];
    [out appendFormat:@"Baccus %@ (%@)\n",
        info[@"CFBundleShortVersionString"] ?: @"1.0",
        info[@"CFBundleVersion"] ?: @"1.0"];
    [out appendFormat:@"device=%s os=%@ %@\n", uts.machine,
        [UIDevice currentDevice].systemName ?: @"",
        [UIDevice currentDevice].systemVersion ?: @""];
    [out appendFormat:@"mode=%ld reason=%@\n",
        (long)BCStartupModeCurrent(), BCStartupModeReason()];
    [out appendFormat:@"%@\n", BCMonitorSummary()];
    NSString *statePath = [BCStartupLogPath().stringByDeletingLastPathComponent
        stringByAppendingPathComponent:@"baccus-startup-state.txt"];
    NSString *state = [NSString stringWithContentsOfFile:statePath
        encoding:NSUTF8StringEncoding error:nil];
    if (state.length) [out appendFormat:@"state:\n%@\n", state];
    [out appendString:@"--- log ---\n"];
    [out appendString:BCLogTail(BCStartupLogPath(), 196608)];
    NSString *old = BCLogTail(
        [BCStartupLogPath() stringByAppendingString:@".old"], 65536);
    if (old.length)
        [out appendFormat:@"\n--- previous log ---\n%@", old];
    return out;
}

static void BCMemoryInfo(uint64_t *footprint, uint64_t *resident,
                         uint64_t *available) {
    task_vm_info_data_t info;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    kern_return_t result = task_info(mach_task_self(), TASK_VM_INFO,
        (task_info_t)&info, &count);
    if (footprint) *footprint = result == KERN_SUCCESS
        ? (uint64_t)info.phys_footprint : 0;
    if (resident) *resident = result == KERN_SUCCESS
        ? (uint64_t)info.resident_size : 0;
    if (available) *available = (uint64_t)os_proc_available_memory();
}

static int BCThreadCount(void) {
    thread_act_array_t threads = NULL;
    mach_msg_type_number_t count = 0;
    kern_return_t result = task_threads(mach_task_self(), &threads, &count);
    if (result != KERN_SUCCESS) return -1;
    for (mach_msg_type_number_t i = 0; i < count; i++)
        mach_port_deallocate(mach_task_self(), threads[i]);
    vm_deallocate(mach_task_self(), (vm_address_t)threads,
        count * sizeof(thread_t));
    return (int)count;
}

static double BCCpuSeconds(void) {
    task_basic_info_data_t info;
    mach_msg_type_number_t count = TASK_BASIC_INFO_COUNT;
    kern_return_t result = task_info(mach_task_self(), TASK_BASIC_INFO,
        (task_info_t)&info, &count);
    if (result != KERN_SUCCESS) return 0;
    return info.user_time.seconds + info.user_time.microseconds / 1000000.0
        + info.system_time.seconds
        + info.system_time.microseconds / 1000000.0;
}

void BCStartupLog(NSString *message) {
    uint64_t footprint = 0;
    uint64_t available = 0;
    BCMemoryInfo(&footprint, NULL, &available);
    uint64_t tid = 0;
    pthread_threadid_np(NULL, &tid);
    pthread_mutex_lock(&BCLogMutex);
    unsigned long long seq = ++BCLogSeq;
    NSString *line = [NSString stringWithFormat:
        @"+%lldms seq=%llu pid=%d tid=%llu main=%d mem=%lluMB avail=%lluMB %@\n",
        BCMonotonicMs(), seq, (int)getpid(), (unsigned long long)tid,
        [NSThread isMainThread] ? 1 : 0,
        (unsigned long long)(footprint / 1048576),
        (unsigned long long)(available / 1048576), message ?: @""];
    NSString *logPath = BCStartupLogPath();
    if (logPath.length && ![logPath isEqualToString:BCLogFdPath]) {
        if (BCLogFd >= 0) close(BCLogFd);
        BCLogFd = -1;
        [[NSFileManager defaultManager]
            createDirectoryAtPath:logPath.stringByDeletingLastPathComponent
            withIntermediateDirectories:YES attributes:nil error:nil];
        BCLogFd = open(logPath.fileSystemRepresentation,
            O_WRONLY | O_CREAT | O_APPEND, 0644);
        BCLogFdPath = BCLogFd >= 0 ? [logPath copy] : nil;
    }
    if (BCLogFd >= 0) {
        NSData *data = [line dataUsingEncoding:NSUTF8StringEncoding];
        const char *bytes = data.bytes;
        NSUInteger left = data.length;
        while (left > 0) {
            ssize_t written = write(BCLogFd, bytes, left);
            if (written <= 0) break;
            bytes += written;
            left -= (NSUInteger)written;
        }
    }
    pthread_mutex_unlock(&BCLogMutex);
}

static const int BCSignals[] = {SIGABRT, SIGBUS, SIGFPE, SIGILL, SIGSEGV,
    SIGSYS, SIGTRAP};
static struct sigaction BCPreviousActions[16];
static NSUncaughtExceptionHandler *BCPreviousExceptionHandler = NULL;

static void BCSignalHandler(int signalNumber, siginfo_t *info,
                            void *context) {
    const char *env = getenv("MOZ_BACCUS_STARTUP_LOG");
    if (env && env[0]) {
        int fd = open(env, O_WRONLY | O_CREAT | O_APPEND, 0644);
        if (fd >= 0) {
            uint64_t footprint = 0;
            uint64_t available = 0;
            BCMemoryInfo(&footprint, NULL, &available);
            uint64_t tid = 0;
            pthread_threadid_np(NULL, &tid);
            char buffer[320];
            int length = snprintf(buffer, sizeof(buffer),
                "+%lldms SIGNAL %d (%s) code=%d addr=%p pid=%d tid=%llu "
                "mem=%lluMB avail=%lluMB frames=%llu\n",
                BCMonotonicMs(), signalNumber, strsignal(signalNumber),
                info ? info->si_code : 0, info ? info->si_addr : NULL,
                (int)getpid(), (unsigned long long)tid,
                (unsigned long long)(footprint / 1048576),
                (unsigned long long)(available / 1048576),
                BCFrameCount);
            if (length > 0) write(fd, buffer, (size_t)length);
            void *frames[64];
            int frameCount = backtrace(frames, 64);
            if (frameCount > 0)
                backtrace_symbols_fd(frames, frameCount, fd);
            fsync(fd);
            close(fd);
        }
    }
    for (NSUInteger i = 0; i < sizeof(BCSignals) / sizeof(BCSignals[0]);
         i++) {
        if (BCSignals[i] != signalNumber) continue;
        struct sigaction previous = BCPreviousActions[i];
        if (previous.sa_flags & SA_SIGINFO) {
            if (previous.sa_sigaction
                && previous.sa_sigaction != BCSignalHandler) {
                previous.sa_sigaction(signalNumber, info, context);
                return;
            }
        } else if (previous.sa_handler != SIG_DFL
                   && previous.sa_handler != SIG_IGN
                   && previous.sa_handler != NULL) {
            previous.sa_handler(signalNumber);
            return;
        }
        break;
    }
    signal(signalNumber, SIG_DFL);
    raise(signalNumber);
    _exit(128 + signalNumber);
}

static void BCExceptionHandler(NSException *exception) {
    BCStartupLog([NSString stringWithFormat:
        @"EXCEPTION %@ %@\n%@", exception.name, exception.reason,
        [exception.callStackSymbols componentsJoinedByString:@"\n"]]);
    if (BCPreviousExceptionHandler
        && BCPreviousExceptionHandler != BCExceptionHandler)
        BCPreviousExceptionHandler(exception);
}

static void BCInstallSignalHandlers(BOOL logReplacement) {
    static BOOL installed = NO;
    if (installed) return;
    installed = YES;
    for (NSUInteger i = 0; i < sizeof(BCSignals) / sizeof(BCSignals[0]);
         i++) {
        struct sigaction current;
        memset(&current, 0, sizeof(current));
        sigaction(BCSignals[i], NULL, &current);
        BOOL ours = (current.sa_flags & SA_SIGINFO)
            && current.sa_sigaction == BCSignalHandler;
        if (ours) continue;
        if (logReplacement)
            BCStartupLog([NSString stringWithFormat:
                @"signal handler replaced sig=%d (%s) handler=%p reinstall",
                BCSignals[i], strsignal(BCSignals[i]),
                (current.sa_flags & SA_SIGINFO)
                    ? (void *)current.sa_sigaction
                    : (void *)current.sa_handler]);
        BCPreviousActions[i] = current;
        struct sigaction action;
        memset(&action, 0, sizeof(action));
        action.sa_sigaction = BCSignalHandler;
        action.sa_flags = SA_SIGINFO;
        sigemptyset(&action.sa_mask);
        sigaction(BCSignals[i], &action, NULL);
    }
    NSUncaughtExceptionHandler *current =
        NSGetUncaughtExceptionHandler();
    if (current != BCExceptionHandler) {
        if (logReplacement && current)
            BCStartupLog(@"exception handler replaced reinstall");
        BCPreviousExceptionHandler = current;
        NSSetUncaughtExceptionHandler(BCExceptionHandler);
    }
}

void BCReinstallCrashLog(void) {
    NSString *path = BCStartupLogPath();
    if (path.length)
        setenv("MOZ_BACCUS_STARTUP_LOG",
            path.fileSystemRepresentation, 1);
    BCInstallSignalHandlers(NO);
}

static void BCAtexitLog(void) {
    const char *env = getenv("MOZ_BACCUS_STARTUP_LOG");
    if (!env || !env[0]) return;
    int fd = open(env, O_WRONLY | O_CREAT | O_APPEND, 0644);
    if (fd < 0) return;
    char buffer[160];
    int length = snprintf(buffer, sizeof(buffer),
        "+%lldms atexit pid=%d frames=%llu\n", BCMonotonicMs(),
        (int)getpid(), BCFrameCount);
    if (length > 0) write(fd, buffer, (size_t)length);
    fsync(fd);
    close(fd);
}

typedef struct {
    int pid;
    char type[48];
    long long startMs;
    int alive;
} BCChildRecord;
static BCChildRecord BCChildren[16];
static pthread_mutex_t BCChildrenMutex = PTHREAD_MUTEX_INITIALIZER;

void BCNoteChildPID(int pid, NSString *processType) {
    if (pid <= 0) return;
    pthread_mutex_lock(&BCChildrenMutex);
    for (int i = 0; i < 16; i++) {
        if (BCChildren[i].pid == pid && BCChildren[i].alive) {
            pthread_mutex_unlock(&BCChildrenMutex);
            return;
        }
    }
    for (int i = 0; i < 16; i++) {
        if (BCChildren[i].pid == 0 || !BCChildren[i].alive) {
            BCChildren[i].pid = pid;
            BCChildren[i].startMs = BCMonotonicMs();
            BCChildren[i].alive = 1;
            strncpy(BCChildren[i].type,
                processType.UTF8String ?: "", 47);
            BCChildren[i].type[47] = '\0';
            break;
        }
    }
    pthread_mutex_unlock(&BCChildrenMutex);
}

void BCNoteFrame(void) {
    unsigned long long count = __sync_add_and_fetch(&BCFrameCount, 1);
    if (count == 1)
        BCStartupLog(@"first frame rendered");
}

static long long BCMainLagMs(void) {
    if (!BCMainProbePending) return 0;
    long long lag = BCMonotonicMs() - BCMainProbeSentMs;
    return lag > 0 ? lag : 0;
}

NSString *BCMonitorSummary(void) {
    uint64_t footprint = 0;
    uint64_t available = 0;
    BCMemoryInfo(&footprint, NULL, &available);
    return [NSString stringWithFormat:
        @"mem=%lluMB avail=%lluMB lag=%lldms frames=%llu threads=%d",
        (unsigned long long)(footprint / 1048576),
        (unsigned long long)(available / 1048576), BCMainLagMs(),
        BCFrameCount, BCThreadCount()];
}

static void *BCMonitorMain(void *unused) {
    long long tick = 0;
    for (;;) {
        long long elapsed = BCMonotonicMs();
        if (elapsed >= 60000) break;
        long intervalUs = 1000000;
        usleep((useconds_t)intervalUs);
        tick++;
        if (!BCMainProbePending) {
            BCMainProbeSentMs = BCMonotonicMs();
            BCMainProbePending = 1;
            dispatch_async(dispatch_get_main_queue(), ^{
                BCMainAckMs = BCMonotonicMs();
                BCMainProbePending = 0;
            });
        }
        pthread_mutex_lock(&BCChildrenMutex);
        for (int i = 0; i < 16; i++) {
            if (!BCChildren[i].pid || !BCChildren[i].alive) continue;
            errno = 0;
            if (kill(BCChildren[i].pid, 0) != 0 && errno == ESRCH) {
                BCChildren[i].alive = 0;
                BCStartupLog([NSString stringWithFormat:
                    @"child died pid=%d type=%s after=%lldms",
                    BCChildren[i].pid, BCChildren[i].type,
                    BCMonotonicMs() - BCChildren[i].startMs]);
            }
        }
        pthread_mutex_unlock(&BCChildrenMutex);
        uint64_t footprint = 0;
        uint64_t resident = 0;
        uint64_t available = 0;
        BCMemoryInfo(&footprint, &resident, &available);
        NSMutableString *children = [NSMutableString string];
        pthread_mutex_lock(&BCChildrenMutex);
        for (int i = 0; i < 16; i++) {
            if (BCChildren[i].pid && BCChildren[i].alive)
                [children appendFormat:@"%s%d:%s",
                    children.length ? "," : "", BCChildren[i].pid,
                    BCChildren[i].type];
        }
        pthread_mutex_unlock(&BCChildrenMutex);
        BCStartupLog([NSString stringWithFormat:
            @"heartbeat tick=%lld mem=%lluMB resident=%lluMB "
            @"avail=%lluMB lag=%lldms frames=%llu threads=%d cpu=%.1fs "
            @"children=[%@]",
            tick, (unsigned long long)(footprint / 1048576),
            (unsigned long long)(resident / 1048576),
            (unsigned long long)(available / 1048576), BCMainLagMs(),
            BCFrameCount, BCThreadCount(), BCCpuSeconds(), children]);
    }
    return NULL;
}

void BCInstallCrashLog(void) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        clock_gettime(CLOCK_MONOTONIC, &BCProcessStart);
        NSString *bundle = [[NSBundle mainBundle] bundlePath];
        BOOL isExtension =
            [bundle.pathExtension isEqualToString:@"appex"];
        NSString *path = BCStartupLogPath();
        if (path.length && !isExtension) {
            NSFileManager *fm = [NSFileManager defaultManager];
            NSDictionary *attrs =
                [fm attributesOfItemAtPath:path error:nil];
            if ([attrs fileSize] > 4194304) {
                NSString *old = [path stringByAppendingString:@".old"];
                [fm removeItemAtPath:old error:nil];
                [fm moveItemAtPath:path toPath:old error:nil];
            }
        }
        BCReinstallCrashLog();
        atexit(BCAtexitLog);
        if (path.length && !isExtension) {
            int fd = open(path.fileSystemRepresentation,
                O_WRONLY | O_CREAT | O_APPEND, 0644);
            if (fd >= 0) {
                dup2(fd, STDOUT_FILENO);
                dup2(fd, STDERR_FILENO);
                if (fd > STDERR_FILENO) close(fd);
                setvbuf(stdout, NULL, _IOLBF, 0);
                setvbuf(stderr, NULL, _IOLBF, 0);
            }
        }
        struct utsname uts;
        uname(&uts);
        struct statvfs vfs;
        unsigned long long freeMB = 0;
        if (statvfs(BCAppContainerDir().fileSystemRepresentation, &vfs) == 0)
            freeMB = (unsigned long long)vfs.f_bavail * vfs.f_frsize
                / 1048576;
        BCStartupLog([NSString stringWithFormat:
            @"=== launch pid=%d bundle=%@ date=%@ device=%s os=%@ "
            @"physMem=%lluMB free=%lluMB ===",
            (int)getpid(), bundle ?: @"", [NSDate date], uts.machine,
            [UIDevice currentDevice].systemVersion ?: @"",
            (unsigned long long)
                ([NSProcessInfo processInfo].physicalMemory / 1048576),
            freeMB]);
        dispatch_source_t pressure = dispatch_source_create(
            DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
            DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL,
            dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
        dispatch_source_set_event_handler(pressure, ^{
            unsigned long flags = dispatch_source_get_data(pressure);
            BCStartupLog([NSString stringWithFormat:
                @"memory pressure flags=%lu %@", flags,
                BCMonitorSummary()]);
        });
        dispatch_resume(pressure);
        pthread_t thread;
        if (pthread_create(&thread, NULL, BCMonitorMain, NULL) == 0)
            pthread_detach(thread);
    });
}


NSString *const BCGeckoFailureNotification = @"baccus.gecko.failure";
static BCStartupMode BCStartupModeValue = BCStartupModeNormal;
static NSString *BCStartupReasonValue = @"";
static BOOL BCStartupPrepared = NO;
static BOOL BCStartupSessionAllowed = NO;
static BOOL BCFirstSessionOpenDone = NO;

static NSString *BCStartupStatePath(void) {
    NSString *log = BCStartupLogPath();
    if (!log.length) return nil;
    return [log.stringByDeletingLastPathComponent
        stringByAppendingPathComponent:@"baccus-startup-state.txt"];
}

static NSDictionary *BCStartupReadState(void) {
    NSString *path = BCStartupStatePath();
    NSString *text = path.length
        ? [NSString stringWithContentsOfFile:path
            encoding:NSUTF8StringEncoding error:nil] : nil;
    NSMutableDictionary *state = [NSMutableDictionary dictionary];
    for (NSString *line in [text componentsSeparatedByString:@"\n"]) {
        NSRange eq = [line rangeOfString:@"="];
        if (eq.location == NSNotFound || eq.location == 0) continue;
        state[[line substringToIndex:eq.location]] =
            [line substringFromIndex:eq.location + 1];
    }
    return state;
}

static void BCStartupWriteState(NSString *stage) {
    NSString *path = BCStartupStatePath();
    if (!path.length) return;
    NSString *dir = path.stringByDeletingLastPathComponent;
    [[NSFileManager defaultManager] createDirectoryAtPath:dir
        withIntermediateDirectories:YES attributes:nil error:nil];
    NSString *text = [NSString stringWithFormat:
        @"stage=%@\nmode=%ld\nupdated=%.0f\nreason=%@\n",
        stage ?: @"", (long)BCStartupModeValue,
        [NSDate date].timeIntervalSince1970,
        BCStartupReasonValue ?: @""];
    NSString *tmp = [path stringByAppendingString:@".tmp"];
    NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
    int fd = open(tmp.fileSystemRepresentation,
        O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return;
    const char *bytes = data.bytes;
    NSUInteger left = data.length;
    while (left > 0) {
        ssize_t written = write(fd, bytes, left);
        if (written <= 0) break;
        bytes += written;
        left -= (NSUInteger)written;
    }
    fsync(fd);
    close(fd);
    rename(tmp.fileSystemRepresentation, path.fileSystemRepresentation);
    int dirFd = open(dir.fileSystemRepresentation, O_RDONLY);
    if (dirFd >= 0) {
        fsync(dirFd);
        close(dirFd);
    }
}

BCStartupMode BCStartupPrepare(void) {
    if (BCStartupPrepared) return BCStartupModeValue;
    BCStartupPrepared = YES;
    NSDictionary *state = BCStartupReadState();
    NSString *stage = state[@"stage"];
    if (!stage.length || [stage isEqualToString:@"ready"]) {
        BCStartupModeValue = BCStartupModeNormal;
        BCStartupReasonValue = @"";
        BCStartupSessionAllowed = YES;
        BCStartupWriteState(@"gecko-init");
    } else if ([stage isEqualToString:@"ui"]
               || [stage isEqualToString:@"session-held"]) {
        BCStartupModeValue = BCStartupModeSessionHeld;
        BCStartupReasonValue =
            @"ページ表示を止めています。再試行で表示します。";
        BCStartupSessionAllowed = NO;
        BCStartupWriteState(@"gecko-init");
    } else {
        BCStartupModeValue = BCStartupModeGeckoDisabled;
        BCStartupReasonValue =
            @"前回Geckoの起動で終了したため、画面だけ表示しています。"
            @"再試行でGeckoを起動します。";
        BCStartupSessionAllowed = NO;
        BCStartupWriteState(@"gecko-disabled");
    }
    BCStartupLog([NSString stringWithFormat:
        @"startup prepare previousStage=%@ mode=%ld",
        stage ?: @"", (long)BCStartupModeValue]);
    return BCStartupModeValue;
}

BCStartupMode BCStartupModeCurrent(void) {
    return BCStartupModeValue;
}

NSString *BCStartupModeReason(void) {
    return BCStartupReasonValue ?: @"";
}

BOOL BCGeckoDisabled(void) {
    return BCStartupModeValue == BCStartupModeGeckoDisabled;
}

BOOL BCStartupSessionHeld(void) {
    return BCStartupModeValue == BCStartupModeSessionHeld
        && !BCStartupSessionAllowed;
}

void BCStartupAllowSessionOpen(void) {
    BCStartupSessionAllowed = YES;
    BCStartupLog(@"startup session open allowed by user");
}

void BCStartupMarkStage(NSString *stage) {
    if (BCGeckoDisabled()) return;
    BCStartupWriteState(stage);
    BCStartupLog([NSString stringWithFormat:@"startup stage=%@", stage]);
}

void BCStartupMarkReady(void) {
    if (BCGeckoDisabled()) return;
    BCStartupWriteState(@"ready");
    BCStartupLog(@"startup stage=ready");
}

void BCStartupClearGuard(void) {
    BCStartupModeValue = BCStartupModeNormal;
    BCStartupReasonValue = @"";
    BCStartupSessionAllowed = YES;
    BCStartupWriteState(@"ready");
    BCStartupLog(@"startup guard cleared");
}

void BCStartupForceGeckoDisabled(NSString *reason) {
    BCStartupModeValue = BCStartupModeGeckoDisabled;
    BCStartupReasonValue = reason.length ? [reason copy]
        : @"Geckoを起動できませんでした。画面だけ表示しています。";
    BCStartupWriteState(@"gecko-disabled");
    BCStartupLog(@"startup forced gecko disabled");
}

void BCGeckoNotifyFailure(NSString *reason) {
    BCStartupLog([NSString stringWithFormat:
        @"gecko failure notify reason=%@", reason ?: @""]);
    dispatch_async(dispatch_get_main_queue(), ^{
        [[NSNotificationCenter defaultCenter]
            postNotificationName:BCGeckoFailureNotification
            object:nil
            userInfo:@{@"reason": reason ?: @""}];
    });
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
        NSDictionary *attrs = [[NSFileManager defaultManager]
            attributesOfItemAtPath:path error:nil];
        BCStartupLog([NSString stringWithFormat:
            @"dlopen enter path=%@ size=%llu", path,
            (unsigned long long)[attrs fileSize]]);
        long long started = BCMonotonicMs();
        handle = dlopen(path.fileSystemRepresentation, RTLD_NOW | RTLD_GLOBAL);
        if (!handle) {
            const char *error = dlerror();
            BCStartupLog([NSString stringWithFormat:
                @"dlopen failed ms=%lld error=%s",
                BCMonotonicMs() - started, error ?: "unknown"]);
        } else {
            BCStartupLog([NSString stringWithFormat:
                @"dlopen ok ms=%lld handle=%p",
                BCMonotonicMs() - started, handle]);
        }
    });
    return handle;
}

static void *BCSymbol(const char *name) {
    void *handle = BCXULHandle();
    void *sym = handle ? dlsym(handle, name) : NULL;
    BCStartupLog([NSString stringWithFormat:@"dlsym %s %@",
        name, sym ? @"ok" : @"missing"]);
    return sym;
}

static NSString *BCContainerPath(void) {
    return BCAppContainerDir();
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
    if (!getenv("MOZ_DOCUMENTS_SANDBOX_EXTENSION")) {
        NSString *documents = [BCContainerPath()
            stringByAppendingPathComponent:@"Documents"];
        void *sandbox = dlopen("/usr/lib/system/libsystem_sandbox.dylib",
            RTLD_LAZY);
        typedef char *(*BCIssueFn)(const char *, const char *, uint32_t);
        BCIssueFn issue = sandbox
            ? (BCIssueFn)dlsym(sandbox, "sandbox_extension_issue_file")
            : NULL;
        if (issue) {
            char *token = issue("com.apple.app-sandbox.read",
                documents.fileSystemRepresentation, 0);
            if (token) {
                setenv("MOZ_DOCUMENTS_SANDBOX_EXTENSION", token, 1);
                free(token);
            }
        }
    }
    setenv("MOZ_APP_DATA", appData.fileSystemRepresentation, 1);
    setenv("MOZ_LOCAL_APP_DATA", localData.fileSystemRepresentation, 1);
    if (!getenv("HOME") || !getenv("HOME")[0])
        setenv("HOME", BCContainerPath().fileSystemRepresentation, 1);
    setenv("TMPDIR", tmp.fileSystemRepresentation, 1);
    setenv("MOZ_FORCE_DISABLE_E10S", "1", 1);
    setenv("MOZ_FORCE_DISABLE_FISSION", "1", 1);
    setenv("MOZ_DISABLE_CRASHREPORTER", "1", 0);
    setenv("MOZ_CRASHREPORTER_DISABLE", "1", 0);
    NSString *userJs = [profile stringByAppendingPathComponent:@"user.js"];
    NSString *existing = [NSString stringWithContentsOfFile:userJs
        encoding:NSUTF8StringEncoding error:nil] ?: @"";
    NSString *singleProcess =
        @"user_pref(\"dom.ipc.processCount\", 1);\n"
        @"user_pref(\"dom.ipc.processCount.webIsolated\", 0);\n"
        @"user_pref(\"dom.ipc.processCount.extension\", 0);\n"
        @"user_pref(\"dom.ipc.processCount.file\", 0);\n"
        @"user_pref(\"browser.tabs.remote.autostart\", false);\n";
    if (![existing hasSuffix:singleProcess]) {
        [[existing stringByAppendingString:singleProcess]
            writeToFile:userJs atomically:YES
            encoding:NSUTF8StringEncoding error:nil];
    }
    BCStartupLog([NSString stringWithFormat:
        @"prepareEnvironment appData=%@ localData=%@ tmp=%@ profile=%@ "
        @"home=%s", appData, localData, tmp, profile,
        getenv("HOME") ?: ""]);
}

@interface BCGeckoDispatcher ()
@property (nonatomic, strong) id<GeckoEventDispatcher> gecko;
@property (nonatomic, strong) NSMutableArray *queue;
@property (nonatomic, strong) NSMutableDictionary *listeners;
@property (nonatomic) BOOL activated;
@property (nonatomic) BOOL activateRequested;
@property (nonatomic, copy) void (^onActivated)(void);
@end

static volatile long long BCTrafficCount = 0;

static void BCTrafficLog(NSString *message) {
    long long count = __sync_add_and_fetch(&BCTrafficCount, 1);
    if (count <= 3000) BCStartupLog(message);
    else if (count == 3001)
        BCStartupLog(@"traffic log cap reached");
}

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
    BCTrafficLog([NSString stringWithFormat:
        @"dispatch->swift type=%@ callback=%d", type, callback != nil]);
    NSArray *handlers = [self handlersForType:type];
    BCGeckoEventHandler wildcard = self.wildcardHandler;
    void (^run)(void) = ^{
        @try {
            BOOL handled = NO;
            for (BCGeckoEventHandler handler in handlers) {
                if (handler(type, message, callback)) handled = YES;
            }
            if (!handled && wildcard) wildcard(type, message, callback);
        } @catch (NSException *exception) {
            BCStartupLog([NSString stringWithFormat:
                @"dispatcher handler exception type=%@ name=%@ reason=%@",
                type, exception.name, exception.reason]);
            if (callback) {
                @try { [callback sendError:nil]; }
                @catch (NSException *ignored) {}
            }
        }
    };
    if ([NSThread isMainThread]) run();
    else dispatch_async(dispatch_get_main_queue(), run);
}

- (void)attach:(id<GeckoEventDispatcher>)gecko {
    BCStartupLog([NSString stringWithFormat:
        @"dispatcher attach gecko=%@ queued=%lu",
        gecko ? @"yes" : @"no", (unsigned long)self.queue.count]);
    self.gecko = gecko;
    if (gecko && self.activateRequested) [self activate];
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
    self.activateRequested = YES;
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self activate];
        });
        return;
    }
    BCStartupLog([NSString stringWithFormat:
        @"dispatcher activate gecko=%@ queued=%lu",
        self.gecko ? @"yes" : @"no",
        (unsigned long)self.queue.count]);
    if (!self.gecko) return;
    NSArray *pending;
    @synchronized (self) {
        if (self.activated && !self.queue.count) return;
        self.activated = YES;
        pending = self.queue;
        self.queue = nil;
    }
    for (NSDictionary *item in pending) {
        BCTrafficLog([NSString stringWithFormat:
            @"dispatch->gecko(queued) type=%@", item[@"type"]]);
        id callback = item[@"callback"];
        @try {
            [self.gecko dispatchToGecko:item[@"type"]
                                message:item[@"message"] == [NSNull null] ? nil : item[@"message"]
                               callback:callback == [NSNull null] ? nil : callback];
        } @catch (NSException *exception) {
            BCStartupLog([NSString stringWithFormat:
                @"dispatcher activate exception type=%@ name=%@ reason=%@",
                item[@"type"], exception.name, exception.reason]);
        }
    }
    void (^activated)(void) = self.onActivated;
    if (activated) {
        if ([NSThread isMainThread]) activated();
        else dispatch_async(dispatch_get_main_queue(), activated);
    }
}

- (void)dispatchType:(NSString *)type message:(id)message {
    [self dispatchType:type message:message callback:nil];
}

- (void)dispatchType:(NSString *)type
             message:(id)message
            callback:(id<EventCallback>)callback {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self dispatchType:type message:message callback:callback];
        });
        return;
    }
    NSArray *handlers = [self handlersForType:type];
    BCTrafficLog([NSString stringWithFormat:
        @"dispatch type=%@ handlers=%lu queued=%d gecko=%d", type,
        (unsigned long)handlers.count, self.queue != nil,
        self.gecko != nil]);
    if (handlers.count > 0) {
        [self deliverType:type message:message callback:callback];
        return;
    }
    @synchronized (self) {
        if (!self.activated || !self.gecko) {
            if (!self.queue) self.queue = [NSMutableArray array];
            [self.queue addObject:@{
                @"type": type,
                @"message": message ?: [NSNull null],
                @"callback": (id)callback ?: [NSNull null],
            }];
            return;
        }
    }
    @try {
        [self.gecko dispatchToGecko:type message:message callback:callback];
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"dispatch exception type=%@ name=%@ reason=%@",
            type, exception.name, exception.reason]);
    }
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
    BCStartupLog([NSString stringWithFormat:
        @"dispatcherByName %s", name ?: ""]);
    return [self dispatcherNamed:[NSString stringWithUTF8String:name]];
}

- (void)childProcessDidStartWithPID:(NSNumber *)pid processType:(NSString *)processType {
    int childPid = pid.intValue;
    BCStartupLog([NSString stringWithFormat:
        @"child started pid=%d type=%@", childPid, processType]);
    BCNoteChildPID(childPid, processType);
    [self.runtimeDispatcherObject deliverType:@"GeckoRuntime.ChildProcessDidStart"
                                      message:@{@"pid": pid ?: @0,
                                                @"processType": processType ?: @""}
                                     callback:nil];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *helper = [[[NSBundle mainBundle] bundlePath]
            stringByAppendingPathComponent:@"ts_ptrace_jit"];
        BOOL ok = NO;
        NSUserDefaults *jitDefaults = [NSUserDefaults standardUserDefaults];
        NSString *jitMethod = [jitDefaults stringForKey:@"baccus.jit.method"];
        BOOL jitAppliedOff = [jitDefaults boolForKey:@"baccus.jit.appliedOff"];
        BOOL usePtrace = [jitDefaults boolForKey:@"baccus.jit.ptrace"]
            && !jitAppliedOff;
        if (!jitAppliedOff
            && ([jitMethod isEqualToString:@"dynamic-codesigning"]
                || [jitMethod isEqualToString:@"allow-jit"]
                || [jitMethod isEqualToString:@"simulator"]))
            ok = YES;
        BCStartupLog([NSString stringWithFormat:
            @"jit child pid=%d method=%@ appliedOff=%d ptrace=%d ok=%d",
            childPid, jitMethod ?: @"", jitAppliedOff, usePtrace, ok]);
        if (usePtrace &&
            [[NSFileManager defaultManager] isExecutableFileAtPath:helper]) {
            char pidText[32];
            snprintf(pidText, sizeof(pidText), "%d", childPid);
            char *args[] = {(char *)helper.fileSystemRepresentation, pidText, NULL};
            pid_t spawned = 0;
            int spawnResult = posix_spawn(&spawned, args[0], NULL, NULL,
                args, environ);
            BCStartupLog([NSString stringWithFormat:
                @"jit helper spawn pid=%d result=%d spawned=%d",
                childPid, spawnResult, (int)spawned]);
            if (spawnResult == 0) {
                int status = 0;
                waitpid(spawned, &status, 0);
                BCStartupLog([NSString stringWithFormat:
                    @"jit helper exit pid=%d status=%d exited=%d code=%d "
                    @"signal=%d", childPid, status,
                    WIFEXITED(status) ? 1 : 0,
                    WIFEXITED(status) ? WEXITSTATUS(status) : -1,
                    WIFSIGNALED(status) ? WTERMSIG(status) : 0]);
                ok = WIFEXITED(status) && WEXITSTATUS(status) == 0;
            }
        }
        BCStartupLog([NSString stringWithFormat:
            @"jit pid=%d ok=%d", childPid, ok]);
        BCReportJITFn report = (BCReportJITFn)BCSymbol("ReportJITStatusForChild");
        BCStartupLog([NSString stringWithFormat:
            @"ReportJITStatusForChild enter pid=%d ok=%d", childPid, ok]);
        if (report) {
            @try { report(childPid, ok, 0, 0); }
            @catch (NSException *exception) {
                BCStartupLog([NSString stringWithFormat:
                    @"ReportJITStatusForChild exception name=%@ reason=%@",
                    exception.name, exception.reason]);
            }
        }
        BCStartupLog(@"ReportJITStatusForChild returned");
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
        __weak BCGeckoSession *weakActivated = self;
        _dispatcher.onActivated = ^{
            void (^handler)(void) = weakActivated.onActivated;
            if (handler) handler();
        };
        _sessionId = [[NSUUID UUID].UUIDString
            stringByReplacingOccurrencesOfString:@"-" withString:@""];
        __weak BCGeckoSession *weakSelf = self;
        _dispatcher.wildcardHandler = ^BOOL(NSString *type, id message,
                                            id<EventCallback> callback) {
            BCGeckoEventHandler handler = weakSelf.eventHandler;
            if (handler && handler(type, message, callback)) return YES;
            if (!callback) return NO;
            if ([type isEqualToString:@"GeckoView:OnLoadRequest"]) {
                [callback sendSuccess:@NO];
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

- (BOOL)isActivated {
    return self.dispatcher.activated;
}

- (UIView *)view {
    return self.window.view;
}

- (BOOL)open {
    BCStartupLog([NSString stringWithFormat:
        @"session open enter id=%@ alreadyOpen=%d private=%d mode=%ld",
        [self.sessionId substringToIndex:8], self.window != nil,
        self.privateMode, (long)BCStartupModeCurrent()]);
    if (self.window) return YES;
    if (BCGeckoDisabled()) {
        BCStartupLog(@"session open blocked gecko disabled");
        BCGeckoNotifyFailure(BCStartupModeReason());
        return NO;
    }
    if (BCStartupSessionHeld()) {
        BCStartupLog(@"session open held");
        BCGeckoNotifyFailure(BCStartupModeReason());
        return NO;
    }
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
        @"GeckoViewPermission": @NO,
        @"GeckoViewProgress": @YES,
    };
    BCOpenWindowFn openWindow = (BCOpenWindowFn)BCSymbol("GeckoViewOpenWindow");
    if (!openWindow) {
        BCStartupLog(@"GeckoViewOpenWindow missing");
        BCGeckoNotifyFailure(@"Geckoの表示部品が見つかりませんでした。");
        return NO;
    }
    BOOL firstOpen = !BCFirstSessionOpenDone;
    if (firstOpen) BCStartupMarkStage(@"session-open");
    BCStartupLog(@"GeckoViewOpenWindow enter");
    long long started = BCMonotonicMs();
    id<GeckoViewWindow> window = nil;
    @try {
        window = openWindow(self.sessionId, self.dispatcher,
                            @{@"settings": settings, @"modules": modules},
                            self.privateMode);
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"GeckoViewOpenWindow exception ms=%lld name=%@ reason=%@",
            BCMonotonicMs() - started, exception.name, exception.reason]);
        BCGeckoNotifyFailure(@"ページ表示を開始できませんでした。");
        return NO;
    }
    UIView *view = nil;
    @try {
        view = window ? window.view : nil;
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"GeckoViewOpenWindow view exception name=%@ reason=%@",
            exception.name, exception.reason]);
        view = nil;
    }
    BCStartupLog([NSString stringWithFormat:
        @"GeckoViewOpenWindow returned ms=%lld window=%@ view=%@ "
        @"viewClass=%@ frame=%@",
        BCMonotonicMs() - started, window ? @"yes" : @"no",
        view ? @"yes" : @"no",
        view ? NSStringFromClass(view.class) : @"",
        view ? NSStringFromCGRect(view.frame) : @""]);
    if (!window || ![view isKindOfClass:[UIView class]]) {
        BCStartupLog(@"GeckoViewOpenWindow returned no view");
        if (window) {
            @try { [window close]; } @catch (NSException *ignored) {}
        }
        BCGeckoNotifyFailure(@"ページ表示を開始できませんでした。");
        return NO;
    }
    self.window = window;
    if (firstOpen) {
        BCFirstSessionOpenDone = YES;
        BCStartupMarkStage(@"first-load");
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW,
            (int64_t)(20.0 * NSEC_PER_SEC)),
            dispatch_get_main_queue(), ^{
                BCStartupMarkReady();
            });
    }
    return YES;
}

- (void)close {
    BCStartupLog(@"session close enter");
    @try { [self.window close]; }
    @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"session close exception name=%@ reason=%@",
            exception.name, exception.reason]);
    }
    self.window = nil;
    BCStartupLog(@"session close done");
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
    BCStartupLog([NSString stringWithFormat:
        @"session setActive=%d open=%d", active, self.isOpen]);
    [self dispatchType:@"GeckoView:SetActive" message:@{@"active": @(active)}];
}

@end

void BCGeckoSetDefaultPrefs(NSDictionary<NSString *, id> *prefs) {
    if (BCGeckoDisabled()) {
        BCStartupLog(@"SetDefaultPrefs skipped gecko disabled");
        return;
    }
    BCStartupLog([NSString stringWithFormat:
        @"SetDefaultPrefs count=%lu", (unsigned long)prefs.count]);
    [[BCGeckoRuntime sharedRuntime].runtimeDispatcherObject
        dispatchType:@"GeckoView:SetDefaultPrefs" message:prefs];
}

void BCGeckoKillContentProcesses(void) {
    if (BCGeckoDisabled()) return;
    BCVoidFn kill = (BCVoidFn)BCSymbol("KillContentProcesses");
    if (kill) {
        @try { kill(); }
        @catch (NSException *exception) {
            BCStartupLog([NSString stringWithFormat:
                @"KillContentProcesses exception name=%@ reason=%@",
                exception.name, exception.reason]);
        }
    }
}

static NSDictionary *BCLightweightPrefs(void) {
    BOOL hw = [NSProcessInfo processInfo]
        .operatingSystemVersion.majorVersion >= 17
        && ![NSProcessInfo processInfo]
               .environment[@"SIMULATOR_DEVICE_NAME"];
    return @{
        @"gfx.webrender.all": @(hw),
        @"gfx.webrender.software": @((BOOL)(!hw)),
        @"layers.acceleration.disabled": @((BOOL)(!hw)),
        @"dom.ipc.processCount": @1,
        @"browser.tabs.remote.autostart": @NO,
        @"dom.ipc.processCount.webIsolated": @0,
        @"dom.ipc.processCount.extension": @0,
        @"dom.ipc.processCount.file": @0,
        @"dom.ipc.processCount.privilegedabout": @0,
        @"dom.ipc.processCount.privilegedmozilla": @0,
        @"dom.ipc.processCount.inference": @0,
        @"dom.ipc.processPrelaunch.enabled": @NO,
        @"browser.sessionhistory.max_total_viewers": @2,
        @"browser.cache.memory.capacity": @8192,
        @"fission.autostart": @NO,
        @"network.process.enabled": @NO,
        @"layers.gpu-process.enabled": @NO,
        @"media.rdd-process.enabled": @NO,
        @"image.mem.max_decoded_image_kb": @32768,
        @"media.memory_cache_max_size": @16384,
        @"network.http.max-connections": @48,
        @"devtools.debugger.remote-enabled": @NO,
        @"devtools.chrome.enabled": @NO,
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
    if (BCGeckoDisabled()) {
        BCStartupLog(@"BCGeckoMain skipped gecko disabled");
        return 253;
    }
    NSMutableString *args = [NSMutableString string];
    for (int i = 0; i < argc; i++)
        [args appendFormat:@"%s%s", i ? " " : "", argv[i] ?: ""];
    BCStartupLog([NSString stringWithFormat:
        @"BCGeckoMain enter argc=%d argv=%@", argc, args]);
    BCPrepareEnvironment();
    BCGeckoSetDefaultPrefs(BCLightweightPrefs());
    BCMainProcessInitFn mainInit = (BCMainProcessInitFn)BCSymbol("MainProcessInit");
    if (!mainInit) {
        BCStartupLog(@"MainProcessInit missing");
        return 255;
    }
    BCStartupLog([NSString stringWithFormat:
        @"MainProcessInit enter %@", BCMonitorSummary()]);
    long long started = BCMonotonicMs();
    int result = 254;
    @try {
        result = mainInit(argc, argv, [BCGeckoRuntime sharedRuntime]);
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"MainProcessInit exception ms=%lld name=%@ reason=%@",
            BCMonotonicMs() - started, exception.name, exception.reason]);
        return 254;
    }
    BCStartupLog([NSString stringWithFormat:
        @"MainProcessInit returned %d ms=%lld %@", result,
        BCMonotonicMs() - started, BCMonitorSummary()]);
    return result;
}

void *BCGeckoXPCConnectionFromNSXPC(NSXPCConnection *connection) {
    typedef void *(*BCBridgeFn)(NSXPCConnection *);
    BCBridgeFn bridge = (BCBridgeFn)BCSymbol("XPCConnectionFromNSXPC");
    if (!bridge) {
        BCStartupLog(@"XPCConnectionFromNSXPC missing");
        return NULL;
    }
    @try {
        return bridge(connection);
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"XPCConnectionFromNSXPC exception name=%@ reason=%@",
            exception.name, exception.reason]);
        return NULL;
    }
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
    BCStartupLog([NSString stringWithFormat:
        @"ChildProcessInit enter connection=%p process=%@ %@",
        (void *)connection, process ? @"yes" : @"no",
        BCMonitorSummary()]);
    @try {
        childInit((void *)connection, process,
            [BCGeckoRuntime sharedRuntime]);
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"ChildProcessInit exception name=%@ reason=%@",
            exception.name, exception.reason]);
    }
    BCStartupLog(@"ChildProcessInit returned");
}
