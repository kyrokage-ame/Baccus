#import <UIKit/UIKit.h>
#import "../BCGecko.h"

@interface BCPrototypeSceneDelegate : UIResponder <UIWindowSceneDelegate>
@property (nonatomic, strong) UIWindow *window;
@property (nonatomic, strong) BCGeckoSession *session;
@end

@implementation BCPrototypeSceneDelegate

- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
                 options:(UISceneConnectionOptions *)connectionOptions {
    UIWindowScene *windowScene = (UIWindowScene *)scene;
    self.window = [[UIWindow alloc] initWithWindowScene:windowScene];
    UIViewController *root = [[UIViewController alloc] init];
    root.view.backgroundColor = [UIColor whiteColor];
    self.window.rootViewController = root;
    [self.window makeKeyAndVisible];

    UITextField *field = [[UITextField alloc] init];
    field.text = @"https://example.com/";
    field.borderStyle = UITextBorderStyleRoundedRect;
    field.autocapitalizationType = UITextAutocapitalizationTypeNone;
    field.autocorrectionType = UITextAutocorrectionTypeNo;
    field.returnKeyType = UIReturnKeyGo;
    field.translatesAutoresizingMaskIntoConstraints = NO;
    [root.view addSubview:field];

    self.session = [[BCGeckoSession alloc] initWithPrivateMode:NO];
    self.session.eventHandler = ^BOOL(NSString *type, id message,
                                      id<EventCallback> callback) {
        NSLog(@"Baccus Prototype event %@ %@", type, message);
        return NO;
    };
    [self.session open];
    UIView *content = self.session.view;
    content.translatesAutoresizingMaskIntoConstraints = NO;
    [root.view addSubview:content];
    UILayoutGuide *safe = root.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [field.topAnchor constraintEqualToAnchor:safe.topAnchor constant:8],
        [field.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:8],
        [field.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-8],
        [field.heightAnchor constraintEqualToConstant:40],
        [content.topAnchor constraintEqualToAnchor:field.bottomAnchor constant:8],
        [content.leadingAnchor constraintEqualToAnchor:root.view.leadingAnchor],
        [content.trailingAnchor constraintEqualToAnchor:root.view.trailingAnchor],
        [content.bottomAnchor constraintEqualToAnchor:root.view.bottomAnchor],
    ]];
    [self.session setActive:YES];
    [self.session loadURI:field.text];
    __weak BCGeckoSession *weakSession = self.session;
    [field addAction:[UIAction actionWithHandler:^(UIAction *action) {
        [weakSession loadURI:field.text];
    }] forControlEvents:UIControlEventEditingDidEndOnExit];
}

@end

int main(int argc, char *argv[]) {
    @autoreleasepool {
        return BCGeckoMain(argc, argv);
    }
}
