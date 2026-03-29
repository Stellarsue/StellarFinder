#include "filebrowsermodel.h"

#include <QClipboard>
#include <QDateTime>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QGuiApplication>
#include <QLocale>
#include <QNetworkInterface>
#include <QProcess>
#include <QUrl>

FileBrowserModel::FileBrowserModel(QObject *parent)
    : QAbstractListModel(parent)
{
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

void FileBrowserModel::goBack()
{
    if (!canGoBack()) {
        return;
    }

    --m_historyIndex;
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
    setLastErrorMessage({});
    rebuildEntries();
}

void FileBrowserModel::openEntry(int index)
{
    if (index < 0 || index >= m_entries.size()) {
        return;
    }

    const FileEntry &entry = m_entries.at(index);
    if (entry.isDir) {
        navigateTo(entry.path, true);
        return;
    }

    QDesktopServices::openUrl(QUrl::fromLocalFile(entry.path));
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
    if (info.isDir()) {
        navigateTo(info.absoluteFilePath(), true);
        return true;
    }

    const bool opened = QDesktopServices::openUrl(QUrl::fromLocalFile(info.absoluteFilePath()));
    if (!opened) {
        setLastErrorMessage(QStringLiteral("无法打开该项目。"));
    }
    return opened;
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
    rebuildEntries();
    return true;
}

bool FileBrowserModel::moveEntryToTrash(const QString &path)
{
    const QString absolutePath = localPathFromInput(path);
    if (absolutePath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("无法移到废纸篓：路径无效。"));
        return false;
    }

    const QFileInfo info(absolutePath);
    if (!info.exists()) {
        setLastErrorMessage(QStringLiteral("该项目不存在。"));
        return false;
    }

    if (!QFile::supportsMoveToTrash()) {
        setLastErrorMessage(QStringLiteral("当前系统不支持移到废纸篓。"));
        return false;
    }

    if (!QFile::moveToTrash(absolutePath)) {
        setLastErrorMessage(QStringLiteral("移到废纸篓失败。"));
        return false;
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
    rebuildEntries();
}

QString FileBrowserModel::localPathFromInput(const QString &path) const
{
    QString candidate = path.trimmed();
    if (candidate.isEmpty()) {
        return {};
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
        return;
    }

    const bool changed = normalizedPath != m_currentPath;
    if (trackHistory) {
        while (m_history.size() > m_historyIndex + 1) {
            m_history.removeLast();
        }
        m_history.append(normalizedPath);
        m_historyIndex = m_history.size() - 1;
    }

    if (changed) {
        m_currentPath = normalizedPath;
        emit currentPathChanged();
        emit currentFolderNameChanged();
    }

    emit navigationStateChanged();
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

    if (info.isFile()) {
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

QString FileBrowserModel::humanReadableSize(qint64 bytes) const
{
    return QLocale().formattedDataSize(bytes, 1, QLocale::DataSizeIecFormat);
}

void FileBrowserModel::setLastErrorMessage(const QString &message)
{
    if (m_lastErrorMessage == message) {
        return;
    }

    m_lastErrorMessage = message;
    emit lastErrorMessageChanged();
}

void FileBrowserModel::rebuildEntries()
{
    QString normalizedPath = normalizeDirectoryPath(m_currentPath);
    if (normalizedPath.isEmpty()) {
        normalizedPath = QDir::homePath();
        if (normalizedPath != m_currentPath) {
            m_currentPath = normalizedPath;
            emit currentPathChanged();
            emit currentFolderNameChanged();
        }
    }

    QDir dir(normalizedPath);
    const QFileInfoList fileInfos = dir.entryInfoList(
        QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Readable,
        QDir::DirsFirst | QDir::LocaleAware | QDir::IgnoreCase | QDir::Name);

    QVector<FileEntry> nextEntries;
    nextEntries.reserve(fileInfos.size());

    for (const QFileInfo &info : fileInfos) {
        if (!m_filterText.isEmpty()
            && !info.fileName().contains(m_filterText, Qt::CaseInsensitive)) {
            continue;
        }

        FileEntry entry;
        entry.name = info.fileName();
        entry.path = info.absoluteFilePath();
        entry.modified = info.lastModified().toString("yyyy-MM-dd HH:mm");
        entry.sizeText = info.isDir() ? QStringLiteral("-") : humanReadableSize(info.size());
        entry.kind = m_iconProvider.type(info).trimmed();
        entry.isDir = info.isDir();
        entry.iconSource = QStringLiteral("image://fileicons/%1")
                               .arg(QString::fromLatin1(QUrl::toPercentEncoding(entry.path)));

        if (entry.kind.isEmpty()) {
            entry.kind = info.isDir() ? QStringLiteral("Folder") : QStringLiteral("File");
        }

        nextEntries.push_back(std::move(entry));
    }

    beginResetModel();
    m_entries = std::move(nextEntries);
    endResetModel();

    emit itemCountChanged();
}
