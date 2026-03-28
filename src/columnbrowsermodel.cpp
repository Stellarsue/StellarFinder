#include "columnbrowsermodel.h"

#include "filebrowsermodel.h"

#include <QDesktopServices>
#include <QDir>
#include <QFileInfo>
#include <QLocale>
#include <QUrl>

ColumnBrowserModel::ColumnBrowserModel(FileBrowserModel *browser, QObject *parent)
    : QObject(parent)
    , m_browser(browser)
{
    Q_ASSERT(m_browser);

    connect(m_browser, &FileBrowserModel::currentPathChanged, this, &ColumnBrowserModel::rebuild);
    connect(m_browser, &FileBrowserModel::filterTextChanged, this, &ColumnBrowserModel::rebuild);
    connect(m_browser, &FileBrowserModel::itemCountChanged, this, &ColumnBrowserModel::rebuild);

    rebuild();
}

QVariantList ColumnBrowserModel::columns() const
{
    return m_columns;
}

QVariantMap ColumnBrowserModel::previewItem() const
{
    return m_previewItem;
}

void ColumnBrowserModel::activateEntry(const QString &path, bool isDir)
{
    if (!m_browser) {
        return;
    }

    if (isDir) {
        m_selectedFilePath.clear();
        m_browser->setCurrentPath(path);
        return;
    }

    const QString absoluteFilePath = filePathFromInput(path);
    const QFileInfo info(absoluteFilePath);
    if (!info.exists() || info.isDir()) {
        return;
    }

    const QString parentPath = normalizeDirectoryPath(info.absolutePath());
    m_selectedFilePath = info.absoluteFilePath();

    if (parentPath != m_browser->currentPath()) {
        m_browser->setCurrentPath(parentPath);
        return;
    }

    rebuild();
}

void ColumnBrowserModel::openEntry(const QString &path, bool isDir)
{
    if (isDir) {
        activateEntry(path, true);
        return;
    }

    const QString absoluteFilePath = filePathFromInput(path);
    const QFileInfo info(absoluteFilePath);
    if (!info.exists() || info.isDir()) {
        return;
    }

    QDesktopServices::openUrl(QUrl::fromLocalFile(info.absoluteFilePath()));
}

void ColumnBrowserModel::rebuild()
{
    if (!m_browser) {
        return;
    }

    const QString currentPath = normalizeDirectoryPath(m_browser->currentPath());
    if (currentPath.isEmpty()) {
        return;
    }

    const QFileInfo selectedInfo(m_selectedFilePath);
    const bool selectedFileValid = selectedInfo.exists()
                                   && selectedInfo.isFile()
                                   && normalizeDirectoryPath(selectedInfo.absolutePath()) == currentPath
                                   && (m_browser->filterText().isEmpty()
                                       || selectedInfo.fileName().contains(m_browser->filterText(),
                                                                           Qt::CaseInsensitive));
    if (!selectedFileValid) {
        m_selectedFilePath.clear();
    }

    QStringList directoryChain;
    directoryChain.push_back(QDir::rootPath());

    QString partialPath = QDir::rootPath();
    const QStringList segments = currentPath.split(u'/', Qt::SkipEmptyParts);
    for (const QString &segment : segments) {
        if (partialPath == QDir::rootPath()) {
            partialPath += segment;
        } else {
            partialPath += u'/' + segment;
        }
        directoryChain.push_back(partialPath);
    }

    QVariantList nextColumns;
    nextColumns.reserve(directoryChain.size());

    for (int index = 0; index < directoryChain.size(); ++index) {
        const QString &directoryPath = directoryChain.at(index);
        const bool isLastColumn = index == directoryChain.size() - 1;

        QVariantMap column;
        column.insert(QStringLiteral("title"), displayNameForPath(directoryPath));
        column.insert(QStringLiteral("directoryPath"), directoryPath);
        column.insert(QStringLiteral("items"),
                      buildItemsForDirectory(directoryPath,
                                             isLastColumn ? m_browser->filterText() : QString()));

        if (index + 1 < directoryChain.size()) {
            column.insert(QStringLiteral("selectedPath"), directoryChain.at(index + 1));
        } else if (!m_selectedFilePath.isEmpty()) {
            column.insert(QStringLiteral("selectedPath"), m_selectedFilePath);
        } else {
            column.insert(QStringLiteral("selectedPath"), QString());
        }

        nextColumns.push_back(column);
    }

    m_columns = nextColumns;
    emit columnsChanged();

    const QString previewPath = m_selectedFilePath.isEmpty() ? currentPath : m_selectedFilePath;
    const QVariantMap nextPreview = buildPreviewMap(previewPath, m_selectedFilePath.isEmpty());
    if (nextPreview != m_previewItem) {
        m_previewItem = nextPreview;
        emit previewItemChanged();
    }
}

QVariantList ColumnBrowserModel::buildItemsForDirectory(const QString &directoryPath,
                                                        const QString &filterText) const
{
    QDir dir(directoryPath);
    const QFileInfoList entries = dir.entryInfoList(
        QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Readable,
        QDir::DirsFirst | QDir::LocaleAware | QDir::IgnoreCase | QDir::Name);

    QVariantList items;
    items.reserve(entries.size());

    for (const QFileInfo &info : entries) {
        if (!filterText.isEmpty()
            && !info.fileName().contains(filterText, Qt::CaseInsensitive)) {
            continue;
        }

        items.push_back(buildItemMap(info));
    }

    return items;
}

QVariantMap ColumnBrowserModel::buildItemMap(const QFileInfo &info) const
{
    QVariantMap item;
    item.insert(QStringLiteral("name"), info.fileName());
    item.insert(QStringLiteral("path"), info.absoluteFilePath());
    item.insert(QStringLiteral("isDir"), info.isDir());
    item.insert(QStringLiteral("kind"), displayKindForInfo(info));
    item.insert(QStringLiteral("modified"), info.lastModified().toString(QStringLiteral("yyyy-MM-dd HH:mm")));
    item.insert(QStringLiteral("sizeText"),
                info.isDir() ? QStringLiteral("-") : humanReadableSize(info.size()));
    item.insert(QStringLiteral("iconSource"), iconSourceForPath(info.absoluteFilePath()));
    return item;
}

QVariantMap ColumnBrowserModel::buildPreviewMap(const QString &path, bool isDirectoryHint) const
{
    const QString absolutePath = isDirectoryHint ? normalizeDirectoryPath(path) : filePathFromInput(path);
    const QFileInfo info(absolutePath);
    if (!info.exists()) {
        return {};
    }

    const bool isDirectory = info.isDir() || isDirectoryHint;
    QVariantMap preview;
    preview.insert(QStringLiteral("name"), displayNameForPath(absolutePath));
    preview.insert(QStringLiteral("path"), absolutePath);
    preview.insert(QStringLiteral("isDir"), isDirectory);
    preview.insert(QStringLiteral("kind"), displayKindForInfo(info));
    preview.insert(QStringLiteral("iconSource"), iconSourceForPath(absolutePath));
    preview.insert(QStringLiteral("modified"),
                   info.lastModified().toString(QStringLiteral("yyyy-MM-dd HH:mm")));

    if (isDirectory) {
        const int itemCount = QDir(absolutePath).entryList(
            QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Readable).size();
        preview.insert(QStringLiteral("caption"), QStringLiteral("%1 个项目").arg(itemCount));
    } else {
        preview.insert(QStringLiteral("caption"), humanReadableSize(info.size()));
    }

    return preview;
}

QString ColumnBrowserModel::normalizeDirectoryPath(const QString &path) const
{
    QString candidate = path.trimmed();
    if (candidate.isEmpty()) {
        return {};
    }

    const QUrl url(candidate);
    if (url.isValid() && url.isLocalFile()) {
        candidate = url.toLocalFile();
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

QString ColumnBrowserModel::displayNameForPath(const QString &path) const
{
    if (path == QDir::rootPath()) {
        return QStringLiteral("Macintosh HD");
    }

    const QFileInfo info(path);
    return info.fileName().isEmpty() ? path : info.fileName();
}

QString ColumnBrowserModel::displayKindForInfo(const QFileInfo &info) const
{
    QString kind = m_iconProvider.type(info).trimmed();
    if (kind.isEmpty()) {
        kind = info.isDir() ? QStringLiteral("Folder") : QStringLiteral("File");
    }

    return kind;
}

QString ColumnBrowserModel::iconSourceForPath(const QString &path) const
{
    return QStringLiteral("image://fileicons/%1")
        .arg(QString::fromLatin1(QUrl::toPercentEncoding(path)));
}

QString ColumnBrowserModel::humanReadableSize(qint64 bytes) const
{
    return QLocale().formattedDataSize(bytes, 1, QLocale::DataSizeIecFormat);
}

QString ColumnBrowserModel::filePathFromInput(const QString &path) const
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
