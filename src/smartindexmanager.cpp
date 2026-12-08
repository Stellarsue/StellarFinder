#include "smartindexmanager.h"
#include "quicksearchcache.h"

#include <algorithm>
#include <utility>

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QFileInfoList>
#include <QLockFile>
#include <QLocale>
#include <QMap>
#include <QRegularExpression>
#include <QSet>
#include <QSqlError>
#include <QSqlQuery>
#include <QSqlRecord>
#include <QStandardPaths>
#include <QTimeZone>
#include <QUuid>

namespace {

constexpr qint64 kMaxTextExtractBytes = 1024 * 1024;
constexpr qint64 kMaxHashFileBytes = 16 * 1024 * 1024;
constexpr int kBatchSize = 4;
constexpr int kScanBatchSize = 4;
constexpr int kSemanticResultLimit = 50;
constexpr int kFileSearchResultLimit = 200;
constexpr qint64 kLargeFileThresholdBytes = 100LL * 1024LL * 1024LL;

bool isGeneratedDirectoryName(const QString &name)
{
    static const QSet<QString> generatedNames = {
        QStringLiteral(".git"),       QStringLiteral(".svn"),
        QStringLiteral(".hg"),        QStringLiteral(".cache"),
        QStringLiteral(".gradle"),    QStringLiteral(".venv"),
        QStringLiteral("venv"),       QStringLiteral("__pycache__"),
        QStringLiteral("node_modules"), QStringLiteral("pods"),
        QStringLiteral("deriveddata"),  QStringLiteral(".build"),
        QStringLiteral("build"),        QStringLiteral("dist"),
        QStringLiteral("out"),          QStringLiteral("target"),
    };
    return generatedNames.contains(name.toLower());
}

QString displayNameForPath(const QString &path)
{
    const QFileInfo info(path);
    return info.fileName().isEmpty() ? path : info.fileName();
}

QString normalizedTimestamp(const QDateTime &dateTime)
{
    return dateTime.toUTC().toString(Qt::ISODate);
}

QString formattedSize(qint64 bytes)
{
    return QLocale().formattedDataSize(bytes, 1, QLocale::DataSizeIecFormat);
}

bool executeStatement(QSqlQuery &query, const QString &statement, QString *errorMessage = nullptr)
{
    if (query.exec(statement)) {
        return true;
    }

    if (errorMessage) {
        *errorMessage = query.lastError().text();
    }
    return false;
}

bool isBinaryPayload(const QByteArray &payload)
{
    if (payload.isEmpty()) {
        return false;
    }

    int suspiciousBytes = 0;
    for (const char byte : payload) {
        const unsigned char value = static_cast<unsigned char>(byte);
        if (value == 0) {
            return true;
        }

        if (value < 9 || (value > 13 && value < 32)) {
            ++suspiciousBytes;
        }
    }

    return suspiciousBytes > payload.size() / 12;
}

QStringList tokenizeQuery(const QString &query)
{
    QString normalized = query.simplified().toLower();
    if (normalized.isEmpty()) {
        return {};
    }

    normalized.replace(QRegularExpression(QStringLiteral(
                           "(?:最近|过去)\\s*\\d+\\s*(?:天|日|周|个月|月)")),
                       QStringLiteral(" "));

    static const QStringList intentPhrases = {
        QStringLiteral("请帮我"),       QStringLiteral("出现在哪些"),
        QStringLiteral("出现在哪里"), QStringLiteral("相关的"),
        QStringLiteral("有关的"),       QStringLiteral("新增的"),
        QStringLiteral("修改的"),       QStringLiteral("帮我"),
        QStringLiteral("找出"),         QStringLiteral("找到"),
        QStringLiteral("查找"),         QStringLiteral("搜索"),
        QStringLiteral("显示"),         QStringLiteral("打开"),
        QStringLiteral("所有"),         QStringLiteral("哪些"),
        QStringLiteral("哪个"),         QStringLiteral("关于"),
        QStringLiteral("相关"),         QStringLiteral("出现"),
        QStringLiteral("在哪里"),       QStringLiteral("在哪"),
        QStringLiteral("新增"),         QStringLiteral("修改"),
        QStringLiteral("一下"),         QStringLiteral("里面"),
        QStringLiteral("中的"),         QStringLiteral("文件"),
        QStringLiteral("资料"),         QStringLiteral("文档"),
        QStringLiteral("某个"),         QStringLiteral("一个"),
        QStringLiteral("今天"),         QStringLiteral("昨天"),
        QStringLiteral("本周"),         QStringLiteral("上周"),
        QStringLiteral("本月"),         QStringLiteral("上个月"),
        QStringLiteral("上月"),         QStringLiteral("今年"),
        QStringLiteral("去年"),         QStringLiteral("请"),
        QStringLiteral("的"),
    };
    for (const QString &phrase : intentPhrases) {
        normalized.replace(phrase, QStringLiteral(" "), Qt::CaseInsensitive);
    }

    normalized.replace(QRegularExpression(QStringLiteral("(?:以及|或者|和|与|或|但)")),
                       QStringLiteral(" "));

    QStringList tokens = normalized.split(
        QRegularExpression(QStringLiteral("[\\s,，。；;、|/：:！!？?‘’“”\\\"'（）()【】\\[\\]]+")),
        Qt::SkipEmptyParts);
    tokens.erase(std::remove_if(tokens.begin(),
                                tokens.end(),
                                [](const QString &token) {
                                    return token == QStringLiteral("的")
                                           || token == QStringLiteral("里")
                                           || token == QStringLiteral("个")
                                           || token == QStringLiteral("我");
                                }),
                 tokens.end());
    tokens.removeDuplicates();
    if (tokens.size() > 16)
        tokens.resize(16);
    return tokens;
}

struct QueryTimeRange {
    QString startUtc;
    QString endUtc;

    bool isActive() const { return !startUtc.isEmpty() || !endUtc.isEmpty(); }
};

QueryTimeRange timeRangeForQuery(const QString &query)
{
    QueryTimeRange range;
    const QDateTime now = QDateTime::currentDateTime();
    const QTimeZone zone = now.timeZone();

    const QRegularExpression rollingExpression(QStringLiteral(
        "(?:最近|过去)\\s*(\\d+)\\s*(天|日|周|个月|月)"));
    const QRegularExpressionMatch rollingMatch = rollingExpression.match(query);
    if (rollingMatch.hasMatch()) {
        const int amount = qBound(1LL, rollingMatch.captured(1).toLongLong(), 3650LL);
        const QString unit = rollingMatch.captured(2);
        QDateTime start = now;
        if (unit == QStringLiteral("周")) {
            start = start.addDays(-7 * amount);
        } else if (unit == QStringLiteral("个月") || unit == QStringLiteral("月")) {
            start = start.addMonths(-amount);
        } else {
            start = start.addDays(-amount);
        }
        range.startUtc = normalizedTimestamp(start.toUTC());
        return range;
    }

    if (query.contains(QStringLiteral("今天"))) {
        range.startUtc = normalizedTimestamp(QDateTime(now.date(), QTime(0, 0), zone).toUTC());
        return range;
    }

    if (query.contains(QStringLiteral("昨天"))) {
        range.startUtc = normalizedTimestamp(now.date().addDays(-1).startOfDay(zone));
        range.endUtc = normalizedTimestamp(now.date().startOfDay(zone));
        return range;
    }

    if (query.contains(QStringLiteral("上个月")) || query.contains(QStringLiteral("上月"))
        || query.contains(QStringLiteral("本月"))) {
        const QDate monthStart(now.date().year(), now.date().month(), 1);
        if (query.contains(QStringLiteral("本月"))) {
            range.startUtc = normalizedTimestamp(monthStart.startOfDay(zone));
        } else {
            range.startUtc = normalizedTimestamp(monthStart.addMonths(-1).startOfDay(zone));
            range.endUtc = normalizedTimestamp(monthStart.startOfDay(zone));
        }
        return range;
    }

    if (query.contains(QStringLiteral("本周"))) {
        const QDate weekStart = now.date().addDays(1 - now.date().dayOfWeek());
        range.startUtc = normalizedTimestamp(QDateTime(weekStart, QTime(0, 0), zone).toUTC());
        return range;
    }

    if (query.contains(QStringLiteral("上周"))) {
        const QDate thisWeekStart = now.date().addDays(1 - now.date().dayOfWeek());
        range.startUtc = normalizedTimestamp(
            QDateTime(thisWeekStart.addDays(-7), QTime(0, 0), zone).toUTC());
        range.endUtc = normalizedTimestamp(QDateTime(thisWeekStart, QTime(0, 0), zone).toUTC());
        return range;
    }

    if (query.contains(QStringLiteral("去年"))) {
        range.startUtc = normalizedTimestamp(
            QDateTime(QDate(now.date().year() - 1, 1, 1), QTime(0, 0), zone).toUTC());
        range.endUtc = normalizedTimestamp(
            QDateTime(QDate(now.date().year(), 1, 1), QTime(0, 0), zone).toUTC());
        return range;
    }

    if (query.contains(QStringLiteral("今年"))) {
        range.startUtc = normalizedTimestamp(
            QDateTime(QDate(now.date().year(), 1, 1), QTime(0, 0), zone).toUTC());
    }
    return range;
}

QString normalizedSnippet(QString text)
{
    text.replace(QRegularExpression(QStringLiteral("\\s+")), QStringLiteral(" "));
    return text.trimmed();
}

QString makePreviewSnippet(const QString &text, const QStringList &tokens)
{
    const QString cleaned = normalizedSnippet(text);
    if (cleaned.isEmpty()) {
        return {};
    }

    constexpr int kPreviewLength = 118;
    int bestIndex = -1;
    for (const QString &token : tokens) {
        const int index = cleaned.indexOf(token, 0, Qt::CaseInsensitive);
        if (index >= 0 && (bestIndex < 0 || index < bestIndex)) {
            bestIndex = index;
        }
    }

    if (bestIndex < 0) {
        return cleaned.left(kPreviewLength);
    }

    const int start = qMax(0, bestIndex - 28);
    const QString snippet = cleaned.mid(start, kPreviewLength);
    return start > 0 ? QStringLiteral("…") + snippet : snippet;
}

struct GraphFile {
    QString path;
    QString name;
    QString directoryPath;
    QString suffix;
    QString kind;
    QString contentHash;
    QString textSample;
    QString modifiedAt;
    int extractedCharCount = 0;
    qint64 sizeBytes = 0;
};

QVariantMap makeGraphNode(const QString &title,
                          const QString &subtitle,
                          qreal x,
                          qreal y,
                          int size,
                          const QString &color,
                          const QString &border,
                          const QString &kind = QString(),
                          const QString &path = QString())
{
    QVariantMap node;
    node.insert(QStringLiteral("title"), title);
    node.insert(QStringLiteral("subtitle"), subtitle);
    node.insert(QStringLiteral("x"), x);
    node.insert(QStringLiteral("y"), y);
    node.insert(QStringLiteral("size"), size);
    node.insert(QStringLiteral("color"), color);
    node.insert(QStringLiteral("border"), border);
    node.insert(QStringLiteral("kind"), kind);
    node.insert(QStringLiteral("path"), path);
    return node;
}

QVariantMap makeGraphLink(int from, int to, const QString &kind)
{
    return {{QStringLiteral("from"), from},
            {QStringLiteral("to"), to},
            {QStringLiteral("kind"), kind}};
}

QSet<QString> contentShingles(const QString &text)
{
    QSet<QString> shingles;
    QString segment;
    const auto appendSegment = [&shingles, &segment]() {
        if (segment.size() >= 3) {
            for (int index = 0; index + 3 <= segment.size(); ++index) {
                shingles.insert(segment.mid(index, 3));
            }
        }
        segment.clear();
    };

    for (const QChar character : text.toLower()) {
        if (character.isLetterOrNumber()) {
            segment.append(character);
        } else {
            appendSegment();
        }
    }
    appendSegment();
    return shingles;
}

bool hasSimilarContent(const QString &leftText, const QString &rightText)
{
    const QSet<QString> left = contentShingles(leftText);
    const QSet<QString> right = contentShingles(rightText);
    if (left.size() < 8 || right.size() < 8) {
        return false;
    }

    int sharedCount = 0;
    for (const QString &shingle : left) {
        if (right.contains(shingle)) {
            ++sharedCount;
        }
    }
    return sharedCount >= 8
           && static_cast<qreal>(sharedCount) / qMin(left.size(), right.size()) >= 0.55;
}

} // namespace

SmartIndexManager::SmartIndexManager(QObject *parent)
    : SmartIndexManager(QString(), parent)
{
}

SmartIndexManager::SmartIndexManager(const QString &databasePath, QObject *parent)
    : SmartIndexManager(databasePath, InitialSummary::Immediate, parent)
{
}

SmartIndexManager::SmartIndexManager(const QString &databasePath, InitialSummary initialSummary,
                                     QObject *parent)
    : QObject(parent)
    , m_connectionName(QStringLiteral("smart_index_%1")
                           .arg(reinterpret_cast<quintptr>(this), 0, 16))
    , m_databasePath(databasePath.trimmed().isEmpty() ? defaultDatabasePath() : databasePath)
    , m_operationLock(std::make_unique<QLockFile>(m_databasePath
                                                   + QStringLiteral(".operation.lock")))
{
    // A full metadata scan can legitimately run for hours. Only process-liveness,
    // never lock-file age, should decide whether another writer may take over.
    m_operationLock->setStaleLockTime(0);
    m_batchTimer.setInterval(0);
    connect(&m_batchTimer, &QTimer::timeout, this, &SmartIndexManager::processNextBatch);
    m_scanTimer.setInterval(0);
    connect(&m_scanTimer, &QTimer::timeout, this, &SmartIndexManager::processNextScanBatch);
    m_semanticSearchPool.setMaxThreadCount(1);

    if (initialSummary == InitialSummary::Immediate) {
        const bool databaseReady = openDatabase();
        if (databaseReady)
            refreshSummaryData();
        updateInitialStatus(databaseReady);
        setInitialSummaryReady();
    }
}

SmartIndexManager::~SmartIndexManager()
{
    cancelSemanticSearch();
    m_initialSummaryPool.waitForDone();
    m_semanticSearchPool.waitForDone();
    releaseOperationLock();
    if (m_database.isValid()) {
        m_database.close();
        m_database = {};
        QSqlDatabase::removeDatabase(m_connectionName);
    }
}

bool SmartIndexManager::initialSummaryReady() const
{
    return m_initialSummaryReady;
}

void SmartIndexManager::loadInitialSummary()
{
    if (m_initialSummaryReady || m_initialSummaryLoading)
        return;

    m_initialSummaryLoading = true;
    if (!m_scanning && !m_indexing)
        setStatusText(QStringLiteral("正在读取智能索引…"));
    m_initialSummaryPool.start([this, path = m_databasePath,
                                connectionName = m_connectionName + QStringLiteral("_initial")] {
        QString error;
        SummarySnapshot summary;
        std::optional<LastScanState> scanState;
        if (QFileInfo::exists(path)) {
            {
                auto database = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), connectionName);
                database.setDatabaseName(path);
                database.setConnectOptions(QStringLiteral("QSQLITE_OPEN_READONLY"));
                if (database.open() && database.transaction()) {
                    scanState = loadLastScanState(database);
                    summary = loadSummarySnapshot(database);
                    database.rollback();
                } else {
                    error = database.lastError().text();
                }
            }
            QSqlDatabase::removeDatabase(connectionName);
        }

        QMetaObject::invokeMethod(this, [this, error = std::move(error), scanState = std::move(scanState),
                                         summary = std::move(summary)] {
            m_initialSummaryLoading = false;
            // A completed scan can have published newer results.
            if (m_initialSummaryReady)
                return;

            const bool idle = !m_scanning && !m_indexing;
            if (idle && scanState)
                applyLastScanState(*scanState);
            if (error.isEmpty())
                applySummarySnapshot(summary);
            if (idle) {
                if (!error.isEmpty() && m_lastErrorMessage.isEmpty())
                    setLastErrorMessage(error);
                updateInitialStatus(error.isEmpty());
            }
            setInitialSummaryReady();
        }, Qt::QueuedConnection);
    });
}

void SmartIndexManager::updateInitialStatus(bool databaseReady)
{
    if (databaseReady) {
        if (m_scannedDirectoryCount > 0 || m_scannedFileCount > 0) {
            setStatusText(QStringLiteral("最近一次扫描发现 %1 个文件，覆盖 %2 个文件夹。")
                              .arg(m_scannedFileCount)
                              .arg(m_scannedDirectoryCount));
        } else if (m_indexedFileCount > 0) {
            setStatusText(QStringLiteral("已建立 %1 个文件的索引。").arg(m_indexedFileCount));
        } else {
            setStatusText(QStringLiteral("尚未开始扫描。"));
        }
    } else {
        setStatusText(QStringLiteral("索引数据库初始化失败。"));
    }
}

void SmartIndexManager::setInitialSummaryReady()
{
    if (m_initialSummaryReady)
        return;

    m_initialSummaryReady = true;
    emit initialSummaryReadyChanged();
}

bool SmartIndexManager::indexing() const
{
    return m_indexing;
}

bool SmartIndexManager::scanning() const
{
    return m_scanning;
}

QString SmartIndexManager::statusText() const
{
    return m_statusText;
}

QString SmartIndexManager::currentRootPath() const
{
    return m_currentRootPath;
}

QString SmartIndexManager::homeDirectory() const
{
    return QDir::homePath();
}

QString SmartIndexManager::fullScanRoot() const
{
    return QDir::rootPath();
}

QString SmartIndexManager::databasePath() const
{
    return m_databasePath;
}

QString SmartIndexManager::semanticQuery() const
{
    return m_semanticQuery;
}

QString SmartIndexManager::fileSearchQuery() const
{
    return m_fileSearchQuery;
}

QString SmartIndexManager::lastIndexedPath() const
{
    return m_lastIndexedPath;
}

QString SmartIndexManager::currentScanPath() const
{
    return m_currentScanPath;
}

QString SmartIndexManager::lastErrorMessage() const
{
    return m_lastErrorMessage;
}

int SmartIndexManager::queuedFileCount() const
{
    return m_queuedFileCount;
}

int SmartIndexManager::processedFileCount() const
{
    return m_processedFileCount;
}

int SmartIndexManager::scannedDirectoryCount() const
{
    return m_scannedDirectoryCount;
}

int SmartIndexManager::scannedFileCount() const
{
    return m_scannedFileCount;
}

int SmartIndexManager::discoveredDirectoryCount() const
{
    return m_discoveredDirectoryCount;
}

int SmartIndexManager::pendingDirectoryCount() const
{
    return m_pendingDirectoryCount;
}

int SmartIndexManager::skippedDirectoryCount() const
{
    return m_skippedDirectoryCount;
}

int SmartIndexManager::scanProgressMaximum() const
{
    return qMax(1, m_discoveredDirectoryCount);
}

int SmartIndexManager::scanProgressValue() const
{
    return qMin(m_scannedDirectoryCount, scanProgressMaximum());
}

bool SmartIndexManager::hasScanResults() const
{
    return m_scanning || m_scannedDirectoryCount > 0 || m_scannedFileCount > 0;
}

int SmartIndexManager::currentRunIndexedCount() const
{
    return m_currentRunIndexedCount;
}

int SmartIndexManager::currentRunExtractedTextCount() const
{
    return m_currentRunExtractedTextCount;
}

int SmartIndexManager::indexedFileCount() const
{
    return m_indexedFileCount;
}

int SmartIndexManager::extractedTextFileCount() const
{
    return m_extractedTextFileCount;
}

int SmartIndexManager::duplicateGroupCount() const
{
    return m_duplicateGroupCount;
}

int SmartIndexManager::duplicateFileCount() const
{
    return m_duplicateFileCount;
}

int SmartIndexManager::messyFileCount() const
{
    return m_messyFileCount;
}

int SmartIndexManager::recentFileCount() const
{
    return m_recentFileCount;
}

int SmartIndexManager::largeFileCount() const
{
    return m_largeFileCount;
}

int SmartIndexManager::intelligenceScore() const
{
    if (m_scannedFileCount <= 0 && m_indexedFileCount <= 0) {
        return 0;
    }

    const int knownFiles = qMax(m_scannedFileCount, m_indexedFileCount);
    const qreal indexCoverage = knownFiles > 0
                                    ? qMin<qreal>(1.0, qreal(m_indexedFileCount) / knownFiles)
                                    : 0.0;
    const qreal textCoverage = m_indexedFileCount > 0
                                   ? qMin<qreal>(1.0,
                                                 qreal(m_extractedTextFileCount)
                                                     / m_indexedFileCount)
                                   : 0.0;
    const int score = 20 + qRound(indexCoverage * 55.0) + qRound(textCoverage * 25.0);
    return qBound(0, score, 100);
}

qint64 SmartIndexManager::indexedTotalBytes() const
{
    return m_indexedTotalBytes;
}

qint64 SmartIndexManager::largeFileBytes() const
{
    return m_largeFileBytes;
}

qint64 SmartIndexManager::potentialCleanupBytes() const
{
    return m_potentialCleanupBytes;
}

QVariantList SmartIndexManager::topDirectories() const
{
    return m_topDirectories;
}

QVariantList SmartIndexManager::topFileTypes() const
{
    return m_topFileTypes;
}

QVariantList SmartIndexManager::recentRuns() const
{
    return m_recentRuns;
}

QVariantList SmartIndexManager::cleanupCandidates() const
{
    return m_cleanupCandidates;
}

QVariantList SmartIndexManager::recentFiles() const
{
    return m_recentFiles;
}

QVariantList SmartIndexManager::semanticResults() const
{
    return m_semanticResults;
}

bool SmartIndexManager::semanticSearching() const
{
    return bool(m_semanticSearchCancelled);
}

bool SmartIndexManager::semanticResultsTruncated() const
{
    return m_semanticResultsTruncated;
}

QString SmartIndexManager::semanticSearchError() const
{
    return m_semanticSearchError;
}

QVariantList SmartIndexManager::fileSearchResults() const
{
    return m_fileSearchResults;
}

QString SmartIndexManager::graphFocusPath() const
{
    return m_graphFocusPath;
}

QString SmartIndexManager::graphFocusLabel() const
{
    return m_graphFocusLabel;
}

QVariantList SmartIndexManager::graphNodes() const
{
    return m_graphNodes;
}

QVariantList SmartIndexManager::graphLinks() const
{
    return m_graphLinks;
}

QVariantList SmartIndexManager::graphHighlights() const
{
    return m_graphHighlights;
}

QVariantList SmartIndexManager::graphRelatedItems() const
{
    return m_graphRelatedItems;
}

void SmartIndexManager::startIndexing(const QString &rootPath)
{
    startScan(rootPath);
}

void SmartIndexManager::indexHomeDirectory()
{
    startScan(homeDirectory());
}

void SmartIndexManager::startScan(const QString &rootPath)
{
    scanDirectory(rootPath, true);
}

void SmartIndexManager::scanFileNames(const QString &rootPath)
{
    scanDirectory(rootPath, false);
}

void SmartIndexManager::scanDirectory(const QString &rootPath, bool includeContent)
{
    const QString normalizedRootPath = normalizeDirectoryPath(rootPath);
    if (normalizedRootPath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("无法开始扫描：目录无效。"));
        return;
    }

    if (!openDatabase()) {
        setLastErrorMessage(QStringLiteral("无法打开扫描数据库。"));
        return;
    }

    if (m_indexing) {
        stopIndexing();
    }

    if (m_scanning) {
        stopScan();
    }

    if (!acquireOperationLock()) {
        return;
    }

    const bool rootChanged = m_currentRootPath != normalizedRootPath;
    m_currentRootPath = normalizedRootPath;
    m_currentScanPath = normalizedRootPath;
    m_indexSourceScanRunId = -1;
    m_indexCursorRowId = 0;
    m_pendingDirectoryPaths.clear();
    m_pendingDirectoryPaths.push_back(normalizedRootPath);
    m_nextPendingDirectoryIndex = 0;
    m_scannedDirectoryCount = 0;
    m_scannedFileCount = 0;
    m_discoveredDirectoryCount = 1;
    m_pendingDirectoryCount = 1;
    m_skippedDirectoryCount = 0;
    m_currentRunId = -1;
    m_currentScanRunId = -1;
    m_runToken = QUuid::createUuid().toString(QUuid::WithoutBraces);
    m_queuedFileCount = 0;
    m_processedFileCount = 0;
    m_currentRunIndexedCount = 0;
    m_currentRunExtractedTextCount = 0;
    m_lastIndexedPath.clear();
    m_contentIndexingEnabled = includeContent && normalizedRootPath != QDir::rootPath();
    m_runHadDatabaseError = false;
    setLastErrorMessage({});

    updateFileSearchResults({});

    QSqlQuery insertRun(m_database);
    insertRun.prepare(QStringLiteral(
        "INSERT INTO scan_runs (root_path, started_at_utc, status, discovered_directories) "
        "VALUES (?, ?, ?, ?)"));
    insertRun.addBindValue(normalizedRootPath);
    insertRun.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));
    insertRun.addBindValue(QStringLiteral("running"));
    insertRun.addBindValue(m_discoveredDirectoryCount);
    if (!insertRun.exec()) {
        const QString error = insertRun.lastError().text();
        setLastErrorMessage(error);
        setStatusText(QStringLiteral("无法创建分析任务：%1").arg(error));
        m_pendingDirectoryPaths.clear();
        m_pendingDirectoryCount = 0;
        releaseOperationLock();
        emit scanProgressChanged();
        return;
    } else {
        m_currentScanRunId = insertRun.lastInsertId().toInt();
    }

    if (rootChanged) {
        emit currentRootPathChanged();
    }
    emit progressChanged();
    emit scanProgressChanged();
    emit summaryChanged();

    setStatusText(m_contentIndexingEnabled
                      ? QStringLiteral("正在准备分析 %1 中的资料。").arg(normalizedRootPath)
                      : QStringLiteral("正在准备扫描 %1，建立文件清单。")
                            .arg(normalizedRootPath));
    setScanning(true);
    m_scanTimer.start();
}

void SmartIndexManager::startFullScan()
{
    startScan(fullScanRoot());
}

void SmartIndexManager::stopIndexing()
{
    if (!m_indexing) {
        return;
    }

    const bool scanAnalysis = m_contentIndexingEnabled;
    finishCurrentRun(QStringLiteral("cancelled"));
    setStatusText(scanAnalysis
                      ? QStringLiteral("分析已停止，已完成的结果仍可使用。")
                      : QStringLiteral("索引已停止。"));
}

void SmartIndexManager::stopScan()
{
    if (!m_scanning) {
        return;
    }

    finishCurrentScan(QStringLiteral("扫描已停止。"));
}

void SmartIndexManager::refreshSummary()
{
    if (m_initialSummaryReady)
        refreshSummaryData();
    else
        loadInitialSummary();
    if (!m_semanticQuery.isEmpty())
        searchSemanticInBackground(m_semanticQuery);
    if (!m_graphFocusPath.isEmpty()) {
        refreshRelationGraph(m_graphFocusPath);
    }
}

QString SmartIndexManager::formatBytes(qint64 bytes) const
{
    return formattedSize(bytes);
}

void SmartIndexManager::setSemanticQuery(const QString &query)
{
    const QString normalized = query.simplified();
    if (m_semanticQuery == normalized) {
        return;
    }

    m_semanticQuery = normalized;
    emit semanticQueryChanged();
}

void SmartIndexManager::setFileSearchQuery(const QString &query)
{
    const QString normalized = query.simplified();
    if (m_fileSearchQuery == normalized) {
        return;
    }

    m_fileSearchQuery = normalized;
    emit fileSearchQueryChanged();
}

void SmartIndexManager::searchSemantic(const QString &query)
{
    cancelSemanticSearch();
    setSemanticQuery(query);
    const std::atomic_bool cancelled{false};
    publishSemanticResults(loadSemanticResults(m_databasePath, m_semanticQuery, cancelled));
}

void SmartIndexManager::searchSemanticInBackground(const QString &query)
{
    cancelSemanticSearch();
    setSemanticQuery(query);
    if (m_semanticQuery.isEmpty()) {
        publishSemanticResults({});
        return;
    }

    const auto cancelled = std::make_shared<std::atomic_bool>(false);
    m_semanticSearchCancelled = cancelled;
    publishSemanticResults({});
    m_semanticSearchPool.start([this, path = m_databasePath, queryText = m_semanticQuery, cancelled] {
        auto result = loadSemanticResults(path, queryText, *cancelled);
        if (cancelled->load())
            return;
        QMetaObject::invokeMethod(this, [this, cancelled, result = std::move(result)]() mutable {
            if (cancelled->load())
                return;
            m_semanticSearchCancelled.reset();
            publishSemanticResults(std::move(result));
        }, Qt::QueuedConnection);
    });
}

void SmartIndexManager::cancelSemanticSearch()
{
    if (m_semanticSearchCancelled)
        m_semanticSearchCancelled->store(true);
    m_semanticSearchCancelled.reset();
    m_semanticSearchPool.clear();
}

void SmartIndexManager::publishSemanticResults(SemanticSearchResult result)
{
    m_semanticSearchError = std::move(result.error);
    m_semanticResultsTruncated = result.truncated;
    updateSemanticResults(result.rows);
    emit semanticSearchStateChanged();
}

void SmartIndexManager::searchFiles(const QString &query)
{
    setFileSearchQuery(query);
    if (!openDatabase()) {
        updateFileSearchResults({});
        return;
    }

    updateFileSearchResults(loadFileSearchResults(m_fileSearchQuery));
}

void SmartIndexManager::clearFileSearchResults()
{
    updateFileSearchResults({});
}

void SmartIndexManager::refreshRelationGraph(const QString &focusPath)
{
    QString normalizedFocus = normalizeDirectoryPath(focusPath);
    if (normalizedFocus.isEmpty()) {
        normalizedFocus = m_currentRootPath.isEmpty() ? homeDirectory() : m_currentRootPath;
    }

    const QString focusLabel = displayNameForPath(normalizedFocus);
    QVariantList nodes;
    QVariantList links;
    QVariantList highlights;
    QVariantList relatedItems;

    nodes.push_back(makeGraphNode(focusLabel,
                                  QStringLiteral("当前目录"),
                                  0.48,
                                  0.45,
                                  92,
                                  QStringLiteral("#DDEEFF"),
                                  QStringLiteral("#BCD8FF"),
                                  QStringLiteral("focus"), normalizedFocus));

    if (!openDatabase()) {
        updateGraphData(normalizedFocus, focusLabel, nodes, links, highlights, relatedItems);
        return;
    }

    const QString pathPrefix = normalizedFocus == QDir::rootPath()
                                   ? normalizedFocus : normalizedFocus + QStringLiteral("/");
    const QString pathUpperBound = normalizedFocus == QDir::rootPath()
                                       ? QStringLiteral("0") : normalizedFocus + QStringLiteral("0");
    int fileCount = 0;
    int textReadyCount = 0;
    qint64 totalBytes = 0;

    QSqlQuery summaryQuery(m_database);
    summaryQuery.prepare(QStringLiteral(
        "SELECT COUNT(*), "
        "COALESCE(SUM(size_bytes), 0) "
        "FROM scanned_files "
        "WHERE directory_path = ? OR (directory_path >= ? AND directory_path < ?)"));
    summaryQuery.addBindValue(normalizedFocus);
    summaryQuery.addBindValue(pathPrefix);
    summaryQuery.addBindValue(pathUpperBound);
    if (summaryQuery.exec() && summaryQuery.next()) {
        fileCount = summaryQuery.value(0).toInt();
        totalBytes = summaryQuery.value(1).toLongLong();
    }

    QSqlQuery indexedSummaryQuery(m_database);
    indexedSummaryQuery.prepare(QStringLiteral(
        "SELECT COUNT(*), SUM(CASE WHEN extracted_char_count > 0 THEN 1 ELSE 0 END), "
        "COALESCE(SUM(size_bytes), 0) FROM indexed_files "
        "WHERE directory_path = ? OR (directory_path >= ? AND directory_path < ?)"));
    indexedSummaryQuery.addBindValue(normalizedFocus);
    indexedSummaryQuery.addBindValue(pathPrefix);
    indexedSummaryQuery.addBindValue(pathUpperBound);
    if (indexedSummaryQuery.exec() && indexedSummaryQuery.next()) {
        textReadyCount = indexedSummaryQuery.value(1).toInt();
        if (fileCount == 0) {
            fileCount = indexedSummaryQuery.value(0).toInt();
            totalBytes = indexedSummaryQuery.value(2).toLongLong();
        }
    }

    QVariantList topTypes;

    QVariantList topChildren;
    QSqlQuery scannedDirectoryQuery(m_database);
    scannedDirectoryQuery.prepare(QStringLiteral(
        "SELECT path, total_entry_count FROM scanned_directories WHERE parent_path = ? "
        "ORDER BY total_entry_count DESC, path LIMIT 3"));
    scannedDirectoryQuery.addBindValue(normalizedFocus);
    if (scannedDirectoryQuery.exec()) {
        while (scannedDirectoryQuery.next()) {
            const QString path = scannedDirectoryQuery.value(0).toString();
            topChildren.push_back(QVariantMap{
                {QStringLiteral("label"), displayNameForPath(path)},
                {QStringLiteral("path"), path},
                {QStringLiteral("fileCount"), scannedDirectoryQuery.value(1)}});
        }
    }
    if (topChildren.isEmpty()) {
        const QFileInfoList directories = QDir(normalizedFocus).entryInfoList(
            QDir::Dirs | QDir::NoDotAndDotDot | QDir::Readable, QDir::Name);
        for (int index = 0; index < directories.size() && index < 3; ++index) {
            topChildren.push_back(QVariantMap{
                {QStringLiteral("label"), directories.at(index).fileName()},
                {QStringLiteral("path"), directories.at(index).absoluteFilePath()},
                {QStringLiteral("fileCount"), 0}});
        }
    }

    QList<GraphFile> graphFiles;
    QSqlQuery recentQuery(m_database);
    recentQuery.prepare(QStringLiteral(
        "SELECT s.path, s.name, s.kind, s.modified_utc, s.directory_path, s.suffix, "
        "COALESCE(i.content_hash, ''), COALESCE(substr(i.extracted_text, 1, 2048), ''), "
        "COALESCE(i.extracted_char_count, 0), s.size_bytes "
        "FROM scanned_files AS s LEFT JOIN indexed_files AS i ON i.path = s.path "
        "WHERE (s.directory_path = ? OR (s.directory_path >= ? AND s.directory_path < ?)) "
        "AND s.name NOT LIKE '.%' "
        "ORDER BY (s.directory_path = ?) DESC, s.modified_utc DESC LIMIT 6"));
    recentQuery.addBindValue(normalizedFocus);
    recentQuery.addBindValue(pathPrefix);
    recentQuery.addBindValue(pathUpperBound);
    recentQuery.addBindValue(normalizedFocus);
    if (recentQuery.exec()) {
        while (recentQuery.next()) {
            QVariantMap item;
            item.insert(QStringLiteral("path"), recentQuery.value(0).toString());
            item.insert(QStringLiteral("title"), recentQuery.value(1).toString());
            item.insert(QStringLiteral("subtitle"), recentQuery.value(2).toString());
            item.insert(QStringLiteral("modifiedAt"), recentQuery.value(3).toString());
            relatedItems.push_back(item);
            if (graphFiles.size() < 4) {
                graphFiles.push_back({recentQuery.value(0).toString(),
                                      recentQuery.value(1).toString(),
                                      recentQuery.value(4).toString(),
                                      recentQuery.value(5).toString(),
                                      recentQuery.value(2).toString(),
                                      recentQuery.value(6).toString(),
                                      recentQuery.value(7).toString(),
                                      recentQuery.value(3).toString(),
                                      recentQuery.value(8).toInt(),
                                      recentQuery.value(9).toLongLong()});
            }
        }
    }
    if (graphFiles.isEmpty()) {
        QSqlQuery indexedQuery(m_database);
        indexedQuery.prepare(QStringLiteral(
            "SELECT path, name, kind, modified_utc, directory_path, suffix, content_hash, "
            "COALESCE(substr(extracted_text, 1, 2048), ''), extracted_char_count, size_bytes "
            "FROM indexed_files "
            "WHERE (directory_path = ? OR (directory_path >= ? AND directory_path < ?)) "
            "AND name NOT LIKE '.%' "
            "ORDER BY (directory_path = ?) DESC, modified_utc DESC LIMIT 4"));
        indexedQuery.addBindValue(normalizedFocus);
        indexedQuery.addBindValue(pathPrefix);
        indexedQuery.addBindValue(pathUpperBound);
        indexedQuery.addBindValue(normalizedFocus);
        if (indexedQuery.exec()) {
            while (indexedQuery.next()) {
                graphFiles.push_back({indexedQuery.value(0).toString(),
                                      indexedQuery.value(1).toString(),
                                      indexedQuery.value(4).toString(),
                                      indexedQuery.value(5).toString(),
                                      indexedQuery.value(2).toString(),
                                      indexedQuery.value(6).toString(),
                                      indexedQuery.value(7).toString(),
                                      indexedQuery.value(3).toString(),
                                      indexedQuery.value(8).toInt(),
                                      indexedQuery.value(9).toLongLong()});
            }
        }
    }
    if (graphFiles.isEmpty()) {
        const QFileInfoList files = QDir(normalizedFocus).entryInfoList(
            QDir::Files | QDir::Readable | QDir::NoDotAndDotDot, QDir::Time);
        for (int index = 0; index < files.size() && index < 4; ++index) {
            const QFileInfo &info = files.at(index);
            graphFiles.push_back({info.absoluteFilePath(), info.fileName(), info.absolutePath(),
                                  info.suffix(), QStringLiteral("本机文件"), {}, {},
                                  normalizedTimestamp(info.lastModified()), 0, info.size()});
        }
    }
    if (relatedItems.isEmpty()) {
        for (const GraphFile &file : std::as_const(graphFiles)) {
            relatedItems.push_back(QVariantMap{
                {QStringLiteral("path"), file.path},
                {QStringLiteral("title"), file.name},
                {QStringLiteral("subtitle"), file.kind},
                {QStringLiteral("modifiedAt"), file.modifiedAt}});
        }
    }

    QMap<QString, int> visibleTypes;
    for (const GraphFile &file : std::as_const(graphFiles)) {
        visibleTypes[file.suffix.isEmpty() ? QStringLiteral("无扩展名")
                                           : file.suffix.toUpper()] += 1;
    }
    QList<QPair<QString, int>> rankedTypes;
    for (auto it = visibleTypes.cbegin(); it != visibleTypes.cend(); ++it) {
        rankedTypes.push_back({it.key(), it.value()});
    }
    std::sort(rankedTypes.begin(), rankedTypes.end(), [](const auto &left, const auto &right) {
        return left.second != right.second ? left.second > right.second
                                           : left.first < right.first;
    });
    for (int index = 0; index < rankedTypes.size() && index < 2; ++index) {
        topTypes.push_back(QVariantMap{
            {QStringLiteral("label"), rankedTypes.at(index).first},
            {QStringLiteral("fileCount"), rankedTypes.at(index).second}});
    }

    QMap<QString, int> directoryNodeByPath;
    const QList<qreal> directoryY = {0.20, 0.48, 0.76};
    for (int index = 0; index < topChildren.size(); ++index) {
        const QVariantMap item = topChildren.at(index).toMap();
        const QString path = item.value(QStringLiteral("path")).toString();
        directoryNodeByPath.insert(path, nodes.size());
        nodes.push_back(makeGraphNode(item.value(QStringLiteral("label")).toString(),
                                      item.value(QStringLiteral("fileCount")).toInt() > 0
                                          ? QStringLiteral("目录 · %1 项")
                                                .arg(item.value(QStringLiteral("fileCount")).toInt())
                                          : QStringLiteral("文件夹"),
                                      0.16, directoryY.at(index), 70,
                                      QStringLiteral("#EAF5FF"), QStringLiteral("#B8DAFA"),
                                      QStringLiteral("directory"), path));
        links.push_back(makeGraphLink(0, nodes.size() - 1, QStringLiteral("contains")));
    }

    QMap<QString, int> typeNodeBySuffix;
    const QList<qreal> typeX = {0.38, 0.62};
    for (int index = 0; index < topTypes.size() && index < 2; ++index) {
        const QVariantMap item = topTypes.at(index).toMap();
        const QString suffix = item.value(QStringLiteral("label")).toString();
        typeNodeBySuffix.insert(suffix, nodes.size());
        nodes.push_back(makeGraphNode(suffix,
                                      QStringLiteral("类型 · %1 项")
                                          .arg(item.value(QStringLiteral("fileCount")).toInt()),
                                      typeX.at(index), 0.87, 54,
                                      QStringLiteral("#EAF8EF"), QStringLiteral("#BCE3C8"),
                                      QStringLiteral("type")));
    }

    const QList<qreal> fileY = {0.16, 0.38, 0.60, 0.82};
    QList<int> fileNodeIndexes;
    for (int index = 0; index < graphFiles.size(); ++index) {
        const GraphFile &file = graphFiles.at(index);
        const int nodeIndex = nodes.size();
        fileNodeIndexes.push_back(nodeIndex);
        nodes.push_back(makeGraphNode(file.name,
                                      file.extractedCharCount > 0
                                          ? QStringLiteral("正文可搜") : QStringLiteral("文件"),
                                      0.83, fileY.at(index), 58,
                                      QStringLiteral("#F3EEFF"), QStringLiteral("#D7C7F5"),
                                      QStringLiteral("file"), file.path));
        int parentNodeIndex = 0;
        for (auto it = directoryNodeByPath.cbegin(); it != directoryNodeByPath.cend(); ++it) {
            if (file.directoryPath == it.key()
                || file.directoryPath.startsWith(it.key() + QStringLiteral("/"))) {
                parentNodeIndex = it.value();
                break;
            }
        }
        links.push_back(makeGraphLink(parentNodeIndex, nodeIndex, QStringLiteral("contains")));
        const QString suffix = file.suffix.isEmpty() ? QStringLiteral("无扩展名")
                                                      : file.suffix.toUpper();
        if (typeNodeBySuffix.contains(suffix)) {
            links.push_back(makeGraphLink(nodeIndex, typeNodeBySuffix.value(suffix),
                                          QStringLiteral("type")));
        }
    }

    int duplicateConnections = 0;
    int similarConnections = 0;
    for (int left = 0; left < graphFiles.size(); ++left) {
        for (int right = left + 1; right < graphFiles.size(); ++right) {
            if (!graphFiles.at(left).contentHash.isEmpty()
                && graphFiles.at(left).contentHash == graphFiles.at(right).contentHash) {
                links.push_back(makeGraphLink(fileNodeIndexes.at(left), fileNodeIndexes.at(right),
                                              QStringLiteral("duplicate")));
                ++duplicateConnections;
            } else if (hasSimilarContent(graphFiles.at(left).textSample,
                                         graphFiles.at(right).textSample)) {
                links.push_back(makeGraphLink(fileNodeIndexes.at(left), fileNodeIndexes.at(right),
                                              QStringLiteral("similar")));
                ++similarConnections;
            }
        }
    }

    const bool showingLiveSample = fileCount == 0 && !graphFiles.isEmpty();
    if (showingLiveSample) {
        fileCount = graphFiles.size();
        for (const GraphFile &file : std::as_const(graphFiles)) {
            totalBytes += file.sizeBytes;
        }
    }

    QVariantMap coverageCard;
    coverageCard.insert(QStringLiteral("title"),
                        showingLiveSample ? QStringLiteral("图中文件")
                                          : QStringLiteral("范围文件"));
    coverageCard.insert(QStringLiteral("value"), QStringLiteral("%1 项").arg(fileCount));
    coverageCard.insert(QStringLiteral("detail"),
                        showingLiveSample
                            ? QStringLiteral("未分析，仅显示当前目录的部分实时文件")
                            : QStringLiteral("当前目录及子目录中的本机文件"));
    highlights.push_back(coverageCard);

    QVariantMap textCard;
    textCard.insert(QStringLiteral("title"), QStringLiteral("正文可搜"));
    textCard.insert(QStringLiteral("value"), QStringLiteral("%1 项").arg(textReadyCount));
    textCard.insert(QStringLiteral("detail"), QStringLiteral("这些文件已经可以按正文关键词检索"));
    highlights.push_back(textCard);

    QVariantMap duplicateCard;
    duplicateCard.insert(QStringLiteral("title"), QStringLiteral("内容关联"));
    duplicateCard.insert(QStringLiteral("value"),
                         QStringLiteral("%1 条连线").arg(duplicateConnections + similarConnections));
    duplicateCard.insert(QStringLiteral("detail"),
                         QStringLiteral("%1 条相同内容 · %2 条正文相近")
                             .arg(duplicateConnections).arg(similarConnections));
    highlights.push_back(duplicateCard);

    QVariantMap sizeCard;
    sizeCard.insert(QStringLiteral("title"), QStringLiteral("资料体量"));
    sizeCard.insert(QStringLiteral("value"), formatBytes(totalBytes));
    sizeCard.insert(QStringLiteral("detail"), QStringLiteral("当前范围内文件的总大小"));
    highlights.push_back(sizeCard);

    updateGraphData(normalizedFocus, focusLabel, nodes, links, highlights, relatedItems);
}

void SmartIndexManager::processNextBatch()
{
    if (!m_indexing) {
        return;
    }

    if (m_indexSourceScanRunId <= 0 || !openDatabase()) {
        const QString error = QStringLiteral("分析队列不可用。");
        setLastErrorMessage(error);
        finishCurrentRun(QStringLiteral("failed"), error);
        setStatusText(error);
        return;
    }

    QStringList batchPaths;
    qint64 lastRowId = m_indexCursorRowId;
    {
        QSqlQuery queueQuery(m_database);
        queueQuery.prepare(QStringLiteral(
                               "SELECT rowid, path FROM scanned_files "
                               "WHERE root_path = ? AND scan_run_id = ? AND rowid > ? "
                               "ORDER BY rowid LIMIT %1")
                               .arg(kBatchSize));
        queueQuery.addBindValue(m_currentRootPath);
        queueQuery.addBindValue(m_indexSourceScanRunId);
        queueQuery.addBindValue(m_indexCursorRowId);
        if (!queueQuery.exec()) {
            const QString error = queueQuery.lastError().text();
            setLastErrorMessage(error);
            finishCurrentRun(QStringLiteral("failed"), error);
            setStatusText(QStringLiteral("读取分析队列失败：%1").arg(error));
            return;
        }

        while (queueQuery.next()) {
            lastRowId = queueQuery.value(0).toLongLong();
            batchPaths.push_back(queueQuery.value(1).toString());
        }
    }

    if (batchPaths.isEmpty()) {
        const bool scanAnalysis = m_contentIndexingEnabled;
        const int indexedCount = m_currentRunIndexedCount;
        const int textCount = m_currentRunExtractedTextCount;
        const bool completed = finishCurrentRun(QStringLiteral("completed"));
        if (completed) {
            setStatusText(scanAnalysis
                              ? QStringLiteral("分析完成：%1 个文件已就绪，其中 %2 个可以搜索正文。")
                                    .arg(indexedCount)
                                    .arg(textCount)
                              : QStringLiteral("索引完成：共更新 %1 个文件。").arg(indexedCount));
        } else {
            setStatusText(QStringLiteral("分析收尾失败：%1").arg(m_lastErrorMessage));
        }
        return;
    }
    m_indexCursorRowId = lastRowId;

    if (!openDatabase() || !m_database.transaction()) {
        const QString error = m_database.lastError().text().isEmpty()
                                  ? QStringLiteral("无法开始写入分析结果。")
                                  : m_database.lastError().text();
        m_runHadDatabaseError = true;
        setLastErrorMessage(error);
        finishCurrentRun(QStringLiteral("failed"), error);
        setStatusText(QStringLiteral("内容分析失败：%1").arg(error));
        return;
    }

    for (const QString &path : std::as_const(batchPaths)) {
        indexFile(path);
        ++m_processedFileCount;
        m_lastIndexedPath = path;
    }

    if (m_runHadDatabaseError) {
        m_database.rollback();
    } else if (!m_database.commit()) {
        const QString error = m_database.lastError().text();
        m_database.rollback();
        m_runHadDatabaseError = true;
        setLastErrorMessage(error);
    }

    if (m_runHadDatabaseError) {
        const QString error = m_lastErrorMessage.isEmpty()
                                  ? QStringLiteral("无法保存分析结果。")
                                  : m_lastErrorMessage;
        finishCurrentRun(QStringLiteral("failed"), error);
        setStatusText(QStringLiteral("内容分析失败：%1").arg(error));
        return;
    }

    emit progressChanged();
    if (m_contentIndexingEnabled) {
        setStatusText(QStringLiteral("正在读取可搜索内容：%1 / %2，正文就绪 %3 个。")
                          .arg(m_processedFileCount)
                          .arg(m_queuedFileCount)
                          .arg(m_currentRunExtractedTextCount));
    }

    if (m_processedFileCount >= m_queuedFileCount) {
        const bool scanAnalysis = m_contentIndexingEnabled;
        const int indexedCount = m_currentRunIndexedCount;
        const int textCount = m_currentRunExtractedTextCount;
        const bool completed = finishCurrentRun(QStringLiteral("completed"));
        if (completed) {
            setStatusText(scanAnalysis
                              ? QStringLiteral("分析完成：%1 个文件已就绪，其中 %2 个可以搜索正文。")
                                    .arg(indexedCount)
                                    .arg(textCount)
                              : QStringLiteral("索引完成：共更新 %1 个文件。").arg(indexedCount));
        } else {
            setStatusText(QStringLiteral("分析收尾失败：%1").arg(m_lastErrorMessage));
        }
    }
}

void SmartIndexManager::processNextScanBatch()
{
    if (!m_scanning) {
        return;
    }

    const int upperBound = qMin(m_nextPendingDirectoryIndex + kScanBatchSize, m_pendingDirectoryPaths.size());
    for (; m_nextPendingDirectoryIndex < upperBound; ++m_nextPendingDirectoryIndex) {
        const QString directoryPath = m_pendingDirectoryPaths.at(m_nextPendingDirectoryIndex);
        m_currentScanPath = directoryPath;

        const QFileInfo directoryInfo(directoryPath);
        if (!directoryInfo.exists() || !directoryInfo.isDir() || !directoryInfo.isReadable()) {
            ++m_skippedDirectoryCount;
            continue;
        }

        QDir directory(directoryPath);
        const QFileInfoList entries = directory.entryInfoList(QDir::AllEntries | QDir::NoDotAndDotDot
                                                                  | QDir::Hidden | QDir::System,
                                                              QDir::DirsFirst | QDir::IgnoreCase
                                                                  | QDir::Name);
        int directoryFileCount = 0;
        int directoryChildCount = 0;
        const bool databaseReady = openDatabase();
        const bool transactionStarted = databaseReady && m_database.transaction();
        if (!databaseReady || !transactionStarted) {
            const QString error = m_database.lastError().text().isEmpty()
                                      ? QStringLiteral("无法开始写入文件清单。")
                                      : m_database.lastError().text();
            m_runHadDatabaseError = true;
            setLastErrorMessage(error);
            break;
        }
        const QString scannedAt = normalizedTimestamp(QDateTime::currentDateTimeUtc());
        const QString applicationDataPath = QFileInfo(m_databasePath).absolutePath();
        const QString operationLockPath = m_databasePath + QStringLiteral(".operation.lock");
        const QString quickSearchCachePrefix = m_databasePath + QStringLiteral(".quick-search-");
        for (const QFileInfo &entryInfo : entries) {
            if (entryInfo.isDir()) {
                const QString entryPath = entryInfo.absoluteFilePath();
                const bool isHomeLibrary = m_contentIndexingEnabled
                                           && m_currentRootPath == homeDirectory()
                                           && entryPath
                                                  == QDir(homeDirectory()).filePath(
                                                      QStringLiteral("Library"));
                const bool isApplicationData = m_contentIndexingEnabled
                                               && (entryPath == applicationDataPath
                                                   || entryPath.startsWith(
                                                       applicationDataPath
                                                       + QStringLiteral("/")));
                if (isHomeLibrary) {
                    const QFileInfo cloudDocuments(
                        QDir(homeDirectory()).filePath(
                            QStringLiteral("Library/Mobile Documents/com~apple~CloudDocs")));
                    if (cloudDocuments.exists() && cloudDocuments.isDir()
                        && cloudDocuments.isReadable()) {
                        m_pendingDirectoryPaths.push_back(cloudDocuments.absoluteFilePath());
                        ++m_discoveredDirectoryCount;
                        ++directoryChildCount;
                    }
                    ++m_skippedDirectoryCount;
                    continue;
                }
                if (entryInfo.isSymLink() || !entryInfo.isReadable()
                    || (m_contentIndexingEnabled
                        && (isApplicationData || isGeneratedDirectoryName(entryInfo.fileName())))) {
                    ++m_skippedDirectoryCount;
                    continue;
                }

                m_pendingDirectoryPaths.push_back(entryPath);
                ++m_discoveredDirectoryCount;
                ++directoryChildCount;
            } else if (entryInfo.isFile() || entryInfo.isSymLink()) {
                const QString entryPath = entryInfo.absoluteFilePath();
                if (entryPath == m_databasePath
                    || entryPath == m_databasePath + QStringLiteral("-wal")
                    || entryPath == m_databasePath + QStringLiteral("-shm")
                    || entryPath == operationLockPath
                    || entryPath.startsWith(quickSearchCachePrefix)
                    || (m_contentIndexingEnabled
                        && (entryPath == applicationDataPath
                            || entryPath.startsWith(
                                applicationDataPath + QStringLiteral("/"))))) {
                    continue;
                }

                ++m_scannedFileCount;
                ++directoryFileCount;

                if (databaseReady) {
                    QSqlQuery upsertFile(m_database);
                    upsertFile.prepare(QStringLiteral(
                        "INSERT INTO scanned_files ("
                        "path, root_path, directory_path, name, suffix, size_bytes, modified_utc, kind, "
                        "scan_run_id, scanned_at_utc) "
                        "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
                        "ON CONFLICT(path) DO UPDATE SET "
                        "root_path = excluded.root_path, "
                        "directory_path = excluded.directory_path, "
                        "name = excluded.name, "
                        "suffix = excluded.suffix, "
                        "size_bytes = excluded.size_bytes, "
                        "modified_utc = excluded.modified_utc, "
                        "kind = excluded.kind, "
                        "scan_run_id = excluded.scan_run_id, "
                        "scanned_at_utc = excluded.scanned_at_utc"));
                    upsertFile.addBindValue(entryPath);
                    upsertFile.addBindValue(m_currentRootPath);
                    upsertFile.addBindValue(entryInfo.absolutePath());
                    upsertFile.addBindValue(entryInfo.fileName());
                    upsertFile.addBindValue(entryInfo.suffix().toLower());
                    upsertFile.addBindValue(entryInfo.size());
                    upsertFile.addBindValue(normalizedTimestamp(entryInfo.lastModified()));
                    upsertFile.addBindValue(detectKind(entryInfo));
                    upsertFile.addBindValue(m_currentScanRunId);
                    upsertFile.addBindValue(scannedAt);
                    if (!upsertFile.exec()) {
                        m_runHadDatabaseError = true;
                        setLastErrorMessage(upsertFile.lastError().text());
                    }

                }
            }
        }

        if (databaseReady) {
            const QString relativePath = QDir(m_currentRootPath).relativeFilePath(directoryPath);
            const int depth = relativePath == QStringLiteral(".") ? 0 : relativePath.count(u'/') + 1;
            const QString parentPath = directoryPath == m_currentRootPath
                                           ? QString()
                                           : QFileInfo(directoryPath).dir().absolutePath();
            QSqlQuery upsertDirectory(m_database);
            upsertDirectory.prepare(QStringLiteral(
                "INSERT INTO scanned_directories ("
                "path, root_path, parent_path, depth, file_count, child_directory_count, total_entry_count, "
                "scan_run_id, scanned_at_utc) "
                "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?) "
                "ON CONFLICT(path) DO UPDATE SET "
                "root_path = excluded.root_path, "
                "parent_path = excluded.parent_path, "
                "depth = excluded.depth, "
                "file_count = excluded.file_count, "
                "child_directory_count = excluded.child_directory_count, "
                "total_entry_count = excluded.total_entry_count, "
                "scan_run_id = excluded.scan_run_id, "
                "scanned_at_utc = excluded.scanned_at_utc"));
            upsertDirectory.addBindValue(directoryPath);
            upsertDirectory.addBindValue(m_currentRootPath);
            upsertDirectory.addBindValue(parentPath);
            upsertDirectory.addBindValue(depth);
            upsertDirectory.addBindValue(directoryFileCount);
            upsertDirectory.addBindValue(directoryChildCount);
            upsertDirectory.addBindValue(entries.size());
            upsertDirectory.addBindValue(m_currentScanRunId);
            upsertDirectory.addBindValue(scannedAt);
            if (!upsertDirectory.exec()) {
                m_runHadDatabaseError = true;
                setLastErrorMessage(upsertDirectory.lastError().text());
            }
        }

        if (m_runHadDatabaseError) {
            m_database.rollback();
        } else if (!m_database.commit()) {
            const QString error = m_database.lastError().text();
            m_database.rollback();
            m_runHadDatabaseError = true;
            setLastErrorMessage(error);
        }

        ++m_scannedDirectoryCount;
        if (m_runHadDatabaseError) {
            break;
        }
    }

    if (m_nextPendingDirectoryIndex >= 1024) {
        m_pendingDirectoryPaths.erase(m_pendingDirectoryPaths.begin(),
                                      m_pendingDirectoryPaths.begin()
                                          + m_nextPendingDirectoryIndex);
        m_nextPendingDirectoryIndex = 0;
    }

    m_pendingDirectoryCount = qMax(0, m_pendingDirectoryPaths.size() - m_nextPendingDirectoryIndex);
    m_queuedFileCount = m_scannedFileCount;
    if (!m_runHadDatabaseError && openDatabase() && m_currentScanRunId > 0) {
        QSqlQuery updateRun(m_database);
        updateRun.prepare(QStringLiteral(
            "UPDATE scan_runs "
            "SET scanned_directories = ?, discovered_directories = ?, scanned_files = ?, skipped_directories = ? "
            "WHERE id = ?"));
        updateRun.addBindValue(m_scannedDirectoryCount);
        updateRun.addBindValue(m_discoveredDirectoryCount);
        updateRun.addBindValue(m_scannedFileCount);
        updateRun.addBindValue(m_skippedDirectoryCount);
        updateRun.addBindValue(m_currentScanRunId);
        if (!updateRun.exec()) {
            m_runHadDatabaseError = true;
            setLastErrorMessage(updateRun.lastError().text());
        }
    }
    emit progressChanged();
    emit scanProgressChanged();
    emit summaryChanged();
    setStatusText(m_contentIndexingEnabled
                      ? QStringLiteral("正在建立清单 %1，已发现 %2 个可分析文件。")
                            .arg(m_currentScanPath)
                            .arg(m_scannedFileCount)
                      : QStringLiteral("正在扫描 %1，已发现 %2 个文件和 %3 个文件夹。")
                            .arg(m_currentScanPath)
                            .arg(m_scannedFileCount)
                            .arg(m_scannedDirectoryCount));

    if (m_runHadDatabaseError) {
        const QString error = m_lastErrorMessage.isEmpty()
                                  ? QStringLiteral("无法保存文件清单。")
                                  : m_lastErrorMessage;
        finishCurrentScan(QStringLiteral("建立文件清单失败：%1").arg(error));
    } else if (m_nextPendingDirectoryIndex >= m_pendingDirectoryPaths.size()) {
        finishCurrentScan(m_contentIndexingEnabled
                              ? (m_scannedFileCount > 0
                                     ? QStringLiteral("文件清单完成：发现 %1 个文件，开始读取可搜索内容。")
                                           .arg(m_scannedFileCount)
                                     : QStringLiteral("分析完成：当前目录没有可处理的文件。"))
                              : QStringLiteral("扫描完成：共发现 %1 个文件，扫描 %2 个文件夹。")
                                    .arg(m_scannedFileCount)
                                    .arg(m_scannedDirectoryCount));
    }
}

bool SmartIndexManager::openDatabase()
{
    if (m_database.isValid() && m_database.isOpen()) {
        return true;
    }

    const QFileInfo databaseInfo(m_databasePath);
    QDir().mkpath(databaseInfo.absolutePath());

    if (!m_database.isValid()) {
        m_database = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), m_connectionName);
        m_database.setDatabaseName(m_databasePath);
    }

    if (!m_database.open()) {
        setLastErrorMessage(m_database.lastError().text());
        return false;
    }

    return initializeSchema();
}

bool SmartIndexManager::initializeSchema()
{
    QSqlQuery query(m_database);
    QString errorMessage;

    if (!executeStatement(query, QStringLiteral("PRAGMA journal_mode=WAL"), &errorMessage)
        || !executeStatement(query, QStringLiteral("PRAGMA synchronous=NORMAL"), &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE TABLE IF NOT EXISTS indexed_files ("
                                 "path TEXT PRIMARY KEY,"
                                 "root_path TEXT NOT NULL,"
                                 "directory_path TEXT NOT NULL,"
                                 "name TEXT NOT NULL,"
                                 "suffix TEXT,"
                                 "size_bytes INTEGER NOT NULL DEFAULT 0,"
                                 "modified_utc TEXT,"
                                 "kind TEXT,"
                                 "content_hash TEXT,"
                                 "extracted_text TEXT,"
                                 "extracted_char_count INTEGER NOT NULL DEFAULT 0,"
                                 "binary_skipped INTEGER NOT NULL DEFAULT 0,"
                                 "run_token TEXT,"
                                 "indexed_at_utc TEXT NOT NULL)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_indexed_files_root_path "
                                 "ON indexed_files(root_path)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_indexed_files_directory_path "
                                 "ON indexed_files(directory_path)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_indexed_files_suffix "
                                 "ON indexed_files(suffix)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_indexed_files_content_hash "
                                 "ON indexed_files(content_hash)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE TABLE IF NOT EXISTS index_runs ("
                                 "id INTEGER PRIMARY KEY AUTOINCREMENT,"
                                 "root_path TEXT NOT NULL,"
                                 "started_at_utc TEXT NOT NULL,"
                                 "finished_at_utc TEXT,"
                                 "status TEXT NOT NULL,"
                                 "queued_files INTEGER NOT NULL DEFAULT 0,"
                                 "processed_files INTEGER NOT NULL DEFAULT 0,"
                                 "indexed_files INTEGER NOT NULL DEFAULT 0,"
                                 "extracted_text_files INTEGER NOT NULL DEFAULT 0,"
                                 "scanned_directories INTEGER NOT NULL DEFAULT 0,"
                                 "last_error TEXT)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE TABLE IF NOT EXISTS scan_runs ("
                                 "id INTEGER PRIMARY KEY AUTOINCREMENT,"
                                 "root_path TEXT NOT NULL,"
                                 "started_at_utc TEXT NOT NULL,"
                                 "finished_at_utc TEXT,"
                                 "status TEXT NOT NULL,"
                                 "scanned_directories INTEGER NOT NULL DEFAULT 0,"
                                 "discovered_directories INTEGER NOT NULL DEFAULT 0,"
                                 "scanned_files INTEGER NOT NULL DEFAULT 0,"
                                 "skipped_directories INTEGER NOT NULL DEFAULT 0,"
                                 "last_error TEXT)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_scan_runs_root_path "
                                 "ON scan_runs(root_path)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE TABLE IF NOT EXISTS scanned_directories ("
                                 "path TEXT PRIMARY KEY,"
                                 "root_path TEXT NOT NULL,"
                                 "parent_path TEXT,"
                                 "depth INTEGER NOT NULL DEFAULT 0,"
                                 "file_count INTEGER NOT NULL DEFAULT 0,"
                                 "child_directory_count INTEGER NOT NULL DEFAULT 0,"
                                 "total_entry_count INTEGER NOT NULL DEFAULT 0,"
                                 "scan_run_id INTEGER,"
                                 "scanned_at_utc TEXT NOT NULL)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_scanned_directories_root_path "
                                 "ON scanned_directories(root_path)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_scanned_directories_parent_path "
                                 "ON scanned_directories(parent_path)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_scanned_directories_file_count "
                                 "ON scanned_directories(file_count, child_directory_count)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE TABLE IF NOT EXISTS scanned_files ("
                                 "path TEXT PRIMARY KEY,"
                                 "root_path TEXT NOT NULL,"
                                 "directory_path TEXT NOT NULL,"
                                 "name TEXT NOT NULL,"
                                 "suffix TEXT,"
                                 "size_bytes INTEGER NOT NULL DEFAULT 0,"
                                 "modified_utc TEXT,"
                                 "kind TEXT,"
                                 "scan_run_id INTEGER,"
                                 "scanned_at_utc TEXT NOT NULL)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_scanned_files_root_path "
                                 "ON scanned_files(root_path)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_scanned_files_directory_path "
                                 "ON scanned_files(directory_path)"),
                             &errorMessage)
        || !executeStatement(query,
                             QStringLiteral(
                                 "CREATE INDEX IF NOT EXISTS idx_scanned_files_name "
                                 "ON scanned_files(name)"),
                             &errorMessage)) {
        setLastErrorMessage(errorMessage);
        return false;
    }

    return true;
}

QString SmartIndexManager::normalizeDirectoryPath(const QString &path) const
{
    const QString trimmed = path.trimmed();
    if (trimmed.isEmpty()) {
        return {};
    }

    QFileInfo info(trimmed);
    if (!info.exists()) {
        return {};
    }

    if (info.isFile()) {
        info = QFileInfo(info.absolutePath());
    }

    return QDir(info.absoluteFilePath()).absolutePath();
}

QString SmartIndexManager::defaultDatabasePath() const
{
    QString basePath = QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    if (basePath.isEmpty()) {
        basePath = QDir::homePath() + QStringLiteral("/.stellarfinder");
    }

    return QDir(basePath).filePath(QStringLiteral("smart_index.sqlite"));
}

void SmartIndexManager::setIndexing(bool indexing)
{
    if (m_indexing == indexing) {
        return;
    }

    m_indexing = indexing;
    emit indexingChanged();
}

void SmartIndexManager::setScanning(bool scanning)
{
    if (m_scanning == scanning) {
        return;
    }

    m_scanning = scanning;
    emit scanningChanged();
    emit scanProgressChanged();
}

void SmartIndexManager::setStatusText(const QString &text)
{
    if (m_statusText == text) {
        return;
    }

    m_statusText = text;
    emit statusTextChanged();
}

void SmartIndexManager::setLastErrorMessage(const QString &message)
{
    if (m_lastErrorMessage == message) {
        return;
    }

    m_lastErrorMessage = message;
    emit lastErrorMessageChanged();
}

bool SmartIndexManager::acquireOperationLock()
{
    if (!m_operationLock) {
        setLastErrorMessage(QStringLiteral("无法创建分析任务锁。"));
        setStatusText(m_lastErrorMessage);
        return false;
    }

    if (m_operationLock->isLocked() || m_operationLock->tryLock(0)) {
        return true;
    }

    const QString error = m_operationLock->error() == QLockFile::LockFailedError
                              ? QStringLiteral("另一实例正在分析文件，请等待它完成后再试。")
                              : QStringLiteral("无法锁定本地索引数据库，请检查数据目录权限。");
    setLastErrorMessage(error);
    setStatusText(error);
    return false;
}

void SmartIndexManager::releaseOperationLock()
{
    if (m_operationLock && m_operationLock->isLocked()) {
        m_operationLock->unlock();
    }
}

bool SmartIndexManager::finishCurrentRun(const QString &status, const QString &errorMessage)
{
    m_batchTimer.stop();
    setIndexing(false);

    QString finalStatus = m_runHadDatabaseError ? QStringLiteral("failed") : status;
    QString finalError = errorMessage;
    if (finalStatus == QStringLiteral("failed") && finalError.isEmpty()) {
        finalError = m_lastErrorMessage.isEmpty() ? QStringLiteral("本轮分析未能完整保存。")
                                                   : m_lastErrorMessage;
    }

    const auto persistRun = [this](const QString &runStatus, const QString &runError) {
        if (m_currentRunId <= 0) {
            return true;
        }
        if (!openDatabase()) {
            return false;
        }

        QSqlQuery updateRun(m_database);
        updateRun.prepare(QStringLiteral(
            "UPDATE index_runs "
            "SET finished_at_utc = ?, status = ?, processed_files = ?, indexed_files = ?, "
            "extracted_text_files = ?, scanned_directories = ?, last_error = ? "
            "WHERE id = ?"));
        updateRun.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));
        updateRun.addBindValue(runStatus);
        updateRun.addBindValue(m_processedFileCount);
        updateRun.addBindValue(m_currentRunIndexedCount);
        updateRun.addBindValue(m_currentRunExtractedTextCount);
        updateRun.addBindValue(m_scannedDirectoryCount);
        updateRun.addBindValue(runError);
        updateRun.addBindValue(m_currentRunId);
        if (!updateRun.exec()) {
            setLastErrorMessage(updateRun.lastError().text());
            return false;
        }
        return true;
    };

    if (!persistRun(finalStatus, finalError)) {
        m_runHadDatabaseError = true;
        finalStatus = QStringLiteral("failed");
        finalError = m_lastErrorMessage;
    }

    if (finalStatus == QStringLiteral("completed") && !m_runToken.isEmpty()) {
        if (!openDatabase()) {
            m_runHadDatabaseError = true;
            finalStatus = QStringLiteral("failed");
            finalError = m_lastErrorMessage;
        }
    }

    if (finalStatus == QStringLiteral("completed") && !m_runToken.isEmpty()) {
        const QString pathPrefix = m_currentRootPath == QDir::rootPath()
                                       ? QDir::rootPath()
                                       : m_currentRootPath + QStringLiteral("/");
        const QString pathUpperBound = m_currentRootPath == QDir::rootPath()
                                           ? QStringLiteral("0")
                                           : m_currentRootPath + QStringLiteral("0");
        QSqlQuery removeStaleFiles(m_database);
        removeStaleFiles.prepare(QStringLiteral(
            "DELETE FROM indexed_files "
            "WHERE (path = ? OR (path >= ? AND path < ?)) "
            "AND COALESCE(run_token, '') <> ?"));
        removeStaleFiles.addBindValue(m_currentRootPath);
        removeStaleFiles.addBindValue(pathPrefix);
        removeStaleFiles.addBindValue(pathUpperBound);
        removeStaleFiles.addBindValue(m_runToken);
        if (!removeStaleFiles.exec()) {
            m_runHadDatabaseError = true;
            setLastErrorMessage(removeStaleFiles.lastError().text());
            finalStatus = QStringLiteral("failed");
            finalError = m_lastErrorMessage;
            persistRun(finalStatus, finalError);
        }
    }

    refreshSummaryData();
    if (!m_semanticQuery.isEmpty())
        searchSemanticInBackground(m_semanticQuery);
    m_currentRunId = -1;
    m_indexSourceScanRunId = -1;
    m_indexCursorRowId = 0;
    m_runToken.clear();
    m_contentIndexingEnabled = false;
    const bool completed = finalStatus == QStringLiteral("completed");
    m_runHadDatabaseError = false;
    releaseOperationLock();
    return completed;
}

void SmartIndexManager::finishCurrentScan(const QString &statusMessage)
{
    m_scanTimer.stop();
    m_pendingDirectoryCount = qMax(0, m_pendingDirectoryPaths.size() - m_nextPendingDirectoryIndex);
    const bool requestedCancellation = statusMessage.contains(QStringLiteral("停止"));
    QString finalStatus = m_runHadDatabaseError
                              ? QStringLiteral("failed")
                              : (requestedCancellation ? QStringLiteral("cancelled")
                                                       : QStringLiteral("completed"));
    const int completedScanRunId = m_currentScanRunId;

    const auto persistScanRun = [this](const QString &runStatus) {
        if (m_currentScanRunId <= 0) {
            return true;
        }
        if (!openDatabase()) {
            return false;
        }

        QSqlQuery updateRun(m_database);
        updateRun.prepare(QStringLiteral(
            "UPDATE scan_runs "
            "SET finished_at_utc = ?, status = ?, scanned_directories = ?, discovered_directories = ?, "
            "scanned_files = ?, skipped_directories = ?, last_error = ? "
            "WHERE id = ?"));
        updateRun.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));
        updateRun.addBindValue(runStatus);
        updateRun.addBindValue(m_scannedDirectoryCount);
        updateRun.addBindValue(m_discoveredDirectoryCount);
        updateRun.addBindValue(m_scannedFileCount);
        updateRun.addBindValue(m_skippedDirectoryCount);
        updateRun.addBindValue(m_lastErrorMessage);
        updateRun.addBindValue(m_currentScanRunId);
        if (!updateRun.exec()) {
            setLastErrorMessage(updateRun.lastError().text());
            return false;
        }
        return true;
    };

    if (finalStatus == QStringLiteral("completed") && completedScanRunId > 0) {
        // Publish the completed catalog revision in the same commit as the final deletions.
        bool finalized = false;
        if (!m_database.transaction()) {
            setLastErrorMessage(m_database.lastError().text());
        } else {
            if (persistScanRun(finalStatus) && pruneStaleScanRows(completedScanRunId)) {
                finalized = m_database.commit();
                if (!finalized)
                    setLastErrorMessage(m_database.lastError().text());
            }
            if (!finalized)
                m_database.rollback();
        }
        if (!finalized) {
            m_runHadDatabaseError = true;
            finalStatus = QStringLiteral("failed");
            persistScanRun(finalStatus);
        }
    } else if (!persistScanRun(finalStatus)) {
        m_runHadDatabaseError = true;
        finalStatus = QStringLiteral("failed");
    }

    setScanning(false);
    emit scanProgressChanged();
    updateFileSearchResults({});
    m_currentScanRunId = -1;
    m_pendingDirectoryPaths.clear();
    m_pendingDirectoryPaths.squeeze();
    m_nextPendingDirectoryIndex = 0;
    m_pendingDirectoryCount = 0;

    if (finalStatus == QStringLiteral("completed") && m_contentIndexingEnabled) {
        if (!prepareIndexQueue(completedScanRunId)) {
            const QString error = m_lastErrorMessage.isEmpty()
                                      ? QStringLiteral("无法准备内容分析队列。")
                                      : m_lastErrorMessage;
            m_runHadDatabaseError = true;
            finishCurrentRun(QStringLiteral("failed"), error);
            setStatusText(error);
            return;
        }

        m_processedFileCount = 0;
        emit progressChanged();

        if (m_queuedFileCount == 0) {
            const bool completed = finishCurrentRun(QStringLiteral("completed"));
            setStatusText(completed
                              ? QStringLiteral("分析完成：当前目录没有可处理的文件。")
                              : QStringLiteral("分析收尾失败：%1").arg(m_lastErrorMessage));
            return;
        }

        QSqlQuery insertRun(m_database);
        insertRun.prepare(QStringLiteral(
            "INSERT INTO index_runs (root_path, started_at_utc, status, queued_files, scanned_directories) "
            "VALUES (?, ?, ?, ?, ?)"));
        insertRun.addBindValue(m_currentRootPath);
        insertRun.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));
        insertRun.addBindValue(QStringLiteral("running"));
        insertRun.addBindValue(m_queuedFileCount);
        insertRun.addBindValue(m_scannedDirectoryCount);
        if (!insertRun.exec()) {
            const QString error = insertRun.lastError().text();
            m_runHadDatabaseError = true;
            setLastErrorMessage(error);
            finishCurrentRun(QStringLiteral("failed"), error);
            setStatusText(QStringLiteral("无法开始内容分析：%1").arg(error));
            return;
        } else {
            m_currentRunId = insertRun.lastInsertId().toInt();
        }

        setStatusText(statusMessage);
        setIndexing(true);
        m_batchTimer.start();
        return;
    }

    if (finalStatus == QStringLiteral("failed")) {
        const QString error = m_lastErrorMessage.isEmpty()
                                  ? QStringLiteral("文件清单未能完整保存。")
                                  : m_lastErrorMessage;
        setStatusText(QStringLiteral("分析失败：%1").arg(error));
    } else {
        setStatusText(statusMessage);
    }
    refreshSummaryData();
    if (!m_semanticQuery.isEmpty())
        searchSemanticInBackground(m_semanticQuery);
    m_runToken.clear();
    m_contentIndexingEnabled = false;
    m_runHadDatabaseError = false;
    releaseOperationLock();
}

bool SmartIndexManager::prepareIndexQueue(int scanRunId)
{
    m_indexSourceScanRunId = -1;
    m_indexCursorRowId = 0;
    m_queuedFileCount = 0;
    if (scanRunId <= 0 || !openDatabase()) {
        setLastErrorMessage(QStringLiteral("扫描任务无效，无法开始内容分析。"));
        return false;
    }

    QSqlQuery countQuery(m_database);
    countQuery.prepare(QStringLiteral(
        "SELECT COUNT(*) FROM scanned_files WHERE root_path = ? AND scan_run_id = ?"));
    countQuery.addBindValue(m_currentRootPath);
    countQuery.addBindValue(scanRunId);
    if (!countQuery.exec() || !countQuery.next()) {
        setLastErrorMessage(countQuery.lastError().text());
        return false;
    }
    m_queuedFileCount = countQuery.value(0).toInt();
    m_indexSourceScanRunId = scanRunId;
    return true;
}

bool SmartIndexManager::pruneStaleScanRows(int scanRunId)
{
    if (scanRunId <= 0 || !openDatabase()) {
        return false;
    }

    const QString pathPrefix = m_currentRootPath == QDir::rootPath()
                                   ? QDir::rootPath()
                                   : m_currentRootPath + QStringLiteral("/");
    const QString pathUpperBound = m_currentRootPath == QDir::rootPath()
                                       ? QStringLiteral("0")
                                       : m_currentRootPath + QStringLiteral("0");
    const QStringList tables = {QStringLiteral("scanned_files"),
                                QStringLiteral("scanned_directories")};
    for (const QString &table : tables) {
        QSqlQuery query(m_database);
        query.prepare(QStringLiteral(
                          "DELETE FROM %1 WHERE (path = ? OR (path >= ? AND path < ?)) "
                          "AND COALESCE(scan_run_id, -1) <> ?")
                          .arg(table));
        query.addBindValue(m_currentRootPath);
        query.addBindValue(pathPrefix);
        query.addBindValue(pathUpperBound);
        query.addBindValue(scanRunId);
        if (!query.exec()) {
            const QString error = query.lastError().text();
            setLastErrorMessage(error);
            return false;
        }
    }

    return true;
}

void SmartIndexManager::indexFile(const QString &path)
{
    const QFileInfo info(path);
    if (!info.exists() || !info.isFile() || !info.isReadable() || info.isSymLink()) {
        return;
    }

    QByteArray rawData;
    bool binaryLike = false;
    const QString extractedText = extractTextContent(info, &rawData, &binaryLike);
    const QString contentHash = computeContentHash(info, rawData);

    QSqlQuery query(m_database);
    query.prepare(QStringLiteral(
        "INSERT INTO indexed_files ("
        "path, root_path, directory_path, name, suffix, size_bytes, modified_utc, kind, "
        "content_hash, extracted_text, extracted_char_count, binary_skipped, run_token, indexed_at_utc) "
        "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) "
        "ON CONFLICT(path) DO UPDATE SET "
        "root_path = excluded.root_path, "
        "directory_path = excluded.directory_path, "
        "name = excluded.name, "
        "suffix = excluded.suffix, "
        "size_bytes = excluded.size_bytes, "
        "modified_utc = excluded.modified_utc, "
        "kind = excluded.kind, "
        "content_hash = excluded.content_hash, "
        "extracted_text = excluded.extracted_text, "
        "extracted_char_count = excluded.extracted_char_count, "
        "binary_skipped = excluded.binary_skipped, "
        "run_token = excluded.run_token, "
        "indexed_at_utc = excluded.indexed_at_utc"));
    query.addBindValue(info.absoluteFilePath());
    query.addBindValue(m_currentRootPath);
    query.addBindValue(info.absolutePath());
    query.addBindValue(info.fileName());
    query.addBindValue(info.suffix().toLower());
    query.addBindValue(info.size());
    query.addBindValue(normalizedTimestamp(info.lastModified()));
    query.addBindValue(detectKind(info));
    query.addBindValue(contentHash);
    query.addBindValue(extractedText);
    query.addBindValue(extractedText.size());
    query.addBindValue(binaryLike ? 1 : 0);
    query.addBindValue(m_runToken);
    query.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));

    if (!query.exec()) {
        m_runHadDatabaseError = true;
        setLastErrorMessage(query.lastError().text());
        return;
    }

    ++m_currentRunIndexedCount;
    if (!extractedText.isEmpty()) {
        ++m_currentRunExtractedTextCount;
    }
}

QString SmartIndexManager::detectKind(const QFileInfo &info) const
{
    const QString providerType = m_iconProvider.type(info).trimmed();
    if (!providerType.isEmpty()) {
        return providerType;
    }

    if (info.suffix().isEmpty()) {
        return QStringLiteral("无扩展名文件");
    }

    return QStringLiteral("%1 文件").arg(info.suffix().toUpper());
}

bool SmartIndexManager::shouldExtractText(const QFileInfo &info) const
{
    static const QSet<QString> supportedSuffixes = {
        QStringLiteral("txt"), QStringLiteral("md"),       QStringLiteral("markdown"),
        QStringLiteral("log"), QStringLiteral("json"),     QStringLiteral("csv"),
        QStringLiteral("tsv"), QStringLiteral("yaml"),     QStringLiteral("yml"),
        QStringLiteral("xml"), QStringLiteral("html"),     QStringLiteral("htm"),
        QStringLiteral("css"), QStringLiteral("js"),       QStringLiteral("ts"),
        QStringLiteral("qml"), QStringLiteral("cpp"),      QStringLiteral("cc"),
        QStringLiteral("cxx"), QStringLiteral("h"),        QStringLiteral("hpp"),
        QStringLiteral("mm"), QStringLiteral("m"),         QStringLiteral("py"),
        QStringLiteral("java"), QStringLiteral("kt"),      QStringLiteral("swift"),
        QStringLiteral("ini"), QStringLiteral("cfg"),      QStringLiteral("conf"),
        QStringLiteral("sql"), QStringLiteral("sh"),       QStringLiteral("zsh"),
        QStringLiteral("bat"), QStringLiteral("ps1"),      QStringLiteral("rb"),
        QStringLiteral("go"), QStringLiteral("rs"),        QStringLiteral("toml"),
        QStringLiteral("tex"), QStringLiteral("rtf"),
    };

    return supportedSuffixes.contains(info.suffix().toLower()) && info.size() <= kMaxTextExtractBytes;
}

QString SmartIndexManager::extractTextContent(const QFileInfo &info, QByteArray *rawData, bool *binaryLike) const
{
    if (rawData) {
        rawData->clear();
    }

    if (binaryLike) {
        *binaryLike = false;
    }

    if (!shouldExtractText(info)) {
        return {};
    }

    QFile file(info.absoluteFilePath());
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }

    QByteArray payload = file.read(kMaxTextExtractBytes);
    if (rawData) {
        *rawData = payload;
    }

    if (isBinaryPayload(payload)) {
        if (binaryLike) {
            *binaryLike = true;
        }
        return {};
    }

    QString text = QString::fromUtf8(payload);
    if (text.contains(QChar::ReplacementCharacter)) {
        text = QString::fromLocal8Bit(payload);
    }

    text.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
    text.replace(u'\r', u'\n');
    if (text.size() > 20000) {
        text = text.left(20000);
    }

    return text.trimmed();
}

QString SmartIndexManager::computeContentHash(const QFileInfo &info, const QByteArray &preferredData) const
{
    if (!preferredData.isEmpty()) {
        return QString::fromLatin1(QCryptographicHash::hash(preferredData, QCryptographicHash::Sha256).toHex());
    }

    if (info.size() > kMaxHashFileBytes) {
        return {};
    }

    QFile file(info.absoluteFilePath());
    if (!file.open(QIODevice::ReadOnly)) {
        return {};
    }

    QCryptographicHash hash(QCryptographicHash::Sha256);
    while (!file.atEnd()) {
        const QByteArray payload = file.read(64 * 1024);
        if (payload.isEmpty()) {
            break;
        }
        hash.addData(payload);
    }

    return QString::fromLatin1(hash.result().toHex());
}

SmartIndexManager::SummarySnapshot SmartIndexManager::loadSummarySnapshot(const QSqlDatabase &database)
{
    SummarySnapshot snapshot;
    if (!database.isValid() || !database.isOpen()) {
        return snapshot;
    }

    QSqlQuery totalsQuery(database);
    totalsQuery.prepare(QStringLiteral(
        "SELECT COUNT(*), "
        "SUM(CASE WHEN extracted_char_count > 0 THEN 1 ELSE 0 END), "
        "COALESCE(SUM(size_bytes), 0), "
        "SUM(CASE WHEN name LIKE '%副本%' "
        "          OR LOWER(name) LIKE '%copy%' "
        "          OR LOWER(name) LIKE '%draft%' "
        "          OR LOWER(name) LIKE '%final%' "
        "          OR LOWER(name) LIKE '%untitled%' "
        "          OR LOWER(name) LIKE '%screenshot%' "
        "          OR LOWER(name) LIKE '%截屏%' THEN 1 ELSE 0 END), "
        "SUM(CASE WHEN modified_utc >= ? THEN 1 ELSE 0 END), "
        "SUM(CASE WHEN size_bytes >= ? THEN 1 ELSE 0 END), "
        "COALESCE(SUM(CASE WHEN size_bytes >= ? THEN size_bytes ELSE 0 END), 0) "
        "FROM indexed_files"));
    totalsQuery.addBindValue(
        normalizedTimestamp(QDateTime::currentDateTimeUtc().addDays(-7)));
    totalsQuery.addBindValue(kLargeFileThresholdBytes);
    totalsQuery.addBindValue(kLargeFileThresholdBytes);
    if (totalsQuery.exec() && totalsQuery.next()) {
        snapshot.indexedFileCount = totalsQuery.value(0).toInt();
        snapshot.extractedTextFileCount = totalsQuery.value(1).toInt();
        snapshot.indexedTotalBytes = totalsQuery.value(2).toLongLong();
        snapshot.messyFileCount = totalsQuery.value(3).toInt();
        snapshot.recentFileCount = totalsQuery.value(4).toInt();
        snapshot.largeFileCount = totalsQuery.value(5).toInt();
        snapshot.largeFileBytes = totalsQuery.value(6).toLongLong();
    }

    QSqlQuery duplicateGroupsQuery(database);
    if (duplicateGroupsQuery.exec(QStringLiteral(
            "SELECT COUNT(*) FROM ("
            "SELECT content_hash FROM indexed_files "
            "WHERE content_hash IS NOT NULL AND content_hash <> '' "
            "GROUP BY content_hash HAVING COUNT(*) > 1)"))) {
        if (duplicateGroupsQuery.next()) {
            snapshot.duplicateGroupCount = duplicateGroupsQuery.value(0).toInt();
        }
    }

    QSqlQuery duplicateFilesQuery(database);
    if (duplicateFilesQuery.exec(QStringLiteral(
            "SELECT COALESCE(SUM(file_count), 0) FROM ("
            "SELECT COUNT(*) AS file_count FROM indexed_files "
            "WHERE content_hash IS NOT NULL AND content_hash <> '' "
            "GROUP BY content_hash HAVING COUNT(*) > 1)"))) {
        if (duplicateFilesQuery.next()) {
            snapshot.duplicateFileCount = duplicateFilesQuery.value(0).toInt();
        }
    }

    QSqlQuery cleanupBytesQuery(database);
    if (cleanupBytesQuery.exec(QStringLiteral(
            "SELECT COALESCE(SUM((file_count - 1) * file_size), 0) FROM ("
            "SELECT COUNT(*) AS file_count, MAX(size_bytes) AS file_size "
            "FROM indexed_files "
            "WHERE content_hash IS NOT NULL AND content_hash <> '' "
            "GROUP BY content_hash HAVING COUNT(*) > 1)"))) {
        if (cleanupBytesQuery.next()) {
            snapshot.potentialCleanupBytes = cleanupBytesQuery.value(0).toLongLong();
        }
    }

    snapshot.topDirectories = loadTopDirectories(database);
    snapshot.topFileTypes = loadTopFileTypes(database);
    snapshot.recentRuns = loadRecentRuns(database);
    snapshot.cleanupCandidates = loadCleanupCandidates(database);
    snapshot.recentFiles = loadRecentFiles(database);
    return snapshot;
}

QVariantList SmartIndexManager::loadTopDirectories(const QSqlDatabase &database)
{
    QVariantList result;
    if (!database.isValid() || !database.isOpen()) {
        return result;
    }

    QSqlQuery query(database);
    if (query.exec(QStringLiteral(
            "SELECT path, file_count, child_directory_count "
            "FROM scanned_directories "
            "ORDER BY file_count DESC, child_directory_count DESC, path ASC LIMIT 5"))) {
        while (query.next()) {
            QVariantMap item;
            const QString directoryPath = query.value(0).toString();
            item.insert(QStringLiteral("path"), directoryPath);
            item.insert(QStringLiteral("label"), displayNameForPath(directoryPath));
            item.insert(QStringLiteral("fileCount"), query.value(1).toInt());
            item.insert(QStringLiteral("childDirectoryCount"), query.value(2).toInt());
            result.push_back(item);
        }
    }

    if (!result.isEmpty()) {
        return result;
    }

    if (!query.exec(QStringLiteral(
            "SELECT directory_path, COUNT(*) AS file_count, COALESCE(SUM(size_bytes), 0) AS total_bytes "
            "FROM indexed_files GROUP BY directory_path ORDER BY file_count DESC, total_bytes DESC LIMIT 5"))) {
        return result;
    }

    while (query.next()) {
        QVariantMap item;
        const QString directoryPath = query.value(0).toString();
        item.insert(QStringLiteral("path"), directoryPath);
        item.insert(QStringLiteral("label"), displayNameForPath(directoryPath));
        item.insert(QStringLiteral("fileCount"), query.value(1).toInt());
        item.insert(QStringLiteral("totalBytes"), query.value(2).toLongLong());
        result.push_back(item);
    }

    return result;
}

QVariantList SmartIndexManager::loadTopFileTypes(const QSqlDatabase &database)
{
    QVariantList result;
    if (!database.isValid() || !database.isOpen()) {
        return result;
    }

    QSqlQuery query(database);
    if (!query.exec(QStringLiteral(
            "SELECT CASE WHEN suffix IS NULL OR suffix = '' THEN '无扩展名' ELSE UPPER(suffix) END AS suffix_label, "
            "COUNT(*) AS file_count "
            "FROM indexed_files GROUP BY suffix_label ORDER BY file_count DESC LIMIT 6"))) {
        return result;
    }

    while (query.next()) {
        QVariantMap item;
        item.insert(QStringLiteral("label"), query.value(0).toString());
        item.insert(QStringLiteral("fileCount"), query.value(1).toInt());
        result.push_back(item);
    }

    return result;
}

QVariantList SmartIndexManager::loadRecentRuns(const QSqlDatabase &database)
{
    QVariantList result;
    if (!database.isValid() || !database.isOpen()) {
        return result;
    }

    QSqlQuery query(database);
    if (query.exec(QStringLiteral(
            "SELECT root_path, status, discovered_directories, scanned_directories, scanned_files, "
            "started_at_utc, finished_at_utc, skipped_directories "
            "FROM scan_runs ORDER BY id DESC LIMIT 5"))) {
        while (query.next()) {
            QVariantMap item;
            item.insert(QStringLiteral("rootPath"), query.value(0).toString());
            item.insert(QStringLiteral("rootLabel"), displayNameForPath(query.value(0).toString()));
            item.insert(QStringLiteral("status"), query.value(1).toString());
            item.insert(QStringLiteral("queuedFiles"), query.value(2).toInt());
            item.insert(QStringLiteral("processedFiles"), query.value(3).toInt());
            item.insert(QStringLiteral("indexedFiles"), query.value(4).toInt());
            item.insert(QStringLiteral("startedAt"), query.value(5).toString());
            item.insert(QStringLiteral("finishedAt"), query.value(6).toString());
            item.insert(QStringLiteral("skippedDirectories"), query.value(7).toInt());
            result.push_back(item);
        }
    }

    if (!result.isEmpty()) {
        return result;
    }

    if (!query.exec(QStringLiteral(
            "SELECT root_path, status, queued_files, processed_files, indexed_files, started_at_utc, finished_at_utc "
            "FROM index_runs ORDER BY id DESC LIMIT 5"))) {
        return result;
    }

    while (query.next()) {
        QVariantMap item;
        item.insert(QStringLiteral("rootPath"), query.value(0).toString());
        item.insert(QStringLiteral("rootLabel"), displayNameForPath(query.value(0).toString()));
        item.insert(QStringLiteral("status"), query.value(1).toString());
        item.insert(QStringLiteral("queuedFiles"), query.value(2).toInt());
        item.insert(QStringLiteral("processedFiles"), query.value(3).toInt());
        item.insert(QStringLiteral("indexedFiles"), query.value(4).toInt());
        item.insert(QStringLiteral("startedAt"), query.value(5).toString());
        item.insert(QStringLiteral("finishedAt"), query.value(6).toString());
        item.insert(QStringLiteral("skippedDirectories"), 0);
        result.push_back(item);
    }

    return result;
}

QVariantList SmartIndexManager::loadCleanupCandidates(const QSqlDatabase &database)
{
    QVariantList result;
    if (!database.isValid() || !database.isOpen()) {
        return result;
    }

    QSqlQuery query(database);
    query.prepare(QStringLiteral(
        "SELECT f.path, f.name, f.directory_path, f.size_bytes, f.modified_utc, f.kind, "
        "COALESCE(duplicates.file_count, 0) AS duplicate_count, "
        "CASE WHEN f.name LIKE '%副本%' "
        "          OR LOWER(f.name) LIKE '%copy%' "
        "          OR LOWER(f.name) LIKE '%draft%' "
        "          OR LOWER(f.name) LIKE '%final%' "
        "          OR LOWER(f.name) LIKE '%untitled%' "
        "          OR LOWER(f.name) LIKE '%screenshot%' "
        "          OR LOWER(f.name) LIKE '%截屏%' THEN 1 ELSE 0 END AS messy_name "
        "FROM indexed_files AS f "
        "LEFT JOIN ("
        "    SELECT content_hash, COUNT(*) AS file_count "
        "    FROM indexed_files "
        "    WHERE content_hash IS NOT NULL AND content_hash <> '' "
        "    GROUP BY content_hash HAVING COUNT(*) > 1"
        ") AS duplicates ON duplicates.content_hash = f.content_hash "
        "WHERE COALESCE(duplicates.file_count, 0) > 1 "
        "   OR f.name LIKE '%副本%' "
        "   OR LOWER(f.name) LIKE '%copy%' "
        "   OR LOWER(f.name) LIKE '%draft%' "
        "   OR LOWER(f.name) LIKE '%final%' "
        "   OR LOWER(f.name) LIKE '%untitled%' "
        "   OR LOWER(f.name) LIKE '%screenshot%' "
        "   OR LOWER(f.name) LIKE '%截屏%' "
        "   OR f.size_bytes >= ? "
        "ORDER BY (COALESCE(duplicates.file_count, 0) > 1) DESC, messy_name DESC, "
        "f.size_bytes DESC, f.modified_utc DESC LIMIT 12"));
    query.addBindValue(kLargeFileThresholdBytes);
    if (!query.exec()) {
        return result;
    }

    while (query.next()) {
        const qint64 sizeBytes = query.value(3).toLongLong();
        const int duplicateCount = query.value(6).toInt();
        const bool messyName = query.value(7).toBool();
        QString reason;
        QString reasonKey;
        if (duplicateCount > 1) {
            reason = QStringLiteral("发现 %1 份内容相同的文件").arg(duplicateCount);
            reasonKey = QStringLiteral("duplicate");
        } else if (messyName) {
            reason = QStringLiteral("名称看起来像临时稿或重复导出");
            reasonKey = QStringLiteral("messy");
        } else {
            reason = QStringLiteral("大文件，占用空间较多");
            reasonKey = QStringLiteral("large");
        }

        QVariantMap item;
        item.insert(QStringLiteral("path"), query.value(0).toString());
        item.insert(QStringLiteral("name"), query.value(1).toString());
        item.insert(QStringLiteral("directoryPath"), query.value(2).toString());
        item.insert(QStringLiteral("sizeBytes"), sizeBytes);
        item.insert(QStringLiteral("sizeText"), formattedSize(sizeBytes));
        item.insert(QStringLiteral("modifiedAt"), query.value(4).toString());
        item.insert(QStringLiteral("kind"), query.value(5).toString());
        item.insert(QStringLiteral("duplicateCount"), duplicateCount);
        item.insert(QStringLiteral("reason"), reason);
        item.insert(QStringLiteral("reasonKey"), reasonKey);
        result.push_back(item);
    }

    return result;
}

QVariantList SmartIndexManager::loadRecentFiles(const QSqlDatabase &database)
{
    QVariantList result;
    if (!database.isValid() || !database.isOpen()) {
        return result;
    }

    QSqlQuery query(database);
    if (!query.exec(QStringLiteral(
            "SELECT path, name, directory_path, size_bytes, modified_utc, kind "
            "FROM indexed_files "
            "ORDER BY modified_utc DESC, indexed_at_utc DESC LIMIT 8"))) {
        return result;
    }

    while (query.next()) {
        const qint64 sizeBytes = query.value(3).toLongLong();
        QVariantMap item;
        item.insert(QStringLiteral("path"), query.value(0).toString());
        item.insert(QStringLiteral("name"), query.value(1).toString());
        item.insert(QStringLiteral("directoryPath"), query.value(2).toString());
        item.insert(QStringLiteral("sizeBytes"), sizeBytes);
        item.insert(QStringLiteral("sizeText"), formattedSize(sizeBytes));
        item.insert(QStringLiteral("modifiedAt"), query.value(4).toString());
        item.insert(QStringLiteral("kind"), query.value(5).toString());
        result.push_back(item);
    }
    return result;
}

void SmartIndexManager::applySummarySnapshot(const SummarySnapshot &snapshot)
{
    const bool changed = m_indexedFileCount != snapshot.indexedFileCount
                         || m_extractedTextFileCount != snapshot.extractedTextFileCount
                         || m_duplicateGroupCount != snapshot.duplicateGroupCount
                         || m_duplicateFileCount != snapshot.duplicateFileCount
                         || m_messyFileCount != snapshot.messyFileCount
                         || m_recentFileCount != snapshot.recentFileCount
                         || m_largeFileCount != snapshot.largeFileCount
                         || m_indexedTotalBytes != snapshot.indexedTotalBytes
                         || m_largeFileBytes != snapshot.largeFileBytes
                         || m_potentialCleanupBytes != snapshot.potentialCleanupBytes
                         || m_topDirectories != snapshot.topDirectories
                         || m_topFileTypes != snapshot.topFileTypes
                         || m_recentRuns != snapshot.recentRuns
                         || m_cleanupCandidates != snapshot.cleanupCandidates
                         || m_recentFiles != snapshot.recentFiles;
    if (!changed) {
        return;
    }

    m_indexedFileCount = snapshot.indexedFileCount;
    m_extractedTextFileCount = snapshot.extractedTextFileCount;
    m_duplicateGroupCount = snapshot.duplicateGroupCount;
    m_duplicateFileCount = snapshot.duplicateFileCount;
    m_messyFileCount = snapshot.messyFileCount;
    m_recentFileCount = snapshot.recentFileCount;
    m_largeFileCount = snapshot.largeFileCount;
    m_indexedTotalBytes = snapshot.indexedTotalBytes;
    m_largeFileBytes = snapshot.largeFileBytes;
    m_potentialCleanupBytes = snapshot.potentialCleanupBytes;
    m_topDirectories = snapshot.topDirectories;
    m_topFileTypes = snapshot.topFileTypes;
    m_recentRuns = snapshot.recentRuns;
    m_cleanupCandidates = snapshot.cleanupCandidates;
    m_recentFiles = snapshot.recentFiles;
    emit summaryChanged();
}

void SmartIndexManager::refreshSummaryData()
{
    if (!openDatabase()) {
        return;
    }

    if (!m_scanning) {
        if (const auto state = loadLastScanState(m_database))
            applyLastScanState(*state);
    }
    applySummarySnapshot(loadSummarySnapshot(m_database));
    setInitialSummaryReady();
}

std::optional<SmartIndexManager::LastScanState> SmartIndexManager::loadLastScanState(
    const QSqlDatabase &database)
{
    QSqlQuery query(database);
    if (!query.exec(QStringLiteral(
            "SELECT root_path, scanned_directories, discovered_directories, scanned_files, skipped_directories "
            "FROM scan_runs ORDER BY id DESC LIMIT 1")) || !query.next()) {
        return std::nullopt;
    }

    return LastScanState{query.value(0).toString(), query.value(1).toInt(), query.value(2).toInt(),
                         query.value(3).toInt(), query.value(4).toInt()};
}

void SmartIndexManager::applyLastScanState(const LastScanState &state)
{
    const bool currentRootChanged = m_currentRootPath != state.rootPath;
    const bool scanChanged = m_currentScanPath != state.rootPath
                             || m_scannedDirectoryCount != state.scannedDirectories
                             || m_discoveredDirectoryCount != state.discoveredDirectories
                             || m_scannedFileCount != state.scannedFiles
                             || m_skippedDirectoryCount != state.skippedDirectories
                             || m_pendingDirectoryCount != 0;

    m_currentRootPath = state.rootPath;
    m_currentScanPath = state.rootPath;
    m_scannedDirectoryCount = state.scannedDirectories;
    m_discoveredDirectoryCount = state.discoveredDirectories;
    m_scannedFileCount = state.scannedFiles;
    m_skippedDirectoryCount = state.skippedDirectories;
    m_pendingDirectoryCount = 0;

    if (currentRootChanged) {
        emit currentRootPathChanged();
    }
    if (scanChanged) {
        emit scanProgressChanged();
        emit progressChanged();
        emit summaryChanged();
    }
}

SmartIndexManager::SemanticSearchResult SmartIndexManager::loadSemanticResults(
    const QString &databasePath, const QString &query, const std::atomic_bool &cancelled)
{
    SemanticSearchResult result;
    if (query.isEmpty() || cancelled.load() || !QFileInfo::exists(databasePath))
        return result;

    const QStringList tokens = tokenizeQuery(query);
    const QueryTimeRange timeRange = timeRangeForQuery(query);
    if (tokens.isEmpty() && !timeRange.isActive())
        return result;

    const QString error = QStringLiteral("无法读取智能索引，请重试。");
    const auto database = QuickSearchCache::open(databasePath, SQLITE_OPEN_READONLY, cancelled);
    if (!database) {
        result.error = error;
        return result;
    }

    QStringList scoreParts;
    QStringList timeFilters;
    QVariantList bindings;
    // A match on another keyword outranks any change in match location.
    const int coverageWeight = 100 * tokens.size();
    for (QString token : tokens) {
        token.replace(u'\\', QStringLiteral("\\\\"));
        token.replace(u'%', QStringLiteral("\\%"));
        token.replace(u'_', QStringLiteral("\\_"));
        const QString pattern = u'%' + token + u'%';
        scoreParts << QStringLiteral(
            "CASE WHEN name LIKE ? ESCAPE '\\' THEN %1 "
            "WHEN extracted_text LIKE ? ESCAPE '\\' THEN %2 "
            "WHEN directory_path LIKE ? ESCAPE '\\' THEN %3 ELSE 0 END")
                          .arg(coverageWeight + 90)
                          .arg(coverageWeight + 55)
                          .arg(coverageWeight + 30);
        bindings << pattern << pattern << pattern;
    }
    if (!timeRange.startUtc.isEmpty()) {
        timeFilters << QStringLiteral("modified_utc >= ?");
        bindings << timeRange.startUtc;
    }
    if (!timeRange.endUtc.isEmpty()) {
        timeFilters << QStringLiteral("modified_utc < ?");
        bindings << timeRange.endUtc;
    }

    const QString order = QStringLiteral("score DESC, modified_utc DESC, indexed_at_utc DESC, path");
    const QString statement = QStringLiteral(
        "WITH ranked AS MATERIALIZED ("
        "SELECT path, modified_utc, indexed_at_utc, (%1) AS score FROM indexed_files %2), "
        "hits AS (SELECT * FROM ranked %3 ORDER BY %4 LIMIT ?) "
        "SELECT f.path, f.name, f.directory_path, f.suffix, f.size_bytes, f.modified_utc, f.kind, "
        "f.extracted_text, f.extracted_char_count, hits.score "
        "FROM hits JOIN indexed_files f ON f.path = hits.path "
        "ORDER BY hits.score DESC, hits.modified_utc DESC, hits.indexed_at_utc DESC, hits.path")
        .arg(scoreParts.isEmpty() ? QStringLiteral("0") : scoreParts.join(QStringLiteral(" + ")),
             timeFilters.isEmpty() ? QString()
                                   : QStringLiteral("WHERE ") + timeFilters.join(QStringLiteral(" AND ")),
             tokens.isEmpty() ? QString() : QStringLiteral("WHERE score > 0"),
             order);
    bindings << kSemanticResultLimit + 1;
    const auto statementHandle = QuickSearchCache::prepare(database.get(), statement, bindings);
    if (!statementHandle) {
        result.error = error;
        return result;
    }

    const QLocale locale;
    sqlite3_stmt *row = statementHandle.get();
    int status = SQLITE_OK;
    while (!cancelled.load() && (status = sqlite3_step(row)) == SQLITE_ROW) {
        if (result.rows.size() == kSemanticResultLimit) {
            result.truncated = true;
            break;
        }
        const QString path = QuickSearchCache::text(row, 0);
        const QString name = QuickSearchCache::text(row, 1);
        const QString directoryPath = QuickSearchCache::text(row, 2);
        const QString suffix = QuickSearchCache::text(row, 3);
        const qint64 sizeBytes = sqlite3_column_int64(row, 4);
        const QDateTime modifiedAt = QDateTime::fromString(QuickSearchCache::text(row, 5), Qt::ISODate);
        const QString kind = QuickSearchCache::text(row, 6);
        const QString extractedText = QuickSearchCache::text(row, 7);
        const int extractedCharCount = sqlite3_column_int(row, 8);
        const int score = sqlite3_column_int(row, 9);
        QStringList matchReasons;
        bool nameMatched = false;
        bool pathMatched = false;
        bool contentMatched = false;
        for (const QString &token : tokens) {
            nameMatched = nameMatched || name.contains(token, Qt::CaseInsensitive);
            pathMatched = pathMatched || directoryPath.contains(token, Qt::CaseInsensitive);
            contentMatched = contentMatched || extractedText.contains(token, Qt::CaseInsensitive);
        }
        if (nameMatched) {
            matchReasons << QStringLiteral("名称命中");
        }
        if (contentMatched) {
            matchReasons << QStringLiteral("正文命中");
        }
        if (pathMatched) {
            matchReasons << QStringLiteral("路径命中");
        }
        if (timeRange.isActive()) {
            matchReasons << QStringLiteral("时间符合");
        }
        const QString preview = contentMatched ? makePreviewSnippet(extractedText, tokens) : QString();

        QVariantMap item;
        item.insert(QStringLiteral("path"), path);
        item.insert(QStringLiteral("name"), name);
        item.insert(QStringLiteral("directoryPath"), directoryPath);
        item.insert(QStringLiteral("directoryLabel"), displayNameForPath(directoryPath));
        item.insert(QStringLiteral("suffix"), suffix);
        item.insert(QStringLiteral("sizeBytes"), sizeBytes);
        item.insert(QStringLiteral("sizeText"), locale.formattedDataSize(sizeBytes, 1, QLocale::DataSizeIecFormat));
        item.insert(QStringLiteral("modifiedAt"), modifiedAt.toLocalTime().toString(QStringLiteral("yyyy-MM-dd HH:mm")));
        item.insert(QStringLiteral("kind"), kind);
        item.insert(QStringLiteral("score"), score);
        item.insert(QStringLiteral("matchReason"), matchReasons.join(QStringLiteral(" · ")));
        item.insert(QStringLiteral("extractedCharCount"), extractedCharCount);
        item.insert(QStringLiteral("preview"),
                    preview);
        result.rows.push_back(item);
    }

    if (status != SQLITE_DONE && status != SQLITE_ROW && !cancelled.load()) {
        result = {};
        result.error = error;
    }
    return result;
}

QVariantList SmartIndexManager::loadFileSearchResults(const QString &query) const
{
    QVariantList result;
    if (!m_database.isValid() || !m_database.isOpen()) {
        return result;
    }

    const QString normalizedQuery = query.simplified().toLower();
    if (normalizedQuery.size() < 2) {
        return result;
    }

    const QStringList tokens = tokenizeQuery(normalizedQuery);
    if (tokens.isEmpty()) {
        return result;
    }

    QStringList scoreParts;
    QStringList whereParts;
    QVariantList scoreBindings;
    QVariantList whereBindings;
    for (const QString &token : tokens) {
        const QString containsPattern = QStringLiteral("%%1%").arg(token);
        const QString prefixPattern = QStringLiteral("%1%").arg(token);

        scoreParts << QStringLiteral("CASE WHEN LOWER(name) = ? THEN 280 ELSE 0 END")
                   << QStringLiteral("CASE WHEN LOWER(name) LIKE ? THEN 160 ELSE 0 END")
                   << QStringLiteral("CASE WHEN LOWER(name) LIKE ? THEN 80 ELSE 0 END");
        scoreBindings << token << prefixPattern << containsPattern;
        whereParts << QStringLiteral("LOWER(name) LIKE ?");
        whereBindings << containsPattern;
    }

    const QString statement = QStringLiteral(
                                  "SELECT path, name, directory_path, suffix, size_bytes, modified_utc, kind, "
                                  "root_path, (%1) AS score "
                                  "FROM scanned_files "
                                  "WHERE (%2) "
                                  "ORDER BY score DESC, LENGTH(name) ASC, modified_utc DESC, scanned_at_utc DESC LIMIT %3")
                                  .arg(scoreParts.join(QStringLiteral(" + ")),
                                       whereParts.join(QStringLiteral(" OR ")),
                                       QString::number(kFileSearchResultLimit));

    QSqlQuery searchQuery(m_database);
    searchQuery.prepare(statement);
    const QVariantList bindValues = scoreBindings + whereBindings;
    for (const QVariant &value : bindValues) {
        searchQuery.addBindValue(value);
    }

    if (!searchQuery.exec()) {
        return result;
    }

    while (searchQuery.next()) {
        const QString path = searchQuery.value(0).toString();
        const QString name = searchQuery.value(1).toString();
        const QString directoryPath = searchQuery.value(2).toString();
        const QString suffix = searchQuery.value(3).toString();
        const qint64 sizeBytes = searchQuery.value(4).toLongLong();
        const QString modifiedAt = searchQuery.value(5).toString();
        const QString kind = searchQuery.value(6).toString();
        const QString rootPath = searchQuery.value(7).toString();
        const int score = searchQuery.value(8).toInt();

        QVariantMap item;
        item.insert(QStringLiteral("path"), path);
        item.insert(QStringLiteral("name"), name);
        item.insert(QStringLiteral("directoryPath"), directoryPath);
        item.insert(QStringLiteral("directoryLabel"), displayNameForPath(directoryPath));
        item.insert(QStringLiteral("suffix"), suffix);
        item.insert(QStringLiteral("sizeBytes"), sizeBytes);
        item.insert(QStringLiteral("sizeText"), formatBytes(sizeBytes));
        item.insert(QStringLiteral("modifiedAt"), modifiedAt);
        item.insert(QStringLiteral("kind"), kind);
        item.insert(QStringLiteral("rootPath"), rootPath);
        item.insert(QStringLiteral("rootLabel"), displayNameForPath(rootPath));
        item.insert(QStringLiteral("score"), score);
        item.insert(QStringLiteral("matchReason"), QStringLiteral("名称命中"));
        result.push_back(item);
    }

    return result;
}

void SmartIndexManager::updateSemanticResults(const QVariantList &results)
{
    if (m_semanticResults == results) {
        return;
    }

    m_semanticResults = results;
    emit semanticResultsChanged();
}

void SmartIndexManager::updateFileSearchResults(const QVariantList &results)
{
    if (m_fileSearchResults == results) {
        return;
    }

    m_fileSearchResults = results;
    emit fileSearchResultsChanged();
}

void SmartIndexManager::updateGraphData(const QString &focusPath,
                                        const QString &focusLabel,
                                        const QVariantList &nodes,
                                        const QVariantList &links,
                                        const QVariantList &highlights,
                                        const QVariantList &relatedItems)
{
    const bool changed = m_graphFocusPath != focusPath || m_graphFocusLabel != focusLabel
                         || m_graphNodes != nodes || m_graphLinks != links
                         || m_graphHighlights != highlights
                         || m_graphRelatedItems != relatedItems;
    if (!changed) {
        return;
    }

    m_graphFocusPath = focusPath;
    m_graphFocusLabel = focusLabel;
    m_graphNodes = nodes;
    m_graphLinks = links;
    m_graphHighlights = highlights;
    m_graphRelatedItems = relatedItems;
    emit graphChanged();
}
