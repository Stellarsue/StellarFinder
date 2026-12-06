#include "filebrowsermodel.h"

#ifdef Q_OS_MACOS
#include <QFileInfo>
#include <QGuiApplication>

#import <AppKit/AppKit.h>
#endif

bool FileBrowserModel::sendViaAirDrop(const QStringList &paths)
{
#ifdef Q_OS_MACOS
    if (QGuiApplication::platformName() == QStringLiteral("cocoa")) {
        if (paths.isEmpty()) {
            setLastErrorMessage(QStringLiteral("请选择要隔空投送的项目。"));
            return false;
        }

        NSMutableArray<NSURL *> *items = [NSMutableArray arrayWithCapacity:paths.size()];
        for (const QString &path : paths) {
            if (!path.startsWith(u'/') || !QFileInfo::exists(path)) {
                setLastErrorMessage(QStringLiteral("无法隔空投送：所选项目已不存在或不可访问。"));
                return false;
            }
            [items addObject:[NSURL fileURLWithPath:path.toNSString()]];
        }

        NSSharingService *service = [NSSharingService sharingServiceNamed:NSSharingServiceNameSendViaAirDrop];
        if ([service canPerformWithItems:items]) {
            [service performWithItems:items];
            setLastErrorMessage({});
            return true;
        }
    }
#else
    Q_UNUSED(paths);
#endif

    setLastErrorMessage(QStringLiteral("当前无法使用隔空投送。"));
    return false;
}
