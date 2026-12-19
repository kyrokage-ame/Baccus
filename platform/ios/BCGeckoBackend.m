#import "Engine.h"
#import "gecko/BCGecko.h"

static NSString *const BCPromptMarker = @"\001BACCUS\001";

@interface BCBackendCallback : NSObject <EventCallback>
@property (nonatomic, copy) void (^success)(id);
@property (nonatomic, copy) void (^failure)(id);
@property (nonatomic) BOOL done;
@end

@implementation BCBackendCallback
- (void)sendSuccess:(id)response {
    if (self.done) return;
    self.done = YES;
    if (self.success) self.success(response);
}
- (void)sendError:(id)response {
    if (self.done) return;
    self.done = YES;
    if (self.failure) self.failure(response);
}
@end

static BCBackendCallback *BCCallback(void (^success)(id),
                                     void (^failure)(id)) {
    BCBackendCallback *callback = [[BCBackendCallback alloc] init];
    callback.success = success;
    callback.failure = failure;
    return callback;
}

static NSString *BCStringValue(id value) {
    return [value isKindOfClass:[NSString class]] ? value : nil;
}

static NSDictionary *BCDictValue(id value) {
    return [value isKindOfClass:[NSDictionary class]] ? value : nil;
}

static NSError *BCBackendError(NSString *message) {
    return [NSError errorWithDomain:@"BaccusGecko" code:1
        userInfo:@{NSLocalizedDescriptionKey: message ?: @""}];
}

@interface BCBackendContainerView : UIView
@property (nonatomic, copy) void (^windowChanged)(BOOL);
@property (nonatomic, copy) void (^layoutChanged)(void);
@end

@implementation BCBackendContainerView
- (void)didMoveToWindow {
    [super didMoveToWindow];
    BCStartupLog([NSString stringWithFormat:
        @"backend container didMoveToWindow inWindow=%d frame=%@",
        self.window != nil, NSStringFromCGRect(self.frame)]);
    if (self.windowChanged) self.windowChanged(self.window != nil);
}
- (void)layoutSubviews {
    [super layoutSubviews];
    if (self.layoutChanged) self.layoutChanged();
}
@end

@class BCGeckoBackend;

@interface BCGeckoBackendSession : NSObject <BCGeckoBackendSession>
@property (nonatomic, weak) BCEngineSession *engineSession;
@property (nonatomic, weak) BCGeckoBackend *backend;
@property (nonatomic, strong) BCGeckoSession *geckoSession;
@property (nonatomic, strong) BCBackendContainerView *container;
@property (nonatomic, strong) NSMutableDictionary *settings;
@property (nonatomic, copy) NSString *pendingURL;
@property (nonatomic, copy) NSString *currentURL;
@property (nonatomic) BOOL canGoBack;
@property (nonatomic) BOOL canGoForward;
@property (nonatomic) BOOL loading;
@property (nonatomic) BOOL suspended;
@property (nonatomic) BOOL closed;
@property (nonatomic) BOOL inWindow;
@property (nonatomic) BOOL bridgeInjected;
@property (nonatomic, strong) UILabel *errorLabel;
@property (nonatomic, strong) UIButton *logCopyButton;
@property (nonatomic) BOOL openFailed;
@property (nonatomic) BOOL opening;
@property (nonatomic) BOOL deferredLogged;
@property (nonatomic, copy) NSString *openFailureText;
@property (nonatomic, strong) NSMutableDictionary *evalCompletions;
- (instancetype)initWithEngineSession:(BCEngineSession *)session
    backend:(BCGeckoBackend *)backend private:(BOOL)isPrivate;
- (void)applySettings;
- (void)updateActive;
- (void)ensureOpen;
- (void)geckoActivated;
@end

@interface BCGeckoBackend : NSObject <BCGeckoBackend>
@property (nonatomic, strong) NSMutableArray *sessions;
@property (nonatomic, copy) NSString *profileDir;
@property (nonatomic) BOOL started;
- (void)dispatchRuntimeType:(NSString *)type message:(id)message
    callback:(id<EventCallback>)callback;
@end

@implementation BCGeckoBackendSession

- (instancetype)initWithEngineSession:(BCEngineSession *)session
    backend:(BCGeckoBackend *)backend private:(BOOL)isPrivate {
    if ((self = [super init])) {
        _engineSession = session;
        _backend = backend;
        _currentURL = @"";
        _settings = [NSMutableDictionary dictionaryWithDictionary:@{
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
        }];
        _evalCompletions = [NSMutableDictionary dictionary];
        _container = [[BCBackendContainerView alloc]
            initWithFrame:CGRectZero];
        _container.backgroundColor = [UIColor whiteColor];
        _errorLabel = [[UILabel alloc] initWithFrame:CGRectZero];
        _errorLabel.numberOfLines = 0;
        _errorLabel.textAlignment = NSTextAlignmentCenter;
        _errorLabel.font = [UIFont systemFontOfSize:15];
        _errorLabel.textColor = [UIColor darkGrayColor];
        _errorLabel.autoresizingMask =
            UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _errorLabel.text = BCGeckoDisabled() || BCStartupSessionHeld()
            ? BCStartupModeReason() : @"";
        [_container addSubview:_errorLabel];
        _logCopyButton = [UIButton buttonWithType:UIButtonTypeSystem];
        [_logCopyButton setTitle:@"ログをコピー"
            forState:UIControlStateNormal];
        _logCopyButton.titleLabel.font =
            [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];
        [_logCopyButton setTitleColor:[UIColor whiteColor]
            forState:UIControlStateNormal];
        _logCopyButton.backgroundColor =
            [UIColor colorWithRed:0 green:0.38 blue:0.87 alpha:1];
        _logCopyButton.layer.cornerRadius = 10;
        _logCopyButton.hidden = YES;
        [_logCopyButton addTarget:self action:@selector(logCopyTapped:)
            forControlEvents:UIControlEventTouchUpInside];
        [_container addSubview:_logCopyButton];
        __weak BCGeckoBackendSession *weak = self;
        _container.windowChanged = ^(BOOL inWindow) {
            weak.inWindow = inWindow;
            if (inWindow) [weak ensureOpen];
            [weak updateActive];
        };
        _container.layoutChanged = ^{
            [weak ensureOpen];
            UIView *view = weak.geckoSession.view;
            if (view.superview == weak.container
                && !CGRectEqualToRect(view.frame,
                    weak.container.bounds))
                view.frame = weak.container.bounds;
        };
        _geckoSession = [[BCGeckoSession alloc]
            initWithPrivateMode:isPrivate];
        _geckoSession.eventHandler = ^BOOL(NSString *type, id message,
                                           id<EventCallback> callback) {
            return [weak handleType:type message:message callback:callback];
        };
        _geckoSession.onActivated = ^{
            [weak geckoActivated];
        };
    }
    return self;
}

- (void)logCopyTapped:(UIButton *)sender {
    [UIPasteboard generalPasteboard].string = BCLogReport();
    [sender setTitle:@"コピーしました" forState:UIControlStateNormal];
    BCStartupLog(@"log copied from crash screen");
}

- (void)layoutError {
    CGRect bounds = self.container.bounds;
    self.errorLabel.frame = CGRectMake(24, bounds.size.height / 2 - 130,
        MAX(0, bounds.size.width - 48), 110);
    self.logCopyButton.frame = CGRectMake(
        (bounds.size.width - 180) / 2, bounds.size.height / 2 - 8,
        180, 46);
}

- (UIView *)contentView {
    [self layoutError];
    return self.container;
}

- (void)showOpenFailure:(NSString *)text {
    self.openFailed = YES;
    self.openFailureText = text.length ? text
        : @"ページ表示を開始できませんでした。";
    self.errorLabel.text = [NSString stringWithFormat:@"%@\n%@",
        self.openFailureText, self.currentURL ?: @""];
    [self layoutError];
    self.errorLabel.hidden = NO;
    [self.logCopyButton setTitle:@"ログをコピー"
        forState:UIControlStateNormal];
    self.logCopyButton.hidden = NO;
    [self.container bringSubviewToFront:self.errorLabel];
    [self.container bringSubviewToFront:self.logCopyButton];
}

- (BOOL)containerReady {
    CGRect bounds = self.container.bounds;
    return self.container.window != nil
        && bounds.size.width >= 1 && bounds.size.height >= 1;
}

- (void)geckoActivated {
    BCStartupLog([NSString stringWithFormat:
        @"backend geckoActivated frame=%@ pending=%@",
        NSStringFromCGRect(self.container.frame),
        self.pendingURL ?: @""]);
    UIView *view = self.geckoSession.view;
    if (view.superview == self.container) {
        view.frame = self.container.bounds;
        BCStartupLog([NSString stringWithFormat:
            @"backend view resized frame=%@ window=%d",
            NSStringFromCGRect(view.frame), view.window != nil]);
    }
    [self applySettings];
    [self updateActive];
    [self flushPendingURL];
}

- (void)flushPendingURL {
    if (!self.geckoSession.isOpen || !self.pendingURL.length) return;
    if (![self containerReady]) return;
    NSString *url = self.pendingURL;
    self.pendingURL = nil;
    [self.geckoSession loadURI:url];
    BCStartupLog(@"backend pendingURL dispatched");
}

- (void)ensureOpen {
    if (self.closed || self.opening) return;
    if (self.geckoSession.isOpen) {
        [self flushPendingURL];
        return;
    }
    if (BCGeckoDisabled() || BCStartupSessionHeld()) {
        BCStartupLog(@"backend ensureOpen blocked");
        [self showOpenFailure:BCStartupModeReason()];
        BCGeckoNotifyFailure(BCStartupModeReason());
        return;
    }
    if (![self containerReady]) {
        if (!self.deferredLogged) {
            self.deferredLogged = YES;
            BCStartupLog([NSString stringWithFormat:
                @"backend ensureOpen deferred inWindow=%d frame=%@ "
                @"pending=%@",
                self.container.window != nil,
                NSStringFromCGRect(self.container.frame),
                self.pendingURL ?: @""]);
        }
        return;
    }
    self.deferredLogged = NO;
    self.opening = YES;
    BCStartupLog([NSString stringWithFormat:
        @"backend ensureOpen frame=%@",
        NSStringFromCGRect(self.container.frame)]);
    BOOL opened = NO;
    @try {
        opened = [self.geckoSession open];
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"backend ensureOpen exception name=%@ reason=%@",
            exception.name, exception.reason]);
        opened = NO;
    }
    BCStartupLog([NSString stringWithFormat:
        @"backend ensureOpen done opened=%d open=%d", opened,
        self.geckoSession.isOpen]);
    UIView *view = opened ? self.geckoSession.view : nil;
    if (!view) {
        self.opening = NO;
        [self showOpenFailure:@"ページ表示を開始できませんでした。"];
        return;
    }
    self.openFailed = NO;
    self.errorLabel.hidden = YES;
    self.logCopyButton.hidden = YES;
    view.frame = self.container.bounds;
    view.autoresizingMask = UIViewAutoresizingNone;
    view.contentScaleFactor = [UIScreen mainScreen].scale;
    view.backgroundColor = [UIColor whiteColor];
    [self.container addSubview:view];
    BCStartupLog([NSString stringWithFormat:
        @"backend view added class=%@ frame=%@ window=%d",
        NSStringFromClass(view.class), NSStringFromCGRect(view.frame),
        view.window != nil]);
    [self applySettings];
    BCStartupLog(@"backend settings applied");
    self.opening = NO;
    [self updateActive];
    BCStartupLog([NSString stringWithFormat:
        @"backend active updated inWindow=%d suspended=%d pending=%@",
        self.inWindow, self.suspended, self.pendingURL ?: @""]);
    [self flushPendingURL];
}

- (void)updateActive {
    if (!self.geckoSession.isOpen || self.closed) return;
    [self.geckoSession setActive:self.inWindow && !self.suspended];
}

- (void)applySettings {
    if (!self.geckoSession.isOpen) return;
    [self.geckoSession dispatchType:@"GeckoView:UpdateSettings"
        message:[self.settings copy]];
}

- (void)loadURLString:(NSString *)urlString {
    BCStartupLog([NSString stringWithFormat:
        @"backend loadURLString url=%@ closed=%d open=%d",
        urlString ?: @"", self.closed, self.geckoSession.isOpen]);
    if (self.closed) return;
    NSString *url = urlString.length ? urlString : @"about:blank";
    self.currentURL = url;
    self.bridgeInjected = NO;
    self.pendingURL = url;
    self.deferredLogged = NO;
    self.openFailed = NO;
    [self ensureOpen];
    if (!self.geckoSession.isOpen && self.openFailed) {
        [self.engineSession backendDidFailWithError:
            BCBackendError(self.openFailureText.length
                ? self.openFailureText : BCStartupModeReason())];
    }
}

- (void)loadHTMLString:(NSString *)html baseURLString:(NSString *)base {
    NSData *data = [html dataUsingEncoding:NSUTF8StringEncoding];
    NSString *encoded = data
        ? [data base64EncodedStringWithOptions:0] : @"";
    [self loadURLString:
        [@"data:text/html;base64," stringByAppendingString:encoded]];
}

- (void)goBack {
    [self ensureOpen];
    [self.geckoSession goBack];
}

- (void)goForward {
    [self ensureOpen];
    [self.geckoSession goForward];
}

- (void)reload {
    [self ensureOpen];
    if (self.geckoSession.isOpen) [self.geckoSession reload];
    else if (self.currentURL.length) self.pendingURL = self.currentURL;
}

- (void)stopLoading {
    [self.geckoSession stop];
    self.loading = NO;
}

- (void)close {
    if (self.closed) return;
    self.closed = YES;
    [self.geckoSession close];
    [self.container removeFromSuperview];
    [self.backend.sessions removeObject:self];
}

- (void)setUserAgentOverride:(NSString *)userAgent {
    self.settings[@"userAgentOverride"] =
        userAgent.length ? userAgent : [NSNull null];
    self.settings[@"userAgentMode"] = @0;
    BOOL desktop = [userAgent containsString:@"Macintosh"]
        || [userAgent containsString:@"Windows NT"]
        || [userAgent containsString:@"X11;"];
    self.settings[@"viewportMode"] = @(desktop ? 1 : 0);
    [self applySettings];
}

- (void)setZoomScale:(double)zoomScale {
    self.settings[@"pageZoom"] = @(MAX(0.4, MIN(3.0, zoomScale)));
    [self applySettings];
}

- (void)setContentInset:(UIEdgeInsets)inset {
}

- (void)setJavaScriptEnabled:(BOOL)enabled {
    self.settings[@"allowJavascript"] = @(enabled);
    [self applySettings];
}

- (void)suspend {
    self.suspended = YES;
    [self updateActive];
}

- (void)resume {
    self.suspended = NO;
    [self ensureOpen];
    [self updateActive];
}

- (void)snapshotWithCompletion:(void (^)(UIImage *))completion {
    if (!completion) return;
    UIView *view = self.container;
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

- (void)findInPage:(NSString *)query forward:(BOOL)forward
    completion:(void (^)(NSInteger, BOOL))completion {
    if (!query.length) {
        [self.geckoSession dispatchType:@"GeckoView:ClearMatches"
            message:nil];
        if (completion) completion(0, NO);
        return;
    }
    [self ensureOpen];
    __block BOOL finished = NO;
    void (^finish)(NSInteger, BOOL) = ^(NSInteger count, BOOL found) {
        if (finished) return;
        finished = YES;
        if (completion) completion(count, found);
    };
    BCBackendCallback *callback = BCCallback(^(id response) {
        NSDictionary *dict = BCDictValue(response);
        NSInteger total = [dict[@"total"] integerValue];
        finish(total, [dict[@"found"] boolValue]);
    }, ^(id response) {
        finish(0, NO);
    });
    [self.geckoSession dispatchType:@"GeckoView:FindInPage"
        message:@{@"searchString": query,
                  @"backwards": @((BOOL)(!forward)),
                  @"linksOnly": @NO,
                  @"matchCase": @NO,
                  @"wholeWord": @NO}
        callback:callback];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 3 * NSEC_PER_SEC),
        dispatch_get_main_queue(), ^{ finish(0, NO); });
}

- (NSString *)jsonStringLiteral:(NSString *)value {
    NSData *data = [NSJSONSerialization dataWithJSONObject:@[value ?: @""]
        options:0 error:nil];
    NSString *text = data ? [[NSString alloc] initWithData:data
        encoding:NSUTF8StringEncoding] : @"[\"\"]";
    if (text.length < 2) return @"\"\"";
    return [text substringWithRange:NSMakeRange(1, text.length - 2)];
}

- (void)evaluateJavaScript:(NSString *)script
    completion:(void (^)(id, NSError *))completion {
    if (self.closed || !script.length) {
        if (completion) completion(nil, nil);
        return;
    }
    [self ensureOpen];
    if (!self.geckoSession.isOpen) {
        if (completion)
            completion(nil, BCBackendError(@"Gecko起動待ち"));
        return;
    }
    NSString *token = [NSUUID UUID].UUIDString;
    if (completion) self.evalCompletions[token] = [completion copy];
    NSString *wrapped = [NSString stringWithFormat:
        @"javascript:void((function(){var t=%@;var r=null;var e=null;"
        @"try{r=eval(%@);}catch(x){e=String(x&&x.message||x);}"
        @"var p;try{p=JSON.stringify({t:t,r:r===undefined?null:r,e:e});}"
        @"catch(x){p=JSON.stringify({t:t,r:String(r),e:e});}"
        @"prompt(%@+p);})())",
        [self jsonStringLiteral:token],
        [self jsonStringLiteral:script],
        [self jsonStringLiteral:BCPromptMarker]];

    [self.geckoSession loadURI:wrapped];
    if (completion) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC),
            dispatch_get_main_queue(), ^{
                void (^pending)(id, NSError *) =
                    self.evalCompletions[token];
                if (pending) {
                    [self.evalCompletions removeObjectForKey:token];
                    pending(nil, BCBackendError(@"実行できませんでした"));
                }
            });
    }
}

- (void)injectBridge {
    if (self.bridgeInjected) return;
    self.bridgeInjected = YES;
    NSString *script = [NSString stringWithFormat:
        @"(function(){if(window.BaccusBridge)return;"
        @"var send=function(name,body){try{prompt(%@+JSON.stringify("
        @"{bridge:name,body:body}));}catch(e){}};"
        @"window.BaccusBridge={postMessage:function(s){"
        @"var o;try{o=JSON.parse(s);}catch(e){o={};}"
        @"send(o.name||'baccus',o.body||o);}};"
        @"window.BaccusStoreBridge={postMessage:function(s){"
        @"var o;try{o=JSON.parse(s);}catch(e){o={};}"
        @"send('baccusStore',o.body||o);}};})()",
        [self jsonStringLiteral:BCPromptMarker]];

    [self evaluateJavaScript:script completion:nil];
}

- (BOOL)handleBridgePayload:(NSString *)payload {
    NSData *data = [payload dataUsingEncoding:NSUTF8StringEncoding];
    id object = data ? [NSJSONSerialization JSONObjectWithData:data
        options:0 error:nil] : nil;
    NSDictionary *dict = BCDictValue(object);
    if (!dict) return NO;
    NSString *token = BCStringValue(dict[@"t"]);
    if (token.length) {
        void (^completion)(id, NSError *) = self.evalCompletions[token];
        if (completion) {
            [self.evalCompletions removeObjectForKey:token];
            NSString *errorText = BCStringValue(dict[@"e"]);
            id result = dict[@"r"];
            if (result == [NSNull null]) result = nil;
            completion(result,
                errorText.length ? BCBackendError(errorText) : nil);
        }
        return YES;
    }
    NSString *name = BCStringValue(dict[@"bridge"]);
    if (name.length) {
        [self.engineSession backendDidReceiveScriptMessageWithName:name
            body:dict[@"body"]];
        return YES;
    }
    return NO;
}

- (void)notifyNavigation {
    [self.engineSession
        backendUpdateNavigationStateCanGoBack:self.canGoBack
        canGoForward:self.canGoForward loading:self.loading];
}

- (BOOL)handleType:(NSString *)type message:(id)message
    callback:(id<EventCallback>)callback {
    NSDictionary *dict = BCDictValue(message);
    BCEngineSession *engine = self.engineSession;
    if ([type isEqualToString:@"GeckoView:LocationChange"]) {
        NSString *uri = BCStringValue(dict[@"uri"]);
        self.canGoBack = [dict[@"canGoBack"] boolValue];
        self.canGoForward = [dict[@"canGoForward"] boolValue];
        if (uri.length && ![uri hasPrefix:@"javascript:"]) {
            self.currentURL = uri;
            [engine backendDidChangeURLString:uri];
            [engine backendDidCommitURLString:uri];
            NSURL *url = [NSURL URLWithString:uri];
            if ([url.scheme hasPrefix:@"http"] && url.host.length) {
                NSString *favicon = [NSString stringWithFormat:
                    @"%@://%@/favicon.ico", url.scheme, url.host];
                [engine backendDidChangeFaviconURLString:favicon];
            }
        }
        [self notifyNavigation];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:PageTitleChanged"]) {
        NSString *title = BCStringValue(dict[@"title"]);
        if (title) [engine backendDidChangeTitle:title];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:ProgressChanged"]) {
        double progress = [dict[@"progress"] doubleValue];
        if (progress > 1.0) progress /= 100.0;
        [engine backendDidChangeProgress:progress];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:PageStart"]) {
        NSString *uri = BCStringValue(dict[@"uri"]);
        if (uri.length && ![uri hasPrefix:@"javascript:"]) {
            self.loading = YES;
            self.bridgeInjected = NO;
            [engine backendDidStartLoad];
            [self notifyNavigation];
        }
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:PageStop"]) {
        self.loading = NO;
        BCNoteFrame();
        BCStartupMarkReady();
        [self injectBridge];
        [engine backendDidFinishLoad];
        [self notifyNavigation];
                return YES;
    }
    if ([type isEqualToString:@"GeckoView:OnLoadRequest"]
        || [type isEqualToString:@"GeckoView:OnPreNavigation"]) {
        NSString *uri = BCStringValue(dict[@"uri"])
            ?: BCStringValue(dict[@"url"]) ?: @"";
        if ([uri hasPrefix:@"javascript:"]) {
            if (callback) [callback sendSuccess:@NO];
            return YES;
        }
        BOOL allow = [engine backendShouldLoadURLString:uri
            isNewWindow:NO];
        if (callback) [callback sendSuccess:@((BOOL)(!allow))];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:OnNewSession"]) {
        NSString *uri = BCStringValue(dict[@"uri"])
            ?: BCStringValue(dict[@"url"]) ?: @"";
        if (uri.length) {
            BOOL allow = [engine backendShouldLoadURLString:uri
                isNewWindow:YES];
            if (allow)
                [engine backendDidRequestNewTabWithURLString:uri];
        }
        if (callback) [callback sendSuccess:@NO];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:OnLoadError"]) {
        NSString *uri = BCStringValue(dict[@"uri"])
            ?: BCStringValue(dict[@"url"]) ?: self.currentURL;
        NSString *text = BCStringValue(dict[@"error"])
            ?: BCStringValue(dict[@"message"])
            ?: @"ページを開けませんでした";
        self.loading = NO;
        NSMutableDictionary *info = [NSMutableDictionary dictionary];
        info[NSLocalizedDescriptionKey] = text;
        if (uri.length) info[NSURLErrorFailingURLStringErrorKey] = uri;
        [engine backendDidFailWithError:
            [NSError errorWithDomain:NSURLErrorDomain
                code:NSURLErrorCannotLoadFromNetwork userInfo:info]];
        [self notifyNavigation];
        if (callback) [callback sendSuccess:nil];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:ContentCrash"]
        || [type isEqualToString:@"GeckoView:ContentKill"]) {
        self.loading = NO;
        BCStartupLog([NSString stringWithFormat:
            @"content crash type=%@ url=%@", type, self.currentURL ?: @""]);
        [self showOpenFailure:@"タブがクラッシュしました。"];
        BCGeckoNotifyFailure(@"タブがクラッシュしました。");
        [engine backendDidCrash];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:DOMWindowClose"]) {
        [engine backendDidCrash];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:Prompt"]) {
        NSDictionary *prompt = BCDictValue(dict[@"prompt"]) ?: dict;
        NSString *promptType = BCStringValue(prompt[@"type"])
            ?: BCStringValue(prompt[@"promptType"]) ?: @"";
        NSString *text = BCStringValue(prompt[@"msg"])
            ?: BCStringValue(prompt[@"text"])
            ?: BCStringValue(prompt[@"message"]) ?: @"";
        if ([text hasPrefix:BCPromptMarker]) {
            [self handleBridgePayload:
                [text substringFromIndex:BCPromptMarker.length]];
            if (callback)
                [callback sendSuccess:@{@"button": @0, @"text": @""}];
            return YES;
        }
        if ([promptType isEqualToString:@"button"]
            || [promptType isEqualToString:@"confirm"]
            || [promptType isEqualToString:@"confirmCheck"]
            || [promptType isEqualToString:@"confirmEx"]) {
            [engine backendRunJavaScriptConfirmWithMessage:text
                completion:^(BOOL ok) {
                    if (callback) [callback sendSuccess:
                        @{@"button": ok ? @0 : @2}];
                }];
            return YES;
        }
        if ([promptType isEqualToString:@"text"]
            || [promptType isEqualToString:@"prompt"]
            || [promptType isEqualToString:@"promptCheck"]) {
            NSString *value = BCStringValue(prompt[@"value"]) ?: @"";
            [engine backendRunJavaScriptPromptWithMessage:text
                defaultText:value completion:^(NSString *result) {
                    if (callback) {
                        if (result) [callback sendSuccess:
                            @{@"button": @0, @"text": result}];
                        else [callback sendSuccess:@{@"button": @2}];
                    }
                }];
            return YES;
        }
        if ([promptType isEqualToString:@"auth"]) {
            NSDictionary *options = BCDictValue(prompt[@"options"]);
            NSString *username =
                BCStringValue(options[@"username"]) ?: @"";
            NSString *message = text.length ? text
                : @"パスワードを入力してください";
            [engine backendRunJavaScriptPromptWithMessage:message
                defaultText:@"" completion:^(NSString *result) {
                    if (!callback) return;
                    if (result) [callback sendSuccess:
                        @{@"username": username, @"password": result}];
                    else [callback sendSuccess:@{}];
                }];
            return YES;
        }
        if ([promptType isEqualToString:@"beforeUnload"]
            || [promptType isEqualToString:@"repost"]
            || [promptType isEqualToString:@"folderUpload"]) {
            NSString *message = text.length ? text
                : [promptType isEqualToString:@"beforeUnload"]
                    ? @"このページを離れますか？"
                    : @"続けますか？";
            [engine backendRunJavaScriptConfirmWithMessage:message
                completion:^(BOOL ok) {
                    if (callback) [callback sendSuccess:
                        @{@"allow": @(ok)}];
                }];
            return YES;
        }
        if ([promptType isEqualToString:@"popup"]) {
            if (callback) [callback sendSuccess:@{@"response": @YES}];
            return YES;
        }
        if ([promptType isEqualToString:@"redirect"]) {
            NSString *target = BCStringValue(prompt[@"targetUri"]) ?: @"";
            NSString *message = target.length ? target
                : @"開きますか？";
            [engine backendRunJavaScriptConfirmWithMessage:message
                completion:^(BOOL ok) {
                    if (callback) [callback sendSuccess:
                        @{@"response": @(ok)}];
                }];
            return YES;
        }
        if ([promptType isEqualToString:@"alert"]
            || [promptType isEqualToString:@"alertCheck"]
            || !promptType.length) {
            [engine backendRunJavaScriptAlertWithMessage:text
                completion:^{
                    if (callback)
                        [callback sendSuccess:@{@"button": @0}];
                }];
            return YES;
        }
        if (callback) [callback sendError:nil];
        return YES;
    }
    if ([type hasPrefix:@"GeckoView:Prompt:"]) {
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:WebExtension:Download"]) {
        NSString *uri = BCStringValue(dict[@"url"])
            ?: BCStringValue(dict[@"uri"]) ?: @"";
        NSString *name = BCStringValue(dict[@"filename"]) ?: @"";
        if (uri.length)
            [engine backendDidRequestDownloadURLString:uri
                suggestedFilename:name];
        if (callback) [callback sendSuccess:nil];
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:WebExtension:NewTab"]) {
        NSString *uri = BCStringValue(dict[@"url"])
            ?: BCStringValue(dict[@"uri"]) ?: @"";
        if (uri.length)
            [engine backendDidRequestNewTabWithURLString:uri];
        if (callback) [callback sendSuccess:nil];
        return YES;
    }
    if ([type containsString:@"Permission"]) {
        if (callback) [callback sendError:nil];
        return YES;
    }
    return NO;
}

@end

@implementation BCGeckoBackend

- (instancetype)init {
    if ((self = [super init])) {
        _sessions = [NSMutableArray array];
        __weak BCGeckoBackend *weak = self;
        [BCGeckoRuntime sharedRuntime].runtimeDispatcherObject
            .wildcardHandler = ^BOOL(NSString *type, id message,
                                     id<EventCallback> callback) {
            return [weak handleRuntimeType:type message:message
                callback:callback];
        };
    }
    return self;
}

- (BOOL)handleRuntimeType:(NSString *)type message:(id)message
    callback:(id<EventCallback>)callback {
    if ([type isEqualToString:@"GeckoRuntime.ChildProcessDidStart"]) {
        self.started = YES;
        return YES;
    }
    if ([type isEqualToString:@"GeckoView:WebExtension:InstallPrompt"]
        || [type isEqualToString:@"GeckoView:WebExtension:UpdatePrompt"]
        || [type isEqualToString:@"GeckoView:WebExtension:OptionalPrompt"]) {
        if (callback) [callback sendSuccess:@{
            @"allow": @YES,
            @"privateBrowsingAllowed": @YES,
            @"isTechnicalAndInteractionDataGranted": @NO,
        }];
        return YES;
    }
    if ([type hasPrefix:@"GeckoView:WebExtension:On"]) {
        if (callback) [callback sendSuccess:@YES];
        return YES;
    }
    return NO;
}

- (NSString *)statusText {
    if (BCGeckoDisabled()) return @"Geckoを起動できませんでした";
    if (BCStartupSessionHeld()) return @"ページ表示を止めています";
    return self.started ? @"Gecko" : @"Gecko起動待ち";
}

- (void)dispatchRuntimeType:(NSString *)type message:(id)message
    callback:(id<EventCallback>)callback {
    [[BCGeckoRuntime sharedRuntime].runtimeDispatcherObject
        dispatchType:type message:message callback:callback];
}

- (void)startWithProfileDir:(NSString *)profileDir
    prefs:(NSDictionary *)prefs
    completion:(void (^)(BOOL, NSError *))completion {
    BCStartupLog([NSString stringWithFormat:
        @"backend start profileDir=%@ prefs=%lu", profileDir ?: @"",
        (unsigned long)prefs.count]);
    self.profileDir = profileDir;
    if (BCGeckoDisabled()) {
        self.started = NO;
        BCStartupLog(@"backend start blocked gecko disabled");
        if (completion)
            completion(NO, BCBackendError(BCStartupModeReason()));
        return;
    }
    NSMutableDictionary *merged =
        [NSMutableDictionary dictionaryWithDictionary:prefs ?: @{}];
    merged[@"dom.ipc.processCount"] = @1;
    merged[@"browser.tabs.remote.autostart"] = @NO;
    merged[@"dom.ipc.processPrelaunch.enabled"] = @NO;
    merged[@"browser.cache.memory.capacity"] = @8192;
    merged[@"image.mem.max_decoded_image_kb"] = @32768;
    merged[@"media.memory_cache_max_size"] = @16384;
    merged[@"network.http.max-connections"] = @48;
    BCGeckoSetDefaultPrefs(merged);
    self.started = YES;
    BCStartupLog(@"backend start done");
    if (completion) completion(YES, nil);
}

- (void)applyPrefs:(NSDictionary *)prefs {
    if (!prefs.count) return;
    NSMutableDictionary *merged =
        [NSMutableDictionary dictionaryWithDictionary:prefs];
    merged[@"dom.ipc.processCount"] = @1;
    merged[@"browser.tabs.remote.autostart"] = @NO;
    merged[@"dom.ipc.processPrelaunch.enabled"] = @NO;
    BCGeckoSetDefaultPrefs(merged);
}

- (void)setPref:(NSString *)name value:(id)value {
    if (name.length && value) BCGeckoSetDefaultPrefs(@{name: value});
}

- (id<BCGeckoBackendSession>)createBackendSessionForEngineSession:
    (BCEngineSession *)session private:(BOOL)isPrivate {
    BCStartupLog([NSString stringWithFormat:
        @"backend createSession private=%d sessions=%lu", isPrivate,
        (unsigned long)self.sessions.count]);
    BCGeckoBackendSession *backendSession = nil;
    @try {
        backendSession =
            [[BCGeckoBackendSession alloc] initWithEngineSession:session
                backend:self private:isPrivate];
    } @catch (NSException *exception) {
        BCStartupLog([NSString stringWithFormat:
            @"backend createSession exception name=%@ reason=%@",
            exception.name, exception.reason]);
        BCGeckoNotifyFailure(@"ページ表示を開始できませんでした。");
        return nil;
    }
    [self.sessions addObject:backendSession];
    BCStartupLog(@"backend createSession done");
    return backendSession;
}

- (void)installExtensionFileAtPath:(NSString *)path
    extensionId:(NSString *)extensionId
    completion:(void (^)(BOOL, NSError *))completion {
    NSString *uri = [NSURL fileURLWithPath:path].absoluteString;
    __block BOOL finished = NO;
    void (^finish)(BOOL, NSError *) = ^(BOOL ok, NSError *error) {
        if (finished) return;
        finished = YES;
        if (completion) completion(ok, error);
    };
    BCBackendCallback *callback = BCCallback(^(id response) {
        NSDictionary *dict = BCDictValue(response);
        NSDictionary *extension = BCDictValue(dict[@"extension"]);
        NSString *installedId = BCStringValue(extension[@"id"]);
        NSString *targetId = installedId.length ? installedId : extensionId;
        [self setExtensionEnabled:YES extensionId:targetId
            completion:^(BOOL done, NSError *error) {
                finish(done, error);
            }];
    }, ^(id response) {
        NSString *text = BCStringValue(response)
            ?: BCStringValue(BCDictValue(response)[@"message"])
            ?: @"拡張機能を追加できませんでした";
        finish(NO, BCBackendError(text));
    });
    [self dispatchRuntimeType:@"GeckoView:WebExtension:Install"
        message:@{@"locationUri": uri ?: @"",
                  @"installId": extensionId ?: @"",
                  @"installMethod": @"app"}
        callback:callback];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 30 * NSEC_PER_SEC),
        dispatch_get_main_queue(), ^{
            finish(NO, BCBackendError(@"拡張機能の追加が終わりませんでした"));
        });
}

- (void)setExtensionEnabled:(BOOL)enabled extensionId:(NSString *)extensionId
    completion:(void (^)(BOOL, NSError *))completion {
    __block BOOL finished = NO;
    void (^finish)(BOOL, NSError *) = ^(BOOL ok, NSError *error) {
        if (finished) return;
        finished = YES;
        if (completion) completion(ok, error);
    };
    BCBackendCallback *callback = BCCallback(^(id response) {
        finish(YES, nil);
    }, ^(id response) {
        finish(NO, BCBackendError(
            BCStringValue(response) ?: @"拡張機能を変更できませんでした"));
    });
    [self dispatchRuntimeType:enabled
            ? @"GeckoView:WebExtension:Enable"
            : @"GeckoView:WebExtension:Disable"
        message:@{@"webExtensionId": extensionId ?: @"",
                  @"source": @"user"}
        callback:callback];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC),
        dispatch_get_main_queue(), ^{
            finish(NO, BCBackendError(@"拡張機能を変更できませんでした"));
        });
}

- (void)removeExtensionId:(NSString *)extensionId
    completion:(void (^)(BOOL, NSError *))completion {
    __block BOOL finished = NO;
    void (^finish)(BOOL, NSError *) = ^(BOOL ok, NSError *error) {
        if (finished) return;
        finished = YES;
        if (completion) completion(ok, error);
    };
    BCBackendCallback *callback = BCCallback(^(id response) {
        finish(YES, nil);
    }, ^(id response) {
        finish(NO, BCBackendError(
            BCStringValue(response) ?: @"拡張機能を削除できませんでした"));
    });
    [self dispatchRuntimeType:@"GeckoView:WebExtension:Uninstall"
        message:@{@"webExtensionId": extensionId ?: @""}
        callback:callback];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 15 * NSEC_PER_SEC),
        dispatch_get_main_queue(), ^{
            finish(NO, BCBackendError(@"拡張機能を削除できませんでした"));
        });
}

- (void)clearWebsiteDataAll:(BOOL)all
    completion:(void (^)(BOOL))completion {
    __block BOOL finished = NO;
    void (^finish)(BOOL) = ^(BOOL ok) {
        if (finished) return;
        finished = YES;
        if (completion) completion(ok);
    };
    BCBackendCallback *callback = BCCallback(^(id response) {
        finish(YES);
    }, ^(id response) {
        finish(NO);
    });
    [self dispatchRuntimeType:@"GeckoView:ClearData"
        message:@{@"flags": all ? @512 : @6}
        callback:callback];
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 10 * NSEC_PER_SEC),
        dispatch_get_main_queue(), ^{ finish(YES); });
}

@end
