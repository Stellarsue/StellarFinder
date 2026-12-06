#pragma once

#include <QString>
#include <QVariantList>

#include <atomic>
#include <memory>

#include <sqlite3.h>

namespace QuickSearchCache {

using Database = std::unique_ptr<sqlite3, decltype(&sqlite3_close)>;
using Statement = std::unique_ptr<sqlite3_stmt, decltype(&sqlite3_finalize)>;

Database open(const QString &path, int flags, const std::atomic_bool &cancelled);
Statement prepare(sqlite3 *database, const QString &sql, const QVariantList &bindings = {});
QString text(sqlite3_stmt *statement, int column);
bool execute(sqlite3 *database, const char *sql);

bool attachCurrent(sqlite3 *database, const QString &catalogPath, bool &hasTrigrams);
void prepareCache(const QString &catalogPath, const std::atomic_bool &cancelled);

} // namespace QuickSearchCache
