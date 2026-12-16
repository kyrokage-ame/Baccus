#import "Diag.h"
#import "gecko/BCGecko.h"
#import <fcntl.h>
#import <unistd.h>
#import <stdlib.h>

static int BCDiagCurrentLevel = 0;
static int BCDiagStep = 0;
static NSString *BCDiagStepName = @"";
static NSDate *BCDiagStageStart = nil;
static BOOL BCDiagSurvived10Logged = NO;
static BOOL BCDiagSurvived20Logged = NO;
static BOOL BCDiagSurvived60Logged = NO;

BOOL BCDiagEnabled(void) {
#ifdef BACCUS_DIAG
    return YES;
#else
    return NO;
#endif
}

int BCDiagLevel(void) {
    return BCDiagCurrentLevel;
}

void BCDiagSetLevel(int level) {
    BCDiagCurrentLevel = level;
}

int BCDiagCurrentStep(void) {
    return BCDiagStep;
}

NSString *BCDiagCurrentStepName(void) {
    return BCDiagStepName;
}

static NSString *BCDiagDocumentsDir(void) {
    NSArray<NSString *> *dirs = NSSearchPathForDirectoriesInDomains(
        NSDocumentDirectory, NSUserDomainMask, YES);
    return dirs.firstObject ?: NSHomeDirectory();
}

static NSString *BCDiagStatePath(NSString *name) {
    return [BCDiagDocumentsDir() stringByAppendingPathComponent:name];
}

static void BCDiagWriteState(NSString *name, NSString *text) {
    NSString *path = BCDiagStatePath(name);
    [[NSFileManager defaultManager]
        createDirectoryAtPath:path.stringByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:nil error:nil];
    int fd = open(path.fileSystemRepresentation,
        O_WRONLY | O_CREAT | O_TRUNC, 0644);
    if (fd < 0) return;
    NSData *data = [text dataUsingEncoding:NSUTF8StringEncoding];
    write(fd, data.bytes, data.length);
    fsync(fd);
    close(fd);
}

static NSString *BCDiagReadState(NSString *name) {
    return [NSString stringWithContentsOfFile:BCDiagStatePath(name)
        encoding:NSUTF8StringEncoding error:nil];
}

int BCDiagConsumeArmed(void) {
    NSString *text = BCDiagReadState(@"baccus-diag-armed");
    if (!text.length) return 0;
    [[NSFileManager defaultManager]
        removeItemAtPath:BCDiagStatePath(@"baccus-diag-armed") error:nil];
    return text.intValue;
}

static void BCDiagWriteLast(int survived) {
    BCDiagWriteState(@"baccus-diag-last",
        [NSString stringWithFormat:
            @"level=%d step=%d stepName=%@ started=%.0f survived=%d\n",
            BCDiagCurrentLevel, BCDiagStep, BCDiagStepName ?: @"",
            BCDiagStageStart.timeIntervalSince1970, survived]);
}

void BCDiagMarkStart(int level) {
    BCDiagCurrentLevel = level;
    BCDiagStep = 0;
    BCDiagStepName = @"";
    BCDiagStageStart = [NSDate date];
    BCDiagSurvived10Logged = NO;
    BCDiagSurvived20Logged = NO;
    BCDiagSurvived60Logged = NO;
    BCDiagWriteLast(0);
    BCStartupLog([NSString stringWithFormat:
        @"DIAG RUN level=%d start", level]);
}

void BCDiagStepBegin(int step, NSString *name) {
    BCDiagStep = step;
    BCDiagStepName = [name copy] ?: @"";
    BCDiagWriteLast(0);
    BCStartupLog([NSString stringWithFormat:
        @"DIAG STEP %d BEGIN %@", step, BCDiagStepName]);
}

void BCDiagStepEnd(int step) {
    BCStartupLog([NSString stringWithFormat:
        @"DIAG STEP %d END %@", step, BCDiagStepName]);
    BCDiagWriteLast(0);
}

static void BCDiagMarkSurvived(int seconds) {
    BCDiagWriteLast(seconds);
    BCStartupLog([NSString stringWithFormat:
        @"DIAG SURVIVED %ds level=%d step=%d", seconds,
        BCDiagCurrentLevel, BCDiagStep]);
}

static NSString *BCDiagLogText(void) {
    NSString *path = BCStartupLogFilePath();
    if (!path.length) return @"";
    NSFileHandle *handle =
        [NSFileHandle fileHandleForReadingAtPath:path];
    if (!handle) return @"";
    unsigned long long size = [handle seekToEndOfFile];
    unsigned long long start = size > 262144 ? size - 262144 : 0;
    [handle seekToFileOffset:start];
    NSData *data = [handle readDataToEndOfFile];
    [handle closeFile];
    return [[NSString alloc] initWithData:data
        encoding:NSUTF8StringEncoding] ?: @"";
}

static NSArray<NSString *> *BCDiagLastLaunchLines(void) {
    NSString *text = BCDiagLogText();
    if (!text.length) return @[];
    NSArray<NSString *> *lines =
        [text componentsSeparatedByString:@"\n"];
    NSInteger start = 0;
    for (NSInteger i = (NSInteger)lines.count - 1; i >= 0; i--) {
        if ([lines[i] containsString:@"=== launch"]) {
            start = i;
            break;
        }
    }
    return [lines subarrayWithRange:
        NSMakeRange((NSUInteger)start, lines.count - (NSUInteger)start)];
}

static NSString *BCDiagPreviousSummary(void) {
    NSString *text = BCDiagReadState(@"baccus-diag-last");
    if (!text.length) return @"前回: なし";
    int level = 0;
    int step = 0;
    int survived = 0;
    NSString *stepName = @"";
    for (NSString *part in [text componentsSeparatedByString:@" "]) {
        if ([part hasPrefix:@"level="])
            level = [part substringFromIndex:6].intValue;
        if ([part hasPrefix:@"step="])
            step = [part substringFromIndex:5].intValue;
        if ([part hasPrefix:@"stepName="])
            stepName = [part substringFromIndex:9];
        if ([part hasPrefix:@"survived="])
            survived = [part substringFromIndex:9].intValue;
    }
    NSMutableString *summary = [NSMutableString stringWithFormat:
        @"前回: level=%d step=%d %@ ", level, step, stepName];
    if (survived > 0)
        [summary appendFormat:@"%d秒生存", survived];
    else
        [summary appendString:@"生存確認前に終了"];
    NSArray<NSString *> *lines = BCDiagLastLaunchLines();
    NSString *signal = nil;
    NSString *lastStep = nil;
    NSString *lastHeartbeat = nil;
    NSString *lastLine = nil;
    for (NSString *line in lines) {
        if (!line.length) continue;
        lastLine = line;
        if ([line containsString:@" SIGNAL "]
            || [line containsString:@" EXCEPTION "])
            signal = line;
        if ([line containsString:@"DIAG STEP"]) lastStep = line;
        if ([line containsString:@"heartbeat"]) lastHeartbeat = line;
    }
    if (signal) [summary appendFormat:@"\n%@", signal];
    if (lastStep) [summary appendFormat:@"\n%@", lastStep];
    if (lastHeartbeat) [summary appendFormat:@"\n%@", lastHeartbeat];
    if (lastLine && lastLine != lastHeartbeat && lastLine != signal)
        [summary appendFormat:@"\n最後: %@", lastLine];
    return summary;
}

static NSString *BCDiagLogTail(NSUInteger maxLines) {
    NSArray<NSString *> *lines = BCDiagLastLaunchLines();
    if (lines.count > maxLines)
        lines = [lines subarrayWithRange:
            NSMakeRange(lines.count - maxLines, maxLines)];
    return [lines componentsJoinedByString:@"\n"];
}

@interface BCDiagOverlay : NSObject
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) NSTimer *timer;
@property (nonatomic, strong) CADisplayLink *displayLink;
@property (nonatomic) NSUInteger ticks;
@end

@implementation BCDiagOverlay

+ (instancetype)shared {
    static BCDiagOverlay *overlay;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ overlay = [[BCDiagOverlay alloc] init]; });
    return overlay;
}

- (void)installOnScene:(UIWindowScene *)scene {
    if (self.window) return;
    self.window = [[UIWindow alloc] initWithWindowScene:scene];
    self.window.windowLevel = UIWindowLevelAlert + 1;
    self.window.backgroundColor = [UIColor clearColor];
    self.window.userInteractionEnabled = NO;
    UIViewController *root = [[UIViewController alloc] init];
    root.view.backgroundColor = [UIColor clearColor];
    root.view.userInteractionEnabled = NO;
    self.window.rootViewController = root;
    self.label = [[UILabel alloc] init];
    self.label.numberOfLines = 0;
    self.label.font = [UIFont monospacedSystemFontOfSize:9
        weight:UIFontWeightRegular];
    self.label.textColor = [UIColor whiteColor];
    self.label.backgroundColor =
        [[UIColor blackColor] colorWithAlphaComponent:0.72];
    self.label.autoresizingMask = UIViewAutoresizingFlexibleWidth
        | UIViewAutoresizingFlexibleTopMargin;
    [root.view addSubview:self.label];
    self.window.hidden = NO;
    if (!BCDiagStageStart) BCDiagStageStart = [NSDate date];
    self.displayLink = [CADisplayLink displayLinkWithTarget:self
        selector:@selector(frame)];
    [self.displayLink addToRunLoop:[NSRunLoop mainRunLoop]
        forMode:NSRunLoopCommonModes];
    self.timer = [NSTimer scheduledTimerWithTimeInterval:0.25
        target:self selector:@selector(tick) userInfo:nil repeats:YES];
    BCStartupLog(@"DIAG overlay installed");
    [self tick];
}

- (void)frame {
    BCNoteFrame();
}

- (void)tick {
    self.ticks++;
    NSTimeInterval elapsed =
        -[BCDiagStageStart timeIntervalSinceNow];
    if (elapsed >= 10 && !BCDiagSurvived10Logged) {
        BCDiagSurvived10Logged = YES;
        BCDiagMarkSurvived(10);
    }
    if (elapsed >= 20 && !BCDiagSurvived20Logged) {
        BCDiagSurvived20Logged = YES;
        BCDiagMarkSurvived(20);
    }
    if (elapsed >= 60 && !BCDiagSurvived60Logged) {
        BCDiagSurvived60Logged = YES;
        BCDiagMarkSurvived(60);
    }
    CGRect bounds = self.window.bounds;
    CGFloat height = MIN(240, bounds.size.height * 0.42);
    self.label.frame = CGRectMake(0, bounds.size.height - height,
        bounds.size.width, height);
    self.label.text = [NSString stringWithFormat:
        @"DIAG2 level=%d step=%d %@ elapsed=%.0fs %@\n%@",
        BCDiagCurrentLevel, BCDiagStep, BCDiagStepName, elapsed,
        BCDiagMonitorSummary(), BCDiagLogTail(12)];
}

@end

void BCDiagInstallOverlay(UIWindowScene *scene) {
    if (!BCDiagEnabled() || !scene) return;
    [[BCDiagOverlay shared] installOnScene:scene];
}

@interface BCDiagViewController : UIViewController
@property (nonatomic, strong) UILabel *previousLabel;
@property (nonatomic, strong) UITextView *logView;
@property (nonatomic, strong) UILabel *statusLabel;
@end

@implementation BCDiagViewController

- (UIButton *)buttonWithTitle:(NSString *)title
    action:(SEL)action tag:(NSInteger)tag size:(CGFloat)size {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:size];
    button.titleLabel.numberOfLines = 0;
    button.contentHorizontalAlignment =
        UIControlContentHorizontalAlignmentLeft;
    button.tag = tag;
    [button addTarget:self action:action
        forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)refresh {
    self.previousLabel.text = BCDiagPreviousSummary();
    self.logView.text = BCDiagLogTail(300);
    NSRange end = NSMakeRange(self.logView.text.length, 0);
    [self.logView scrollRangeToVisible:end];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    UILabel *title = [[UILabel alloc] init];
#ifdef BACCUS_DIAG2
    title.text = @"Baccus 診断版2 1.0";
#else
    title.text = @"Baccus 診断版 1.0";
#endif
    title.font = [UIFont boldSystemFontOfSize:22];
    self.previousLabel = [[UILabel alloc] init];
    self.previousLabel.numberOfLines = 0;
    self.previousLabel.font = [UIFont monospacedSystemFontOfSize:11
        weight:UIFontWeightRegular];
    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.font = [UIFont systemFontOfSize:13];
    self.statusLabel.text =
        @"まず「自動段階実行」を1回。タップすると終了します。"
        @"もう一度アイコンをタップすると段階が進みます。"
        @"落ちたら再起動すると前回結果とログが出ます。";
    NSMutableArray *items = [NSMutableArray arrayWithObjects:
        title, self.previousLabel, self.statusLabel,
        [self buttonWithTitle:@"自動段階実行（推奨・これ1回）"
            action:@selector(armLevel:) tag:20 size:19],
        [self buttonWithTitle:@"1: XUL読み込み・シンボル確認（この画面で実行）"
            action:@selector(runDlopen) tag:1 size:15],
        [self buttonWithTitle:@"2: Gecko初期化のみ（ブラウザ画面なし）"
            action:@selector(armLevel:) tag:2 size:15],
        [self buttonWithTitle:@"3: ブラウザ画面のみ（エンジン開始・タブなし）"
            action:@selector(armLevel:) tag:3 size:15],
        [self buttonWithTitle:@"4: ブラウザ画面＋エンジン開始（タブなし）"
            action:@selector(armLevel:) tag:4 size:15],
        [self buttonWithTitle:@"5: 通常起動"
            action:@selector(armLevel:) tag:5 size:15],
        nil];
    NSArray<NSString *> *steps = @[
        @"段階1で停止: 画面描画確認",
        @"段階2で停止: エンジン開始",
        @"段階3で停止: セッション作成",
        @"段階4で停止: GeckoViewOpenWindow",
        @"段階5で停止: Web表示を画面へ追加",
        @"段階6で停止: about:blank表示",
        @"段階7で停止: ホーム表示",
        @"段階8で停止: 通常表示",
    ];
    for (NSUInteger i = 0; i < steps.count; i++)
        [items addObject:[self buttonWithTitle:steps[i]
            action:@selector(armLevel:) tag:(NSInteger)(21 + i) size:13]];
    [items addObject:[self buttonWithTitle:@"ログを共有"
        action:@selector(shareLog) tag:0 size:15]];
    [items addObject:[self buttonWithTitle:@"ログ消去"
        action:@selector(clearLog) tag:0 size:15]];
    UIStackView *stack = [[UIStackView alloc]
        initWithArrangedSubviews:items];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    UIScrollView *scroll = [[UIScrollView alloc] init];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:scroll];
    [scroll addSubview:stack];
    self.logView = [[UITextView alloc] init];
    self.logView.editable = NO;
    self.logView.font = [UIFont monospacedSystemFontOfSize:10
        weight:UIFontWeightRegular];
    self.logView.backgroundColor =
        [UIColor colorWithWhite:0.94 alpha:1];
    self.logView.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.logView];
    UILayoutGuide *safe = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.topAnchor constraintEqualToAnchor:safe.topAnchor
            constant:12],
        [scroll.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor
            constant:16],
        [scroll.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor
            constant:-16],
        [scroll.heightAnchor constraintEqualToAnchor:safe.heightAnchor
            multiplier:0.52],
        [stack.topAnchor constraintEqualToAnchor:scroll.topAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.trailingAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.bottomAnchor],
        [stack.widthAnchor constraintEqualToAnchor:scroll.widthAnchor],
        [self.logView.topAnchor constraintEqualToAnchor:scroll.bottomAnchor
            constant:12],
        [self.logView.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor
            constant:8],
        [self.logView.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor
            constant:-8],
        [self.logView.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor
            constant:-8],
    ]];
    [self refresh];
}

- (void)runDlopen {
    BCDiagSetLevel(1);
    BCDiagMarkStart(1);
    self.statusLabel.text = @"1: 実行中";
    [self refresh];
    dispatch_async(dispatch_get_global_queue(
        QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *result = BCDiagDlopenCheck();
        dispatch_async(dispatch_get_main_queue(), ^{
            BCDiagMarkSurvived(1);
            self.statusLabel.text = result;
            [self refresh];
        });
    });
}

- (void)armLevel:(UIButton *)sender {
    int level = (int)sender.tag;
    BCDiagWriteState(@"baccus-diag-armed",
        [NSString stringWithFormat:@"%d\n", level]);
    BCStartupLog([NSString stringWithFormat:
        @"DIAG armed level=%d", level]);
    exit(0);
}

- (void)shareLog {
    NSString *path = BCStartupLogFilePath();
    if (!path.length) return;
    UIActivityViewController *share = [[UIActivityViewController alloc]
        initWithActivityItems:@[[NSURL fileURLWithPath:path]]
        applicationActivities:nil];
    share.popoverPresentationController.sourceView = self.view;
    [self presentViewController:share animated:YES completion:nil];
}

- (void)clearLog {
    NSString *path = BCStartupLogFilePath();
    if (path.length)
        [@"" writeToFile:path atomically:YES
            encoding:NSUTF8StringEncoding error:nil];
    NSFileManager *fm = [NSFileManager defaultManager];
    [fm removeItemAtPath:BCDiagStatePath(@"baccus-diag-last") error:nil];
    [fm removeItemAtPath:BCDiagStatePath(@"baccus-diag-armed") error:nil];
    BCStartupLog(@"DIAG log cleared");
    [self refresh];
}

@end

UIViewController *BCDiagMakeViewController(void) {
    return [[BCDiagViewController alloc] init];
}

@interface BCDiagSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) id<BCSceneConnecting> forward;
@end

@implementation BCDiagSceneDelegate

- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)connectionOptions {
    BCStartupLog(@"DIAG scene willConnect forward");
    Class cls = NSClassFromString(@"BCSceneDelegate");
    self.forward = [[cls alloc] init];
    [self.forward scene:scene willConnectToSession:session
        options:connectionOptions];
}

- (void)scene:(UIScene *)scene
    openURLContexts:(NSSet<UIOpenURLContext *> *)URLContexts {
    if ([self.forward respondsToSelector:
            @selector(scene:openURLContexts:)])
        [self.forward scene:scene openURLContexts:URLContexts];
}

- (void)scene:(UIScene *)scene
    continueUserActivity:(NSUserActivity *)userActivity {
    if ([self.forward respondsToSelector:
            @selector(scene:continueUserActivity:)])
        [self.forward scene:scene continueUserActivity:userActivity];
}

- (void)sceneDidDisconnect:(UIScene *)scene {
    if ([self.forward respondsToSelector:@selector(sceneDidDisconnect:)])
        [self.forward sceneDidDisconnect:scene];
}

@end

int BCDiagMain(int argc, char *argv[]) {
    BCStartupLog(@"DIAG screen main enter");
    return UIApplicationMain(argc, argv, nil, @"BCAppDelegate");
}
