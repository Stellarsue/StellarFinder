#include "sidebarmodel.h"

#include <QDir>
#include <QFileInfo>
#include <QSet>
#include <QStandardPaths>

namespace {

void appendLocation(QVector<SidebarModel::SidebarEntry> &entries,
                    QSet<QString> &seenPaths,
                    const QString &section,
                    const QString &title,
                    const QString &path,
                    const QString &symbolName)
{
    if (path.isEmpty()) {
        return;
    }

    const QFileInfo info(path);
    if (!info.exists()) {
        return;
    }

    const QString absolutePath = QDir(info.absoluteFilePath()).absolutePath();
    if (seenPaths.contains(absolutePath)) {
        return;
    }

    entries.push_back({
        title,
        absolutePath,
        section,
        symbolName,
    });
    seenPaths.insert(absolutePath);
}

QString locateOneDrive()
{
    const QStringList commonCandidates = {
        QDir::homePath() + "/OneDrive",
        QDir::homePath() + "/Library/CloudStorage/OneDrive-Personal",
    };

    for (const QString &candidate : commonCandidates) {
        if (QFileInfo::exists(candidate)) {
            return candidate;
        }
    }

    const QDir cloudStorage(QDir::homePath() + "/Library/CloudStorage");
    const QFileInfoList entries = cloudStorage.entryInfoList(
        QStringList() << "OneDrive*",
        QDir::Dirs | QDir::NoDotAndDotDot);

    if (!entries.isEmpty()) {
        return entries.constFirst().absoluteFilePath();
    }

    return {};
}

} // namespace

SidebarModel::SidebarModel(QObject *parent)
    : QAbstractListModel(parent)
{
    refresh();
}

int SidebarModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) {
        return 0;
    }

    return m_entries.size();
}

QVariant SidebarModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() < 0 || index.row() >= m_entries.size()) {
        return {};
    }

    const SidebarEntry &entry = m_entries.at(index.row());
    switch (role) {
    case TitleRole:
        return entry.title;
    case PathRole:
        return entry.path;
    case SectionRole:
        return entry.section;
    case SymbolNameRole:
        return entry.symbolName;
    default:
        return {};
    }
}

QHash<int, QByteArray> SidebarModel::roleNames() const
{
    return {
        {TitleRole, "title"},
        {PathRole, "path"},
        {SectionRole, "section"},
        {SymbolNameRole, "symbolName"},
    };
}

QString SidebarModel::selectedPathFor(const QString &currentPath) const
{
    if (currentPath.trimmed().isEmpty()) {
        return {};
    }

    const QString normalizedCurrentPath = QDir(currentPath).absolutePath();
    QString bestMatch;
    int bestLength = -1;

    for (const SidebarEntry &entry : m_entries) {
        const QString &candidatePath = entry.path;
        const bool exactMatch = normalizedCurrentPath == candidatePath;
        const bool descendantMatch = candidatePath == QStringLiteral("/")
                                         ? normalizedCurrentPath.startsWith(candidatePath)
                                         : normalizedCurrentPath.startsWith(candidatePath + u'/');
        if (!exactMatch && !descendantMatch) {
            continue;
        }

        if (candidatePath.size() > bestLength) {
            bestMatch = candidatePath;
            bestLength = candidatePath.size();
        }
    }

    return bestMatch;
}

void SidebarModel::refresh()
{
    QVector<SidebarEntry> nextEntries;
    QSet<QString> seenPaths;

    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("个人收藏"),
                   QStringLiteral("主目录"),
                   QDir::homePath(),
                   QStringLiteral("house"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("个人收藏"),
                   QStringLiteral("桌面"),
                   QStandardPaths::writableLocation(QStandardPaths::DesktopLocation),
                   QStringLiteral("desktopcomputer"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("个人收藏"),
                   QStringLiteral("文稿"),
                   QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation),
                   QStringLiteral("doc.text"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("个人收藏"),
                   QStringLiteral("下载"),
                   QStandardPaths::writableLocation(QStandardPaths::DownloadLocation),
                   QStringLiteral("arrow.down.circle"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("个人收藏"),
                   QStringLiteral("音乐"),
                   QStandardPaths::writableLocation(QStandardPaths::MusicLocation),
                   QStringLiteral("music.note"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("个人收藏"),
                   QStringLiteral("图片"),
                   QStandardPaths::writableLocation(QStandardPaths::PicturesLocation),
                   QStringLiteral("photo"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("个人收藏"),
                   QStringLiteral("影片"),
                   QStandardPaths::writableLocation(QStandardPaths::MoviesLocation),
                   QStringLiteral("film"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("个人收藏"),
                   QStringLiteral("应用程序"),
                   QStringLiteral("/Applications"),
                   QStringLiteral("square.grid.2x2"));

    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("云盘"),
                   QStringLiteral("iCloud Drive"),
                   QDir::homePath() + "/Library/Mobile Documents/com~apple~CloudDocs",
                   QStringLiteral("icloud"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("云盘"),
                   QStringLiteral("OneDrive"),
                   locateOneDrive(),
                   QStringLiteral("cloud"));

    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("位置"),
                   QStringLiteral("Macintosh HD"),
                   QStringLiteral("/"),
                   QStringLiteral("internaldrive"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("位置"),
                   QStringLiteral("网络"),
                   QStringLiteral("/Network"),
                   QStringLiteral("network"));
    appendLocation(nextEntries,
                   seenPaths,
                   QStringLiteral("位置"),
                   QStringLiteral("磁盘"),
                   QStringLiteral("/Volumes"),
                   QStringLiteral("externaldrive"));

    beginResetModel();
    m_entries = std::move(nextEntries);
    endResetModel();
}
