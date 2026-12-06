#pragma once

#include <QHash>
#include <QSet>
#include <QStringList>

#include <optional>

struct StorageIndexMetadata
{
    quint64 device = 0;
    quint64 inode = 0;
    quint64 owner = 0;
    quint64 links = 0;
    qint64 size = 0;
    qint64 modifiedSeconds = 0;
    qint64 modifiedNanoseconds = 0;
    qint64 changedSeconds = 0;
    qint64 changedNanoseconds = 0;
    bool locked = false;

    bool operator==(const StorageIndexMetadata &) const = default;
};

struct StorageIndexDirectory
{
    StorageIndexMetadata metadata;
    QStringList subdirectories;
    QHash<QString, StorageIndexMetadata> files;
    bool writable = false;
    bool reusable = false;

    bool operator==(const StorageIndexDirectory &) const = default;
};

struct StorageIndexCategory
{
    QString path;
    QHash<QString, StorageIndexDirectory> directories;
    bool available = false;
    bool partial = false;
    qint64 skippedCount = 0;
    QString reason;

    bool operator==(const StorageIndexCategory &) const = default;
};

struct StorageIndex
{
    QHash<QString, StorageIndexCategory> categories;
    quint64 eventId = 0;
};

std::optional<StorageIndex> loadStorageIndex(const QString &path);
bool saveStorageIndex(const QString &path, const StorageIndex &index);

struct StorageChanges
{
    quint64 eventId = 0;
    bool trusted = false;
    QSet<QString> paths;
};

StorageChanges storageChangesSince(quint64 eventId, const QStringList &roots);
