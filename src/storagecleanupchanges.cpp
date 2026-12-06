#include "storagecleanupindex.h"

#ifdef Q_OS_MACOS

#include <QFile>
#include <QFileInfo>

#include <CoreServices/CoreServices.h>
#include <dispatch/dispatch.h>

#include <utility>

namespace {

constexpr qsizetype maximumChanges = 50000;

bool containsPath(const QString &directory, const QString &path)
{
    return directory == QStringLiteral("/") || path == directory || path.startsWith(directory + u'/');
}

QString logicalPath(const char *path)
{
    QString result = QString::fromUtf8(path).normalized(QString::NormalizationForm_C);
    const auto dataMount = QStringLiteral("/System/Volumes/Data");
    if (result == dataMount)
        return QStringLiteral("/");
    if (result.startsWith(dataMount + u'/'))
        result.remove(0, dataMount.size());
    return result;
}

QString watchablePath(QString path)
{
    for (;;) {
        const QFileInfo info(path);
        if (info.isDir() && !info.isSymLink())
            return path;
        const QString parent = info.absolutePath();
        if (parent == path)
            return {};
        path = parent;
    }
}

struct ChangeLog
{
    const QStringList &roots;
    QSet<QString> paths;
    bool complete = false;
    bool invalid = false;
};

void collectChanges(ConstFSEventStreamRef, void *context, size_t count, void *eventPaths,
                    const FSEventStreamEventFlags flags[], const FSEventStreamEventId[])
{
    auto &log = *static_cast<ChangeLog *>(context);
    auto paths = static_cast<const char *const *>(eventPaths);
    for (size_t index = 0; index < count; ++index) {
        constexpr auto invalidHistory = kFSEventStreamEventFlagMustScanSubDirs
            | kFSEventStreamEventFlagUserDropped | kFSEventStreamEventFlagKernelDropped
            | kFSEventStreamEventFlagEventIdsWrapped | kFSEventStreamEventFlagRootChanged
            | kFSEventStreamEventFlagMount | kFSEventStreamEventFlagUnmount;
        if (flags[index] & invalidHistory) {
            log.invalid = true;
            return;
        }
        if (flags[index] & kFSEventStreamEventFlagHistoryDone) {
            log.complete = true;
            continue;
        }
        if (log.invalid)
            return;

        const QString path = logicalPath(paths[index]);
        for (const QString &root : log.roots) {
            if (containsPath(root, path) || containsPath(path, root)) {
                log.paths.insert(path);
                if (log.paths.size() > maximumChanges)
                    log.invalid = true;
                break;
            }
        }
    }
}

} // namespace

StorageChanges storageChangesSince(quint64 eventId, const QStringList &roots)
{
    StorageChanges result;
    // Keep events arriving during the scan eligible for the next update.
    result.eventId = FSEventsGetCurrentEventId();
    if (eventId == 0 || eventId > result.eventId || roots.isEmpty())
        return result;

    QStringList watched;
    for (const QString &root : roots) {
        const QString path = watchablePath(root);
        if (path.isEmpty())
            return result;
        bool covered = false;
        for (const QString &other : std::as_const(watched)) {
            if (containsPath(other, path)) {
                covered = true;
                break;
            }
        }
        if (!covered)
            watched.append(path);
    }

    CFMutableArrayRef paths = CFArrayCreateMutable(kCFAllocatorDefault, watched.size(), &kCFTypeArrayCallBacks);
    if (!paths)
        return result;
    for (const QString &path : watched) {
        const QByteArray utf8 = QFile::encodeName(path);
        CFStringRef name = CFStringCreateWithBytes(kCFAllocatorDefault,
                                                    reinterpret_cast<const UInt8 *>(utf8.constData()),
                                                    utf8.size(), kCFStringEncodingUTF8, false);
        if (!name) {
            CFRelease(paths);
            return result;
        }
        CFArrayAppendValue(paths, name);
        CFRelease(name);
    }

    ChangeLog log{roots, {}, false, false};
    FSEventStreamContext context{0, &log, nullptr, nullptr, nullptr};
    FSEventStreamRef stream = FSEventStreamCreate(kCFAllocatorDefault, collectChanges, &context, paths,
                                                 eventId, 0.0, kFSEventStreamCreateFlagFileEvents
                                                 | kFSEventStreamCreateFlagWatchRoot
                                                 | kFSEventStreamCreateFlagNoDefer);
    CFRelease(paths);
    if (!stream)
        return result;

    dispatch_queue_t queue = dispatch_queue_create("StellarFinder.storageChanges", DISPATCH_QUEUE_SERIAL);
    FSEventStreamSetDispatchQueue(stream, queue);
    if (FSEventStreamStart(stream)) {
        FSEventStreamFlushSync(stream);
        FSEventStreamStop(stream);
    }
    FSEventStreamInvalidate(stream);
    dispatch_sync_f(queue, nullptr, [](void *) {});
    FSEventStreamRelease(stream);
    dispatch_release(queue);

    result.trusted = log.complete && !log.invalid;
    if (result.trusted)
        result.paths = std::move(log.paths);
    return result;
}

#else

StorageChanges storageChangesSince(quint64, const QStringList &)
{
    return {};
}

#endif
