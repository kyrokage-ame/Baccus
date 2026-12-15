#import <UIKit/UIKit.h>

@class BCEngineSession;

@protocol BCEngineSessionDelegate <NSObject>
@optional
- (BOOL)engineSession:(BCEngineSession *)session
    shouldLoadURLString:(NSString *)urlString isNewWindow:(BOOL)isNewWindow;
- (void)engineSessionDidStartLoad:(BCEngineSession *)session;
- (void)engineSession:(BCEngineSession *)session
    didCommitURLString:(NSString *)urlString;
- (void)engineSessionDidFinishLoad:(BCEngineSession *)session;
- (void)engineSession:(BCEngineSession *)session
    didFailWithError:(NSError *)error;
- (void)engineSession:(BCEngineSession *)session
    didChangeTitle:(NSString *)title;
- (void)engineSession:(BCEngineSession *)session
    didChangeURLString:(NSString *)urlString;
- (void)engineSession:(BCEngineSession *)session
    didChangeProgress:(double)progress;
- (void)engineSession:(BCEngineSession *)session
    didChangeFaviconURLString:(NSString *)urlString;
- (void)engineSession:(BCEngineSession *)session
    didRequestNewTabWithURLString:(NSString *)urlString;
- (void)engineSession:(BCEngineSession *)session
    didRequestDownloadURLString:(NSString *)urlString
    suggestedFilename:(NSString *)suggestedFilename;
- (void)engineSession:(BCEngineSession *)session
    didReceiveScriptMessageWithName:(NSString *)name body:(id)body;
- (void)engineSession:(BCEngineSession *)session
    runJavaScriptAlertWithMessage:(NSString *)message
    completion:(void (^)(void))completion;
- (void)engineSession:(BCEngineSession *)session
    runJavaScriptConfirmWithMessage:(NSString *)message
    completion:(void (^)(BOOL))completion;
- (void)engineSession:(BCEngineSession *)session
    runJavaScriptPromptWithMessage:(NSString *)message
    defaultText:(NSString *)defaultText
    completion:(void (^)(NSString *))completion;
- (void)engineSessionDidCrash:(BCEngineSession *)session;
@end

@protocol BCGeckoBackendSession <NSObject>
@property (nonatomic, strong, readonly) UIView *contentView;
- (void)loadURLString:(NSString *)urlString;
- (void)goBack;
- (void)goForward;
- (void)reload;
- (void)stopLoading;
- (void)close;
@optional
- (void)loadHTMLString:(NSString *)html baseURLString:(NSString *)baseURLString;
- (void)evaluateJavaScript:(NSString *)script
    completion:(void (^)(id result, NSError *error))completion;
- (void)findInPage:(NSString *)query forward:(BOOL)forward
    completion:(void (^)(NSInteger count, BOOL found))completion;
- (void)setUserAgentOverride:(NSString *)userAgent;
- (void)setZoomScale:(double)zoomScale;
- (void)setContentInset:(UIEdgeInsets)inset;
- (void)setJavaScriptEnabled:(BOOL)enabled;
- (void)suspend;
- (void)resume;
- (void)snapshotWithCompletion:(void (^)(UIImage *image))completion;
@end

@protocol BCGeckoBackend <NSObject>
- (void)startWithProfileDir:(NSString *)profileDir
    prefs:(NSDictionary *)prefs
    completion:(void (^)(BOOL started, NSError *error))completion;
- (id<BCGeckoBackendSession>)createBackendSessionForEngineSession:
    (BCEngineSession *)session private:(BOOL)isPrivate;
@optional
- (void)applyPrefs:(NSDictionary *)prefs;
- (void)setPref:(NSString *)name value:(id)value;
- (void)installExtensionFileAtPath:(NSString *)path
    extensionId:(NSString *)extensionId
    completion:(void (^)(BOOL installed, NSError *error))completion;
- (void)setExtensionEnabled:(BOOL)enabled
    extensionId:(NSString *)extensionId
    completion:(void (^)(BOOL done, NSError *error))completion;
- (void)removeExtensionId:(NSString *)extensionId
    completion:(void (^)(BOOL done, NSError *error))completion;
- (NSString *)extensionPageURLStringForId:(NSString *)extensionId
    path:(NSString *)path;
- (void)clearWebsiteDataAll:(BOOL)all
    completion:(void (^)(BOOL done))completion;
- (NSString *)statusText;
@end

@interface BCEngineSession : NSObject
@property (nonatomic, weak) id<BCEngineSessionDelegate> delegate;
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, copy, readonly) NSString *urlString;
@property (nonatomic, copy, readonly) NSString *title;
@property (nonatomic, copy, readonly) NSString *faviconURLString;
@property (nonatomic, readonly) double progress;
@property (nonatomic, readonly) BOOL loading;
@property (nonatomic, readonly) BOOL canGoBack;
@property (nonatomic, readonly) BOOL canGoForward;
@property (nonatomic, readonly) BOOL isPrivate;
@property (nonatomic, readonly) BOOL suspended;
@property (nonatomic, readonly) BOOL backendAttached;
@property (nonatomic) double zoomScale;
@property (nonatomic, copy) NSString *userAgentOverride;
- (instancetype)initWithPrivate:(BOOL)isPrivate
    delegate:(id<BCEngineSessionDelegate>)delegate;
- (void)loadURLString:(NSString *)urlString;
- (void)loadHTMLString:(NSString *)html baseURLString:(NSString *)baseURLString;
- (void)goBack;
- (void)goForward;
- (void)reload;
- (void)stopLoading;
- (void)close;
- (void)evaluateJavaScript:(NSString *)script
    completion:(void (^)(id result, NSError *error))completion;
- (void)findInPage:(NSString *)query forward:(BOOL)forward
    completion:(void (^)(NSInteger count, BOOL found))completion;
- (void)clearFind;
- (void)setDesktopUserAgentEnabled:(BOOL)enabled;
- (void)setContentInset:(UIEdgeInsets)inset;
- (void)setJavaScriptEnabled:(BOOL)enabled;
- (void)suspend;
- (void)resume;
- (void)snapshotWithCompletion:(void (^)(UIImage *image))completion;
- (BOOL)backendShouldLoadURLString:(NSString *)urlString
    isNewWindow:(BOOL)isNewWindow;
- (void)backendDidStartLoad;
- (void)backendDidCommitURLString:(NSString *)urlString;
- (void)backendDidFinishLoad;
- (void)backendDidFailWithError:(NSError *)error;
- (void)backendDidChangeTitle:(NSString *)title;
- (void)backendDidChangeURLString:(NSString *)urlString;
- (void)backendDidChangeProgress:(double)progress;
- (void)backendDidChangeFaviconURLString:(NSString *)urlString;
- (void)backendUpdateNavigationStateCanGoBack:(BOOL)canGoBack
    canGoForward:(BOOL)canGoForward loading:(BOOL)loading;
- (void)backendDidRequestNewTabWithURLString:(NSString *)urlString;
- (void)backendDidRequestDownloadURLString:(NSString *)urlString
    suggestedFilename:(NSString *)suggestedFilename;
- (void)backendDidReceiveScriptMessageWithName:(NSString *)name body:(id)body;
- (void)backendRunJavaScriptAlertWithMessage:(NSString *)message
    completion:(void (^)(void))completion;
- (void)backendRunJavaScriptConfirmWithMessage:(NSString *)message
    completion:(void (^)(BOOL))completion;
- (void)backendRunJavaScriptPromptWithMessage:(NSString *)message
    defaultText:(NSString *)defaultText
    completion:(void (^)(NSString *))completion;
- (void)backendDidCrash;
@end

@interface BCEngineRuntime : NSObject
+ (instancetype)shared;
+ (NSString *)desktopUserAgent;
+ (NSString *)chromeDesktopUserAgent;
@property (nonatomic, readonly) BOOL geckoAvailable;
@property (nonatomic, readonly) BOOL geckoStarted;
@property (nonatomic, copy, readonly) NSString *statusText;
@property (nonatomic, copy, readonly) NSString *profileDir;
@property (nonatomic, copy, readonly) NSString *extensionsDir;
@property (nonatomic, copy, readonly) NSString *disabledExtensionsDir;
@property (nonatomic, strong, readonly) id<BCGeckoBackend> backend;
- (BOOL)prepareProfileWithPrefs:(NSDictionary *)prefs;
- (void)startWithPrefs:(NSDictionary *)prefs
    completion:(void (^)(BOOL started, NSError *error))completion;
- (void)applyPrefs:(NSDictionary *)prefs;
- (BCEngineSession *)createSessionPrivate:(BOOL)isPrivate
    delegate:(id<BCEngineSessionDelegate>)delegate;
- (NSString *)extensionFileNameForId:(NSString *)extensionId;
- (BOOL)installExtensionFileAtPath:(NSString *)path
    extensionId:(NSString *)extensionId;
- (void)installExtensionFileAtPath:(NSString *)path
    extensionId:(NSString *)extensionId
    completion:(void (^)(BOOL installed, NSError *error))completion;
- (BOOL)setExtensionEnabled:(BOOL)enabled extensionId:(NSString *)extensionId;
- (BOOL)removeExtensionId:(NSString *)extensionId;
- (NSString *)extensionUUIDForId:(NSString *)extensionId;
- (NSDictionary *)extensionUUIDs;
- (NSString *)extensionPageURLStringForId:(NSString *)extensionId
    path:(NSString *)path;
- (void)clearWebsiteDataAll:(BOOL)all
    completion:(void (^)(BOOL done))completion;
@end
