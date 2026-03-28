#pragma once

#include <QFileIconProvider>
#include <QObject>
#include <QVariantList>
#include <QVariantMap>

class FileBrowserModel;

class ColumnBrowserModel : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList columns READ columns NOTIFY columnsChanged)
    Q_PROPERTY(QVariantMap previewItem READ previewItem NOTIFY previewItemChanged)

public:
    explicit ColumnBrowserModel(FileBrowserModel *browser, QObject *parent = nullptr);

    QVariantList columns() const;
    QVariantMap previewItem() const;

    Q_INVOKABLE void activateEntry(const QString &path, bool isDir);
    Q_INVOKABLE void openEntry(const QString &path, bool isDir);

signals:
    void columnsChanged();
    void previewItemChanged();

private:
    FileBrowserModel *m_browser = nullptr;
    QFileIconProvider m_iconProvider;
    QVariantList m_columns;
    QVariantMap m_previewItem;
    QString m_selectedFilePath;

    void rebuild();
    QVariantList buildItemsForDirectory(const QString &directoryPath, const QString &filterText) const;
    QVariantMap buildItemMap(const QFileInfo &info) const;
    QVariantMap buildPreviewMap(const QString &path, bool isDirectoryHint = false) const;
    QString normalizeDirectoryPath(const QString &path) const;
    QString displayNameForPath(const QString &path) const;
    QString displayKindForInfo(const QFileInfo &info) const;
    QString iconSourceForPath(const QString &path) const;
    QString humanReadableSize(qint64 bytes) const;
    QString filePathFromInput(const QString &path) const;
};

