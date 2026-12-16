#import <Foundation/Foundation.h>
#import <xpc/xpc.h>
#import "../BCGecko.h"

extern int NSExtensionMain(int argc, char *argv[]);

@protocol BaccusBootstrapPing <NSObject>
- (void)ping;
@end

@interface BaccusHelperMain : NSObject <GeckoProcessExtension, NSExtensionRequestHandling>
@property (nonatomic, strong) NSXPCConnection *connection;
@property (nonatomic) BOOL started;
@end

@implementation BaccusHelperMain

- (void)lockdownSandbox:(NSString *)revision {
    BCStartupLog([NSString stringWithFormat:
        @"Helper lockdownSandbox revision=%@", revision ?: @""]);
}

- (void)beginRequestWithExtensionContext:(NSExtensionContext *)context {
    static BaccusHelperMain *retained = nil;
    retained = self;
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
    BCGeckoChildMain((BCXpcConnection)xpc, self);
    BCStartupLog(@"Helper ChildProcessInit returned");
    [[self.connection remoteObjectProxy] ping];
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
