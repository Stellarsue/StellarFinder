#include "storagecleanupindex.h"

#include <QDataStream>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QThread>

namespace {

constexpr quint32 indexMagic = 0x53464349; // SFCI
constexpr quint16 indexVersion = 1;
constexpr qint64 maximumIndexSize = 256 * 1024 * 1024;
constexpr quint32 maximumStringSize = 64 * 1024;
constexpr quint32 maximumCategories = 32;

void writeText(QDataStream &stream, const QString &value)
{
    const QByteArray bytes = value.toUtf8();
    if (bytes.size() > maximumStringSize) {
        stream.setStatus(QDataStream::WriteFailed);
        return;
    }
    stream << quint32(bytes.size());
    stream.writeRawData(bytes.constData(), bytes.size());
}

bool readText(QDataStream &stream, QString &value)
{
    quint32 size = 0;
    stream >> size;
    if (stream.status() != QDataStream::Ok || size > maximumStringSize
        || size > stream.device()->bytesAvailable()) {
        return false;
    }

    QByteArray bytes(size, Qt::Uninitialized);
    if (stream.readRawData(bytes.data(), size) != size || bytes.contains('\0'))
        return false;
    value = QString::fromUtf8(bytes);
    return true;
}

bool readCount(QDataStream &stream, quint32 &count, int minimumRecordSize)
{
    stream >> count;
    return stream.status() == QDataStream::Ok
        && count <= stream.device()->bytesAvailable() / minimumRecordSize;
}

void writeMetadata(QDataStream &stream, const StorageIndexMetadata &value)
{
    stream << value.device << value.inode << value.owner << value.links << value.size
           << value.modifiedSeconds << value.modifiedNanoseconds << value.changedSeconds
           << value.changedNanoseconds << value.locked;
}

bool readMetadata(QDataStream &stream, StorageIndexMetadata &value)
{
    stream >> value.device >> value.inode >> value.owner >> value.links >> value.size
           >> value.modifiedSeconds >> value.modifiedNanoseconds >> value.changedSeconds
           >> value.changedNanoseconds >> value.locked;
    return stream.status() == QDataStream::Ok && value.size >= 0
        && value.modifiedNanoseconds >= 0 && value.modifiedNanoseconds < 1000000000
        && value.changedNanoseconds >= 0 && value.changedNanoseconds < 1000000000;
}

bool isName(const QString &name)
{
    return !name.isEmpty() && !name.contains(u'/')
        && name != QStringLiteral(".") && name != QStringLiteral("..");
}

bool isRelativeDirectory(const QString &path)
{
    return path.isEmpty()
        || (!QDir::isAbsolutePath(path) && QDir::cleanPath(path) == path
            && path != QStringLiteral(".") && path != QStringLiteral("..")
            && !path.startsWith(QStringLiteral("../")));
}

void writeDirectory(QDataStream &stream, const StorageIndexDirectory &directory)
{
    writeMetadata(stream, directory.metadata);
    stream << directory.writable << directory.reusable << quint32(directory.subdirectories.size());
    for (const QString &name : directory.subdirectories)
        writeText(stream, name);

    stream << quint32(directory.files.size());
    for (auto file = directory.files.cbegin(); file != directory.files.cend(); ++file) {
        if (QThread::currentThread()->isInterruptionRequested())
            return;
        writeText(stream, file.key());
        writeMetadata(stream, file.value());
    }
}

bool readDirectory(QDataStream &stream, StorageIndexDirectory &directory)
{
    if (!readMetadata(stream, directory.metadata))
        return false;
    stream >> directory.writable >> directory.reusable;
    quint32 childCount = 0;
    if (!readCount(stream, childCount, 5))
        return false;
    QSet<QString> children;
    for (quint32 i = 0; i < childCount; ++i) {
        QString name;
        if (!readText(stream, name) || !isName(name) || children.contains(name))
            return false;
        children.insert(name);
        directory.subdirectories.append(std::move(name));
    }

    quint32 fileCount = 0;
    if (!readCount(stream, fileCount, 78))
        return false;
    for (quint32 i = 0; i < fileCount; ++i) {
        if (QThread::currentThread()->isInterruptionRequested())
            return false;
        QString name;
        StorageIndexMetadata metadata;
        if (!readText(stream, name) || !isName(name) || !readMetadata(stream, metadata)
            || directory.files.contains(name) || children.contains(name)) {
            return false;
        }
        directory.files.insert(std::move(name), metadata);
    }
    return true;
}

void writeCategory(QDataStream &stream, const StorageIndexCategory &category)
{
    writeText(stream, category.path);
    stream << category.available << category.partial << category.skippedCount;
    writeText(stream, category.reason);
    stream << quint32(category.directories.size());
    for (auto directory = category.directories.cbegin(); directory != category.directories.cend(); ++directory) {
        if (QThread::currentThread()->isInterruptionRequested())
            return;
        writeText(stream, directory.key());
        writeDirectory(stream, directory.value());
    }
}

bool readCategory(QDataStream &stream, StorageIndexCategory &category)
{
    if (!readText(stream, category.path) || !QDir::isAbsolutePath(category.path)
        || QDir::cleanPath(category.path) != category.path) {
        return false;
    }
    stream >> category.available >> category.partial >> category.skippedCount;
    if (category.skippedCount < 0 || !readText(stream, category.reason))
        return false;

    quint32 directoryCount = 0;
    if (!readCount(stream, directoryCount, 87))
        return false;
    for (quint32 i = 0; i < directoryCount; ++i) {
        if (QThread::currentThread()->isInterruptionRequested())
            return false;
        QString path;
        StorageIndexDirectory directory;
        if (!readText(stream, path) || !isRelativeDirectory(path) || !readDirectory(stream, directory)
            || category.directories.contains(path)) {
            return false;
        }
        category.directories.insert(std::move(path), std::move(directory));
    }
    return true;
}

} // namespace

std::optional<StorageIndex> loadStorageIndex(const QString &path)
{
    QFile file(path);
    if (path.isEmpty() || !file.open(QIODevice::ReadOnly) || file.size() > maximumIndexSize)
        return std::nullopt;

    QDataStream stream(&file);
    stream.setVersion(QDataStream::Qt_6_7);
    quint32 magic = 0;
    quint16 version = 0;
    stream >> magic >> version;
    if (magic != indexMagic || version != indexVersion)
        return std::nullopt;

    StorageIndex index;
    quint32 categoryCount = 0;
    stream >> index.eventId >> categoryCount;
    if (stream.status() != QDataStream::Ok || categoryCount == 0 || categoryCount > maximumCategories)
        return std::nullopt;

    for (quint32 i = 0; i < categoryCount; ++i) {
        QString id;
        StorageIndexCategory category;
        if (!readText(stream, id) || !isName(id) || !readCategory(stream, category)
            || index.categories.contains(id)) {
            return std::nullopt;
        }
        index.categories.insert(std::move(id), std::move(category));
    }
    if (!file.atEnd())
        return std::nullopt;
    return index;
}

bool saveStorageIndex(const QString &path, const StorageIndex &index)
{
    if (path.isEmpty() || !QDir().mkpath(QFileInfo(path).absolutePath()))
        return false;

    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly)
        || !file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner)) {
        return false;
    }

    QDataStream stream(&file);
    stream.setVersion(QDataStream::Qt_6_7);
    stream << indexMagic << indexVersion << index.eventId << quint32(index.categories.size());
    for (auto category = index.categories.cbegin(); category != index.categories.cend(); ++category) {
        writeText(stream, category.key());
        writeCategory(stream, category.value());
        if (QThread::currentThread()->isInterruptionRequested()
            || stream.status() != QDataStream::Ok || file.pos() > maximumIndexSize) {
            return false;
        }
    }
    return file.commit();
}
