#import <UIKit/UIKit.h>

@protocol BCSceneConnecting <NSObject>
- (void)scene:(UIScene *)scene
    willConnectToSession:(UISceneSession *)session
    options:(UISceneConnectionOptions *)connectionOptions;
@optional
- (void)scene:(UIScene *)scene
    openURLContexts:(NSSet<UIOpenURLContext *> *)URLContexts;
- (void)scene:(UIScene *)scene
    continueUserActivity:(NSUserActivity *)userActivity;
- (void)sceneDidDisconnect:(UIScene *)scene;
@end

BOOL BCDiagEnabled(void);
int BCDiagLevel(void);
void BCDiagSetLevel(int level);
int BCDiagConsumeArmed(void);
void BCDiagMarkStart(int level);
int BCDiagMain(int argc, char *argv[]);
UIViewController *BCDiagMakeViewController(void);
void BCDiagInstallOverlay(UIWindowScene *scene);
void BCDiagStepBegin(int step, NSString *name);
void BCDiagStepEnd(int step);
int BCDiagCurrentStep(void);
NSString *BCDiagCurrentStepName(void);
