#import <UIKit/UIKit.h>

BOOL BCDiagEnabled(void);
int BCDiagLevel(void);
void BCDiagSetLevel(int level);
int BCDiagConsumeArmed(void);
void BCDiagMarkStart(int level);
int BCDiagMain(int argc, char *argv[]);
UIViewController *BCDiagMakeViewController(void);
void BCDiagInstallOverlay(UIWindowScene *scene);
