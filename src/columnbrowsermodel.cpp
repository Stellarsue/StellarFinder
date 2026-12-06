#include "columnbrowsermodel.h"

#include "filebrowsermodel.h"

#include <QCollator>
#include <QDir>
#include <QFileInfo>
#include <QLocale>
#include <QUrl>

#include <algorithm>
#include <utility>

ColumnBrowserModel::ColumnBrowserModel(FileBrowserModel *browser, QObject *parent)
    : QObject(parent)
    , m_browser(browser)
{
    Q_ASSERT(m_browser);

    connect(m_browser, &FileBrowserModel::itemCountChanged, this, &ColumnBrowserModel::rebuild);
    connect(m_browser, &FileBrowserModel::currentPathChanged, this, [this]() {
        if (!m_active) {
            m_entryPreviewPath.clear();
        }
    });
}

bool ColumnBrowserModel::isActive() const
{
    return m_active;
}

void ColumnBrowserModel::setActive(bool active)
{
    if (m_active == active) {
        return;
    }

    m_active = active;
    if (active) {
        rebuild();
    } else {
        m_columnPath.clear();
        m_columns.clear();
        m_directoryPreview.clear();
        emit columnsChanged();
        updatePreview();
    }
    emit activeChanged();
}

QVariantList ColumnBrowserModel::columns() const
{
    return m_columns;
}

QVariantMap ColumnBrowserModel::previewItem() const
{
    return m_previewItem;
}

void ColumnBrowserModel::setCurrentEntryPreview(const QString &path)
{
    if (m_entryPreviewPath == path) {
        return;
    }
    m_entryPreviewPath = path;
    if (m_active) {
        updatePreview();
    }
}

void ColumnBrowserModel::activateEntry(const QString &path, bool isDir)
{
    if (!m_active) {
        return;
    }

    if (isDir) {
        m_entryPreviewPath.clear();
        m_browser->setCurrentPath(path);
        return;
    }

    const QString absoluteFilePath = filePathFromInput(path);
    const QFileInfo info(absoluteFilePath);
    if (!info.exists() || (info.isDir() && !info.isBundle())) {
        return;
    }

    const QString parentPath = normalizeDirectoryPath(info.absolutePath());
    if (parentPath != m_browser->currentPath()) {
        m_entryPreviewPath = info.absoluteFilePath();
        m_browser->setCurrentPath(parentPath);
        return;
    }

    setCurrentEntryPreview(info.absoluteFilePath());
}

void ColumnBrowserModel::openEntry(const QString &path, bool isDir)
{
    Q_UNUSED(isDir);

    if (!m_browser) {
        return;
    }

    m_browser->activatePath(path);
}

void ColumnBrowserModel::rebuild()
{
    if (!m_active) {
        return;
    }

    const QString currentPath = m_browser->currentPath();
    if (currentPath.isEmpty()) {
        return;
    }

    const QString filterText = m_browser->filterText();
    const bool filterChangedInCurrentFolder = currentPath == m_columnPath && filterText != m_filterText;
    m_columnPath = currentPath;
    m_filterText = filterText;

    if (filterChangedInCurrentFolder) {
        QVariantMap leaf = m_columns.constLast().toMap();
        leaf.insert(QStringLiteral("items"), currentDirectoryItems());
        m_columns.last() = std::move(leaf);
        emit columnsChanged();
        updatePreview();
        return;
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
                      isLastColumn ? currentDirectoryItems() : buildItemsForDirectory(directoryPath));

        column.insert(QStringLiteral("selectedPath"),
                      isLastColumn ? QString() : directoryChain.at(index + 1));

        nextColumns.push_back(std::move(column));
    }

    m_directoryPreview = buildDirectoryPreview(currentPath);
    m_columns = std::move(nextColumns);
    emit columnsChanged();
    updatePreview();
}

void ColumnBrowserModel::updatePreview()
{
    QVariantMap nextPreview = m_directoryPreview;
    if (m_active && !m_entryPreviewPath.isEmpty()) {
        const int index = m_browser->indexForPath(m_entryPreviewPath);
        if (index < 0) {
            m_entryPreviewPath.clear();
        } else {
            nextPreview = m_browser->entryAt(index);
            if (!nextPreview.value(QStringLiteral("isDir")).toBool()) {
                nextPreview.insert(QStringLiteral("caption"),
                                   nextPreview.value(QStringLiteral("sizeText")));
            }
        }
    }

    if (nextPreview != m_previewItem) {
        m_previewItem = std::move(nextPreview);
        emit previewItemChanged();
    }
}

QVariantList ColumnBrowserModel::currentDirectoryItems() const
{
    const int count = m_browser->itemCount();
    QVariantList items;
    items.reserve(count);
    for (int index = 0; index < count; ++index) {
        items.push_back(m_browser->entryAt(index));
    }
    return items;
}

QVariantList ColumnBrowserModel::buildItemsForDirectory(const QString &directoryPath) const
{
    QDir dir(directoryPath);
    QDir::Filters filters = QDir::AllEntries | QDir::NoDotAndDotDot;
    if (m_browser && m_browser->showHiddenFiles()) {
        filters |= QDir::Hidden | QDir::System;
    }
    QFileInfoList entries = dir.entryInfoList(filters, QDir::NoSort);

    QCollator collator;
    collator.setCaseSensitivity(Qt::CaseInsensitive);
    collator.setNumericMode(true);
    const QString sortField = m_browser ? m_browser->sortField() : QStringLiteral("name");
    const bool ascending = !m_browser || m_browser->sortAscending();
    std::stable_sort(entries.begin(), entries.end(), [&](const QFileInfo &left, const QFileInfo &right) {
        const bool leftIsDirectory = left.isDir() && !left.isBundle();
        const bool rightIsDirectory = right.isDir() && !right.isBundle();
        if (leftIsDirectory != rightIsDirectory) {
            return leftIsDirectory;
        }

        int comparison = 0;
        if (sortField == QStringLiteral("modified")) {
            comparison = left.lastModified() < right.lastModified()
                             ? -1
                             : (left.lastModified() > right.lastModified() ? 1 : 0);
        } else if (sortField == QStringLiteral("size")) {
            comparison = left.size() < right.size() ? -1 : (left.size() > right.size() ? 1 : 0);
        } else if (sortField == QStringLiteral("kind")) {
            comparison = collator.compare(displayKindForInfo(left), displayKindForInfo(right));
        } else {
            comparison = collator.compare(left.fileName(), right.fileName());
        }
        if (comparison == 0) {
            comparison = collator.compare(left.fileName(), right.fileName());
        }
        return ascending ? comparison < 0 : comparison > 0;
    });

    QVariantList items;
    items.reserve(entries.size());

    for (const QFileInfo &info : entries) {
        items.push_back(buildItemMap(info));
    }

    return items;
}

QVariantMap ColumnBrowserModel::buildItemMap(const QFileInfo &info) const
{
    QVariantMap item;
    item.insert(QStringLiteral("name"), info.fileName());
    item.insert(QStringLiteral("path"), info.absoluteFilePath());
    const bool isDirectory = info.isDir() && !info.isBundle();
    item.insert(QStringLiteral("isDir"), isDirectory);
    item.insert(QStringLiteral("kind"), displayKindForInfo(info));
    item.insert(QStringLiteral("modified"), QLocale().toString(info.lastModified(), QLocale::ShortFormat));
    item.insert(QStringLiteral("sizeText"),
                isDirectory ? QStringLiteral("-") : humanReadableSize(info.size()));
    item.insert(QStringLiteral("sizeBytes"), isDirectory ? 0 : info.size());
    item.insert(QStringLiteral("modifiedTimestamp"), info.lastModified().toMSecsSinceEpoch());
    item.insert(QStringLiteral("isHidden"), info.isHidden() || info.fileName().startsWith(u'.'));
    item.insert(QStringLiteral("iconSource"), iconSourceForPath(info.absoluteFilePath()));
    return item;
}

QVariantMap ColumnBrowserModel::buildDirectoryPreview(const QString &directoryPath) const
{
    const QFileInfo info(directoryPath);
    if (!info.exists()) {
        return {};
    }

    QVariantMap preview;
    preview.insert(QStringLiteral("name"), displayNameForPath(directoryPath));
    preview.insert(QStringLiteral("path"), directoryPath);
    preview.insert(QStringLiteral("isDir"), true);
    preview.insert(QStringLiteral("kind"), displayKindForInfo(info));
    preview.insert(QStringLiteral("iconSource"), iconSourceForPath(directoryPath));
    preview.insert(QStringLiteral("modified"),
                   QLocale().toString(info.lastModified(), QLocale::ShortFormat));

    const qsizetype itemCount = QDir(directoryPath).entryList(
        QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Readable).size();
    preview.insert(QStringLiteral("caption"), QStringLiteral("%1 个项目").arg(itemCount));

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
        kind = info.isDir() && !info.isBundle() ? QStringLiteral("Folder")
                                                : QStringLiteral("File");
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
