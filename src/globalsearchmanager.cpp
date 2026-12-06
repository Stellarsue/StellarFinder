#include "globalsearchmanager.h"
#include "quicksearchcache.h"

#include <algorithm>

#include <QDateTime>
#include <QDir>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QTimer>

namespace {

QString defaultMdfindExecutable()
{
#ifdef Q_OS_MACOS
    return QStringLiteral("/usr/bin/mdfind");
#else
    return {};
#endif
}

QStringList simpleSearchTokens(const QString &query)
{
    QStringList tokens = query.toLower().split(
        QRegularExpression(QStringLiteral("[\\s,，。；;、|：:！!？?‘’“”\\\"'（）()【】\\[\\]]+")),
        Qt::SkipEmptyParts);
    tokens.removeDuplicates();
    return tokens;
}

QString spotlightNamePredicate(const QString &query)
{
    QStringList clauses;
    const QStringList tokens = simpleSearchTokens(query);
    for (QString token : tokens) {
        token.replace(QStringLiteral("\\"), QStringLiteral("\\\\"));
        token.replace(QStringLiteral("\""), QStringLiteral("\\\""));
        clauses.push_back(QStringLiteral("kMDItemFSName == \"*%1*\"cd").arg(token));
    }
    return clauses.join(QStringLiteral(" && "));
}

QString kindLabel(const QString &suffix, bool isDirectory)
{
    if (isDirectory) {
        return QStringLiteral("文件夹");
    }
    return suffix.isEmpty() ? QStringLiteral("文件") : QStringLiteral("%1 文件").arg(suffix.toUpper());
}

QString formattedSize(qint64 bytes)
{
    if (bytes < 1024) {
        return QStringLiteral("%1 B").arg(bytes);
    }

    static const QStringList units = {QStringLiteral("KB"),
                                      QStringLiteral("MB"),
                                      QStringLiteral("GB"),
                                      QStringLiteral("TB")};
    qreal value = bytes;
    int unitIndex = -1;
    do {
        value /= 1024.0;
        ++unitIndex;
    } while (value >= 1024.0 && unitIndex + 1 < units.size());
    return QStringLiteral("%1 %2")
        .arg(value, 0, 'f', value >= 100.0 ? 0 : 1)
        .arg(units.at(unitIndex));
}

QStringList categoryExtensions(const QString &category)
{
    using namespace Qt::Literals::StringLiterals;
    static const QHash<QString, QStringList> categories = {
        {u"image"_s, {u"jpg"_s, u"jpeg"_s, u"png"_s, u"gif"_s, u"webp"_s, u"heic"_s,
                      u"tif"_s, u"tiff"_s, u"svg"_s, u"raw"_s}},
        {u"document"_s, {u"pdf"_s, u"txt"_s, u"md"_s, u"rtf"_s, u"doc"_s, u"docx"_s,
                         u"xls"_s, u"xlsx"_s, u"ppt"_s, u"pptx"_s, u"pages"_s,
                         u"numbers"_s, u"key"_s, u"csv"_s, u"html"_s}},
        {u"archive"_s, {u"zip"_s, u"rar"_s, u"7z"_s, u"tar"_s, u"gz"_s, u"bz2"_s,
                        u"xz"_s, u"dmg"_s, u"pkg"_s}},
        {u"video"_s, {u"mp4"_s, u"mov"_s, u"mkv"_s, u"avi"_s, u"webm"_s, u"m4v"_s}},
        {u"audio"_s, {u"mp3"_s, u"m4a"_s, u"aac"_s, u"wav"_s, u"flac"_s, u"ogg"_s}},
    };
    return categories.value(category);
}

QString indexPattern(QString term)
{
    term.replace(u'\\', QStringLiteral("\\\\"));
    term.replace(u'%', QStringLiteral("\\%"));
    term.replace(u'_', QStringLiteral("\\_"));
    term.replace(u'*', u'%');
    return term;
}

struct IndexedPage
{
    QVariantList rows;
    bool hasNextPage = false;
    bool catalogEmpty = false;
    QString error;
};

QuickSearchCache::Statement prepareFastPage(sqlite3 *database, const QString &text, const QStringList &tokens,
                                            const QString &category, const QString &sortKey, bool hasTrigrams,
                                            int limit, int page)
{
    QString rank;
    QString order = QStringLiteral("name COLLATE NOCASE, id");
    QString pageOrder = QStringLiteral("hits.name COLLATE NOCASE, hits.id");
    QVariantList bindings;
    if (sortKey == QStringLiteral("modified")) {
        order = QStringLiteral("modified DESC, id");
        pageOrder = QStringLiteral("hits.modified DESC, hits.id");
    } else if (sortKey == QStringLiteral("size")) {
        order = QStringLiteral("size DESC, id");
        pageOrder = QStringLiteral("hits.size DESC, hits.id");
    } else if (sortKey != QStringLiteral("name") && !tokens.isEmpty()) {
        rank = QStringLiteral(", CASE WHEN name = ? COLLATE NOCASE THEN 0 "
                              "WHEN name LIKE ? ESCAPE '\\' THEN 1 ELSE 2 END AS rank, "
                              "length(name) AS name_length");
        order.prepend(QStringLiteral("rank, name_length, "));
        pageOrder.prepend(QStringLiteral("hits.rank, hits.name_length, "));
        bindings << text << indexPattern(text) + u'%';
    }

    QStringList filters;
    if (category == QStringLiteral("folder") || category == QStringLiteral("folders"))
        filters << QStringLiteral("id < 0");
    else if (category != QStringLiteral("all"))
        filters << QStringLiteral("id > 0");

    const QStringList suffixes = categoryExtensions(category);
    if (!suffixes.isEmpty()) {
        filters << QStringLiteral("suffix IN (%1)").arg(QStringList(suffixes.size(), QStringLiteral("?")).join(u','));
        for (const QString &suffix : suffixes)
            bindings << suffix;
    }

    QString fragment;
    for (const QString &token : tokens) {
        filters << QStringLiteral("name LIKE ? ESCAPE '\\'");
        bindings << u'%' + indexPattern(token) + u'%';
        for (const QString &part : token.split(u'*')) {
            if (part.size() > fragment.size())
                fragment = part;
        }
    }
    if (hasTrigrams && fragment.toUcs4().size() >= 3) {
        filters << QStringLiteral("id IN (SELECT rowid FROM quick.terms WHERE terms MATCH ?)");
        bindings << u'"' + fragment.replace(u'"', QStringLiteral("\"\"")) + u'"';
    }

    const QString statement = QStringLiteral(
        "WITH hits AS MATERIALIZED (SELECT id, name, suffix, size, modified%1 "
        "FROM quick.names %2 ORDER BY %3 LIMIT ? OFFSET ?) "
        "SELECT coalesce(files.path, directories.path), hits.name, files.directory_path, "
        "hits.suffix, hits.size, hits.modified, hits.id < 0 FROM hits "
        "LEFT JOIN scanned_files files ON hits.id > 0 AND files.rowid = hits.id "
        "LEFT JOIN scanned_directories directories ON hits.id < 0 AND directories.rowid = -hits.id "
        "ORDER BY %4")
        .arg(rank, filters.isEmpty() ? QString() : QStringLiteral("WHERE ") + filters.join(QStringLiteral(" AND ")),
             order, pageOrder);
    bindings << limit + 1 << qint64(page) * limit;
    return QuickSearchCache::prepare(database, statement, bindings);
}

IndexedPage readIndexedPage(const QString &path, const QString &text, const QString &category,
                            const QString &sortKey, int limit, int page,
                            const std::atomic_bool &cancelled)
{
    IndexedPage result;
    if (path.isEmpty() || !QFileInfo::exists(path)) {
        result.catalogEmpty = true;
        return result;
    }

    const auto database = QuickSearchCache::open(path, SQLITE_OPEN_READONLY, cancelled);
    const QString indexError = QStringLiteral("无法读取本地索引，可刷新离线清单或切换到 Spotlight。");
    if (!database || !QuickSearchCache::execute(database.get(), "BEGIN")) {
        result.error = indexError;
        return result;
    }

    const QStringList tokens = simpleSearchTokens(text);
    if (!text.isEmpty() && tokens.isEmpty())
        return result;
    const bool rankMatches = !tokens.isEmpty() && sortKey != QStringLiteral("name")
        && sortKey != QStringLiteral("modified") && sortKey != QStringLiteral("size");
    QString order = QStringLiteral("path");
    if (sortKey == QStringLiteral("name"))
        order = QStringLiteral("name COLLATE NOCASE, path");
    else if (sortKey == QStringLiteral("modified"))
        order = QStringLiteral("modified DESC, path");
    else if (sortKey == QStringLiteral("size"))
        order = QStringLiteral("size DESC, path");
    else if (rankMatches)
        order = QStringLiteral("rank, name_length, path");

    QStringList sources;
    QVariantList bindings;
    const auto addSource = [&](const QString &columns, const QString &table, bool directories) {
        QString source = QStringLiteral("SELECT %1 FROM %2").arg(columns, table);
        if (rankMatches) {
            source = QStringLiteral(
                "SELECT path, name, parent, suffix, size, modified, is_dir, "
                "CASE WHEN name = ? COLLATE NOCASE THEN 0 "
                "WHEN name LIKE ? ESCAPE '\\' THEN 1 ELSE 2 END AS rank, "
                "length(name) AS name_length FROM (%1)").arg(source);
            bindings << text << indexPattern(text) + u'%';
        }
        QStringList filters;
        for (const QString &token : tokens) {
            const QString pattern = u'%' + indexPattern(token) + u'%';
            // The inexpensive path condition skips most basename calculations on the directory index.
            if (directories) {
                filters << QStringLiteral("path LIKE ? ESCAPE '\\'");
                bindings << pattern;
            }
            filters << QStringLiteral("name LIKE ? ESCAPE '\\'");
            bindings << pattern;
        }
        const QStringList suffixes = directories ? QStringList() : categoryExtensions(category);
        if (!suffixes.isEmpty()) {
            filters << QStringLiteral("suffix IN (%1)").arg(QStringList(suffixes.size(), QStringLiteral("?")).join(u','));
            for (const QString &suffix : suffixes)
                bindings << suffix;
        }
        if (!filters.isEmpty())
            source += QStringLiteral(" WHERE ") + filters.join(QStringLiteral(" AND "));
        sources << source;
    };

    if (category != QStringLiteral("folder") && category != QStringLiteral("folders")) {
        addSource(QStringLiteral("path, name, directory_path AS parent, suffix, size_bytes AS size, "
                                 "modified_utc AS modified, 0 AS is_dir"),
                  QStringLiteral("scanned_files"), false);
    }
    if (category == QStringLiteral("all") || category == QStringLiteral("folder")
        || category == QStringLiteral("folders")) {
        const QString folderName = tokens.isEmpty() && sortKey != QStringLiteral("name")
            ? QStringLiteral("''")
            : QStringLiteral("substr(path, length(rtrim(path, replace(path, '/', ''))) + 1)");
        addSource(QStringLiteral("path, %1 AS name, '' AS parent, '' AS suffix, "
                                 "0 AS size, NULL AS modified, 1 AS is_dir").arg(folderName),
                  QStringLiteral("scanned_directories"), true);
    }

    const QString statement = QStringLiteral("%1 ORDER BY %2 LIMIT ? OFFSET ?")
                                  .arg(sources.join(QStringLiteral(" UNION ALL ")), order);
    QuickSearchCache::Statement query(nullptr, sqlite3_finalize);
    bool hasTrigrams = false;
    if ((!tokens.isEmpty() || sortKey != QStringLiteral("relevance"))
        && QuickSearchCache::attachCurrent(database.get(), path, hasTrigrams)) {
        query = prepareFastPage(database.get(), text, tokens, category, sortKey, hasTrigrams, limit, page);
    }
    int status = query ? sqlite3_step(query.get()) : SQLITE_ERROR;
    if (status != SQLITE_ROW && status != SQLITE_DONE && !cancelled.load()) {
        bindings << limit + 1 << qint64(page) * limit;
        query = QuickSearchCache::prepare(database.get(), statement, bindings);
        status = query ? sqlite3_step(query.get()) : SQLITE_ERROR;
    }
    if (!query) {
        result.error = indexError;
        return result;
    }

    auto *row = query.get();
    while (!cancelled.load() && status == SQLITE_ROW) {
        if (result.rows.size() == limit) {
            result.hasNextPage = true;
            break;
        }
        const QString filePath = QuickSearchCache::text(row, 0);
        QString name = QuickSearchCache::text(row, 1);
        QString parent = QuickSearchCache::text(row, 2);
        const QString suffix = QuickSearchCache::text(row, 3);
        const qint64 size = sqlite3_column_int64(row, 4);
        const QDateTime modified = QDateTime::fromString(QuickSearchCache::text(row, 5), Qt::ISODate);
        const bool isDirectory = sqlite3_column_int(row, 6) != 0;
        if (parent.isEmpty()) {
            const QFileInfo info(filePath);
            parent = info.absolutePath();
            name = info.fileName().isEmpty() ? filePath : info.fileName();
        }
        result.rows.append(QVariantMap{
            {QStringLiteral("path"), filePath}, {QStringLiteral("name"), name},
            {QStringLiteral("directoryPath"), parent}, {QStringLiteral("suffix"), suffix},
            {QStringLiteral("sizeBytes"), size},
            {QStringLiteral("sizeText"), isDirectory ? QStringLiteral("—") : formattedSize(size)},
            {QStringLiteral("modifiedAt"), modified.toLocalTime().toString(QStringLiteral("yyyy-MM-dd HH:mm"))},
            {QStringLiteral("isDirectory"), isDirectory}, {QStringLiteral("kind"), kindLabel(suffix, isDirectory)},
            {QStringLiteral("source"), QStringLiteral("index")},
        });
        status = sqlite3_step(row);
    }
    if (status != SQLITE_DONE && status != SQLITE_ROW)
        result.error = indexError;

    if (!cancelled.load() && page == 0 && result.rows.isEmpty() && result.error.isEmpty()) {
        const auto exists = QuickSearchCache::prepare(database.get(), QStringLiteral(
            "SELECT EXISTS(SELECT 1 FROM scanned_files) OR EXISTS(SELECT 1 FROM scanned_directories)"));
        if (exists && sqlite3_step(exists.get()) == SQLITE_ROW) {
            result.catalogEmpty = sqlite3_column_int(exists.get(), 0) == 0;
        } else {
            result.error = indexError;
        }
    }
    return result;
}

} // namespace

GlobalSearchManager::GlobalSearchManager(QObject *parent)
    : GlobalSearchManager(defaultMdfindExecutable(), parent)
{
}

GlobalSearchManager::GlobalSearchManager(const QString &mdfindExecutable, QObject *parent)
    : QObject(parent)
    , m_mdfindExecutable(mdfindExecutable.trimmed())
{
    m_indexSearchPool.setMaxThreadCount(1);
    const QFileInfo executableInfo(m_mdfindExecutable);
    m_available = !m_mdfindExecutable.isEmpty() && executableInfo.exists()
                  && executableInfo.isFile() && executableInfo.isExecutable();
    m_statusText = m_available
                       ? QStringLiteral("输入关键词，立即搜索整个 Mac。")
                       : QStringLiteral("Spotlight 全盘搜索服务不可用。");
}

GlobalSearchManager::~GlobalSearchManager()
{
    abandonIndexQuery();
    m_stopIndexPreparation.store(true);
    m_indexPreparationPool.clear();
    m_indexSearchPool.waitForDone();
    m_indexPreparationPool.waitForDone();
    const QList<QProcess *> processes = findChildren<QProcess *>();
    for (QProcess *process : processes) {
        if (process->state() != QProcess::NotRunning) {
            process->disconnect(this);
            process->kill();
            process->waitForFinished(250);
        }
    }
}

QString GlobalSearchManager::everythingQuery() const
{
    return m_query;
}

QVariantList GlobalSearchManager::everythingResults() const
{
    return m_results;
}

int GlobalSearchManager::everythingResultCount() const
{
    return m_results.size();
}

bool GlobalSearchManager::everythingSearching() const
{
    return m_searching;
}

bool GlobalSearchManager::everythingAvailable() const
{
    return m_available;
}

QString GlobalSearchManager::everythingStatusText() const
{
    return m_statusText;
}

QString GlobalSearchManager::everythingErrorMessage() const
{
    return m_errorMessage;
}

bool GlobalSearchManager::everythingTruncated() const
{
    return m_truncated;
}

bool GlobalSearchManager::showingIndexedFiles() const
{
    return m_showingIndexedFiles;
}

bool GlobalSearchManager::indexedFilesEmpty() const
{
    return m_indexedFilesEmpty;
}

bool GlobalSearchManager::indexedFilesHaveNextPage() const
{
    return m_indexedFilesHaveNextPage;
}

void GlobalSearchManager::setIndexDatabasePath(const QString &path)
{
    m_indexDatabasePath = path;
}

void GlobalSearchManager::beginSearch(const QString &query, const QString &category,
                                     int limit, bool indexed)
{
    const QString normalizedQuery = query.simplified();
    const QString normalizedCategory = category.trimmed().toLower();
    detachAndStopCurrentProcess();
    abandonIndexQuery();
    const bool retainIndexedPage = indexed && m_showingIndexedFiles && !m_results.isEmpty();

    if (m_query != normalizedQuery) {
        m_query = normalizedQuery;
        emit everythingQueryChanged();
    }
    m_category = normalizedCategory.isEmpty() ? QStringLiteral("all") : normalizedCategory;
    m_limit = qBound(1, limit, 1000);
    m_candidateLimit = qMin(5000, qMax(m_limit + 1, m_limit * 4));
    m_rawResultLimit = qMin(20000, qMax(5000, m_candidateLimit * 5));
    m_processedRawResultCount = 0;
    m_outputBuffer.clear();
    m_seenPaths.clear();
    m_candidates.clear();
    if (!retainIndexedPage) {
        m_results.clear();
        m_indexedFilesHaveNextPage = false;
    }
    m_truncated = false;
    m_showingIndexedFiles = indexed;
    m_indexedFilesEmpty = false;
    m_stoppedAfterEnoughCandidates = false;
    if (!retainIndexedPage)
        emit everythingResultsChanged();
    setEverythingErrorMessage({});
}

void GlobalSearchManager::searchIndexedFiles(const QString &query, const QString &category,
                                            const QString &sortKey, int page, int pageSize)
{
    beginSearch(query, category, pageSize, true);
    setEverythingSearching(true);
    setEverythingStatusText(QStringLiteral("正在读取本地索引…"));
    prepareIndexInBackground();

    const auto cancelled = std::make_shared<std::atomic_bool>(false);
    m_indexQueryCancelled = cancelled;
    m_indexSearchPool.start([this, cancelled, path = m_indexDatabasePath, text = m_query,
                             category = m_category, sortKey, page = qMax(0, page), limit = m_limit] {
        if (cancelled->load())
            return;
        auto result = readIndexedPage(path, text, category, sortKey, limit, page, *cancelled);
        if (cancelled->load())
            return;

        QMetaObject::invokeMethod(this, [this, cancelled, result = std::move(result)]() mutable {
            if (cancelled->load())
                return;
            m_indexQueryCancelled.reset();
            if (result.catalogEmpty && !m_query.isEmpty() && m_available) {
                searchEverything(m_query, m_category, m_limit);
                return;
            }

            m_results = std::move(result.rows);
            m_indexedFilesEmpty = result.catalogEmpty;
            m_indexedFilesHaveNextPage = result.hasNextPage;
            emit everythingResultsChanged();
            setEverythingSearching(false);
            if (!result.error.isEmpty()) {
                setEverythingErrorMessage(result.error);
                setEverythingStatusText(result.error);
            } else if (result.catalogEmpty) {
                setEverythingStatusText(QStringLiteral("还没有离线清单"));
            } else if (m_results.isEmpty()) {
                setEverythingStatusText(QStringLiteral("当前筛选条件下没有已索引的项目。"));
            } else {
                setEverythingStatusText(QStringLiteral("已索引的文件和文件夹"));
            }
        }, Qt::QueuedConnection);
    });
}

void GlobalSearchManager::prepareIndexInBackground()
{
    if (m_indexDatabasePath.isEmpty() || m_preparingIndex
        || (m_lastIndexPreparation.isValid() && m_lastIndexPreparation.elapsed() < 5000)) {
        return;
    }

    m_preparingIndex = true;
    QTimer::singleShot(300, this, [this, path = m_indexDatabasePath] {
        m_indexPreparationPool.start([this, path] {
            QuickSearchCache::prepareCache(path, m_stopIndexPreparation);
            QMetaObject::invokeMethod(this, [this] {
                m_preparingIndex = false;
                m_lastIndexPreparation.start();
            }, Qt::QueuedConnection);
        });
    });
}

void GlobalSearchManager::searchEverything(const QString &query,
                                           const QString &category,
                                           int limit)
{
    beginSearch(query, category, limit, false);

    const QString predicate = spotlightNamePredicate(m_query);
    if (m_query.isEmpty() || predicate.isEmpty()) {
        setEverythingSearching(false);
        setEverythingStatusText(QStringLiteral("请输入有效的文件名关键词。"));
        return;
    }

    if (!m_available) {
        const QString error = QStringLiteral(
            "Spotlight 全盘搜索服务不可用，请确认系统已启用 Spotlight。");
        setEverythingSearching(false);
        setEverythingErrorMessage(error);
        setEverythingStatusText(error);
        return;
    }

    QProcess *process = new QProcess(this);
    m_process = process;
    process->setProcessChannelMode(QProcess::SeparateChannels);

    connect(process, &QProcess::readyReadStandardOutput, this, [this, process]() {
        if (process == m_process) {
            consumeOutput(process);
        }
    });
    connect(process,
            &QProcess::errorOccurred,
            this,
            [this, process](QProcess::ProcessError error) {
                if (process != m_process || m_stoppedAfterEnoughCandidates) {
                    return;
                }
                if (error == QProcess::FailedToStart) {
                    failSearch(process,
                               QStringLiteral("无法启动 Spotlight 搜索，请检查 mdfind 是否可用。"));
                }
            });
    connect(process,
            qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
            this,
            [this, process](int exitCode, QProcess::ExitStatus exitStatus) {
                if (process != m_process) {
                    process->deleteLater();
                    return;
                }
                completeSearch(process, exitCode, exitStatus == QProcess::CrashExit);
            });

    setEverythingSearching(true);
    setEverythingStatusText(
        QStringLiteral("正在通过 Spotlight 搜索整个 Mac：%1").arg(m_query));
    process->start(m_mdfindExecutable,
                   {QStringLiteral("-0"), predicate},
                   QIODevice::ReadOnly);
}

void GlobalSearchManager::clearEverythingSearch()
{
    detachAndStopCurrentProcess();
    abandonIndexQuery();
    const bool queryChanged = !m_query.isEmpty();
    m_query.clear();
    m_outputBuffer.clear();
    m_seenPaths.clear();
    m_candidates.clear();
    m_results.clear();
    m_truncated = false;
    m_showingIndexedFiles = false;
    m_indexedFilesEmpty = false;
    m_indexedFilesHaveNextPage = false;
    m_stoppedAfterEnoughCandidates = false;
    m_processedRawResultCount = 0;
    if (queryChanged) {
        emit everythingQueryChanged();
    }
    emit everythingResultsChanged();
    setEverythingSearching(false);
    setEverythingErrorMessage({});
    setEverythingStatusText(m_available
                                ? QStringLiteral("输入关键词，立即搜索整个 Mac。")
                                : QStringLiteral("Spotlight 全盘索引不可用。"));
}

void GlobalSearchManager::cancelEverythingSearch()
{
    if (!m_process && !m_searching) {
        return;
    }
    detachAndStopCurrentProcess();
    abandonIndexQuery();
    setEverythingSearching(false);
    setEverythingStatusText(QStringLiteral("已停止全盘搜索。"));
}

void GlobalSearchManager::abandonIndexQuery()
{
    if (m_indexQueryCancelled)
        m_indexQueryCancelled->store(true);
    m_indexQueryCancelled.reset();
    m_indexSearchPool.clear();
}

void GlobalSearchManager::consumeOutput(QProcess *process)
{
    m_outputBuffer += process->readAllStandardOutput();
    if (m_stoppedAfterEnoughCandidates) {
        m_outputBuffer.clear();
        return;
    }

    qsizetype terminator = m_outputBuffer.indexOf('\0');
    while (terminator >= 0) {
        const QByteArray pathBytes = m_outputBuffer.left(terminator);
        m_outputBuffer.remove(0, terminator + 1);
        if (!pathBytes.isEmpty()) {
            ++m_processedRawResultCount;
            appendCandidate(QString::fromUtf8(pathBytes));
        }

        if (m_candidates.size() >= m_candidateLimit
            || m_processedRawResultCount >= m_rawResultLimit) {
            m_truncated = true;
            m_stoppedAfterEnoughCandidates = true;
            process->kill();
            break;
        }
        terminator = m_outputBuffer.indexOf('\0');
    }
}

void GlobalSearchManager::appendCandidate(const QString &path)
{
    const QString normalizedPath = QDir::cleanPath(path);
    if (normalizedPath.isEmpty() || m_seenPaths.contains(normalizedPath)) {
        return;
    }

    const QFileInfo info(normalizedPath);
    if (!info.exists()) {
        return;
    }

    const bool isDirectory = info.isDir();
    const QString suffix = info.suffix().toLower();
    if (!matchesCategory(suffix, isDirectory)) {
        return;
    }

    const QString name = info.fileName().isEmpty() ? normalizedPath : info.fileName();
    m_seenPaths.insert(normalizedPath);
    const qint64 sizeBytes = isDirectory ? 0 : info.size();
    QVariantMap item;
    item.insert(QStringLiteral("path"), normalizedPath);
    item.insert(QStringLiteral("name"), name);
    item.insert(QStringLiteral("directoryPath"), info.absolutePath());
    item.insert(QStringLiteral("suffix"), suffix);
    item.insert(QStringLiteral("sizeBytes"), sizeBytes);
    item.insert(QStringLiteral("sizeText"), isDirectory ? QStringLiteral("—")
                                                         : formattedSize(sizeBytes));
    item.insert(QStringLiteral("modifiedAt"),
                info.lastModified().isValid()
                    ? info.lastModified().toString(QStringLiteral("yyyy-MM-dd HH:mm"))
                    : QString());
    item.insert(QStringLiteral("kind"), kindLabel(suffix, isDirectory));
    item.insert(QStringLiteral("isDirectory"), isDirectory);
    item.insert(QStringLiteral("source"), QStringLiteral("spotlight"));
    item.insert(QStringLiteral("score"), scorePath(normalizedPath, name));
    m_candidates.push_back(item);
}

void GlobalSearchManager::completeSearch(QProcess *process, int exitCode, bool crashed)
{
    consumeOutput(process);
    if (!m_stoppedAfterEnoughCandidates && !m_outputBuffer.isEmpty()) {
        appendCandidate(QString::fromUtf8(m_outputBuffer));
    }
    m_outputBuffer.clear();

    const bool stoppedForLimit = m_stoppedAfterEnoughCandidates;
    const QString standardError = QString::fromUtf8(process->readAllStandardError()).trimmed();
    m_process = nullptr;
    process->deleteLater();

    if (!stoppedForLimit && (crashed || exitCode != 0)) {
        const QString detail = standardError.left(400);
        const QString error = detail.isEmpty()
                                  ? QStringLiteral("Spotlight 搜索失败（退出码 %1）。").arg(exitCode)
                                  : QStringLiteral("Spotlight 搜索失败：%1").arg(detail);
        setEverythingSearching(false);
        setEverythingErrorMessage(error);
        setEverythingStatusText(error);
        return;
    }

    publishCandidates();
    setEverythingSearching(false);
    setEverythingErrorMessage({});
    if (m_truncated) {
        if (m_results.isEmpty()) {
            setEverythingStatusText(
                QStringLiteral("搜索范围过大，已检查前 %1 条候选；请增加关键词。")
                    .arg(m_processedRawResultCount));
        } else {
            setEverythingStatusText(
                QStringLiteral("全盘命中较多，已展示 %1 项；请增加关键词以继续缩小范围。")
                    .arg(m_results.size()));
        }
    } else if (m_results.isEmpty()) {
        setEverythingStatusText(QStringLiteral("没有在全盘找到“%1”。").arg(m_query));
    } else {
        setEverythingStatusText(QStringLiteral("已在全盘找到 %1 项。").arg(m_results.size()));
    }
}

void GlobalSearchManager::failSearch(QProcess *process, const QString &message)
{
    if (process != m_process) {
        return;
    }
    m_process = nullptr;
    process->disconnect(this);
    process->deleteLater();
    setEverythingSearching(false);
    setEverythingErrorMessage(message);
    setEverythingStatusText(message);
}

void GlobalSearchManager::detachAndStopCurrentProcess()
{
    if (!m_process) {
        return;
    }
    QProcess *process = m_process;
    m_process = nullptr;
    process->disconnect(this);
    if (process->state() != QProcess::NotRunning) {
        connect(process,
                qOverload<int, QProcess::ExitStatus>(&QProcess::finished),
                process,
                &QObject::deleteLater);
        connect(process,
                &QProcess::errorOccurred,
                process,
                [process](QProcess::ProcessError error) {
                    if (error == QProcess::FailedToStart) {
                        process->deleteLater();
                    }
                });
        process->kill();
    }
    if (process->state() == QProcess::NotRunning) {
        process->deleteLater();
    }
}

void GlobalSearchManager::publishCandidates()
{
    std::stable_sort(m_candidates.begin(),
                     m_candidates.end(),
                     [](const QVariant &leftValue, const QVariant &rightValue) {
                         const QVariantMap left = leftValue.toMap();
                         const QVariantMap right = rightValue.toMap();
                         const int leftScore = left.value(QStringLiteral("score")).toInt();
                         const int rightScore = right.value(QStringLiteral("score")).toInt();
                         if (leftScore != rightScore) {
                             return leftScore > rightScore;
                         }
                         const QString leftName = left.value(QStringLiteral("name")).toString();
                         const QString rightName = right.value(QStringLiteral("name")).toString();
                         if (leftName.size() != rightName.size()) {
                             return leftName.size() < rightName.size();
                         }
                         return leftName.localeAwareCompare(rightName) < 0;
                     });

    if (m_candidates.size() > m_limit) {
        m_truncated = true;
        m_candidates.erase(m_candidates.begin() + m_limit, m_candidates.end());
    }
    m_results = m_candidates;
    emit everythingResultsChanged();
}

void GlobalSearchManager::setEverythingSearching(bool searching)
{
    if (m_searching == searching) {
        return;
    }
    m_searching = searching;
    emit everythingSearchingChanged();
}

void GlobalSearchManager::setEverythingStatusText(const QString &text)
{
    if (m_statusText == text) {
        return;
    }
    m_statusText = text;
    emit everythingStatusTextChanged();
}

void GlobalSearchManager::setEverythingErrorMessage(const QString &message)
{
    if (m_errorMessage == message) {
        return;
    }
    m_errorMessage = message;
    emit everythingErrorMessageChanged();
}

bool GlobalSearchManager::matchesCategory(const QString &suffix, bool isDirectory) const
{
    if (m_category == QStringLiteral("all")) {
        return true;
    }
    if (m_category == QStringLiteral("folder") || m_category == QStringLiteral("folders")) {
        return isDirectory;
    }
    if (m_category == QStringLiteral("file") || m_category == QStringLiteral("files")) {
        return !isDirectory;
    }
    if (isDirectory) {
        return false;
    }

    const QStringList suffixes = categoryExtensions(m_category);
    return suffixes.isEmpty() || suffixes.contains(suffix);
}

int GlobalSearchManager::scorePath(const QString &path, const QString &name) const
{
    const QString normalizedQuery = m_query.toLower();
    const QString lowerName = name.toLower();
    const QString lowerPath = path.toLower();
    int score = 0;
    if (lowerName == normalizedQuery) {
        score += 10000;
    } else if (lowerName.startsWith(normalizedQuery)) {
        score += 6000;
    } else if (lowerName.contains(normalizedQuery)) {
        score += 3500;
    } else if (lowerPath.contains(normalizedQuery)) {
        score += 1200;
    }

    for (const QString &token : simpleSearchTokens(normalizedQuery)) {
        if (lowerName == token) {
            score += 1200;
        } else if (lowerName.startsWith(token)) {
            score += 700;
        } else if (lowerName.contains(token)) {
            score += 400;
        } else if (lowerPath.contains(token)) {
            score += 120;
        }
    }
    return score;
}
