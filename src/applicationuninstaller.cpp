#include "applicationuninstaller.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>

#ifdef Q_OS_MACOS
#include <sys/mount.h>
#include <sys/stat.h>

namespace {

bool readBundleIdentity(const QString &path, struct stat &info)
{
    return ::lstat(QFile::encodeName(path).constData(), &info) == 0 && S_ISDIR(info.st_mode);
}

} // namespace
#endif

ApplicationUninstaller::ApplicationUninstaller(QObject *parent)
    : QObject(parent)
{
#ifdef Q_OS_MACOS
    const QString executablePath = QFileInfo(QCoreApplication::applicationFilePath()).canonicalFilePath();
    if (executablePath.isEmpty()) {
        return;
    }

    QDir bundle = QFileInfo(executablePath).dir();
    if (bundle.dirName() != QStringLiteral("MacOS") || !bundle.cdUp()
        || bundle.dirName() != QStringLiteral("Contents") || !bundle.cdUp()
        || !bundle.dirName().endsWith(QStringLiteral(".app"), Qt::CaseInsensitive)
        || !QFileInfo(bundle.filePath(QStringLiteral("Contents/Info.plist"))).isFile()) {
        return;
    }

    struct stat info {};
    if (readBundleIdentity(bundle.absolutePath(), info)) {
        m_applicationPath = bundle.absolutePath();
        m_bundleDevice = static_cast<quint64>(info.st_dev);
        m_bundleInode = static_cast<quint64>(info.st_ino);
    }
#endif
}

QString ApplicationUninstaller::applicationPath() const
{
    return m_applicationPath;
}

QString ApplicationUninstaller::uninstall()
{
#ifdef Q_OS_MACOS
    if (m_applicationPath.isEmpty()) {
        return QStringLiteral("请从 macOS 应用包打开 StellarFinder 后再卸载。");
    }

    struct stat info {};
    if (!readBundleIdentity(m_applicationPath, info)
        || static_cast<quint64>(info.st_dev) != m_bundleDevice
        || static_cast<quint64>(info.st_ino) != m_bundleInode) {
        return QStringLiteral("当前应用的位置已变化。请重新打开要卸载的 StellarFinder。");
    }

    struct statfs volume {};
    if (::statfs(QFile::encodeName(m_applicationPath).constData(), &volume) == 0
        && (volume.f_flags & MNT_RDONLY)) {
        return QStringLiteral("当前副本位于只读位置。如果要卸载已安装的版本，请从「应用程序」打开它。");
    }

    if (!QFile::moveToTrash(m_applicationPath)) {
        return QStringLiteral("无法将 StellarFinder 移到废纸篓。请检查所在位置的权限，或退出后在 Finder 中手动移除。");
    }

    QCoreApplication::quit();
    return {};
#else
    return QStringLiteral("软件卸载仅在 macOS 上可用。");
#endif
}
