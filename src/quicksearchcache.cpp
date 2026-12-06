#include "quicksearchcache.h"

#include <cstdio>

#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QLockFile>
#include <QTemporaryFile>
#include <QUrl>

namespace QuickSearchCache {
namespace {

QString cachePath(const QString &catalogPath)
{
    return catalogPath + QStringLiteral(".quick-search-v1");
}

QString readOnlyUrl(const QString &path)
{
    QUrl url = QUrl::fromLocalFile(QFileInfo(path).absoluteFilePath());
    url.setQuery(QStringLiteral("mode=ro"));
    return url.toString(QUrl::FullyEncoded);
}

QString revision(sqlite3 *database, const QString &catalogPath, const QString &schema)
{
    const auto statement = prepare(database, QStringLiteral(
        "SELECT id || ':' || status || ':' || COALESCE(finished_at_utc, '') || ':' "
        "|| scanned_files || ':' || scanned_directories "
        "FROM %1.scan_runs WHERE id = (SELECT MAX(id) FROM %1.scan_runs) "
        "AND status <> 'running'").arg(schema));
    if (!statement || sqlite3_step(statement.get()) != SQLITE_ROW)
        return {};

    const auto schemaVersion = prepare(database, QStringLiteral("PRAGMA %1.schema_version").arg(schema));
    if (!schemaVersion || sqlite3_step(schemaVersion.get()) != SQLITE_ROW)
        return {};
    return QString::number(QFileInfo(catalogPath).birthTime().toMSecsSinceEpoch())
        + u':' + text(schemaVersion.get(), 0) + u':' + text(statement.get(), 0);
}

bool attach(sqlite3 *database, const QString &schema, const QString &path)
{
    const auto statement = prepare(database, QStringLiteral("ATTACH DATABASE ? AS ") + schema,
                                   {readOnlyUrl(path)});
    return statement && sqlite3_step(statement.get()) == SQLITE_DONE;
}

} // namespace

Database open(const QString &path, int flags, const std::atomic_bool &cancelled)
{
    sqlite3 *handle = nullptr;
    const QByteArray encodedPath = path.toUtf8();
    const int status = sqlite3_open_v2(encodedPath.constData(), &handle, flags | SQLITE_OPEN_URI, nullptr);
    Database database(handle, sqlite3_close);
    if (status != SQLITE_OK)
        return {nullptr, sqlite3_close};

    sqlite3_busy_timeout(handle, 150);
    sqlite3_progress_handler(handle, 2048, [](void *context) -> int {
        return static_cast<const std::atomic_bool *>(context)->load(std::memory_order_relaxed);
    }, const_cast<std::atomic_bool *>(&cancelled));
    return database;
}

Statement prepare(sqlite3 *database, const QString &sql, const QVariantList &bindings)
{
    sqlite3_stmt *handle = nullptr;
    const QByteArray utf8 = sql.toUtf8();
    const int status = sqlite3_prepare_v2(database, utf8.constData(), utf8.size(), &handle, nullptr);
    Statement statement(handle, sqlite3_finalize);
    if (status != SQLITE_OK)
        return {nullptr, sqlite3_finalize};

    for (qsizetype index = 0; index < bindings.size(); ++index) {
        const QVariant &value = bindings.at(index);
        int bindStatus;
        if (value.metaType().id() == QMetaType::QString) {
            const QByteArray string = value.toString().toUtf8();
            bindStatus = sqlite3_bind_text(handle, index + 1, string.constData(), string.size(), SQLITE_TRANSIENT);
        } else {
            bindStatus = sqlite3_bind_int64(handle, index + 1, value.toLongLong());
        }
        if (bindStatus != SQLITE_OK)
            return {nullptr, sqlite3_finalize};
    }
    return statement;
}

QString text(sqlite3_stmt *statement, int column)
{
    const auto *value = reinterpret_cast<const char *>(sqlite3_column_text(statement, column));
    return value ? QString::fromUtf8(value, sqlite3_column_bytes(statement, column)) : QString();
}

bool execute(sqlite3 *database, const char *sql)
{
    return sqlite3_exec(database, sql, nullptr, nullptr, nullptr) == SQLITE_OK;
}

bool attachCurrent(sqlite3 *database, const QString &catalogPath, bool &hasTrigrams)
{
    if (!QFileInfo(cachePath(catalogPath)).isFile())
        return false;

    const QString current = revision(database, catalogPath, QStringLiteral("main"));
    if (current.isEmpty() || !attach(database, QStringLiteral("quick"), cachePath(catalogPath)))
        return false;

    const auto stamp = prepare(database, QStringLiteral("SELECT trigrams FROM quick.stamp WHERE revision = ?"),
                               {current});
    if (!stamp || sqlite3_step(stamp.get()) != SQLITE_ROW)
        return false;

    hasTrigrams = sqlite3_column_int(stamp.get(), 0) != 0;
    return true;
}

void prepareCache(const QString &catalogPath, const std::atomic_bool &cancelled)
{
    const QString destination = cachePath(catalogPath);
    QLockFile lock(destination + QStringLiteral(".lock"));
    lock.setStaleLockTime(0);
    if (cancelled.load() || !lock.tryLock(0))
        return;

    {
        auto catalog = open(catalogPath, SQLITE_OPEN_READONLY, cancelled);
        if (!catalog || !execute(catalog.get(), "BEGIN"))
            return;
        bool hasTrigrams = false;
        if (revision(catalog.get(), catalogPath, QStringLiteral("main")).isEmpty()
            || attachCurrent(catalog.get(), catalogPath, hasTrigrams)) {
            return;
        }
    }

    QTemporaryFile staging(destination + QStringLiteral(".XXXXXX"));
    if (!staging.open())
        return;
    staging.close();

    {
        auto cache = open(staging.fileName(), SQLITE_OPEN_READWRITE, cancelled);
        if (!cache || !attach(cache.get(), QStringLiteral("catalog"), catalogPath)
            || !execute(cache.get(), "PRAGMA journal_mode=OFF; BEGIN")) {
            return;
        }
        const QString current = revision(cache.get(), catalogPath, QStringLiteral("catalog"));
        if (current.isEmpty() || !execute(cache.get(),
            "CREATE TABLE stamp(revision TEXT PRIMARY KEY, trigrams INTEGER NOT NULL);"
            "CREATE TABLE names(id INTEGER PRIMARY KEY, name TEXT NOT NULL, suffix TEXT, size INTEGER, modified TEXT);"
            "INSERT INTO names SELECT rowid, name, suffix, size_bytes, modified_utc FROM catalog.scanned_files;"
            "INSERT INTO names SELECT -rowid,"
            "  CASE WHEN path = '/' THEN path"
            "  WHEN COALESCE(parent_path, '') = '' THEN substr(path, length(rtrim(path, replace(path, '/', ''))) + 1)"
            "  ELSE substr(path, length(rtrim(parent_path, '/')) + 2) END,"
            "  '', 0, NULL FROM catalog.scanned_directories;")) {
            return;
        }
        bool trigrams = execute(cache.get(),
            "CREATE VIRTUAL TABLE terms USING fts5(name, content='names', content_rowid='id', tokenize='trigram')");
        if (trigrams && !execute(cache.get(), "INSERT INTO terms(terms) VALUES('rebuild')"))
            return;
        const auto stamp = prepare(cache.get(), QStringLiteral("INSERT INTO stamp VALUES(?, ?)"),
                                   {current, int(trigrams)});
        if (!stamp || sqlite3_step(stamp.get()) != SQLITE_DONE || cancelled.load()
            || !execute(cache.get(), "COMMIT")) {
            return;
        }
    }

    // Readers keep their existing snapshot while the completed cache replaces it.
    if (!cancelled.load())
        std::rename(QFile::encodeName(staging.fileName()).constData(), QFile::encodeName(destination).constData());
}

} // namespace QuickSearchCache
