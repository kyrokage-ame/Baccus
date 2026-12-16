#import "Diag.h"
#import "gecko/BCGecko.h"
#import <fcntl.h>
#import <unistd.h>
#import <stdlib.h>

static int BCDiagCurrentLevel = 0;
static NSDate *BCDiagStageStart = nil;
static BOOL BCDiagSurvivedLogged = NO;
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

void BCDiagMarkStart(int level) {
    BCDiagStageStart = [NSDate date];
    BCDiagSurvivedLogged = NO;
    BCDiagSurvived60Logged = NO;
    BCDiagWriteState(@"baccus-diag-last",
        [NSString stringWithFormat:@"level=%d started=%.0f survived=0\n",
            level, BCDiagStageStart.timeIntervalSince1970]);
    BCStartupLog([NSString stringWithFormat:
        @"DIAG RUN level=%d start", level]);
}

static void BCDiagMarkSurvived(int seconds) {
    NSString *text = BCDiagReadState(@"baccus-diag-last") ?: @"";
    text = [text stringByReplacingOccurrencesOfString:@"survived=0"
        withString:[NSString stringWithFormat:@"survived=%d", seconds]];
    BCDiagWriteState(@"baccus-diag-last", text);
    BCStartupLog([NSString stringWithFormat:
        @"DIAG SURVIVED %ds level=%d", seconds, BCDiagCurrentLevel]);
}

static NSString *BCDiagPreviousSummary(void) {
    NSString *text = BCDiagReadState(@"baccus-diag-last");
    if (!text.length) return @"前回: なし";
    int level = 0;
    int survived = 0;
    for (NSString *part in [text componentsSeparatedByString:@" "]) {
        if ([part hasPrefix:@"level="]) level = [part substringFromIndex:6].intValue;
        if ([part hasPrefix:@"survived="])
            survived = [part substringFromIndex:9].intValue;
    }
    if (survived > 0)
        return [NSString stringWithFormat:
            @"前回: level=%d %d秒生存", level, survived];
    return [NSString stringWithFormat:
        @"前回: level=%d 生存確認前に終了（クラッシュ疑い）", level];
}

static NSString *BCDiagLogTail(NSUInteger maxLines) {
    NSString *path = BCStartupLogFilePath();
    NSString *text = path.length
        ? [NSString stringWithContentsOfFile:path
            encoding:NSUTF8StringEncoding error:nil] : nil;
    if (!text.length) return @"";
    NSArray<NSString *> *lines =
        [text componentsSeparatedByString:@"\n"];
    if (lines.count > maxLines)
        lines = [lines subarrayWithRange:
            NSMakeRange(lines.count - maxLines, maxLines)];
    return [lines componentsJoinedByString:@"\n"];
}

@interface BCDiagOverlay : NSObject
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) UILabel *label;
@property (nonatomic, strong) NSTimer *timer;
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
    self.timer = [NSTimer scheduledTimerWithTimeInterval:0.5
        target:self selector:@selector(tick) userInfo:nil repeats:YES];
    [self tick];
}

- (void)tick {
    self.ticks++;
    NSTimeInterval elapsed =
        -[BCDiagStageStart timeIntervalSinceNow];
    if (self.ticks % 2 == 0)
        BCStartupLog([NSString stringWithFormat:
            @"DIAG heartbeat level=%d elapsed=%.0fs",
            BCDiagCurrentLevel, elapsed]);
    if (elapsed >= 20 && !BCDiagSurvivedLogged) {
        BCDiagSurvivedLogged = YES;
        BCDiagMarkSurvived(20);
    }
    if (elapsed >= 60 && !BCDiagSurvived60Logged) {
        BCDiagSurvived60Logged = YES;
        BCDiagMarkSurvived(60);
    }
    CGRect bounds = self.window.bounds;
    CGFloat height = MIN(190, bounds.size.height * 0.34);
    self.label.frame = CGRectMake(0, bounds.size.height - height,
        bounds.size.width, height);
    self.label.text = [NSString stringWithFormat:
        @"DIAG level=%d elapsed=%.0fs\n%@",
        BCDiagCurrentLevel, elapsed, BCDiagLogTail(14)];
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
    action:(SEL)action tag:(NSInteger)tag {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:17];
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
    self.logView.text = BCDiagLogTail(200);
    NSRange end = NSMakeRange(self.logView.text.length, 0);
    [self.logView scrollRangeToVisible:end];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor whiteColor];
    UILabel *title = [[UILabel alloc] init];
    title.text = @"Baccus 診断版 1.0";
    title.font = [UIFont boldSystemFontOfSize:22];
    self.previousLabel = [[UILabel alloc] init];
    self.previousLabel.numberOfLines = 0;
    self.previousLabel.font = [UIFont systemFontOfSize:15];
    self.statusLabel = [[UILabel alloc] init];
    self.statusLabel.numberOfLines = 0;
    self.statusLabel.font = [UIFont systemFontOfSize:13];
    self.statusLabel.text =
        @"2〜5をタップすると終了します。もう一度アイコンをタップしてください。"
        @"落ちたら再起動するとここに前回結果とログが出ます。";
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[
        title,
        self.previousLabel,
        self.statusLabel,
        [self buttonWithTitle:@"1: XUL読み込み・シンボル確認（この画面で実行）"
            action:@selector(runDlopen) tag:1],
        [self buttonWithTitle:@"2: Gecko初期化のみ（ブラウザUIなし）"
            action:@selector(armLevel:) tag:2],
        [self buttonWithTitle:@"3: ブラウザUI＋エンジン開始（タブなし）"
            action:@selector(armLevel:) tag:3],
        [self buttonWithTitle:@"4: タブ作成＋about:blank表示"
            action:@selector(armLevel:) tag:4],
        [self buttonWithTitle:@"5: 通常起動"
            action:@selector(armLevel:) tag:5],
        [self buttonWithTitle:@"ログを共有"
            action:@selector(shareLog) tag:0],
        [self buttonWithTitle:@"ログ消去"
            action:@selector(clearLog) tag:0],
    ]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:stack];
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
        [stack.topAnchor constraintEqualToAnchor:safe.topAnchor
            constant:12],
        [stack.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor
            constant:16],
        [stack.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor
            constant:-16],
        [self.logView.topAnchor constraintEqualToAnchor:stack.bottomAnchor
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
@property (nonatomic, strong) UIWindow *window;
@end

@implementation BCDiagSceneDelegate

- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)connectionOptions {
    BCStartupLog(@"DIAG scene willConnect");
    self.window = [[UIWindow alloc]
        initWithWindowScene:(UIWindowScene *)scene];
    self.window.rootViewController = BCDiagMakeViewController();
    [self.window makeKeyAndVisible];
}

@end

@interface BCDiagAppDelegate : UIResponder <UIApplicationDelegate>
@end

@implementation BCDiagAppDelegate

- (BOOL)application:(UIApplication *)application
    didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    BCStartupLog(@"DIAG app didFinishLaunching");
    return YES;
}

- (UISceneConfiguration *)application:(UIApplication *)application
    configurationForConnectingSceneSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)options {
    UISceneConfiguration *config = [[UISceneConfiguration alloc]
        initWithName:@"Default Configuration" sessionRole:session.role];
    config.delegateClass = [BCDiagSceneDelegate class];
    return config;
}

@end

int BCDiagMain(int argc, char *argv[]) {
    BCStartupLog(@"DIAG screen main enter");
    return UIApplicationMain(argc, argv, nil, @"BCDiagAppDelegate");
}
