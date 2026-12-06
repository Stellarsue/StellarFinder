#pragma once

#include <QFileIconProvider>
#include <QObject>
#include <QVariantList>
#include <QVariantMap>

class FileBrowserModel;

class ColumnBrowserModel : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool active READ isActive WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QVariantList columns READ columns NOTIFY columnsChanged)
    Q_PROPERTY(QVariantMap previewItem READ previewItem NOTIFY previewItemChanged)

public:
    explicit ColumnBrowserModel(FileBrowserModel *browser, QObject *parent = nullptr);

    bool isActive() const;
    void setActive(bool active);
    QVariantList columns() const;
    QVariantMap previewItem() const;

    Q_INVOKABLE void setCurrentEntryPreview(const QString &path);
    Q_INVOKABLE void activateEntry(const QString &path, bool isDir);
    Q_INVOKABLE void openEntry(const QString &path, bool isDir);

signals:
    void activeChanged();
    void columnsChanged();
    void previewItemChanged();

private:
    FileBrowserModel *m_browser = nullptr;
    QFileIconProvider m_iconProvider;
    bool m_active = false;
    QVariantList m_columns;
    QVariantMap m_previewItem;
    QVariantMap m_directoryPreview;
    QString m_columnPath;
    QString m_filterText;
    QString m_entryPreviewPath;

    void rebuild();
    void updatePreview();
    QVariantList currentDirectoryItems() const;
    QVariantList buildItemsForDirectory(const QString &directoryPath) const;
    QVariantMap buildItemMap(const QFileInfo &info) const;
    QVariantMap buildDirectoryPreview(const QString &directoryPath) const;
    QString normalizeDirectoryPath(const QString &path) const;
    QString displayNameForPath(const QString &path) const;
    QString displayKindForInfo(const QFileInfo &info) const;
    QString iconSourceForPath(const QString &path) const;
    QString humanReadableSize(qint64 bytes) const;
    QString filePathFromInput(const QString &path) const;
};

