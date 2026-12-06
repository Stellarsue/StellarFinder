#include "storagecleanupmanager.h"
#include "storagecleanupindex.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QHash>
#include <QSet>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QThread>

#include <algorithm>
#include <cerrno>
#include <optional>
#include <queue>
#include <utility>
#include <vector>

#include <dirent.h>
#include <fcntl.h>
#include <sys/stat.h>
#include <unistd.h>

namespace {
constexpr size_t entryLimit = 300;
constexpr qint64 minimumDownloadSize = 100LL * 1024 * 1024;

struct Category
{
    QString id;
    QString label;
    QString base;
    QString path;
    bool canTrash;
    qint64 minimumSize = 0;
};

struct Candidate
{
    QString path;
    QString name;
    QString reason;
    StorageIndexMetadata file;
    StorageIndexMetadata parent;
    StorageIndexMetadata root;
    qsizetype category = 0;
};

struct CategoryScan
{
    qint64 bytes = 0;
    qint64 fileCount = 0;
    qint64 skippedCount = 0;
    bool available = false;
    bool partial = false;
    QString reason;
    std::vector<Candidate> entries;
};

struct ScanResult
{
    std::vector<CategoryScan> categories;
    StorageIndex index;
    qsizetype enumeratedDirectories = 0;
    qsizetype reusedDirectories = 0;
    bool cancelled = false;
    bool needsSaving = false;
    bool cacheSaveFailed = false;
};

struct CleanupResult
{
    QList<Candidate> moved;
    QVariantList failures;
    std::optional<ScanResult> updated;
};

class Directory
{
public:
    Directory() : m_fd(::open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC)) {}
    Directory(const Directory &parent, const QString &name)
        : m_fd(parent.openChildDescriptor(name)) {}
    ~Directory()
    {
        if (m_fd >= 0)
            ::close(m_fd);
    }

    Directory(const Directory &) = delete;
    Directory &operator=(const Directory &) = delete;

    bool openChild(const QString &name)
    {
        const int child = openChildDescriptor(name);
        if (child < 0)
            return false;
        ::close(m_fd);
        m_fd = child;
        return true;
    }

    bool attributes(struct stat &info) const
    {
        return ::fstat(m_fd, &info) == 0;
    }

    bool childAttributes(const QString &name, struct stat &info) const
    {
        const QByteArray nativeName = QFile::encodeName(name);
        return ::fstatat(m_fd, nativeName.constData(), &info, AT_SYMLINK_NOFOLLOW) == 0;
    }

    bool canWrite() const
    {
        return ::faccessat(m_fd, ".", W_OK | X_OK, 0) == 0;
    }

    DIR *enumerate() const
    {
        const int descriptor = ::fcntl(m_fd, F_DUPFD_CLOEXEC, 0);
        if (descriptor < 0)
            return nullptr;
        DIR *stream = ::fdopendir(descriptor);
        if (!stream) {
            const int error = errno;
            ::close(descriptor);
            errno = error;
        }
        return stream;
    }

private:
    int openChildDescriptor(const QString &name) const
    {
        const QByteArray nativeName = QFile::encodeName(name);
        return ::openat(m_fd, nativeName.constData(),
                        O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    }

    int m_fd;
};

QString normalizedRoot(const QString &path)
{
    const QFileInfo info(QDir(path).absolutePath());
    const QString canonicalPath = info.canonicalFilePath();
    return canonicalPath.isEmpty() ? info.absoluteFilePath() : canonicalPath;
}

QList<Category> scanCategories(const QString &home, const QString &system)
{
    const QDir homeDir(home);
    const QDir systemDir(system);
    return {
        {QStringLiteral("caches"), QStringLiteral("用户缓存"), home,
         homeDir.filePath(QStringLiteral("Library/Caches")), true},
        {QStringLiteral("logs"), QStringLiteral("用户日志"), home,
         homeDir.filePath(QStringLiteral("Library/Logs")), true},
        {QStringLiteral("developer"), QStringLiteral("Xcode 构建缓存"), home,
         homeDir.filePath(QStringLiteral("Library/Developer/Xcode/DerivedData")), true},
        {QStringLiteral("downloads"), QStringLiteral("下载大文件"), home,
         homeDir.filePath(QStringLiteral("Downloads")), true, minimumDownloadSize},
        {QStringLiteral("system"), QStringLiteral("macOS 系统资源"), system,
         systemDir.filePath(QStringLiteral("System/Library")), false},
        {QStringLiteral("library"), QStringLiteral("共享资料库"), system,
         systemDir.filePath(QStringLiteral("Library")), false},
    };
}

QString directoryError()
{
    if (errno == ENOENT)
        return QStringLiteral("目录不存在。");
    if (errno == EACCES || errno == EPERM)
        return QStringLiteral("没有读取该目录的权限。");
    if (errno == ENOTDIR || errno == ELOOP)
        return QStringLiteral("目录路径包含无效位置或符号链接。");
    return QStringLiteral("无法访问该目录。");
}

bool openCategory(const Category &category, Directory &directory, struct stat &root,
                  QString &reason)
{
    const QStringList baseParts = category.base.split(u'/', Qt::SkipEmptyParts);
    for (const QString &part : baseParts) {
        if (!directory.openChild(part)) {
            reason = directoryError();
            return false;
        }
    }

    struct stat base {};
    if (!directory.attributes(base)) {
        reason = directoryError();
        return false;
    }
    if (category.canTrash && base.st_uid != ::geteuid()) {
        reason = QStringLiteral("个人目录不属于当前用户。");
        return false;
    }

    const QString relativePath = QDir(category.base).relativeFilePath(category.path);
    const QStringList rootParts = relativePath.split(u'/', Qt::SkipEmptyParts);
    for (const QString &part : rootParts) {
        if (!directory.openChild(part) || !directory.attributes(root)) {
            reason = directoryError();
            return false;
        }
        if (category.canTrash && (root.st_dev != base.st_dev || root.st_uid != ::geteuid())) {
            reason = QStringLiteral("目录位于其他卷或不属于当前用户。");
            return false;
        }
    }
    return true;
}

bool isLocked(const struct stat &info)
{
#ifdef Q_OS_MACOS
    return (info.st_flags & (UF_IMMUTABLE | SF_IMMUTABLE | UF_APPEND | SF_APPEND)) != 0;
#else
    Q_UNUSED(info);
    return false;
#endif
}

StorageIndexMetadata metadata(const struct stat &info)
{
#ifdef Q_OS_MACOS
    const auto &modified = info.st_mtimespec;
    const auto &changed = info.st_ctimespec;
#else
    const auto &modified = info.st_mtim;
    const auto &changed = info.st_ctim;
#endif
    return {static_cast<quint64>(info.st_dev), static_cast<quint64>(info.st_ino),
            static_cast<quint64>(info.st_uid), static_cast<quint64>(info.st_nlink),
            info.st_size, modified.tv_sec, modified.tv_nsec, changed.tv_sec, changed.tv_nsec,
            isLocked(info)};
}

bool sameObject(const StorageIndexMetadata &left, const StorageIndexMetadata &right)
{
    return left.device == right.device && left.inode == right.inode;
}

bool sameTimestamps(const StorageIndexMetadata &left, const StorageIndexMetadata &right)
{
    return left.modifiedSeconds == right.modifiedSeconds
        && left.modifiedNanoseconds == right.modifiedNanoseconds
        && left.changedSeconds == right.changedSeconds
        && left.changedNanoseconds == right.changedNanoseconds;
}

bool sameFile(const struct stat &info, const StorageIndexMetadata &previous)
{
    const StorageIndexMetadata current = metadata(info);
    return S_ISREG(info.st_mode) && !current.locked && sameObject(current, previous)
        && current.size == previous.size && current.owner == ::geteuid() && current.links == 1
        && sameTimestamps(current, previous);
}

bool comesBefore(const Candidate &left, const Candidate &right)
{
    if (left.file.size != right.file.size)
        return left.file.size > right.file.size;
    return left.path < right.path;
}

bool isPackage(const QString &name)
{
    static const QSet<QString> packageSuffixes = {
        QStringLiteral("app"), QStringLiteral("bundle"), QStringLiteral("framework"),
        QStringLiteral("pkg"), QStringLiteral("plugin"), QStringLiteral("kext"),
        QStringLiteral("photoslibrary"), QStringLiteral("photolibrary"),
        QStringLiteral("imovielibrary"), QStringLiteral("fcpbundle"),
        QStringLiteral("pages"), QStringLiteral("numbers"), QStringLiteral("key"),
        QStringLiteral("band"), QStringLiteral("logicx"), QStringLiteral("vmwarevm"),
        QStringLiteral("sparsebundle"), QStringLiteral("rtfd"),
        QStringLiteral("download"), QStringLiteral("crdownload"),
    };
    return packageSuffixes.contains(QFileInfo(name).suffix().toLower());
}

QString childPath(const QString &directory, const QString &name)
{
    return directory.isEmpty() ? name : directory + u'/' + name;
}

bool validChildName(const QString &name)
{
    return !name.isEmpty() && name != QStringLiteral(".") && name != QStringLiteral("..")
        && !name.contains(u'/') && !name.contains(QChar::Null);
}

bool interrupted()
{
    return QThread::currentThread()->isInterruptionRequested();
}

class CategoryRefresh
{
public:
    CategoryRefresh(const Category &category, const StorageIndexCategory *previous,
                    const StorageChanges &changes)
        : m_category(category), m_trusted(previous && changes.trusted)
    {
        m_result.path = category.path;
        if (previous)
            m_result.directories = previous->directories;
        if (!m_trusted)
            return;

        const QString prefix = category.path + u'/';
        for (const QString &path : changes.paths) {
            if (path == QStringLiteral("/") || path == category.path
                || category.path.startsWith(path + u'/')) {
                m_trusted = false;
                break;
            }
            if (!path.startsWith(prefix))
                continue;

            const QString relative = path.sliced(prefix.size());
            // A rename or replacement can change the entry at this path and its parent's listing.
            m_dirty.insert(relative);
            const qsizetype separator = relative.lastIndexOf(u'/');
            m_dirty.insert(separator < 0 ? QString() : relative.first(separator));
            markAncestors(relative);
        }
        for (auto it = previous->directories.cbegin(); it != previous->directories.cend(); ++it) {
            if (!it->reusable) {
                m_dirty.insert(it.key());
                markAncestors(it.key());
            }
            for (const QString &name : it->subdirectories) {
                const QString path = childPath(it.key(), name);
                if (!previous->directories.contains(path))
                    markAncestors(path);
            }
        }
    }

    StorageIndexCategory run()
    {
        Directory root;
        struct stat info {};
        if (!openCategory(m_category, root, info, m_result.reason)) {
            m_result.directories.clear();
            return std::move(m_result);
        }

        const StorageIndexMetadata rootInfo = metadata(info);
        m_device = rootInfo.device;
        const auto previous = m_result.directories.constFind(QString());
        if (previous != m_result.directories.constEnd() && !sameObject(previous->metadata, rootInfo)) {
            m_result.directories.clear();
            m_trusted = false;
        }
        m_result.available = refreshDirectory(root, {}, rootInfo);
        if (m_result.partial && m_result.reason.isEmpty())
            m_result.reason = QStringLiteral("部分项目无法读取。");
        return std::move(m_result);
    }

    qsizetype enumerated() const { return m_enumerated; }

private:
    void markAncestors(QString path)
    {
        while (true) {
            m_branches.insert(path);
            if (path.isEmpty())
                break;
            const qsizetype separator = path.lastIndexOf(u'/');
            path = separator < 0 ? QString() : path.first(separator);
        }
    }

    void discardBranch(const QString &path)
    {
        const StorageIndexDirectory removed = m_result.directories.take(path);
        for (const QString &name : removed.subdirectories)
            discardBranch(childPath(path, name));
    }

    void markError()
    {
        m_result.partial = true;
        ++m_result.skippedCount;
    }

    bool readDirectory(const Directory &directory, StorageIndexDirectory &indexed)
    {
        using DirStream = std::unique_ptr<DIR, decltype(&::closedir)>;
        DirStream entries(directory.enumerate(), ::closedir);
        ++m_enumerated;
        if (!entries)
            return false;

        while (!interrupted()) {
            errno = 0;
            const dirent *entry = ::readdir(entries.get());
            if (!entry) {
                if (errno != 0) {
                    markError();
                    indexed.reusable = false;
                }
                break;
            }

            const QString name = QFile::decodeName(entry->d_name);
            if (!validChildName(name))
                continue;
            struct stat info {};
            if (!directory.childAttributes(name, info)) {
                markError();
                indexed.reusable = false;
                continue;
            }
            if (S_ISDIR(info.st_mode)) {
                if (m_category.minimumSize == 0 || !isPackage(name))
                    indexed.subdirectories.append(name);
            } else if (S_ISREG(info.st_mode) && static_cast<quint64>(info.st_dev) == m_device) {
                indexed.files.insert(name, metadata(info));
            }
        }

        struct stat current {};
        if (!directory.attributes(current) || !sameTimestamps(indexed.metadata, metadata(current))) {
            markError();
            indexed.reusable = false;
        }
        return true;
    }

    void refreshKnownFiles(const Directory &directory, StorageIndexDirectory &indexed)
    {
        for (auto file = indexed.files.begin(); file != indexed.files.end() && !interrupted();) {
            struct stat info {};
            if (!directory.childAttributes(file.key(), info) || !S_ISREG(info.st_mode)
                || static_cast<quint64>(info.st_dev) != m_device) {
                file = indexed.files.erase(file);
                indexed.reusable = false;
                markError();
            } else {
                file.value() = metadata(info);
                ++file;
            }
        }

        struct stat current {};
        if (!directory.attributes(current) || !sameTimestamps(indexed.metadata, metadata(current))) {
            indexed.reusable = false;
            markError();
        }
    }

    bool refreshDirectory(const Directory &directory, const QString &path,
                          const StorageIndexMetadata &info)
    {
        const auto previous = m_result.directories.constFind(path);
        const bool known = previous != m_result.directories.constEnd();
        const StorageIndexDirectory old = known ? previous.value() : StorageIndexDirectory();
        const bool sameDirectory = known && sameObject(old.metadata, info);
        const bool unchanged = sameDirectory && old.reusable && sameTimestamps(old.metadata, info);
        const bool reusedListing = unchanged && !m_dirty.contains(path);

        StorageIndexDirectory node;
        if (reusedListing) {
            node = old;
            // File metadata can change without modifying its directory's timestamps.
            if (!m_trusted)
                refreshKnownFiles(directory, node);
        } else {
            node.metadata = info;
            node.reusable = true;
            if (!readDirectory(directory, node)) {
                if (path.isEmpty())
                    m_result.reason = directoryError();
                markError();
                discardBranch(path);
                return false;
            }

            const QSet<QString> retained(node.subdirectories.cbegin(), node.subdirectories.cend());
            for (const QString &name : old.subdirectories) {
                if (!sameDirectory || !retained.contains(name))
                    discardBranch(childPath(path, name));
            }
        }

        node.writable = m_category.canTrash && !info.locked && directory.canWrite();
        m_result.directories.insert(path, node);
        for (const QString &name : std::as_const(node.subdirectories)) {
            if (interrupted())
                break;
            const QString child = childPath(path, name);
            if (m_trusted && reusedListing && !m_branches.contains(child)
                && m_result.directories.contains(child)) {
                continue;
            }

            struct stat childInfo {};
            const Directory childDirectory(directory, name);
            if (!childDirectory.attributes(childInfo)) {
                markError();
                discardBranch(child);
                continue;
            }
            const StorageIndexMetadata current = metadata(childInfo);
            if (current.device != m_device) {
                discardBranch(child);
                continue;
            }
            refreshDirectory(childDirectory, child, current);
        }
        return true;
    }

    const Category &m_category;
    StorageIndexCategory m_result;
    QSet<QString> m_dirty;
    QSet<QString> m_branches;
    quint64 m_device = 0;
    qsizetype m_enumerated = 0;
    bool m_trusted;
};

CategoryScan projectCategory(const Category &category, const StorageIndexCategory &indexed,
                             qsizetype categoryIndex)
{
    CategoryScan result;
    result.available = indexed.available;
    result.partial = indexed.partial;
    result.skippedCount = indexed.skippedCount;
    result.reason = indexed.reason;
    const auto root = indexed.directories.constFind(QString());
    if (root == indexed.directories.constEnd())
        return result;

    struct Branch
    {
        QString path;
        bool ancestorsOwned;
    };

    std::vector<Branch> pending = {{QString(), category.canTrash}};
    std::priority_queue<Candidate, std::vector<Candidate>, decltype(&comesBefore)>
        largest(&comesBefore);
    while (!pending.empty() && !interrupted()) {
        const Branch branch = pending.back();
        pending.pop_back();
        const auto dir = indexed.directories.constFind(branch.path);
        if (dir == indexed.directories.constEnd())
            continue;

        const bool owned = branch.ancestorsOwned && dir->metadata.owner == ::geteuid();
        for (const QString &name : dir->subdirectories)
            pending.push_back({childPath(branch.path, name), owned});

        for (auto file = dir->files.cbegin(); file != dir->files.cend() && !interrupted(); ++file) {
            if (file->size < category.minimumSize || file->device != root->metadata.device)
                continue;

            ++result.fileCount;
            result.bytes += file->size;
            if (largest.size() == entryLimit && file->size < largest.top().file.size)
                continue;

            Candidate candidate;
            candidate.path = category.path + u'/' + childPath(branch.path, file.key());
            candidate.name = file.key();
            candidate.file = file.value();
            candidate.parent = dir->metadata;
            candidate.root = root->metadata;
            candidate.category = categoryIndex;
            if (!category.canTrash)
                candidate.reason = QStringLiteral("此位置仅供查看。");
            else if (file->links != 1)
                candidate.reason = QStringLiteral("该文件存在其他硬链接。");
            else if (file->locked)
                candidate.reason = QStringLiteral("文件已锁定。");
            else if (file->owner != ::geteuid() || !owned || !dir->writable)
                candidate.reason = QStringLiteral("文件或目录权限不允许清理。");

            if (largest.size() == entryLimit && comesBefore(candidate, largest.top()))
                largest.pop();
            if (largest.size() < entryLimit)
                largest.push(std::move(candidate));
        }
    }

    result.entries.reserve(largest.size());
    while (!largest.empty()) {
        result.entries.push_back(largest.top());
        largest.pop();
    }
    std::reverse(result.entries.begin(), result.entries.end());
    return result;
}

ScanResult scan(const QList<Category> &categories, const ScanResult &previous, bool useJournal)
{
    QStringList roots;
    for (const Category &category : categories)
        roots.append(category.path);

    ScanResult result;
    const quint64 previousEvent = previous.index.eventId;
    const StorageChanges changes = useJournal ? storageChangesSince(previousEvent, roots)
                                              : StorageChanges();
    result.index.eventId = changes.eventId;
    result.needsSaving = previous.cacheSaveFailed
        || (!changes.trusted && changes.eventId != previousEvent);
    result.categories.reserve(categories.size());
    for (const Category &category : categories) {
        if (interrupted()) {
            result.cancelled = true;
            return result;
        }
        const auto old = previous.index.categories.constFind(category.id);
        const bool known = old != previous.index.categories.constEnd();
        CategoryRefresh refresh(category, known ? &*old : nullptr,
                                changes);
        StorageIndexCategory indexed = refresh.run();
        if (interrupted()) {
            result.cancelled = true;
            return result;
        }
        result.enumeratedDirectories += refresh.enumerated();
        result.reusedDirectories += std::max(qsizetype(0), indexed.directories.size() - refresh.enumerated());
        const auto categoryIndex = result.categories.size();
        if (known && *old == indexed) {
            result.categories.push_back(previous.categories[categoryIndex]);
        } else {
            result.needsSaving = true;
            result.categories.push_back(projectCategory(category, indexed, categoryIndex));
        }
        result.index.categories.insert(category.id, std::move(indexed));
    }
    result.cancelled = interrupted();
    return result;
}

std::optional<ScanResult> restoreResult(const QList<Category> &categories, const QString &cachePath)
{
    auto index = loadStorageIndex(cachePath);
    if (!index || index->categories.size() != categories.size())
        return std::nullopt;

    ScanResult result;
    result.categories.reserve(categories.size());
    for (const Category &category : categories) {
        const auto indexed = index->categories.constFind(category.id);
        if (indexed == index->categories.constEnd() || indexed->path != category.path || interrupted())
            return std::nullopt;
        result.categories.push_back(projectCategory(category, *indexed, result.categories.size()));
    }
    if (interrupted())
        return std::nullopt;
    result.index = std::move(*index);
    return result;
}

ScanResult updateAfterTrash(const QList<Category> &categories, StorageIndex index,
                            const QList<Candidate> &moved)
{
    for (const Candidate &candidate : moved) {
        const Category &category = categories.at(candidate.category);
        const QString containingFolder = QFileInfo(candidate.path).absolutePath();
        const QString relativeFolder = containingFolder == category.path
            ? QString() : containingFolder.sliced(category.path.size() + 1);
        auto &directories = index.categories[category.id].directories;
        auto parent = directories.find(relativeFolder);
        if (parent != directories.end()) {
            parent->files.remove(candidate.name);
            parent->reusable = false;
        }
    }

    ScanResult result;
    result.categories.reserve(categories.size());
    for (const Category &category : categories)
        result.categories.push_back(projectCategory(category, index.categories.value(category.id),
                                                    result.categories.size()));
    result.index = std::move(index);
    return result;
}

QString validateCandidate(const Category &category, const Candidate &candidate)
{
    Directory parent;
    QString reason;
    struct stat root {};
    if (!openCategory(category, parent, root, reason))
        return reason;
    if (!sameObject(metadata(root), candidate.root))
        return QStringLiteral("清理目录已发生变化，请重新扫描。");

    const QString relativePath = QDir(category.path).relativeFilePath(candidate.path);
    const QStringList parts = relativePath.split(u'/', Qt::SkipEmptyParts);
    if (QDir::isAbsolutePath(relativePath) || parts.isEmpty() || parts.contains(QStringLiteral("..")))
        return QStringLiteral("项目不在可清理的目录内。");

    struct stat parentInfo = root;
    for (qsizetype index = 0; index < parts.size() - 1; ++index) {
        if (!parent.openChild(parts.at(index)) || !parent.attributes(parentInfo)
            || parentInfo.st_dev != root.st_dev || parentInfo.st_uid != ::geteuid()) {
            return QStringLiteral("文件所在目录已变化或无法访问，请重新扫描。");
        }
    }

    struct stat file {};
    if (!sameObject(metadata(parentInfo), candidate.parent) || !parent.childAttributes(parts.last(), file)
        || !sameFile(file, candidate.file)) {
        return QStringLiteral("文件已变化或已移动，请重新扫描。");
    }
    if (isLocked(parentInfo) || !parent.canWrite())
        return QStringLiteral("文件所在目录权限不允许清理。");

    const QByteArray nativePath = QFile::encodeName(candidate.path);
    if (::lstat(nativePath.constData(), &file) != 0 || !sameFile(file, candidate.file))
        return QStringLiteral("文件已变化或已移动，请重新扫描。");
    return {};
}

QVariantMap categoryRow(const Category &category, const CategoryScan &result)
{
    return {
        {QStringLiteral("id"), category.id},
        {QStringLiteral("label"), category.label},
        {QStringLiteral("path"), category.path},
        {QStringLiteral("bytes"), result.bytes},
        {QStringLiteral("fileCount"), result.fileCount},
        {QStringLiteral("skippedCount"), result.skippedCount},
        {QStringLiteral("available"), result.available},
        {QStringLiteral("partial"), result.partial},
        {QStringLiteral("canTrash"), category.canTrash},
        {QStringLiteral("truncated"), result.fileCount > static_cast<qint64>(result.entries.size())},
        {QStringLiteral("reason"), result.reason},
    };
}

QVariantMap entryRow(const Category &category, const Candidate &candidate)
{
    return {
        {QStringLiteral("categoryId"), category.id},
        {QStringLiteral("name"), candidate.name},
        {QStringLiteral("path"), candidate.path},
        {QStringLiteral("bytes"), candidate.file.size},
        {QStringLiteral("modified"), QDateTime::fromSecsSinceEpoch(candidate.file.modifiedSeconds)},
        {QStringLiteral("canTrash"), candidate.reason.isEmpty()},
        {QStringLiteral("isDirectory"), false},
        {QStringLiteral("reason"), candidate.reason},
    };
}
}

class StorageCleanupManagerPrivate
{
public:
    bool publishResults()
    {
        QVariantList nextCategories;
        QVariantList nextEntries;
        candidates.clear();
        for (qsizetype index = 0; index < scope.size(); ++index) {
            const Category &category = scope.at(index);
            const CategoryScan &result = scanResult.categories[index];
            nextCategories.append(categoryRow(category, result));
            for (const Candidate &candidate : result.entries) {
                nextEntries.append(entryRow(category, candidate));
                candidates.insert(candidate.path, candidate);
            }
        }
        if (nextCategories == categoryRows && nextEntries == entryRows)
            return false;
        categoryRows = std::move(nextCategories);
        entryRows = std::move(nextEntries);
        return true;
    }

    QString cachePath;
    QString systemRoot;
    QList<Category> scope;
    std::function<bool(const QString &)> trashFile;
    QThread *worker = nullptr;
    QString volumeName;
    qint64 totalBytes = -1;
    qint64 availableBytes = -1;
    bool scanning = false;
    bool incrementalScan = false;
    bool useJournal = false;
    bool cleaning = false;
    bool hasScanned = false;
    QString statusText;
    QString errorMessage;
    QVariantList categoryRows;
    QVariantList entryRows;
    QVariantMap cleanupResult;
    QVariantMap scanStatistics;
    ScanResult scanResult;
    QHash<QString, Candidate> candidates;
};

StorageCleanupManager::StorageCleanupManager(QObject *parent)
    : StorageCleanupManager(QDir::homePath(), QDir::rootPath(),
                            [](const QString &path) { return QFile::moveToTrash(path); }, parent)
{
    const QString appData = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    if (!appData.isEmpty())
        d->cachePath = QDir(appData).filePath(QStringLiteral("storage-cleanup.index"));
    d->useJournal = true;
}

StorageCleanupManager::StorageCleanupManager(const QString &homePath, const QString &systemRoot,
                                             std::function<bool(const QString &)> trashFile,
                                             QObject *parent)
    : StorageCleanupManager(homePath, systemRoot, std::move(trashFile), QString(), parent)
{
}

StorageCleanupManager::StorageCleanupManager(const QString &homePath, const QString &systemRoot,
                                             std::function<bool(const QString &)> trashFile,
                                             const QString &cachePath, QObject *parent)
    : QObject(parent)
    , d(std::make_unique<StorageCleanupManagerPrivate>())
{
    d->systemRoot = normalizedRoot(systemRoot);
    d->scope = scanCategories(normalizedRoot(homePath), d->systemRoot);
    d->trashFile = std::move(trashFile);
    d->cachePath = cachePath;
    d->scanResult.categories.resize(d->scope.size());
    if (!cachePath.isEmpty()) {
        if (auto result = restoreResult(d->scope, cachePath)) {
            d->scanResult = std::move(*result);
            d->hasScanned = true;
            d->statusText = QStringLiteral("已载入上次扫描结果。");
        }
    }
    d->publishResults();
    refreshDiskSpace();
}

StorageCleanupManager::~StorageCleanupManager()
{
    if (d->worker) {
        d->worker->requestInterruption();
        d->worker->wait();
        delete d->worker;
    }
}

QString StorageCleanupManager::volumeName() const { return d->volumeName; }
qint64 StorageCleanupManager::totalBytes() const { return d->totalBytes; }
qint64 StorageCleanupManager::availableBytes() const { return d->availableBytes; }
QVariantList StorageCleanupManager::categories() const { return d->categoryRows; }
QVariantList StorageCleanupManager::entries() const { return d->entryRows; }
bool StorageCleanupManager::scanning() const { return d->scanning; }
bool StorageCleanupManager::incrementalScan() const { return d->incrementalScan; }
bool StorageCleanupManager::cleaning() const { return d->cleaning; }
bool StorageCleanupManager::hasScanned() const { return d->hasScanned; }
QString StorageCleanupManager::statusText() const { return d->statusText; }
QString StorageCleanupManager::errorMessage() const { return d->errorMessage; }
QVariantMap StorageCleanupManager::cleanupResult() const { return d->cleanupResult; }
QVariantMap StorageCleanupManager::scanStatistics() const { return d->scanStatistics; }

void StorageCleanupManager::refreshDiskSpace()
{
    const QStorageInfo volume(d->systemRoot);
    const bool ready = volume.isValid() && volume.isReady();
    const qint64 total = ready ? volume.bytesTotal() : -1;
    const qint64 available = ready ? volume.bytesAvailable() : -1;
    const QString name = volume.name().isEmpty() ? QStringLiteral("系统磁盘") : volume.name();
    if (d->totalBytes == total && d->availableBytes == available && d->volumeName == name)
        return;
    d->totalBytes = total;
    d->availableBytes = available;
    d->volumeName = name;
    emit diskSpaceChanged();
}

void StorageCleanupManager::restoreAndRefresh()
{
    if (d->worker || d->hasScanned || d->cachePath.isEmpty() || !QFileInfo::exists(d->cachePath))
        return;

    auto result = std::make_shared<std::optional<ScanResult>>();
    QThread *worker = QThread::create([scope = d->scope, cachePath = d->cachePath, result] {
        *result = restoreResult(scope, cachePath);
    });
    worker->setParent(this);
    d->worker = worker;
    d->scanning = true;
    d->incrementalScan = true;
    d->statusText = QStringLiteral("正在读取上次扫描结果…");

    connect(worker, &QThread::finished, this, [this, worker, result] {
        worker->deleteLater();
        d->worker = nullptr;
        d->scanning = false;
        d->incrementalScan = false;
        d->statusText.clear();
        if (!*result) {
            emit stateChanged();
            return;
        }

        d->hasScanned = true;
        d->scanResult = std::move(**result);
        d->statusText = QStringLiteral("已载入上次扫描结果。");
        if (d->publishResults())
            emit resultsChanged();
        startScan();
    });
    worker->start();
    emit stateChanged();
}

void StorageCleanupManager::startScan()
{
    if (d->worker)
        return;

    auto result = std::make_shared<ScanResult>();
    const bool incremental = !d->scanResult.index.categories.isEmpty();
    QThread *worker = QThread::create(
        [scope = d->scope, previous = d->scanResult, useJournal = d->useJournal,
         cachePath = d->cachePath, result] {
            *result = scan(scope, previous, useJournal);
            result->cancelled = result->cancelled || interrupted();
            if (!result->cancelled && result->needsSaving && !cachePath.isEmpty()
                && !saveStorageIndex(cachePath, result->index)) {
                result->cancelled = interrupted();
                result->cacheSaveFailed = !result->cancelled;
            }
        });
    worker->setParent(this);
    d->worker = worker;
    d->scanning = true;
    d->incrementalScan = incremental;
    d->statusText = incremental ? QStringLiteral("正在增量更新存储用量…")
                                : QStringLiteral("正在扫描可查看的文件…");
    d->errorMessage.clear();
    d->cleanupResult.clear();

    connect(worker, &QThread::finished, this, [this, worker, result, incremental] {
        worker->deleteLater();
        d->worker = nullptr;
        d->scanning = false;
        d->incrementalScan = false;
        if (result->cancelled) {
            d->statusText = d->hasScanned ? QStringLiteral("更新已停止，已保留上次扫描结果。")
                                          : QStringLiteral("扫描已停止。");
            emit stateChanged();
            return;
        }

        d->hasScanned = true;
        d->scanStatistics = {
            {QStringLiteral("enumeratedDirectories"), result->enumeratedDirectories},
            {QStringLiteral("reusedDirectories"), result->reusedDirectories},
        };
        d->scanResult = std::move(*result);
        const bool changed = d->publishResults();
        d->statusText = incremental ? QStringLiteral("增量更新完成，共列出 %1 项。").arg(d->entryRows.size())
                                    : QStringLiteral("扫描完成，共列出 %1 项。").arg(d->entryRows.size());
        if (d->scanResult.cacheSaveFailed)
            d->errorMessage = QStringLiteral("无法保存本次扫描结果，请检查可用空间和目录权限。");
        if (changed)
            emit resultsChanged();
        emit stateChanged();
    });
    worker->start();
    refreshDiskSpace();
    emit stateChanged();
}

void StorageCleanupManager::cancelScan()
{
    if (!d->scanning || !d->worker->isRunning())
        return;
    d->worker->requestInterruption();
    d->statusText = QStringLiteral("正在停止扫描…");
    emit stateChanged();
}

void StorageCleanupManager::moveToTrash(const QStringList &paths)
{
    if (d->worker || paths.isEmpty())
        return;

    auto result = std::make_shared<CleanupResult>();
    auto trashFile = d->trashFile;
    QThread *worker = QThread::create(
        [paths, candidates = d->candidates, scope = d->scope, index = d->scanResult.index,
         cachePath = d->cachePath, trashFile = std::move(trashFile), result] {
            QSet<QString> visited;
            for (const QString &path : paths) {
                if (QThread::currentThread()->isInterruptionRequested())
                    break;
                if (visited.contains(path))
                    continue;
                visited.insert(path);

                const auto candidate = candidates.constFind(path);
                QString error;
                if (candidate == candidates.constEnd()) {
                    error = QStringLiteral("该项目不在当前扫描结果中。");
                } else if (!candidate->reason.isEmpty()) {
                    error = candidate->reason;
                } else {
                    error = validateCandidate(scope.at(candidate->category), *candidate);
                    if (error.isEmpty() && (!trashFile || !trashFile(path)))
                        error = QStringLiteral("系统未能将此文件移到废纸篓。");
                }
                if (error.isEmpty()) {
                    result->moved.append(*candidate);
                } else {
                    result->failures.append(QVariantMap{
                        {QStringLiteral("path"), path},
                        {QStringLiteral("message"), error},
                    });
                }
            }
            if (!result->moved.isEmpty() && !interrupted()) {
                result->updated = updateAfterTrash(scope, index, result->moved);
                if (!interrupted() && !cachePath.isEmpty())
                    result->updated->cacheSaveFailed = !saveStorageIndex(cachePath, result->updated->index);
            }
        });
    worker->setParent(this);
    d->worker = worker;
    d->cleaning = true;
    d->statusText = QStringLiteral("正在将所选文件移到废纸篓…");
    d->errorMessage.clear();
    d->cleanupResult.clear();

    connect(worker, &QThread::finished, this, [this, worker, result] {
        worker->deleteLater();
        d->worker = nullptr;
        d->cleaning = false;

        QStringList movedPaths;
        qint64 movedBytes = 0;
        for (const Candidate &candidate : std::as_const(result->moved)) {
            movedBytes += candidate.file.size;
            movedPaths.append(candidate.path);
        }
        d->cleanupResult = {
            {QStringLiteral("movedCount"), movedPaths.size()},
            {QStringLiteral("failedCount"), result->failures.size()},
            {QStringLiteral("movedBytes"), movedBytes},
            {QStringLiteral("movedPaths"), movedPaths},
            {QStringLiteral("failures"), result->failures},
        };
        d->statusText = QStringLiteral("已将 %1 项移到废纸篓。").arg(movedPaths.size());
        if (!result->failures.isEmpty()) {
            d->errorMessage = QStringLiteral("%1 项无法移到废纸篓。").arg(result->failures.size());
        }
        if (result->updated) {
            if (result->updated->cacheSaveFailed) {
                const QString message = QStringLiteral("无法保存更新后的扫描结果。");
                d->errorMessage = d->errorMessage.isEmpty() ? message : d->errorMessage + message;
            }
            d->scanResult = std::move(*result->updated);
            if (d->publishResults())
                emit resultsChanged();
        }
        refreshDiskSpace();
        emit stateChanged();
    });
    worker->start();
    emit stateChanged();
}
