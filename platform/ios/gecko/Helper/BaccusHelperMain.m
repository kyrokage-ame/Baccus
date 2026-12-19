#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <objc/runtime.h>
#import <xpc/xpc.h>
#import "../BCGecko.h"

static void BCDecoderValidationNoop(id self, SEL _cmd, Class cls,
                                    NSString *key, BOOL invocations) {
}

__attribute__((used, visibility("default")))
int NSExtensionMain(int argc, char *argv[]) {
    Class decoder = NSClassFromString(@"NSXPCDecoder");
    SEL selector = NSSelectorFromString(
        @"_validateAllowedClass:forKey:allowingInvocations:");
    Method method = decoder
        ? class_getInstanceMethod(decoder, selector) : NULL;
    if (method)
        method_setImplementation(method, (IMP)BCDecoderValidationNoop);
    int (*next)(int, char **) =
        (int (*)(int, char **))dlsym(RTLD_NEXT, "NSExtensionMain");
    return next(argc, argv);
}

@protocol BaccusBootstrapPing <NSObject>
- (void)ping;
@end

@interface BaccusHelperMain : NSObject <GeckoProcessExtension, NSExtensionRequestHandling>
@property (nonatomic, strong) NSXPCConnection *connection;
@property (nonatomic, strong) NSExtensionContext *extensionContext;
@property (nonatomic) BOOL started;
@end

@implementation BaccusHelperMain

- (void)lockdownSandbox:(NSString *)revision {
    BCStartupLog([NSString stringWithFormat:
        @"Helper lockdownSandbox revision=%@", revision ?: @""]);
}

- (void)beginRequestWithExtensionContext:(NSExtensionContext *)context {
    if (![NSThread isMainThread]) {
        dispatch_async(dispatch_get_main_queue(), ^{
            [self beginRequestWithExtensionContext:context];
        });
        return;
    }
    static BaccusHelperMain *retained = nil;
    retained = self;
    self.extensionContext = context;
    BCStartupLog([NSString stringWithFormat:
        @"Helper beginRequest items=%lu started=%d %@",
        (unsigned long)context.inputItems.count, self.started,
        BCMonitorSummary()]);
    NSXPCListenerEndpoint *endpoint = nil;
    for (NSExtensionItem *item in context.inputItems) {
        id value = item.userInfo[@"BaccusXPCListenerEndpoint"];
        if ([value isKindOfClass:[NSXPCListenerEndpoint class]]) endpoint = value;
    }
    if (!endpoint) {
        BCStartupLog(@"Helper missing listener endpoint");
        [context cancelRequestWithError:
            [NSError errorWithDomain:@"app.kyrokage-ame.baccus.helper"
                                code:1 userInfo:nil]];
        return;
    }
    if (self.started) return;
    self.started = YES;
    BCStartupLog(@"Helper endpoint found");
    self.connection = [[NSXPCConnection alloc] initWithListenerEndpoint:endpoint];
    self.connection.remoteObjectInterface =
        [NSXPCInterface interfaceWithProtocol:@protocol(BaccusBootstrapPing)];
    self.connection.interruptionHandler = ^{
        BCStartupLog(@"Helper XPC interruption");
    };
    self.connection.invalidationHandler = ^{
        BCStartupLog(@"Helper XPC invalidation");
    };
    [self.connection resume];
    BCStartupLog(@"Helper XPC connection resumed");
    void *xpc = BCGeckoXPCConnectionFromNSXPC(self.connection);
    if (!xpc || xpc_get_type((__bridge xpc_object_t)xpc) != XPC_TYPE_CONNECTION) {
        BCStartupLog(@"Helper bridge failed");
        [context cancelRequestWithError:
            [NSError errorWithDomain:@"app.kyrokage-ame.baccus.helper"
                                code:2 userInfo:nil]];
        return;
    }
    BCStartupLog(@"Helper bridge ok");
    id proxy = [self.connection remoteObjectProxyWithErrorHandler:
        ^(NSError *error) {
            BCStartupLog([NSString stringWithFormat:
                @"Helper ping error=%@", error]);
        }];
    BCGeckoChildMain((BCXpcConnection)xpc, self);
    BCStartupLog(@"Helper ChildProcessInit returned");
    [proxy ping];
    BCStartupLog(@"Helper ping sent");
}

- (void)cancelRequestWithError:(NSError *)error {
    BCStartupLog([NSString stringWithFormat:
        @"Helper cancelled error=%@", error]);
}

@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        BCInstallCrashLog();
        NSMutableString *args = [NSMutableString string];
        for (int i = 0; i < argc; i++)
            [args appendFormat:@"%s%s", i ? " " : "", argv[i] ?: ""];
        BCStartupLog([NSString stringWithFormat:
            @"Helper main enter argc=%d argv=%@ log=%@", argc, args,
            BCStartupLogFilePath() ?: @""]);
        return NSExtensionMain(argc, argv);
    }
}
