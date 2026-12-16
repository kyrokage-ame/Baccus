#import <Foundation/Foundation.h>
#import <dlfcn.h>
#import <xpc/xpc.h>
#import "../BCGecko.h"

extern int NSExtensionMain(int argc, char *argv[]);

@protocol BaccusBootstrapPing <NSObject>
- (void)ping;
@end

@interface BaccusHelperMain : NSObject <GeckoProcessExtension>
@property (nonatomic, strong) NSXPCConnection *connection;
@property (nonatomic) BOOL started;
@end

@implementation BaccusHelperMain

- (void)lockdownSandbox:(NSString *)revision {
    NSLog(@"Baccus Helper lockdownSandbox %@", revision);
}

- (void)beginRequestWithExtensionContext:(NSExtensionContext *)context {
    NSXPCListenerEndpoint *endpoint = nil;
    for (NSExtensionItem *item in context.inputItems) {
        id value = item.userInfo[@"BaccusXPCListenerEndpoint"];
        if ([value isKindOfClass:[NSXPCListenerEndpoint class]]) endpoint = value;
    }
    if (!endpoint) {
        NSLog(@"Baccus Helper missing listener endpoint");
        [context cancelRequestWithError:
            [NSError errorWithDomain:@"app.kyrokage-ame.baccus.helper"
                                code:1 userInfo:nil]];
        return;
    }
    if (self.started) return;
    self.started = YES;
    self.connection = [[NSXPCConnection alloc] initWithListenerEndpoint:endpoint];
    self.connection.remoteObjectInterface =
        [NSXPCInterface interfaceWithProtocol:@protocol(BaccusBootstrapPing)];
    [self.connection resume];
    typedef void *(*BCBridgeFn)(NSXPCConnection *);
    BCBridgeFn bridge = (BCBridgeFn)dlsym(RTLD_DEFAULT, "XPCConnectionFromNSXPC");
    if (!bridge) {
        NSLog(@"Baccus Helper XPCConnectionFromNSXPC missing");
        return;
    }
    void *xpc = bridge(self.connection);
    if (!xpc || xpc_get_type((__bridge xpc_object_t)xpc) != XPC_TYPE_CONNECTION) {
        BCStartupLog(@"Helper bridge failed");
        [context cancelRequestWithError:
            [NSError errorWithDomain:@"app.kyrokage-ame.baccus.helper"
                                code:2 userInfo:nil]];
        return;
    }
    BCStartupLog(@"Helper bridge ok");
    BCGeckoChildMain((BCXpcConnection)xpc, self);
    id proxy = [self.connection remoteObjectProxyWithErrorHandler:^(NSError *error) {
        NSLog(@"Baccus Helper ping error %@", error);
    }];
    [proxy ping];
}

- (void)cancelRequestWithError:(NSError *)error {
    NSLog(@"Baccus Helper cancelled %@", error);
}

@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return NSExtensionMain(argc, argv);
    }
}
