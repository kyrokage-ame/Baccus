#import "Engine.h"
#import "gecko/BCGecko.h"
#import <objc/runtime.h>
#import <dlfcn.h>
#import <string.h>
#import <sys/stat.h>

static NSError *BCEngineError(NSString *message) {
    return [NSError errorWithDomain:@"BaccusEngine" code:1
        userInfo:@{NSLocalizedDescriptionKey: message ?: @""}];
}

@interface BCEngineSession ()
@property (nonatomic, strong) id<BCGeckoBackendSession> backendSession;
@property (nonatomic, strong) UIView *placeholderView;
@property (nonatomic, strong) UILabel *placeholderLabel;
@property (nonatomic, copy, readwrite) NSString *urlString;
@property (nonatomic, copy, readwrite) NSString *title;
@property (nonatomic, copy, readwrite) NSString *faviconURLString;
@property (nonatomic, readwrite) double progress;
@property (nonatomic, readwrite) BOOL loading;
@property (nonatomic, readwrite) BOOL canGoBack;
@property (nonatomic, readwrite) BOOL canGoForward;
@property (nonatomic, readwrite) BOOL isPrivate;
@property (nonatomic, readwrite) BOOL suspended;
@property (nonatomic) BOOL closed;
@end

@implementation BCEngineSession

- (instancetype)initWithPrivate:(BOOL)isPrivate
    delegate:(id<BCEngineSessionDelegate>)delegate {
    if ((self = [super init])) {
        _isPrivate = isPrivate;
        _delegate = delegate;
        _urlString = @"";
        _title = @"";
        _zoomScale = 1.0;
        BCEngineRuntime *runtime = [BCEngineRuntime shared];
        BCStartupLog([NSString stringWithFormat:
            @"engine session init private=%d backend=%d", isPrivate,
            runtime.backend != nil]);
        if (runtime.backend) {
            @try {
                _backendSession = [runtime.backend
                    createBackendSessionForEngineSession:self
                    private:isPrivate];
            } @catch (NSException *exception) {
                BCStartupLog([NSString stringWithFormat:
                    @"engine session backend exception name=%@ reason=%@",
                    exception.name, exception.reason]);
                _backendSession = nil;
            }
        }
        BCStartupLog([NSString stringWithFormat:
            @"engine session init done backendAttached=%d",
            _backendSession != nil]);
    }
    return self;
}

- (BOOL)backendAttached {
    return _backendSession != nil;
}

- (UIView *)contentView {
    if (_backendSession.contentView) return _backendSession.contentView;
    if (!_placeholderView) {
        _placeholderView = [[UIView alloc] initWithFrame:CGRectZero];
        _placeholderView.backgroundColor = [UIColor whiteColor];
        _placeholderLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _placeholderLabel.numberOfLines = 0;
        _placeholderLabel.textAlignment = NSTextAlignmentCenter;
        _placeholderLabel.font = [UIFont systemFontOfSize:15];
        _placeholderLabel.textColor = [UIColor darkGrayColor];
        _placeholderLabel.autoresizingMask =
            UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        [_placeholderView addSubview:_placeholderLabel];
    }
    _placeholderLabel.frame = _placeholderView.bounds;
    _placeholderLabel.text = [NSString stringWithFormat:@"%@\n%@",
        [BCEngineRuntime shared].statusText, _urlString ?: @""];
    return _placeholderView;
}

- (void)refreshPlaceholder {
    if (_placeholderLabel)
        _placeholderLabel.text = [NSString stringWithFormat:@"%@\n%@",
            [BCEngineRuntime shared].statusText, _urlString ?: @""];
}

- (void)loadURLString:(NSString *)urlString {
    BCStartupLog([NSString stringWithFormat:
        @"engine loadURLString url=%@ closed=%d backendAttached=%d",
        urlString ?: @"", _closed, _backendSession != nil]);
    if (_closed) return;
    _urlString = [urlString copy] ?: @"";
    _progress = 0;
    [self refreshPlaceholder];
    if (_backendSession) [_backendSession loadURLString:_urlString];
    else [self backendDidFailWithError:
        BCEngineError([BCEngineRuntime shared].statusText)];
}

- (void)loadHTMLString:(NSString *)html
    baseURLString:(NSString *)baseURLString {
    if (_closed) return;
    if (baseURLString.length) _urlString = [baseURLString copy];
    [self refreshPlaceholder];
    if ([_backendSession respondsToSelector:
            @selector(loadHTMLString:baseURLString:)]) {
        [_backendSession loadHTMLString:html ?: @""
            baseURLString:baseURLString ?: @""];
    } else if (_backendSession) {
        NSString *data = [html dataUsingEncoding:NSUTF8StringEncoding]
            ? [[html dataUsingEncoding:NSUTF8StringEncoding]
                base64EncodedStringWithOptions:0] : @"";
        [_backendSession loadURLString:
            [@"data:text/html;base64," stringByAppendingString:data ?: @""]];
    } else {
        [self backendDidFailWithError:
            BCEngineError([BCEngineRuntime shared].statusText)];
    }
}

- (void)goBack {
    if (_backendSession && _canGoBack) [_backendSession goBack];
}

- (void)goForward {
    if (_backendSession && _canGoForward) [_backendSession goForward];
}

- (void)reload {
    if (_backendSession) [_backendSession reload];
    else if (_urlString.length) [self loadURLString:_urlString];
}

- (void)stopLoading {
    [_backendSession stopLoading];
    _loading = NO;
}

- (void)close {
    if (_closed) return;
    _closed = YES;
    [_backendSession close];
    _backendSession = nil;
    [_placeholderView removeFromSuperview];
}

- (void)evaluateJavaScript:(NSString *)script
    completion:(void (^)(id result, NSError *error))completion {
    if ([_backendSession respondsToSelector:
            @selector(evaluateJavaScript:completion:)]) {
        [_backendSession evaluateJavaScript:script ?: @""
            completion:completion];
    } else if (completion) {
        completion(nil, BCEngineError([BCEngineRuntime shared].statusText));
    }
}

- (void)findInPage:(NSString *)query forward:(BOOL)forward
    completion:(void (^)(NSInteger count, BOOL found))completion {
    if ([_backendSession respondsToSelector:
            @selector(findInPage:forward:completion:)]) {
        [_backendSession findInPage:query ?: @"" forward:forward
            completion:completion];
        return;
    }
    NSString *escaped = [[query ?: @""
        stringByReplacingOccurrencesOfString:@"\\" withString:@"\\\\"]
        stringByReplacingOccurrencesOfString:@"'" withString:@"\\'"];
    NSString *js = [NSString stringWithFormat:
        @"(function(){var q='%@';var text=document.body?"
        @"document.body.innerText:'';var count=0;var at=0;"
        @"while(true){var i=text.toLowerCase().indexOf(q.toLowerCase(),at);"
        @"if(i<0)break;count++;at=i+Math.max(1,q.length);}"
        @"var found=window.find(q,false,%@,true,false,false,false);"
        @"return [count,found?1:0];})()",
        escaped, forward ? @"false" : @"true"];
    [self evaluateJavaScript:js completion:^(id result, NSError *error) {
        NSInteger count = 0;
        BOOL found = NO;
        if ([result isKindOfClass:[NSArray class]]
            && [result count] >= 2) {
            count = [result[0] integerValue];
            found = [result[1] boolValue];
        } else if ([result respondsToSelector:@selector(integerValue)]) {
            count = [result integerValue];
            found = count > 0;
        }
        if (completion) completion(count, found);
    }];
}

- (void)clearFind {
    [self evaluateJavaScript:
        @"window.getSelection&&window.getSelection().removeAllRanges()"
        completion:nil];
}

- (void)setZoomScale:(double)zoomScale {
    _zoomScale = MAX(0.4, MIN(3.0, zoomScale));
    if ([_backendSession respondsToSelector:@selector(setZoomScale:)])
        [_backendSession setZoomScale:_zoomScale];
    else
        [self evaluateJavaScript:[NSString stringWithFormat:
            @"document.documentElement.style.zoom='%g'", _zoomScale]
            completion:nil];
}

- (void)setUserAgentOverride:(NSString *)userAgentOverride {
    _userAgentOverride = [userAgentOverride copy];
    if ([_backendSession respondsToSelector:@selector(setUserAgentOverride:)])
        [_backendSession setUserAgentOverride:_userAgentOverride];
}

- (void)setDesktopUserAgentEnabled:(BOOL)enabled {
    self.userAgentOverride = enabled
        ? [BCEngineRuntime desktopUserAgent] : nil;
}

- (void)setContentInset:(UIEdgeInsets)inset {
    if ([_backendSession respondsToSelector:@selector(setContentInset:)])
        [_backendSession setContentInset:inset];
}

- (void)setJavaScriptEnabled:(BOOL)enabled {
    if ([_backendSession respondsToSelector:@selector(setJavaScriptEnabled:)])
        [_backendSession setJavaScriptEnabled:enabled];
}

- (void)suspend {
    _suspended = YES;
    [_backendSession stopLoading];
    if ([_backendSession respondsToSelector:@selector(suspend)])
        [_backendSession suspend];
}

- (void)resume {
    _suspended = NO;
    if ([_backendSession respondsToSelector:@selector(resume)])
        [_backendSession resume];
}

- (void)snapshotWithCompletion:(void (^)(UIImage *image))completion {
    if (!completion) return;
    if ([_backendSession respondsToSelector:
            @selector(snapshotWithCompletion:)]) {
        [_backendSession snapshotWithCompletion:completion];
        return;
    }
    UIView *view = self.contentView;
    CGSize size = view.bounds.size;
    if (size.width < 1 || size.height < 1) {
        completion(nil);
        return;
    }
    CGFloat scale = MIN(1.0, 320.0 / size.width);
    UIGraphicsBeginImageContextWithOptions(size, YES, scale);
    [view drawViewHierarchyInRect:view.bounds afterScreenUpdates:NO];
    UIImage *image = UIGraphicsGetImageFromCurrentImageContext();
    UIGraphicsEndImageContext();
    completion(image);
}

- (BOOL)backendShouldLoadURLString:(NSString *)urlString
    isNewWindow:(BOOL)isNewWindow {
    if ([_delegate respondsToSelector:
            @selector(engineSession:shouldLoadURLString:isNewWindow:)])
        return [_delegate engineSession:self
            shouldLoadURLString:urlString ?: @"" isNewWindow:isNewWindow];
    return YES;
}

- (void)backendDidStartLoad {
    _loading = YES;
    if ([_delegate respondsToSelector:@selector(engineSessionDidStartLoad:)])
        [_delegate engineSessionDidStartLoad:self];
}

- (void)backendDidCommitURLString:(NSString *)urlString {
    if (urlString.length) _urlString = [urlString copy];
    [self refreshPlaceholder];
    if ([_delegate respondsToSelector:
            @selector(engineSession:didCommitURLString:)])
        [_delegate engineSession:self didCommitURLString:_urlString];
}

- (void)backendDidFinishLoad {
    _loading = NO;
    _progress = 1.0;
    if ([_delegate respondsToSelector:@selector(engineSessionDidFinishLoad:)])
        [_delegate engineSessionDidFinishLoad:self];
}

- (void)backendDidFailWithError:(NSError *)error {
    _loading = NO;
    if ([_delegate respondsToSelector:
            @selector(engineSession:didFailWithError:)])
        [_delegate engineSession:self didFailWithError:error];
}

- (void)backendDidChangeTitle:(NSString *)title {
    _title = [title copy] ?: @"";
    if ([_delegate respondsToSelector:
            @selector(engineSession:didChangeTitle:)])
        [_delegate engineSession:self didChangeTitle:_title];
}

- (void)backendDidChangeURLString:(NSString *)urlString {
    if (urlString.length) _urlString = [urlString copy];
    [self refreshPlaceholder];
    if ([_delegate respondsToSelector:
            @selector(engineSession:didChangeURLString:)])
        [_delegate engineSession:self didChangeURLString:_urlString];
}

- (void)backendDidChangeProgress:(double)progress {
    _progress = MAX(0.0, MIN(1.0, progress));
    _loading = _progress < 1.0;
    if ([_delegate respondsToSelector:
            @selector(engineSession:didChangeProgress:)])
        [_delegate engineSession:self didChangeProgress:_progress];
}

- (void)backendDidChangeFaviconURLString:(NSString *)urlString {
    _faviconURLString = [urlString copy];
    if ([_delegate respondsToSelector:
            @selector(engineSession:didChangeFaviconURLString:)])
        [_delegate engineSession:self didChangeFaviconURLString:_faviconURLString];
}

- (void)backendUpdateNavigationStateCanGoBack:(BOOL)canGoBack
    canGoForward:(BOOL)canGoForward loading:(BOOL)loading {
    _canGoBack = canGoBack;
    _canGoForward = canGoForward;
    _loading = loading;
}

- (void)backendDidRequestNewTabWithURLString:(NSString *)urlString {
    if ([_delegate respondsToSelector:
            @selector(engineSession:didRequestNewTabWithURLString:)])
        [_delegate engineSession:self
            didRequestNewTabWithURLString:urlString ?: @""];
}

- (void)backendDidRequestDownloadURLString:(NSString *)urlString
    suggestedFilename:(NSString *)suggestedFilename {
    if ([_delegate respondsToSelector:
            @selector(engineSession:didRequestDownloadURLString:suggestedFilename:)])
        [_delegate engineSession:self
            didRequestDownloadURLString:urlString ?: @""
            suggestedFilename:suggestedFilename ?: @""];
}

- (void)backendDidReceiveScriptMessageWithName:(NSString *)name body:(id)body {
    if ([_delegate respondsToSelector:
            @selector(engineSession:didReceiveScriptMessageWithName:body:)])
        [_delegate engineSession:self
            didReceiveScriptMessageWithName:name ?: @"" body:body];
}

- (void)backendRunJavaScriptAlertWithMessage:(NSString *)message
    completion:(void (^)(void))completion {
    if ([_delegate respondsToSelector:
            @selector(engineSession:runJavaScriptAlertWithMessage:completion:)])
        [_delegate engineSession:self
            runJavaScriptAlertWithMessage:message ?: @"" completion:completion];
    else if (completion) completion();
}

- (void)backendRunJavaScriptConfirmWithMessage:(NSString *)message
    completion:(void (^)(BOOL))completion {
    if ([_delegate respondsToSelector:
            @selector(engineSession:runJavaScriptConfirmWithMessage:completion:)])
        [_delegate engineSession:self
            runJavaScriptConfirmWithMessage:message ?: @"" completion:completion];
    else if (completion) completion(NO);
}

- (void)backendRunJavaScriptPromptWithMessage:(NSString *)message
    defaultText:(NSString *)defaultText
    completion:(void (^)(NSString *))completion {
    if ([_delegate respondsToSelector:
            @selector(engineSession:runJavaScriptPromptWithMessage:defaultText:completion:)])
        [_delegate engineSession:self
            runJavaScriptPromptWithMessage:message ?: @""
            defaultText:defaultText ?: @"" completion:completion];
    else if (completion) completion(nil);
}

- (void)backendDidCrash {
    BCStartupLog([NSString stringWithFormat:
        @"engine backendDidCrash url=%@ %@", _urlString ?: @"",
        BCMonitorSummary()]);
    _loading = NO;
    if ([_delegate respondsToSelector:@selector(engineSessionDidCrash:)])
        [_delegate engineSessionDidCrash:self];
}

@end

@interface BCEngineRuntime ()
@property (nonatomic, strong, readwrite) id<BCGeckoBackend> backend;
@property (nonatomic, readwrite) BOOL geckoStarted;
@property (nonatomic, copy) NSString *startErrorText;
@end

@implementation BCEngineRuntime

+ (instancetype)shared {
    static BCEngineRuntime *shared = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [[BCEngineRuntime alloc] init]; });
    return shared;
}

+ (NSString *)desktopUserAgent {
    return @"Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:162.0) "
        @"Gecko/20100101 Firefox/162.0 Baccus/1.0";
}

+ (NSString *)chromeDesktopUserAgent {
    return @"Mozilla/5.0 (Windows NT 10.0; Win64; x64) "
        @"AppleWebKit/537.36 (KHTML, like Gecko) "
        @"Chrome/140.0.0.0 Safari/537.36";
}

- (instancetype)init {
    if ((self = [super init])) {
        Class backendClass = NSClassFromString(@"BCGeckoBackend");
        BCStartupLog([NSString stringWithFormat:
            @"engine runtime init backendClass=%d",
            backendClass != nil]);
        if (backendClass
            && [backendClass conformsToProtocol:@protocol(BCGeckoBackend)])
            _backend = [[backendClass alloc] init];
        BCStartupLog([NSString stringWithFormat:
            @"engine runtime init done backend=%d", _backend != nil]);
    }
    return self;
}

- (BOOL)geckoAvailable {
    return _backend != nil;
}

- (NSString *)statusText {
    if (BCGeckoDisabled()) return @"Geckoを起動できませんでした";
    if (BCStartupSessionHeld()) return @"ページ表示を止めています";
    if ([_backend respondsToSelector:@selector(statusText)]) {
        NSString *text = [_backend statusText];
        if (text.length) return text;
    }
    if (_geckoStarted) return @"Gecko";
    if (_backend) return @"Gecko起動待ち";
    if (dlsym(RTLD_DEFAULT, "MainProcessInit")
        || dlsym(RTLD_DEFAULT, "GeckoViewOpenWindow"))
        return @"Gecko本体あり・シェル統合待ち";
    return @"Gecko未統合";
}

- (NSString *)profileDir {
    return [BCGeckoProfileDirectory()
        stringByAppendingPathComponent:@"Profile"];
}

- (NSString *)extensionsDir {
    return [self.profileDir stringByAppendingPathComponent:@"extensions"];
}

- (NSString *)disabledExtensionsDir {
    return [self.profileDir
        stringByAppendingPathComponent:@"extensions-disabled"];
}

- (NSString *)prefLiteral:(id)value {
    if ([value isKindOfClass:[NSString class]]) {
        NSString *escaped = [[value
            stringByReplacingOccurrencesOfString:@"\\" withString:@"\\\\"]
            stringByReplacingOccurrencesOfString:@"\"" withString:@"\\\""];
        escaped = [escaped stringByReplacingOccurrencesOfString:@"\n"
            withString:@"\\n"];
        return [NSString stringWithFormat:@"\"%@\"", escaped];
    }
    if ([value isKindOfClass:[NSNumber class]]) {
        const char *type = [value objCType];
        if (type && (strcmp(type, @encode(BOOL)) == 0
            || strcmp(type, "c") == 0 || strcmp(type, "B") == 0))
            return [value boolValue] ? @"true" : @"false";
        double number = [value doubleValue];
        if (number == (double)(long long)number)
            return [NSString stringWithFormat:@"%lld", (long long)number];
        return [NSString stringWithFormat:@"%g", number];
    }
    return nil;
}

- (void)prepareProfileDirs {
    NSFileManager *fm = [NSFileManager defaultManager];
    for (NSString *dir in @[self.profileDir, self.extensionsDir,
            self.disabledExtensionsDir,
            [self.profileDir stringByAppendingPathComponent:@"chrome"]]) {
        [fm createDirectoryAtPath:dir withIntermediateDirectories:YES
            attributes:nil error:nil];
    }
    static BOOL dbChecked = NO;
    if (dbChecked) return;
    dbChecked = YES;
    for (NSString *name in @[@"cookies.sqlite", @"storage.sqlite",
            @"permissions.sqlite", @"places.sqlite", @"favicons.sqlite",
            @"webappsstore.sqlite", @"protections.sqlite"]) {
        NSString *path = [self.profileDir
            stringByAppendingPathComponent:name];
        struct stat st;
        if (stat(path.fileSystemRepresentation, &st) != 0) continue;
        if ((st.st_mode & 0200) == 0) {
            chmod(path.fileSystemRepresentation, 0600);
        }
    }
}

- (BOOL)prepareProfileWithPrefs:(NSDictionary *)prefs {
    [self prepareProfileDirs];
    NSMutableString *text = [NSMutableString string];
    NSArray *keys = [prefs.allKeys sortedArrayUsingSelector:
        @selector(compare:)];
    for (NSString *key in keys) {
        NSString *literal = [self prefLiteral:prefs[key]];
        if (!literal) continue;
        [text appendFormat:@"user_pref(\"%@\", %@);\n", key, literal];
    }
    NSString *path = [self.profileDir
        stringByAppendingPathComponent:@"user.js"];
    NSString *existing = [NSString stringWithContentsOfFile:path
        encoding:NSUTF8StringEncoding error:nil];
    if ([existing isEqualToString:text]) return YES;
    return [text writeToFile:path atomically:YES
        encoding:NSUTF8StringEncoding error:nil];
}

- (void)startWithPrefs:(NSDictionary *)prefs
    completion:(void (^)(BOOL started, NSError *error))completion {
    BCStartupLog([NSString stringWithFormat:
        @"engine runtime start prefs=%lu backend=%d profileDir=%@",
        (unsigned long)prefs.count, _backend != nil,
        self.profileDir ?: @""]);
    [self prepareProfileWithPrefs:prefs];
    BCStartupLog(@"engine runtime profile prepared");
    if (BCGeckoDisabled()) {
        _geckoStarted = NO;
        _startErrorText = BCStartupModeReason();
        if (completion)
            completion(NO, BCEngineError(BCStartupModeReason()));
        return;
    }
    if (!_backend) {
        if (completion)
            completion(NO, BCEngineError(self.statusText));
        return;
    }
    __weak BCEngineRuntime *weak = self;
    @try {
        [_backend startWithProfileDir:self.profileDir prefs:prefs
            completion:^(BOOL started, NSError *error) {
                weak.geckoStarted = started;
                weak.startErrorText = error.localizedDescription;
                if (completion) completion(started, error);
            }];
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"engine runtime start exception name=%@ reason=%@",
            exception.name, exception.reason]);
        _geckoStarted = NO;
        _startErrorText = exception.reason;
        if (completion)
            completion(NO, BCEngineError(
                @"Geckoを起動できませんでした。"));
    }
}

- (void)applyPrefs:(NSDictionary *)prefs {
    [self prepareProfileWithPrefs:prefs];
    if ([_backend respondsToSelector:@selector(applyPrefs:)])
        [_backend applyPrefs:prefs];
}

- (BCEngineSession *)createSessionPrivate:(BOOL)isPrivate
    delegate:(id<BCEngineSessionDelegate>)delegate {
    return [[BCEngineSession alloc] initWithPrivate:isPrivate
        delegate:delegate];
}

- (NSString *)extensionFileNameForId:(NSString *)extensionId {
    NSString *safe = [[extensionId ?: @""
        componentsSeparatedByCharactersInSet:
            [NSCharacterSet characterSetWithCharactersInString:@"/\\"]]
        componentsJoinedByString:@"_"];
    return [safe stringByAppendingString:@".xpi"];
}

- (BOOL)placeExtensionFileAtPath:(NSString *)path
    extensionId:(NSString *)extensionId {
    if (!path.length || !extensionId.length) return NO;
    [self prepareProfileDirs];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *name = [self extensionFileNameForId:extensionId];
    NSString *dest = [self.extensionsDir stringByAppendingPathComponent:name];
    NSString *disabled = [self.disabledExtensionsDir
        stringByAppendingPathComponent:name];
    [fm removeItemAtPath:disabled error:nil];
    if ([dest isEqualToString:path]) return YES;
    [fm removeItemAtPath:dest error:nil];
    return [fm copyItemAtPath:path toPath:dest error:nil];
}

- (BOOL)installExtensionFileAtPath:(NSString *)path
    extensionId:(NSString *)extensionId {
    [self extensionUUIDForId:extensionId];
    return [self placeExtensionFileAtPath:path extensionId:extensionId];
}

- (void)installExtensionFileAtPath:(NSString *)path
    extensionId:(NSString *)extensionId
    completion:(void (^)(BOOL installed, NSError *error))completion {
    BOOL placed = [self installExtensionFileAtPath:path
        extensionId:extensionId];
    if (!placed) {
        if (completion)
            completion(NO, BCEngineError(@"拡張機能を配置できませんでした"));
        return;
    }
    if (_geckoStarted && [_backend respondsToSelector:
            @selector(installExtensionFileAtPath:extensionId:completion:)]) {
        NSString *dest = [self.extensionsDir stringByAppendingPathComponent:
            [self extensionFileNameForId:extensionId]];
        [_backend installExtensionFileAtPath:dest extensionId:extensionId
            completion:completion];
        return;
    }
    if (completion) completion(YES, nil);
}

- (BOOL)setExtensionEnabled:(BOOL)enabled extensionId:(NSString *)extensionId {
    if (!extensionId.length) return NO;
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *name = [self extensionFileNameForId:extensionId];
    NSString *onPath = [self.extensionsDir stringByAppendingPathComponent:name];
    NSString *offPath = [self.disabledExtensionsDir
        stringByAppendingPathComponent:name];
    [fm createDirectoryAtPath:self.extensionsDir
        withIntermediateDirectories:YES attributes:nil error:nil];
    [fm createDirectoryAtPath:self.disabledExtensionsDir
        withIntermediateDirectories:YES attributes:nil error:nil];
    if (_geckoStarted && [_backend respondsToSelector:
            @selector(setExtensionEnabled:extensionId:completion:)]) {
        [_backend setExtensionEnabled:enabled extensionId:extensionId
            completion:nil];
    }
    if (enabled) {
        if ([fm fileExistsAtPath:onPath]) return YES;
        if (![fm fileExistsAtPath:offPath]) return NO;
        return [fm moveItemAtPath:offPath toPath:onPath error:nil];
    }
    if ([fm fileExistsAtPath:offPath]) return YES;
    if (![fm fileExistsAtPath:onPath]) return NO;
    return [fm moveItemAtPath:onPath toPath:offPath error:nil];
}

- (BOOL)removeExtensionId:(NSString *)extensionId {
    if (!extensionId.length) return NO;
    if (_geckoStarted && [_backend respondsToSelector:
            @selector(removeExtensionId:completion:)])
        [_backend removeExtensionId:extensionId completion:nil];
    NSFileManager *fm = [NSFileManager defaultManager];
    NSString *name = [self extensionFileNameForId:extensionId];
    BOOL a = [fm removeItemAtPath:
        [self.extensionsDir stringByAppendingPathComponent:name] error:nil];
    BOOL b = [fm removeItemAtPath:
        [self.disabledExtensionsDir stringByAppendingPathComponent:name]
        error:nil];
    return a || b;
}

- (NSDictionary *)extensionUUIDs {
    NSDictionary *stored = [[NSUserDefaults standardUserDefaults]
        dictionaryForKey:@"baccus.ext.uuids"];
    return [stored isKindOfClass:[NSDictionary class]] ? stored : @{};
}

- (NSString *)extensionUUIDForId:(NSString *)extensionId {
    if (!extensionId.length) return @"";
    NSMutableDictionary *uuids = [[self extensionUUIDs] mutableCopy];
    NSString *uuid = uuids[extensionId];
    if (![uuid isKindOfClass:[NSString class]] || !uuid.length) {
        uuid = [NSUUID UUID].UUIDString.lowercaseString;
        uuids[extensionId] = uuid;
        [[NSUserDefaults standardUserDefaults] setObject:uuids
            forKey:@"baccus.ext.uuids"];
    }
    return uuid;
}

- (NSString *)extensionPageURLStringForId:(NSString *)extensionId
    path:(NSString *)path {
    if ([_backend respondsToSelector:
            @selector(extensionPageURLStringForId:path:)]) {
        NSString *url = [_backend extensionPageURLStringForId:extensionId
            path:path];
        if (url.length) return url;
    }
    NSString *uuid = [self extensionUUIDForId:extensionId];
    NSString *clean = path ?: @"";
    while ([clean hasPrefix:@"/"]) clean = [clean substringFromIndex:1];
    NSCharacterSet *allowed = [NSCharacterSet
        characterSetWithCharactersInString:
            @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~/"];
    clean = [clean stringByAddingPercentEncodingWithAllowedCharacters:allowed]
        ?: clean;
    return [NSString stringWithFormat:@"moz-extension://%@/%@", uuid, clean];
}

- (void)clearWebsiteDataAll:(BOOL)all
    completion:(void (^)(BOOL done))completion {
    if (_geckoStarted && [_backend respondsToSelector:
            @selector(clearWebsiteDataAll:completion:)]) {
        [_backend clearWebsiteDataAll:all completion:completion];
        return;
    }
    if (_geckoStarted) {
        if (completion) completion(NO);
        return;
    }
    NSFileManager *fm = [NSFileManager defaultManager];
    NSArray *cacheNames = @[@"cache2", @"startupCache", @"thumbnails",
        @"shader-cache", @"OfflineCache", @"storage"];
    if (!all) {
        for (NSString *name in cacheNames)
            [fm removeItemAtPath:
                [self.profileDir stringByAppendingPathComponent:name]
                error:nil];
        if (completion) completion(YES);
        return;
    }
    NSSet *keep = [NSSet setWithArray:@[@"extensions",
        @"extensions-disabled", @"user.js", @"chrome"]];
    for (NSString *name in [fm contentsOfDirectoryAtPath:self.profileDir
            error:nil] ?: @[]) {
        if ([keep containsObject:name]) continue;
        [fm removeItemAtPath:
            [self.profileDir stringByAppendingPathComponent:name] error:nil];
    }
    if (completion) completion(YES);
}

@end
