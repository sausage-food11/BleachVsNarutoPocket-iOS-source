#import <UIKit/UIKit.h>
#import "AppDelegate.h"

// UIApplicationMain runs the UIKit run loop; Pocket2D's SDL3 UIKit backend
// attaches its window to the app's key window and its event pump serves the
// engine loop running on the background thread started by GameViewController.
int main(int argc, char *argv[]) {
    @autoreleasepool {
        return UIApplicationMain(argc, argv, nil, NSStringFromClass([AppDelegate class]));
    }
}
