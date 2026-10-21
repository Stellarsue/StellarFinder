#include "macwindowstylehelper.h"

#include <QGuiApplication>
#include <QWindow>

#ifdef Q_OS_MACOS
#import <AppKit/AppKit.h>
#endif

void configureMacWindow(QWindow *window)
{
    if (!window) {
        return;
    }

#ifdef Q_OS_MACOS
    if (QGuiApplication::platformName() != QStringLiteral("cocoa")) {
        return;
    }

    window->create();
    const WId nativeId = window->winId();
    if (!nativeId) {
        return;
    }

    NSView *nativeView = (__bridge NSView *)(reinterpret_cast<void *>(nativeId));
    if (!nativeView || !nativeView.window) {
        return;
    }

    NSWindow *nativeWindow = nativeView.window;
    nativeWindow.titleVisibility = NSWindowTitleHidden;
    nativeWindow.titlebarAppearsTransparent = YES;
    nativeWindow.styleMask |= NSWindowStyleMaskFullSizeContentView;

    if (@available(macOS 11.0, *)) {
        nativeWindow.toolbarStyle = NSWindowToolbarStyleUnifiedCompact;
        nativeWindow.titlebarSeparatorStyle = NSTitlebarSeparatorStyleNone;
    }
#else
    Q_UNUSED(window);
#endif
}

void playFolderOpenFeedback()
{
#ifdef Q_OS_MACOS
    if (QGuiApplication::platformName() != QStringLiteral("cocoa")) {
        return;
    }

    static NSSound *folderOpenSound = nil;
    if (!folderOpenSound) {
        folderOpenSound = [NSSound soundNamed:@"Tink"];
        if (!folderOpenSound) {
            folderOpenSound = [NSSound soundNamed:@"Pop"];
        }
        folderOpenSound.volume = 0.24;
    }

    if (folderOpenSound) {
        [folderOpenSound stop];
        folderOpenSound.currentTime = 0.0;
        [folderOpenSound play];
    }
#endif
}
