#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>

#include <functional>
#include <memory>

class StorageCleanupManagerPrivate;

class StorageCleanupManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString volumeName READ volumeName NOTIFY diskSpaceChanged)
    Q_PROPERTY(qint64 totalBytes READ totalBytes NOTIFY diskSpaceChanged)
    Q_PROPERTY(qint64 availableBytes READ availableBytes NOTIFY diskSpaceChanged)
    Q_PROPERTY(QVariantList categories READ categories NOTIFY resultsChanged)
    Q_PROPERTY(QVariantList entries READ entries NOTIFY resultsChanged)
    Q_PROPERTY(bool scanning READ scanning NOTIFY stateChanged)
    Q_PROPERTY(bool incrementalScan READ incrementalScan NOTIFY stateChanged)
    Q_PROPERTY(bool cleaning READ cleaning NOTIFY stateChanged)
    Q_PROPERTY(bool hasScanned READ hasScanned NOTIFY stateChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY stateChanged)
    Q_PROPERTY(QString errorMessage READ errorMessage NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap cleanupResult READ cleanupResult NOTIFY stateChanged)
    Q_PROPERTY(QVariantMap scanStatistics READ scanStatistics NOTIFY stateChanged)

public:
    explicit StorageCleanupManager(QObject *parent = nullptr);
    StorageCleanupManager(const QString &homePath, const QString &systemRoot,
                          std::function<bool(const QString &)> trashFile, QObject *parent = nullptr);
    StorageCleanupManager(const QString &homePath, const QString &systemRoot,
                          std::function<bool(const QString &)> trashFile, const QString &cachePath,
                          QObject *parent = nullptr);
    ~StorageCleanupManager() override;

    QString volumeName() const;
    qint64 totalBytes() const;
    qint64 availableBytes() const;
    QVariantList categories() const;
    QVariantList entries() const;
    bool scanning() const;
    bool incrementalScan() const;
    bool cleaning() const;
    bool hasScanned() const;
    QString statusText() const;
    QString errorMessage() const;
    QVariantMap cleanupResult() const;
    QVariantMap scanStatistics() const;

    Q_INVOKABLE void refreshDiskSpace();
    Q_INVOKABLE void restoreAndRefresh();
    Q_INVOKABLE void startScan();
    Q_INVOKABLE void cancelScan();
    Q_INVOKABLE void moveToTrash(const QStringList &paths);

signals:
    void diskSpaceChanged();
    void resultsChanged();
    void stateChanged();

private:
    std::unique_ptr<StorageCleanupManagerPrivate> d;
};
