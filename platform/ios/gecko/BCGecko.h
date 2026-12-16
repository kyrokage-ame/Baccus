#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>

typedef struct BCXpcObject *BCXpcConnection;

@protocol SwiftEventDispatcher;
@protocol GeckoEventDispatcher;
@protocol EventCallback;

@protocol SwiftGeckoViewRuntime <NSObject>
- (id<SwiftEventDispatcher>)runtimeDispatcher;
- (id<SwiftEventDispatcher>)dispatcherByName:(const char *)name;
@end

@protocol GeckoProcessExtension <NSObject>
- (void)lockdownSandbox:(NSString *)revision;
@end

@protocol EventCallback <NSObject>
- (void)sendSuccess:(id)response;
- (void)sendError:(id)response;
@end

@protocol GeckoEventDispatcher <NSObject>
- (void)dispatchToGecko:(NSString *)type
                message:(id)message
               callback:(id<EventCallback>)callback;
- (BOOL)hasListener:(NSString *)type;
@end

@protocol SwiftEventDispatcher <NSObject>
- (void)attach:(id<GeckoEventDispatcher>)gecko;
- (void)dispatchToSwift:(NSString *)type
                message:(id)message
               callback:(id<EventCallback>)callback;
- (BOOL)hasListener:(NSString *)type;
- (void)activate;
@end

@protocol GeckoViewWindow <NSObject>
- (UIView *)view;
- (void)close;
@end

typedef BOOL (^BCGeckoEventHandler)(NSString *type, id message,
                                    id<EventCallback> callback);

@interface BCGeckoDispatcher : NSObject <SwiftEventDispatcher>
@property (nonatomic, copy) BCGeckoEventHandler wildcardHandler;
- (void)addListenerForType:(NSString *)type handler:(BCGeckoEventHandler)handler;
- (void)dispatchType:(NSString *)type message:(id)message;
- (void)dispatchType:(NSString *)type
             message:(id)message
            callback:(id<EventCallback>)callback;
@end

@interface BCGeckoRuntime : NSObject <SwiftGeckoViewRuntime>
+ (instancetype)sharedRuntime;
@property (nonatomic, strong, readonly) BCGeckoDispatcher *runtimeDispatcherObject;
- (BCGeckoDispatcher *)dispatcherNamed:(NSString *)name;
@end

@interface BCGeckoSession : NSObject
@property (nonatomic, copy) BCGeckoEventHandler eventHandler;
@property (nonatomic, strong, readonly) BCGeckoDispatcher *dispatcher;
@property (nonatomic, copy, readonly) NSString *sessionId;
@property (nonatomic, readonly) BOOL isOpen;
@property (nonatomic, readonly) UIView *view;
- (instancetype)initWithPrivateMode:(BOOL)privateMode;
- (void)open;
- (void)close;
- (void)loadURI:(NSString *)uri;
- (void)reload;
- (void)stop;
- (void)goBack;
- (void)goForward;
- (void)setActive:(BOOL)active;
- (void)dispatchType:(NSString *)type message:(id)message;
- (void)dispatchType:(NSString *)type
             message:(id)message
            callback:(id<EventCallback>)callback;
@end

int BCGeckoMain(int argc, char *argv[]);
void BCStartupLog(NSString *message);
NSString *BCStartupLogFilePath(void);
void BCInstallCrashLog(void);
void BCReinstallCrashLog(void);
NSString *BCDiagMonitorSummary(void);
void BCNoteFrame(void);
void BCNoteChildPID(int pid, NSString *processType);
NSString *BCDiagDlopenCheck(void);
void *BCGeckoXPCConnectionFromNSXPC(NSXPCConnection *connection);
void BCGeckoChildMain(BCXpcConnection connection, id<GeckoProcessExtension> process);
void BCGeckoSetDefaultPrefs(NSDictionary<NSString *, id> *prefs);
void BCGeckoKillContentProcesses(void);
NSString *BCGeckoProfileDirectory(void);
