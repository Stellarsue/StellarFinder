#include "filebrowsermodel.h"

#include <QClipboard>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QDrag>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QLocale>
#include <QMimeData>
#include <QMetaObject>
#include <QNetworkInterface>
#include <QProcess>
#include <QUrl>

#include <QCollator>

#include <algorithm>
#include <filesystem>

namespace {

bool fileSystemEntryExists(const QString &path)
{
    const QFileInfo info(path);
    return info.exists() || info.isSymLink();
}

std::filesystem::path nativeFileSystemPath(const QString &path)
{
    return std::filesystem::path(QFile::encodeName(path).constData());
}

} // namespace

FileBrowserModel::FileBrowserModel(QObject *parent)
    : QAbstractListModel(parent)
{
    m_refreshTimer.setSingleShot(true);
    m_refreshTimer.setInterval(120);
    connect(&m_refreshTimer, &QTimer::timeout, this, &FileBrowserModel::refresh);
    connect(&m_fileSystemWatcher,
            &QFileSystemWatcher::directoryChanged,
            this,
            [this](const QString &) { m_refreshTimer.start(); });
    m_directoryPollTimer.setInterval(1000);
    connect(&m_directoryPollTimer, &QTimer::timeout, this, [this]() {
        const QFileInfo directoryInfo(m_currentPath);
        const qint64 timestamp = directoryInfo.isDir()
                                     ? directoryInfo.lastModified().toMSecsSinceEpoch()
                                     : -1;
        if (timestamp == m_watchedDirectoryTimestamp) {
            return;
        }
        m_watchedDirectoryTimestamp = timestamp;
        m_refreshTimer.start();
    });
    m_directoryPollTimer.start();
    if (QClipboard *clipboard = QGuiApplication::clipboard()) {
        connect(clipboard, &QClipboard::dataChanged, this, &FileBrowserModel::clipboardStateChanged);
    }

    navigateTo(QDir::homePath(), true);
}

int FileBrowserModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) {
        return 0;
    }

    return m_entries.size();
}

QVariant FileBrowserModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_entries.size()) {
        return {};
    }

    const FileEntry &entry = m_entries.at(index.row());
    switch (role) {
    case NameRole:
        return entry.name;
    case PathRole:
        return entry.path;
    case ModifiedRole:
        return entry.modified;
    case SizeTextRole:
        return entry.sizeText;
    case KindRole:
        return entry.kind;
    case IsDirRole:
        return entry.isDir;
    case IconSourceRole:
        return entry.iconSource;
    case SizeBytesRole:
        return entry.sizeBytes;
    case ModifiedTimestampRole:
        return entry.modifiedTimestamp;
    case IsHiddenRole:
        return entry.isHidden;
    default:
        return {};
    }
}

QHash<int, QByteArray> FileBrowserModel::roleNames() const
{
    return {
        {NameRole, "name"},
        {PathRole, "path"},
        {ModifiedRole, "modified"},
        {SizeTextRole, "sizeText"},
        {KindRole, "kind"},
        {IsDirRole, "isDir"},
        {IconSourceRole, "iconSource"},
        {SizeBytesRole, "sizeBytes"},
        {ModifiedTimestampRole, "modifiedTimestamp"},
        {IsHiddenRole, "isHidden"},
    };
}

QString FileBrowserModel::currentPath() const
{
    return m_currentPath;
}

QString FileBrowserModel::currentFolderName() const
{
    if (m_currentPath == QDir::rootPath()) {
        return QStringLiteral("Macintosh HD");
    }

    const QFileInfo info(m_currentPath);
    return info.fileName().isEmpty() ? m_currentPath : info.fileName();
}

QString FileBrowserModel::filterText() const
{
    return m_filterText;
}

bool FileBrowserModel::canGoBack() const
{
    return m_historyIndex > 0;
}

bool FileBrowserModel::canGoForward() const
{
    return m_historyIndex >= 0 && m_historyIndex < m_history.size() - 1;
}

int FileBrowserModel::itemCount() const
{
    return m_entries.size();
}

QString FileBrowserModel::lastErrorMessage() const
{
    return m_lastErrorMessage;
}

QString FileBrowserModel::sortField() const
{
    return m_sortField;
}

bool FileBrowserModel::sortAscending() const
{
    return m_sortAscending;
}

bool FileBrowserModel::showHiddenFiles() const
{
    return m_showHiddenFiles;
}

bool FileBrowserModel::canPaste() const
{
    return !clipboardLocalPaths().isEmpty();
}

QStringList FileBrowserModel::lastOperationPaths() const
{
    return m_lastOperationPaths;
}

void FileBrowserModel::goBack()
{
    if (!canGoBack()) {
        return;
    }

    --m_historyIndex;
    clearFilterForNavigation();
    m_currentPath = m_history.at(m_historyIndex);
    emit currentPathChanged();
    emit currentFolderNameChanged();
    emit navigationStateChanged();
    rebuildEntries();
}

void FileBrowserModel::goForward()
{
    if (!canGoForward()) {
        return;
    }

    ++m_historyIndex;
    clearFilterForNavigation();
    m_currentPath = m_history.at(m_historyIndex);
    emit currentPathChanged();
    emit currentFolderNameChanged();
    emit navigationStateChanged();
    rebuildEntries();
}

void FileBrowserModel::goUp()
{
    if (m_currentPath == QDir::rootPath()) {
        return;
    }

    QDir dir(m_currentPath);
    if (dir.cdUp()) {
        navigateTo(dir.absolutePath(), true);
    }
}

void FileBrowserModel::refresh()
{
    if (m_dragInProgress) {
        m_refreshAfterDrag = true;
        return;
    }
    setLastErrorMessage({});
    rebuildEntries();
}

void FileBrowserModel::openEntry(int index)
{
    if (index < 0 || index >= m_entries.size()) {
        return;
    }

    const QString entryPath = m_entries.at(index).path;
    activatePath(entryPath);
}

bool FileBrowserModel::activatePath(const QString &path)
{
    const QString absolutePath = localPathFromInput(path);
    const QFileInfo info(absolutePath);
    const bool isNavigableDirectory = info.exists() && info.isDir() && !info.isBundle();

    if (!openPath(path)) {
        return false;
    }

    if (isNavigableDirectory) {
        emit folderActivationFeedbackRequested();
    }
    return true;
}

bool FileBrowserModel::openPath(const QString &path)
{
    const QString absolutePath = localPathFromInput(path);
    if (absolutePath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("路径无效。"));
        return false;
    }

    const QFileInfo info(absolutePath);
    if (!info.exists()) {
        setLastErrorMessage(QStringLiteral("该项目不存在。"));
        return false;
    }

    setLastErrorMessage({});
    if (info.isDir() && !info.isBundle()) {
        navigateTo(info.absoluteFilePath(), true);
        return true;
    }

    const bool opened = QDesktopServices::openUrl(QUrl::fromLocalFile(info.absoluteFilePath()));
    if (!opened) {
        setLastErrorMessage(QStringLiteral("无法打开该项目。"));
    }
    return opened;
}

QVariantMap FileBrowserModel::entryAt(int index) const
{
    if (index < 0 || index >= m_entries.size()) {
        return {};
    }

    const FileEntry &entry = m_entries.at(index);
    return {
        {QStringLiteral("name"), entry.name},
        {QStringLiteral("path"), entry.path},
        {QStringLiteral("modified"), entry.modified},
        {QStringLiteral("sizeText"), entry.sizeText},
        {QStringLiteral("kind"), entry.kind},
        {QStringLiteral("isDir"), entry.isDir},
        {QStringLiteral("iconSource"), entry.iconSource},
        {QStringLiteral("sizeBytes"), entry.sizeBytes},
        {QStringLiteral("modifiedTimestamp"), entry.modifiedTimestamp},
        {QStringLiteral("isHidden"), entry.isHidden},
    };
}

QString FileBrowserModel::pathAt(int index) const
{
    return index >= 0 && index < m_entries.size() ? m_entries.at(index).path : QString();
}

int FileBrowserModel::indexForPath(const QString &path) const
{
    const QString absolutePath = localPathFromInput(path);
    for (int index = 0; index < m_entries.size(); ++index) {
        if (m_entries.at(index).path == absolutePath) {
            return index;
        }
    }
    return -1;
}

void FileBrowserModel::sortBy(const QString &field)
{
    const QString normalized = field == QStringLiteral("modified")
                                   || field == QStringLiteral("size")
                                   || field == QStringLiteral("kind")
                               ? field
                               : QStringLiteral("name");
    if (normalized == m_sortField) {
        m_sortAscending = !m_sortAscending;
    } else {
        m_sortField = normalized;
        m_sortAscending = true;
    }
    emit sortChanged();
    rebuildEntries(false);
}

bool FileBrowserModel::copyTextToClipboard(const QString &text)
{
    if (text.isEmpty()) {
        setLastErrorMessage(QStringLiteral("没有可复制的内容。"));
        return false;
    }

    if (QClipboard *clipboard = QGuiApplication::clipboard()) {
        clipboard->setText(text);
        setLastErrorMessage({});
        return true;
    }

    setLastErrorMessage(QStringLiteral("无法访问系统剪贴板。"));
    return false;
}

bool FileBrowserModel::copyPathToClipboard(const QString &path)
{
    const QString absolutePath = localPathFromInput(path);
    if (absolutePath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("路径无效。"));
        return false;
    }

    return copyTextToClipboard(absolutePath);
}

bool FileBrowserModel::copyEntriesToClipboard(const QStringList &paths)
{
    QList<QUrl> urls;
    const QStringList absolutePaths = existingLocalPaths(paths);
    for (const QString &absolutePath : absolutePaths) {
        urls.push_back(QUrl::fromLocalFile(absolutePath));
    }

    if (urls.isEmpty()) {
        setLastErrorMessage(QStringLiteral("没有可复制的项目。"));
        return false;
    }

    QClipboard *clipboard = QGuiApplication::clipboard();
    if (!clipboard) {
        setLastErrorMessage(QStringLiteral("无法访问系统剪贴板。"));
        return false;
    }

    auto *mimeData = new QMimeData;
    mimeData->setUrls(urls);
    mimeData->setText(absolutePaths.join(u'\n'));
    clipboard->setMimeData(mimeData);
    setLastErrorMessage({});
    return true;
}

bool FileBrowserModel::startCopyDrag(const QStringList &paths)
{
    const QStringList absolutePaths = existingLocalPaths(paths);
    if (absolutePaths.isEmpty()) {
        setLastErrorMessage(QStringLiteral("没有可拖拽的项目。"));
        return false;
    }

    if (m_dragPending || m_dragInProgress) {
        return true;
    }

    m_dragPending = true;
    QMetaObject::invokeMethod(
        this,
        [this, absolutePaths]() {
            m_dragPending = false;
            if (!(QGuiApplication::mouseButtons() & Qt::LeftButton)) {
                return;
            }
            executeCopyDrag(absolutePaths);
        },
        Qt::QueuedConnection);
    setLastErrorMessage({});
    return true;
}

void FileBrowserModel::executeCopyDrag(const QStringList &paths)
{
    const QStringList absolutePaths = existingLocalPaths(paths);
    if (absolutePaths.isEmpty()) {
        setLastErrorMessage(QStringLiteral("没有可拖拽的项目。"));
        return;
    }

    QList<QUrl> urls;
    urls.reserve(absolutePaths.size());
    for (const QString &absolutePath : absolutePaths) {
        urls.push_back(QUrl::fromLocalFile(absolutePath));
    }

    auto *drag = new QDrag(this);
    auto *mimeData = new QMimeData;
    mimeData->setUrls(urls);
    mimeData->setText(absolutePaths.join(u'\n'));
    drag->setMimeData(mimeData);

    const QPixmap pixmap = m_iconProvider.icon(QFileInfo(absolutePaths.constFirst()))
                                .pixmap(QSize(48, 48));
    if (!pixmap.isNull()) {
        drag->setPixmap(pixmap);
        drag->setHotSpot(QPoint(pixmap.width() / 2, pixmap.height() / 2));
    }

    setLastErrorMessage({});
    m_dragInProgress = true;
    drag->exec(Qt::CopyAction, Qt::CopyAction);
    m_dragInProgress = false;
    drag->deleteLater();
    if (m_refreshAfterDrag) {
        m_refreshAfterDrag = false;
        QTimer::singleShot(0, this, &FileBrowserModel::refresh);
    }
}

bool FileBrowserModel::copyEntriesToDirectory(const QStringList &paths,
                                              const QString &targetDirectory)
{
    if (paths.isEmpty()) {
        setLastErrorMessage(QStringLiteral("没有可复制的项目。"));
        return false;
    }
    return transferEntries(paths, targetDirectory, false, true);
}

bool FileBrowserModel::canCopyEntriesToDirectory(const QStringList &paths,
                                                 const QString &targetDirectory) const
{
    const QString absoluteTargetDirectory = normalizeDirectoryPath(targetDirectory);
    const QStringList sourcePaths = existingLocalPaths(paths);
    if (absoluteTargetDirectory.isEmpty() || sourcePaths.isEmpty()) {
        return false;
    }

    for (const QString &sourcePath : sourcePaths) {
        if (directoryContainsTarget(QFileInfo(sourcePath), absoluteTargetDirectory)) {
            return false;
        }
    }
    return true;
}

bool FileBrowserModel::pasteEntries(const QString &targetDirectory, bool move)
{
    const QStringList sourcePaths = clipboardLocalPaths();
    if (sourcePaths.isEmpty()) {
        setLastErrorMessage(QStringLiteral("剪贴板中没有可粘贴的文件。"));
        return false;
    }

    return transferEntries(sourcePaths, targetDirectory, move);
}

bool FileBrowserModel::transferEntries(const QStringList &paths,
                                       const QString &targetDirectory,
                                       bool move,
                                       bool deferRefresh)
{
    const QString absoluteTargetDirectory = normalizeDirectoryPath(targetDirectory);
    if (absoluteTargetDirectory.isEmpty()) {
        setLastErrorMessage(QStringLiteral("无法%1：目标文件夹无效。")
                                .arg(move ? QStringLiteral("移动") : QStringLiteral("复制")));
        setLastOperationPaths({});
        return false;
    }

    const QStringList sourcePaths = existingLocalPaths(paths);
    if (sourcePaths.isEmpty()) {
        setLastErrorMessage(QStringLiteral("没有可%1的项目。")
                                .arg(move ? QStringLiteral("移动") : QStringLiteral("复制")));
        setLastOperationPaths({});
        return false;
    }

    for (const QString &sourcePath : sourcePaths) {
        const QFileInfo sourceInfo(sourcePath);
        const QString sourceParent = QDir(sourceInfo.absolutePath()).absolutePath();
        if (move && sourceParent == absoluteTargetDirectory) {
            setLastErrorMessage(QStringLiteral("“%1”已经位于此文件夹中。")
                                    .arg(sourceInfo.fileName()));
            setLastOperationPaths({});
            return false;
        }

        if (directoryContainsTarget(sourceInfo, absoluteTargetDirectory)) {
            setLastErrorMessage(QStringLiteral("不能将文件夹复制或移动到它自身内部。"));
            setLastOperationPaths({});
            return false;
        }
    }

    QStringList completedPaths;
    for (const QString &sourcePath : sourcePaths) {
        const QFileInfo sourceInfo(sourcePath);
        if (!sourceInfo.exists() && !sourceInfo.isSymLink()) {
            setLastErrorMessage(QStringLiteral("无法粘贴：源项目已不存在。"));
            setLastOperationPaths(completedPaths);
            return false;
        }

        const QString destinationPath = uniqueDestinationPath(absoluteTargetDirectory, sourceInfo);
        bool completed = false;
        if (move) {
            QDir sourceDirectory(sourceInfo.absolutePath());
            completed = sourceDirectory.rename(sourceInfo.fileName(), destinationPath);
            if (!completed && copyRecursively(sourceInfo.absoluteFilePath(), destinationPath)) {
                completed = removeRecursively(sourceInfo.absoluteFilePath());
            }
        } else {
            completed = copyRecursively(sourceInfo.absoluteFilePath(), destinationPath);
        }

        if (!completed) {
            if (lastErrorMessage().isEmpty()) {
                setLastErrorMessage(QStringLiteral("无法%1“%2”。")
                                        .arg(move ? QStringLiteral("移动") : QStringLiteral("复制"),
                                             sourceInfo.fileName()));
            }
            setLastOperationPaths(completedPaths);
            if (deferRefresh) {
                if (m_dragInProgress) {
                    m_refreshAfterDrag = true;
                } else {
                    QTimer::singleShot(0, this, [this]() { rebuildEntries(); });
                }
            } else {
                rebuildEntries();
            }
            return false;
        }

        completedPaths.push_back(destinationPath);
    }

    setLastErrorMessage({});
    setLastOperationPaths(completedPaths);
    if (deferRefresh) {
        if (m_dragInProgress) {
            m_refreshAfterDrag = true;
        } else {
            QTimer::singleShot(0, this, &FileBrowserModel::refresh);
        }
    } else {
        refresh();
    }
    return true;
}

bool FileBrowserModel::duplicateEntries(const QStringList &paths)
{
    if (paths.isEmpty()) {
        setLastErrorMessage(QStringLiteral("没有可制作副本的项目。"));
        return false;
    }

    QStringList completedPaths;
    for (const QString &path : paths) {
        const QString absolutePath = localPathFromInput(path);
        const QFileInfo sourceInfo(absolutePath);
        if (!sourceInfo.exists()) {
            setLastErrorMessage(QStringLiteral("无法制作副本：源项目已不存在。"));
            setLastOperationPaths(completedPaths);
            return false;
        }

        const QString destinationPath = uniqueDestinationPath(sourceInfo.absolutePath(), sourceInfo);
        if (!copyRecursively(sourceInfo.absoluteFilePath(), destinationPath)) {
            setLastOperationPaths(completedPaths);
            rebuildEntries();
            return false;
        }
        completedPaths.push_back(destinationPath);
    }

    setLastErrorMessage({});
    setLastOperationPaths(completedPaths);
    refresh();
    return true;
}

QString FileBrowserModel::selectionSizeText(const QStringList &paths) const
{
    qint64 totalBytes = 0;
    bool hasFile = false;
    for (const QString &path : paths) {
        const QFileInfo info(localPathFromInput(path));
        if (!info.exists() || (info.isDir() && !info.isBundle())) {
            continue;
        }
        totalBytes += info.size();
        hasFile = true;
    }
    return hasFile ? humanReadableSize(totalBytes) : QString();
}

bool FileBrowserModel::quickLook(const QString &path)
{
    const QString absolutePath = localPathFromInput(path);
    if (absolutePath.isEmpty() || !QFileInfo::exists(absolutePath)) {
        setLastErrorMessage(QStringLiteral("无法快速查看：项目不存在。"));
        return false;
    }

#ifdef Q_OS_MACOS
    const bool opened = QProcess::startDetached(QStringLiteral("/usr/bin/qlmanage"),
                                                {QStringLiteral("-p"), absolutePath});
#else
    const bool opened = QDesktopServices::openUrl(QUrl::fromLocalFile(absolutePath));
#endif
    setLastErrorMessage(opened ? QString() : QStringLiteral("无法快速查看该项目。"));
    return opened;
}

bool FileBrowserModel::revealInFinder(const QString &path)
{
    const QString absolutePath = localPathFromInput(path);
    if (absolutePath.isEmpty() || !QFileInfo::exists(absolutePath)) {
        setLastErrorMessage(QStringLiteral("无法显示：项目不存在。"));
        return false;
    }

#ifdef Q_OS_MACOS
    const bool opened = QProcess::startDetached(QStringLiteral("/usr/bin/open"),
                                                {QStringLiteral("-R"), absolutePath});
#else
    const bool opened = QDesktopServices::openUrl(QUrl::fromLocalFile(QFileInfo(absolutePath).absolutePath()));
#endif
    setLastErrorMessage(opened ? QString() : QStringLiteral("无法在 Finder 中显示该项目。"));
    return opened;
}

QString FileBrowserModel::machineMacAddress() const
{
    auto normalizedMac = [](const QString &value) {
        const QString upper = value.trimmed().toUpper();
        if (upper.isEmpty() || upper == QStringLiteral("00:00:00:00:00:00")) {
            return QString();
        }
        return upper;
    };

    const QList<QNetworkInterface> interfaces = QNetworkInterface::allInterfaces();
    for (const QNetworkInterface &iface : interfaces) {
        if (!iface.flags().testFlag(QNetworkInterface::IsUp)
            || !iface.flags().testFlag(QNetworkInterface::IsRunning)
            || iface.flags().testFlag(QNetworkInterface::IsLoopBack)) {
            continue;
        }

        const QString mac = normalizedMac(iface.hardwareAddress());
        if (!mac.isEmpty()) {
            return mac;
        }
    }

    for (const QNetworkInterface &iface : interfaces) {
        if (iface.flags().testFlag(QNetworkInterface::IsLoopBack)) {
            continue;
        }

        const QString mac = normalizedMac(iface.hardwareAddress());
        if (!mac.isEmpty()) {
            return mac;
        }
    }

    return {};
}

bool FileBrowserModel::openTerminalAtPath(const QString &path)
{
    const QString absoluteDirectoryPath = normalizeDirectoryPath(path);
    if (absoluteDirectoryPath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("无法打开终端：目录无效。"));
        return false;
    }

    const bool started = QProcess::startDetached(QStringLiteral("/usr/bin/open"),
                                                 {
                                                     QStringLiteral("-a"),
                                                     QStringLiteral("Terminal"),
                                                     absoluteDirectoryPath,
                                                 });
    if (!started) {
        setLastErrorMessage(QStringLiteral("无法打开终端。"));
        return false;
    }

    setLastErrorMessage({});
    return true;
}

bool FileBrowserModel::renameEntry(const QString &path, const QString &newName)
{
    const QString absolutePath = localPathFromInput(path);
    if (absolutePath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("无法重命名：路径无效。"));
        return false;
    }

    const QFileInfo info(absolutePath);
    if (!info.exists()) {
        setLastErrorMessage(QStringLiteral("无法重命名：项目不存在。"));
        return false;
    }

    const QString trimmedName = newName.trimmed();
    if (trimmedName.isEmpty()) {
        setLastErrorMessage(QStringLiteral("名称不能为空。"));
        return false;
    }

    if (trimmedName == QStringLiteral(".") || trimmedName == QStringLiteral("..")
        || trimmedName.contains(u'/')) {
        setLastErrorMessage(QStringLiteral("名称包含无效字符。"));
        return false;
    }

    if (trimmedName == info.fileName()) {
        setLastErrorMessage({});
        return true;
    }

    QDir parentDir(info.absolutePath());
    if (parentDir.exists(trimmedName)) {
        setLastErrorMessage(QStringLiteral("已存在同名项目。"));
        return false;
    }

    if (!parentDir.rename(info.fileName(), trimmedName)) {
        setLastErrorMessage(QStringLiteral("重命名失败。"));
        return false;
    }

    setLastErrorMessage({});
    setLastOperationPaths({parentDir.absoluteFilePath(trimmedName)});
    rebuildEntries();
    return true;
}

bool FileBrowserModel::moveEntryToTrash(const QString &path)
{
    return moveEntriesToTrash({path});
}

bool FileBrowserModel::moveEntriesToTrash(const QStringList &paths)
{
    if (!QFile::supportsMoveToTrash()) {
        setLastErrorMessage(QStringLiteral("当前系统不支持移到废纸篓。"));
        return false;
    }

    QStringList absolutePaths;
    for (const QString &path : paths) {
        const QString absolutePath = localPathFromInput(path);
        if (absolutePath.isEmpty() || !QFileInfo::exists(absolutePath)) {
            setLastErrorMessage(QStringLiteral("无法移到废纸篓：项目不存在。"));
            return false;
        }
        if (!absolutePaths.contains(absolutePath)) {
            absolutePaths.push_back(absolutePath);
        }
    }

    if (absolutePaths.isEmpty()) {
        setLastErrorMessage(QStringLiteral("没有可移到废纸篓的项目。"));
        return false;
    }

    for (const QString &absolutePath : std::as_const(absolutePaths)) {
        if (!QFile::moveToTrash(absolutePath)) {
            setLastErrorMessage(QStringLiteral("无法将“%1”移到废纸篓。")
                                    .arg(QFileInfo(absolutePath).fileName()));
            rebuildEntries();
            return false;
        }
    }

    setLastErrorMessage({});
    rebuildEntries();
    return true;
}

bool FileBrowserModel::createFolder(const QString &parentPath, const QString &name)
{
    const QString absoluteParentPath = normalizeDirectoryPath(parentPath);
    if (absoluteParentPath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("无法创建文件夹：目录无效。"));
        return false;
    }

    QDir directory(absoluteParentPath);
    const QString requestedName = name.trimmed().isEmpty()
                                      ? uniqueNameInDirectory(directory, QStringLiteral("新建文件夹"))
                                      : name.trimmed();

    if (requestedName.isEmpty() || requestedName == QStringLiteral(".")
        || requestedName == QStringLiteral("..") || requestedName.contains(u'/')) {
        setLastErrorMessage(QStringLiteral("文件夹名称无效。"));
        return false;
    }

    if (directory.exists(requestedName)) {
        setLastErrorMessage(QStringLiteral("已存在同名文件夹。"));
        return false;
    }

    if (!directory.mkdir(requestedName)) {
        setLastErrorMessage(QStringLiteral("创建文件夹失败。"));
        return false;
    }

    setLastErrorMessage({});
    setLastOperationPaths({directory.absoluteFilePath(requestedName)});
    rebuildEntries();
    return true;
}

QString FileBrowserModel::suggestedFolderName(const QString &parentPath, const QString &baseName) const
{
    const QString absoluteParentPath = normalizeDirectoryPath(parentPath);
    if (absoluteParentPath.isEmpty()) {
        return baseName.trimmed().isEmpty() ? QStringLiteral("新建文件夹") : baseName.trimmed();
    }

    const QString normalizedBaseName = baseName.trimmed().isEmpty()
                                           ? QStringLiteral("新建文件夹")
                                           : baseName.trimmed();
    return uniqueNameInDirectory(QDir(absoluteParentPath), normalizedBaseName);
}

bool FileBrowserModel::isCurrentPath(const QString &path) const
{
    return normalizeDirectoryPath(path) == m_currentPath;
}

void FileBrowserModel::setCurrentPath(const QString &path)
{
    navigateTo(path, true);
}

void FileBrowserModel::setFilterText(const QString &text)
{
    if (m_filterText == text) {
        return;
    }

    m_filterText = text;
    emit filterTextChanged();
    rebuildEntries(false);
}

void FileBrowserModel::setSortField(const QString &field)
{
    const QString normalized = field == QStringLiteral("modified")
                                   || field == QStringLiteral("size")
                                   || field == QStringLiteral("kind")
                               ? field
                               : QStringLiteral("name");
    if (m_sortField == normalized) {
        return;
    }
    m_sortField = normalized;
    emit sortChanged();
    rebuildEntries(false);
}

void FileBrowserModel::setSortAscending(bool ascending)
{
    if (m_sortAscending == ascending) {
        return;
    }
    m_sortAscending = ascending;
    emit sortChanged();
    rebuildEntries(false);
}

void FileBrowserModel::setShowHiddenFiles(bool show)
{
    if (m_showHiddenFiles == show) {
        return;
    }
    m_showHiddenFiles = show;
    emit showHiddenFilesChanged();
    rebuildEntries();
}

QString FileBrowserModel::localPathFromInput(const QString &path) const
{
    QString candidate = path.trimmed();
    if (candidate.isEmpty()) {
        return {};
    }

    if (candidate == QStringLiteral("~")) {
        candidate = QDir::homePath();
    } else if (candidate.startsWith(QStringLiteral("~/"))) {
        candidate = QDir::homePath() + candidate.mid(1);
    }

    const QUrl url(candidate);
    if (url.isValid() && url.isLocalFile()) {
        candidate = url.toLocalFile();
    }

    return QFileInfo(candidate).absoluteFilePath();
}

void FileBrowserModel::navigateTo(const QString &path, bool trackHistory)
{
    const QString normalizedPath = normalizeDirectoryPath(path);
    if (normalizedPath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("无法打开该位置：路径不存在或不可访问。"));
        return;
    }

    const bool changed = normalizedPath != m_currentPath;
    if (trackHistory && (changed || m_history.isEmpty())) {
        while (m_history.size() > m_historyIndex + 1) {
            m_history.removeLast();
        }
        m_history.append(normalizedPath);
        m_historyIndex = m_history.size() - 1;
    }

    if (changed) {
        clearFilterForNavigation();
        m_currentPath = normalizedPath;
        emit currentPathChanged();
        emit currentFolderNameChanged();
    }

    emit navigationStateChanged();
    setLastErrorMessage({});
    updateWatchedPath();
    rebuildEntries();
}

QString FileBrowserModel::normalizeDirectoryPath(const QString &path) const
{
    QString candidate = localPathFromInput(path);
    if (candidate.isEmpty()) {
        return {};
    }

    QFileInfo info(candidate);
    if (!info.exists()) {
        return {};
    }

    if (info.isFile() || info.isBundle()) {
        info = QFileInfo(info.absolutePath());
    }

    return QDir(info.absoluteFilePath()).absolutePath();
}

QString FileBrowserModel::uniqueNameInDirectory(const QDir &directory, const QString &baseName) const
{
    QString candidate = baseName;
    int suffix = 2;

    while (directory.exists(candidate)) {
        candidate = QStringLiteral("%1 %2").arg(baseName).arg(suffix);
        ++suffix;
    }

    return candidate;
}

QString FileBrowserModel::uniqueDestinationPath(const QString &targetDirectory,
                                                const QFileInfo &sourceInfo) const
{
    const QDir targetDir(targetDirectory);
    const QString originalName = sourceInfo.fileName();
    QString candidatePath = targetDir.absoluteFilePath(originalName);
    if (!fileSystemEntryExists(candidatePath)
        && QDir(sourceInfo.absolutePath()).absolutePath() != targetDir.absolutePath()) {
        return candidatePath;
    }

    const bool isPlainFile = sourceInfo.isFile() && !sourceInfo.isBundle();
    const QString suffix = isPlainFile ? sourceInfo.completeSuffix() : QString();
    QString baseName = isPlainFile ? sourceInfo.completeBaseName() : originalName;
    if (baseName.isEmpty()) {
        baseName = originalName;
    }

    const QString extension = suffix.isEmpty() ? QString() : QStringLiteral(".") + suffix;
    QString candidateName = baseName + QStringLiteral(" 副本") + extension;
    candidatePath = targetDir.absoluteFilePath(candidateName);
    int duplicateNumber = 2;
    while (fileSystemEntryExists(candidatePath)) {
        candidateName = QStringLiteral("%1 副本 %2%3")
                            .arg(baseName)
                            .arg(duplicateNumber)
                            .arg(extension);
        candidatePath = targetDir.absoluteFilePath(candidateName);
        ++duplicateNumber;
    }
    return candidatePath;
}

QString FileBrowserModel::humanReadableSize(qint64 bytes) const
{
    return QLocale().formattedDataSize(bytes, 1, QLocale::DataSizeIecFormat);
}

QStringList FileBrowserModel::clipboardLocalPaths() const
{
    const QClipboard *clipboard = QGuiApplication::clipboard();
    const QMimeData *mimeData = clipboard ? clipboard->mimeData() : nullptr;
    if (!mimeData || !mimeData->hasUrls()) {
        return {};
    }

    QStringList paths;
    const QList<QUrl> urls = mimeData->urls();
    for (const QUrl &url : urls) {
        if (!url.isLocalFile()) {
            continue;
        }
        const QString path = QFileInfo(url.toLocalFile()).absoluteFilePath();
        if (fileSystemEntryExists(path) && !paths.contains(path)) {
            paths.push_back(path);
        }
    }
    return paths;
}

QStringList FileBrowserModel::existingLocalPaths(const QStringList &paths) const
{
    QStringList absolutePaths;
    absolutePaths.reserve(paths.size());
    for (const QString &path : paths) {
        const QString absolutePath = localPathFromInput(path);
        if (absolutePath.isEmpty() || !fileSystemEntryExists(absolutePath)
            || absolutePaths.contains(absolutePath)) {
            continue;
        }
        absolutePaths.push_back(absolutePath);
    }
    return absolutePaths;
}

bool FileBrowserModel::directoryContainsTarget(const QFileInfo &sourceInfo,
                                               const QString &targetDirectory) const
{
    if (sourceInfo.isSymLink() || !sourceInfo.isDir()) {
        return false;
    }

    QString sourcePath = sourceInfo.canonicalFilePath();
    if (sourcePath.isEmpty()) {
        sourcePath = sourceInfo.absoluteFilePath();
    }

    const QFileInfo targetInfo(targetDirectory);
    QString targetPath = targetInfo.canonicalFilePath();
    if (targetPath.isEmpty()) {
        targetPath = targetInfo.absoluteFilePath();
    }

    sourcePath = QDir::cleanPath(sourcePath);
    targetPath = QDir::cleanPath(targetPath);
    return targetPath == sourcePath || targetPath.startsWith(sourcePath + u'/');
}

bool FileBrowserModel::copyRecursively(const QString &sourcePath, const QString &destinationPath)
{
    const QFileInfo sourceInfo(sourcePath);
    if (sourceInfo.isSymLink()) {
        std::error_code error;
        std::filesystem::copy_symlink(nativeFileSystemPath(sourcePath),
                                      nativeFileSystemPath(destinationPath),
                                      error);
        if (error) {
            setLastErrorMessage(QStringLiteral("无法复制链接“%1”。").arg(sourceInfo.fileName()));
            return false;
        }
        return true;
    }

    if (!sourceInfo.exists()) {
        setLastErrorMessage(QStringLiteral("无法复制：源项目已不存在。"));
        return false;
    }

    if (!sourceInfo.isDir()) {
        if (!QFile::copy(sourcePath, destinationPath)) {
            setLastErrorMessage(QStringLiteral("无法复制“%1”。").arg(sourceInfo.fileName()));
            return false;
        }
        return true;
    }

    if (!QDir().mkdir(destinationPath)) {
        setLastErrorMessage(QStringLiteral("无法创建文件夹“%1”。").arg(sourceInfo.fileName()));
        return false;
    }

    const QDir sourceDirectory(sourcePath);
    const QFileInfoList children = sourceDirectory.entryInfoList(
        QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System,
        QDir::NoSort);
    for (const QFileInfo &child : children) {
        const QString childDestination = QDir(destinationPath).absoluteFilePath(child.fileName());
        if (!copyRecursively(child.absoluteFilePath(), childDestination)) {
            QDir(destinationPath).removeRecursively();
            return false;
        }
    }
    return true;
}

bool FileBrowserModel::removeRecursively(const QString &path)
{
    const QFileInfo info(path);
    if (info.isSymLink()) {
        return QFile::remove(path);
    }
    if (!info.exists()) {
        return true;
    }
    if (!info.isDir()) {
        return QFile::remove(path);
    }
    return QDir(path).removeRecursively();
}

void FileBrowserModel::clearFilterForNavigation()
{
    if (m_filterText.isEmpty()) {
        return;
    }
    m_filterText.clear();
    emit filterTextChanged();
}

void FileBrowserModel::setLastOperationPaths(const QStringList &paths)
{
    if (m_lastOperationPaths == paths) {
        return;
    }
    m_lastOperationPaths = paths;
    emit lastOperationPathsChanged();
}

void FileBrowserModel::setLastErrorMessage(const QString &message)
{
    if (m_lastErrorMessage == message) {
        return;
    }

    m_lastErrorMessage = message;
    emit lastErrorMessageChanged();
}

void FileBrowserModel::updateWatchedPath()
{
    const QStringList watchedPaths = m_fileSystemWatcher.directories();
    if (watchedPaths.size() != 1 || watchedPaths.constFirst() != m_currentPath) {
        if (!watchedPaths.isEmpty()) {
            m_fileSystemWatcher.removePaths(watchedPaths);
        }
        if (QFileInfo(m_currentPath).isDir()) {
            m_fileSystemWatcher.addPath(m_currentPath);
        }
    }
    const QFileInfo directoryInfo(m_currentPath);
    m_watchedDirectoryTimestamp = directoryInfo.isDir()
                                      ? directoryInfo.lastModified().toMSecsSinceEpoch()
                                      : -1;
}

void FileBrowserModel::rebuildEntries(bool reloadFromDisk)
{
    QString normalizedPath = normalizeDirectoryPath(m_currentPath);
    if (normalizedPath.isEmpty()) {
        QString fallbackPath = QFileInfo(m_currentPath).absolutePath();
        while (!fallbackPath.isEmpty() && !QFileInfo(fallbackPath).isDir()) {
            const QString parentPath = QFileInfo(fallbackPath).absolutePath();
            if (parentPath == fallbackPath) {
                fallbackPath.clear();
                break;
            }
            fallbackPath = parentPath;
        }
        normalizedPath = fallbackPath.isEmpty() ? QDir::homePath() : fallbackPath;
        if (normalizedPath != m_currentPath) {
            m_currentPath = normalizedPath;
            if (m_historyIndex >= 0 && m_historyIndex < m_history.size()) {
                m_history[m_historyIndex] = normalizedPath;
            }
            emit currentPathChanged();
            emit currentFolderNameChanged();
            emit navigationStateChanged();
        }
        setLastErrorMessage(QStringLiteral("原位置已不可用，已返回上层文件夹。"));
        reloadFromDisk = true;
    }

    if (reloadFromDisk) {
        QDir dir(normalizedPath);
        QDir::Filters filters = QDir::AllEntries | QDir::NoDotAndDotDot;
        if (m_showHiddenFiles) {
            filters |= QDir::Hidden | QDir::System;
        }
        const QFileInfoList fileInfos = dir.entryInfoList(filters, QDir::NoSort);

        QVector<FileEntry> allEntries;
        allEntries.reserve(fileInfos.size());
        for (const QFileInfo &info : fileInfos) {
            FileEntry entry;
            entry.name = info.fileName();
            entry.path = info.absoluteFilePath();
            entry.modified = QLocale().toString(info.lastModified(), QLocale::ShortFormat);
            entry.isDir = info.isDir() && !info.isBundle();
            entry.sizeText = entry.isDir ? QStringLiteral("-") : humanReadableSize(info.size());
            entry.kind = m_iconProvider.type(info).trimmed();
            entry.sizeBytes = entry.isDir ? 0 : info.size();
            entry.modifiedTimestamp = info.lastModified().toMSecsSinceEpoch();
            entry.isHidden = info.isHidden() || info.fileName().startsWith(u'.');
            entry.iconSource = QStringLiteral("image://fileicons/%1")
                                   .arg(QString::fromLatin1(QUrl::toPercentEncoding(entry.path)));

            if (entry.kind.isEmpty()) {
                entry.kind = entry.isDir ? QStringLiteral("Folder") : QStringLiteral("File");
            }
            allEntries.push_back(std::move(entry));
        }
        m_allEntries = std::move(allEntries);
    }

    QVector<FileEntry> nextEntries;
    nextEntries.reserve(m_allEntries.size());
    for (const FileEntry &entry : std::as_const(m_allEntries)) {
        if (m_filterText.isEmpty()
            || entry.name.contains(m_filterText, Qt::CaseInsensitive)) {
            nextEntries.push_back(entry);
        }
    }

    QCollator collator;
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    collator.setNumericMode(true);
    const QString sortField = m_sortField;
    const bool ascending = m_sortAscending;
    std::stable_sort(nextEntries.begin(), nextEntries.end(), [&](const FileEntry &left, const FileEntry &right) {
        if (left.isDir != right.isDir) {
            return left.isDir;
        }

        int comparison = 0;
        if (sortField == QStringLiteral("modified")) {
            comparison = left.modifiedTimestamp < right.modifiedTimestamp
                             ? -1
                             : (left.modifiedTimestamp > right.modifiedTimestamp ? 1 : 0);
        } else if (sortField == QStringLiteral("size")) {
            comparison = left.sizeBytes < right.sizeBytes ? -1 : (left.sizeBytes > right.sizeBytes ? 1 : 0);
        } else if (sortField == QStringLiteral("kind")) {
            comparison = collator.compare(left.kind, right.kind);
        } else {
            comparison = collator.compare(left.name, right.name);
        }

        if (comparison == 0) {
            comparison = collator.compare(left.name, right.name);
        }
        return ascending ? comparison < 0 : comparison > 0;
    });

    beginResetModel();
    m_entries = std::move(nextEntries);
    endResetModel();

    emit itemCountChanged();
    emit clipboardStateChanged();
    if (reloadFromDisk) {
        updateWatchedPath();
    }
}
