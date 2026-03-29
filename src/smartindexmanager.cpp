#include "smartindexmanager.h"

#include <algorithm>

#include <QCryptographicHash>
#include <QDateTime>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QFileInfo>
#include <QFileInfoList>
#include <QLocale>
#include <QMap>
#include <QRegularExpression>
#include <QSet>
#include <QSqlError>
#include <QSqlQuery>
#include <QSqlRecord>
#include <QStandardPaths>
#include <QUuid>

namespace {

constexpr qint64 kMaxTextExtractBytes = 1024 * 1024;
constexpr qint64 kMaxHashFileBytes = 16 * 1024 * 1024;
constexpr int kBatchSize = 12;
constexpr int kScanBatchSize = 18;
constexpr int kSemanticResultLimit = 18;
constexpr int kFileSearchResultLimit = 200;

QString displayNameForPath(const QString &path)
{
    const QFileInfo info(path);
    return info.fileName().isEmpty() ? path : info.fileName();
}

QString normalizedTimestamp(const QDateTime &dateTime)
{
    return dateTime.toUTC().toString(Qt::ISODate);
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
    const QString normalized = query.simplified().toLower();
    if (normalized.isEmpty()) {
        return {};
    }

    QStringList tokens = normalized.split(
        QRegularExpression(QStringLiteral("[\\s,，。；;、|/]+")),
        Qt::SkipEmptyParts);
    tokens.removeDuplicates();
    return tokens;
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

struct DirectoryAggregate {
    int fileCount = 0;
    qint64 totalBytes = 0;
};

QVariantMap makeGraphNode(const QString &title,
                          const QString &subtitle,
                          qreal x,
                          qreal y,
                          int size,
                          const QString &color,
                          const QString &border)
{
    QVariantMap node;
    node.insert(QStringLiteral("title"), title);
    node.insert(QStringLiteral("subtitle"), subtitle);
    node.insert(QStringLiteral("x"), x);
    node.insert(QStringLiteral("y"), y);
    node.insert(QStringLiteral("size"), size);
    node.insert(QStringLiteral("color"), color);
    node.insert(QStringLiteral("border"), border);
    return node;
}

} // namespace

SmartIndexManager::SmartIndexManager(QObject *parent)
    : QObject(parent)
    , m_connectionName(QStringLiteral("smart_index_%1")
                           .arg(reinterpret_cast<quintptr>(this), 0, 16))
    , m_databasePath(defaultDatabasePath())
{
    m_batchTimer.setInterval(0);
    connect(&m_batchTimer, &QTimer::timeout, this, &SmartIndexManager::processNextBatch);
    m_scanTimer.setInterval(0);
    connect(&m_scanTimer, &QTimer::timeout, this, &SmartIndexManager::processNextScanBatch);

    if (openDatabase()) {
        refreshSummaryData();
        searchSemantic({});
        searchFiles({});
        refreshRelationGraph(homeDirectory());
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

SmartIndexManager::~SmartIndexManager()
{
    const QString connectionName = m_connectionName;
    if (m_database.isValid()) {
        m_database.close();
    }
    m_database = {};
    QSqlDatabase::removeDatabase(connectionName);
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

qint64 SmartIndexManager::indexedTotalBytes() const
{
    return m_indexedTotalBytes;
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

QVariantList SmartIndexManager::semanticResults() const
{
    return m_semanticResults;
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
    const QString normalizedRootPath = normalizeDirectoryPath(rootPath);
    if (normalizedRootPath.isEmpty()) {
        setLastErrorMessage(QStringLiteral("无法建立索引：目录无效。"));
        return;
    }

    if (!openDatabase()) {
        setLastErrorMessage(QStringLiteral("无法打开索引数据库。"));
        return;
    }

    if (m_scanning) {
        stopScan();
    }

    if (m_indexing) {
        finishCurrentRun(QStringLiteral("cancelled"));
    }

    m_pendingFilePaths = collectFilePaths(normalizedRootPath, &m_scannedDirectoryCount);
    m_currentRootPath = normalizedRootPath;
    m_lastIndexedPath.clear();
    m_runToken = QUuid::createUuid().toString(QUuid::WithoutBraces);
    m_nextPendingIndex = 0;
    m_queuedFileCount = m_pendingFilePaths.size();
    m_processedFileCount = 0;
    m_currentRunIndexedCount = 0;
    m_currentRunExtractedTextCount = 0;
    m_currentRunId = -1;

    emit currentRootPathChanged();
    emit progressChanged();
    setLastErrorMessage({});

    QSqlQuery insertRun(m_database);
    insertRun.prepare(QStringLiteral(
        "INSERT INTO index_runs (root_path, started_at_utc, status, queued_files, scanned_directories) "
        "VALUES (?, ?, ?, ?, ?)"));
    insertRun.addBindValue(normalizedRootPath);
    insertRun.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));
    insertRun.addBindValue(QStringLiteral("running"));
    insertRun.addBindValue(m_queuedFileCount);
    insertRun.addBindValue(m_scannedDirectoryCount);
    if (!insertRun.exec()) {
        setLastErrorMessage(insertRun.lastError().text());
    } else {
        m_currentRunId = insertRun.lastInsertId().toInt();
    }

    if (m_pendingFilePaths.isEmpty()) {
        setStatusText(QStringLiteral("当前目录没有找到可索引的文件。"));
        finishCurrentRun(QStringLiteral("completed"));
        return;
    }

    setStatusText(QStringLiteral("正在索引 %1，共 %2 个文件。")
                      .arg(displayNameForPath(normalizedRootPath))
                      .arg(m_queuedFileCount));
    setIndexing(true);
    m_batchTimer.start();
}

void SmartIndexManager::indexHomeDirectory()
{
    startIndexing(homeDirectory());
}

void SmartIndexManager::startScan(const QString &rootPath)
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

    const bool rootChanged = m_currentRootPath != normalizedRootPath;
    m_currentRootPath = normalizedRootPath;
    m_currentScanPath = normalizedRootPath;
    m_pendingDirectoryPaths.clear();
    m_pendingDirectoryPaths.push_back(normalizedRootPath);
    m_nextPendingDirectoryIndex = 0;
    m_scannedDirectoryCount = 0;
    m_scannedFileCount = 0;
    m_discoveredDirectoryCount = 1;
    m_pendingDirectoryCount = 1;
    m_skippedDirectoryCount = 0;
    m_currentScanRunId = -1;
    setLastErrorMessage({});

    QSqlQuery clearFiles(m_database);
    clearFiles.prepare(QStringLiteral("DELETE FROM scanned_files WHERE root_path = ?"));
    clearFiles.addBindValue(normalizedRootPath);
    if (!clearFiles.exec()) {
        setLastErrorMessage(clearFiles.lastError().text());
    }

    QSqlQuery clearDirectories(m_database);
    clearDirectories.prepare(QStringLiteral("DELETE FROM scanned_directories WHERE root_path = ?"));
    clearDirectories.addBindValue(normalizedRootPath);
    if (!clearDirectories.exec()) {
        setLastErrorMessage(clearDirectories.lastError().text());
    }

    updateFileSearchResults(loadFileSearchResults(m_fileSearchQuery));

    QSqlQuery insertRun(m_database);
    insertRun.prepare(QStringLiteral(
        "INSERT INTO scan_runs (root_path, started_at_utc, status, discovered_directories) "
        "VALUES (?, ?, ?, ?)"));
    insertRun.addBindValue(normalizedRootPath);
    insertRun.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));
    insertRun.addBindValue(QStringLiteral("running"));
    insertRun.addBindValue(m_discoveredDirectoryCount);
    if (!insertRun.exec()) {
        setLastErrorMessage(insertRun.lastError().text());
    } else {
        m_currentScanRunId = insertRun.lastInsertId().toInt();
    }

    if (rootChanged) {
        emit currentRootPathChanged();
    }
    emit progressChanged();
    emit scanProgressChanged();

    setStatusText(QStringLiteral("正在准备扫描 %1。").arg(normalizedRootPath));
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

    finishCurrentRun(QStringLiteral("cancelled"));
    setStatusText(QStringLiteral("索引已停止。"));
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
    refreshSummaryData();
    updateSemanticResults(loadSemanticResults(m_semanticQuery));
    updateFileSearchResults(loadFileSearchResults(m_fileSearchQuery));
    refreshRelationGraph(m_graphFocusPath);
}

QString SmartIndexManager::formatBytes(qint64 bytes) const
{
    return QLocale().formattedDataSize(bytes, 1, QLocale::DataSizeIecFormat);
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
    setSemanticQuery(query);
    if (!openDatabase()) {
        updateSemanticResults({});
        return;
    }

    updateSemanticResults(loadSemanticResults(m_semanticQuery));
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
                                  QStringLiteral("当前焦点"),
                                  0.50,
                                  0.44,
                                  104,
                                  QStringLiteral("#DDEEFF"),
                                  QStringLiteral("#BCD8FF")));

    if (!openDatabase()) {
        updateGraphData(normalizedFocus, focusLabel, nodes, links, highlights, relatedItems);
        return;
    }

    const QString likeValue = normalizedFocus + QStringLiteral("/%");
    int fileCount = 0;
    int textReadyCount = 0;
    qint64 totalBytes = 0;

    QSqlQuery summaryQuery(m_database);
    summaryQuery.prepare(QStringLiteral(
        "SELECT COUNT(*), "
        "SUM(CASE WHEN extracted_char_count > 0 THEN 1 ELSE 0 END), "
        "COALESCE(SUM(size_bytes), 0) "
        "FROM indexed_files "
        "WHERE directory_path = ? OR directory_path LIKE ?"));
    summaryQuery.addBindValue(normalizedFocus);
    summaryQuery.addBindValue(likeValue);
    if (summaryQuery.exec() && summaryQuery.next()) {
        fileCount = summaryQuery.value(0).toInt();
        textReadyCount = summaryQuery.value(1).toInt();
        totalBytes = summaryQuery.value(2).toLongLong();
    }

    QVariantList topTypes;
    QSqlQuery typeQuery(m_database);
    typeQuery.prepare(QStringLiteral(
        "SELECT CASE WHEN suffix IS NULL OR suffix = '' THEN '无扩展名' ELSE UPPER(suffix) END AS suffix_label, "
        "COUNT(*) AS file_count "
        "FROM indexed_files "
        "WHERE directory_path = ? OR directory_path LIKE ? "
        "GROUP BY suffix_label ORDER BY file_count DESC LIMIT 3"));
    typeQuery.addBindValue(normalizedFocus);
    typeQuery.addBindValue(likeValue);
    if (typeQuery.exec()) {
        while (typeQuery.next()) {
            QVariantMap item;
            item.insert(QStringLiteral("label"), typeQuery.value(0).toString());
            item.insert(QStringLiteral("fileCount"), typeQuery.value(1).toInt());
            topTypes.push_back(item);
        }
    }

    QMap<QString, DirectoryAggregate> childDirectories;
    QSqlQuery directoryQuery(m_database);
    directoryQuery.prepare(QStringLiteral(
        "SELECT directory_path, COUNT(*) AS file_count, COALESCE(SUM(size_bytes), 0) AS total_bytes "
        "FROM indexed_files "
        "WHERE directory_path = ? OR directory_path LIKE ? "
        "GROUP BY directory_path"));
    directoryQuery.addBindValue(normalizedFocus);
    directoryQuery.addBindValue(likeValue);
    if (directoryQuery.exec()) {
        const QDir focusDirectory(normalizedFocus);
        while (directoryQuery.next()) {
            const QString directoryPath = directoryQuery.value(0).toString();
            const QString relativePath = focusDirectory.relativeFilePath(directoryPath);
            const QString childKey = relativePath == QStringLiteral(".")
                                         ? displayNameForPath(normalizedFocus)
                                         : relativePath.section(u'/', 0, 0);
            DirectoryAggregate aggregate = childDirectories.value(childKey);
            aggregate.fileCount += directoryQuery.value(1).toInt();
            aggregate.totalBytes += directoryQuery.value(2).toLongLong();
            childDirectories.insert(childKey, aggregate);
        }
    }

    QList<QPair<QString, DirectoryAggregate>> sortedDirectories;
    for (auto iterator = childDirectories.cbegin(); iterator != childDirectories.cend(); ++iterator) {
        if (iterator.key() == displayNameForPath(normalizedFocus)) {
            continue;
        }
        sortedDirectories.push_back({iterator.key(), iterator.value()});
    }
    std::sort(sortedDirectories.begin(),
              sortedDirectories.end(),
              [](const auto &left, const auto &right) {
                  if (left.second.fileCount != right.second.fileCount) {
                      return left.second.fileCount > right.second.fileCount;
                  }
                  return left.second.totalBytes > right.second.totalBytes;
              });

    QVariantList topChildren;
    for (int index = 0; index < sortedDirectories.size() && index < 3; ++index) {
        QVariantMap item;
        item.insert(QStringLiteral("label"), sortedDirectories.at(index).first);
        item.insert(QStringLiteral("fileCount"), sortedDirectories.at(index).second.fileCount);
        topChildren.push_back(item);
    }

    QSqlQuery recentQuery(m_database);
    recentQuery.prepare(QStringLiteral(
        "SELECT path, name, kind, modified_utc "
        "FROM indexed_files "
        "WHERE directory_path = ? OR directory_path LIKE ? "
        "ORDER BY modified_utc DESC, indexed_at_utc DESC LIMIT 6"));
    recentQuery.addBindValue(normalizedFocus);
    recentQuery.addBindValue(likeValue);
    if (recentQuery.exec()) {
        while (recentQuery.next()) {
            QVariantMap item;
            item.insert(QStringLiteral("path"), recentQuery.value(0).toString());
            item.insert(QStringLiteral("title"), recentQuery.value(1).toString());
            item.insert(QStringLiteral("subtitle"), recentQuery.value(2).toString());
            item.insert(QStringLiteral("modifiedAt"), recentQuery.value(3).toString());
            relatedItems.push_back(item);
        }
    }

    const QList<QPair<qreal, qreal>> orbitPositions = {
        {0.20, 0.18}, {0.80, 0.18}, {0.18, 0.70}, {0.82, 0.68}, {0.36, 0.82}, {0.64, 0.84},
    };
    int positionIndex = 0;
    int nodeIndex = 1;

    for (int index = 0; index < topChildren.size() && positionIndex < orbitPositions.size(); ++index) {
        const QVariantMap item = topChildren.at(index).toMap();
        const auto position = orbitPositions.at(positionIndex++);
        nodes.push_back(makeGraphNode(item.value(QStringLiteral("label")).toString(),
                                      QStringLiteral("目录 · %1 项")
                                          .arg(item.value(QStringLiteral("fileCount")).toInt()),
                                      position.first,
                                      position.second,
                                      72,
                                      QStringLiteral("#EEF7FF"),
                                      QStringLiteral("#C9E0FF")));
        QVariantList link;
        link.push_back(0);
        link.push_back(nodeIndex++);
        links.push_back(link);
    }

    for (int index = 0; index < topTypes.size() && positionIndex < orbitPositions.size(); ++index) {
        const QVariantMap item = topTypes.at(index).toMap();
        const auto position = orbitPositions.at(positionIndex++);
        nodes.push_back(makeGraphNode(item.value(QStringLiteral("label")).toString(),
                                      QStringLiteral("类型 · %1 项")
                                          .arg(item.value(QStringLiteral("fileCount")).toInt()),
                                      position.first,
                                      position.second,
                                      64,
                                      QStringLiteral("#EEF8F1"),
                                      QStringLiteral("#CCE4D3")));
        QVariantList link;
        link.push_back(0);
        link.push_back(nodeIndex++);
        links.push_back(link);
    }

    QVariantMap coverageCard;
    coverageCard.insert(QStringLiteral("title"), QStringLiteral("覆盖文件"));
    coverageCard.insert(QStringLiteral("value"), QStringLiteral("%1 项").arg(fileCount));
    coverageCard.insert(QStringLiteral("detail"), QStringLiteral("当前目录及子目录中已进入智能索引的文件数量"));
    highlights.push_back(coverageCard);

    QVariantMap textCard;
    textCard.insert(QStringLiteral("title"), QStringLiteral("文本就绪"));
    textCard.insert(QStringLiteral("value"), QStringLiteral("%1 项").arg(textReadyCount));
    textCard.insert(QStringLiteral("detail"), QStringLiteral("这些文件已经具备全文检索和语义分析基础"));
    highlights.push_back(textCard);

    QVariantMap sizeCard;
    sizeCard.insert(QStringLiteral("title"), QStringLiteral("资料体量"));
    sizeCard.insert(QStringLiteral("value"), formatBytes(totalBytes));
    sizeCard.insert(QStringLiteral("detail"), QStringLiteral("用于衡量当前主题的资料规模"));
    highlights.push_back(sizeCard);

    QVariantMap focusCard;
    focusCard.insert(QStringLiteral("title"), QStringLiteral("核心结构"));
    focusCard.insert(QStringLiteral("value"),
                     !topChildren.isEmpty()
                         ? topChildren.constFirst().toMap().value(QStringLiteral("label")).toString()
                         : QStringLiteral("待补充索引"));
    focusCard.insert(QStringLiteral("detail"),
                     !topTypes.isEmpty()
                         ? QStringLiteral("主要类型：%1")
                               .arg(topTypes.constFirst().toMap().value(QStringLiteral("label")).toString())
                         : QStringLiteral("先运行索引后再建立目录关系"));
    highlights.push_back(focusCard);

    updateGraphData(normalizedFocus, focusLabel, nodes, links, highlights, relatedItems);
}

void SmartIndexManager::processNextBatch()
{
    if (!m_indexing) {
        return;
    }

    const int upperBound = qMin(m_nextPendingIndex + kBatchSize, m_pendingFilePaths.size());
    for (; m_nextPendingIndex < upperBound; ++m_nextPendingIndex) {
        const QString path = m_pendingFilePaths.at(m_nextPendingIndex);
        indexFile(path);
        ++m_processedFileCount;
        m_lastIndexedPath = path;
    }

    emit progressChanged();

    if (m_processedFileCount % 60 == 0 || m_processedFileCount == m_queuedFileCount) {
        refreshSummaryData();
    }

    if (m_nextPendingIndex >= m_pendingFilePaths.size()) {
        finishCurrentRun(QStringLiteral("completed"));
        setStatusText(QStringLiteral("索引完成：共更新 %1 个文件。").arg(m_currentRunIndexedCount));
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
        const QString scannedAt = normalizedTimestamp(QDateTime::currentDateTimeUtc());
        for (const QFileInfo &entryInfo : entries) {
            if (entryInfo.isDir()) {
                if (entryInfo.isSymLink() || !entryInfo.isReadable()) {
                    ++m_skippedDirectoryCount;
                    continue;
                }

                m_pendingDirectoryPaths.push_back(entryInfo.absoluteFilePath());
                ++m_discoveredDirectoryCount;
                ++directoryChildCount;
            } else if (entryInfo.isFile() || entryInfo.isSymLink()) {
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
                    upsertFile.addBindValue(entryInfo.absoluteFilePath());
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
                setLastErrorMessage(upsertDirectory.lastError().text());
            }
        }

        ++m_scannedDirectoryCount;
    }

    m_pendingDirectoryCount = qMax(0, m_pendingDirectoryPaths.size() - m_nextPendingDirectoryIndex);
    if (openDatabase() && m_currentScanRunId > 0) {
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
            setLastErrorMessage(updateRun.lastError().text());
        }
    }
    emit progressChanged();
    emit scanProgressChanged();
    setStatusText(QStringLiteral("正在扫描 %1，已发现 %2 个文件和 %3 个文件夹。")
                      .arg(m_currentScanPath)
                      .arg(m_scannedFileCount)
                      .arg(m_scannedDirectoryCount));

    if (m_nextPendingDirectoryIndex >= m_pendingDirectoryPaths.size()) {
        finishCurrentScan(QStringLiteral("扫描完成：共发现 %1 个文件，扫描 %2 个文件夹。")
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

void SmartIndexManager::finishCurrentRun(const QString &status, const QString &errorMessage)
{
    m_batchTimer.stop();
    setIndexing(false);

    if (openDatabase() && m_currentRunId > 0) {
        QSqlQuery updateRun(m_database);
        updateRun.prepare(QStringLiteral(
            "UPDATE index_runs "
            "SET finished_at_utc = ?, status = ?, processed_files = ?, indexed_files = ?, "
            "extracted_text_files = ?, scanned_directories = ?, last_error = ? "
            "WHERE id = ?"));
        updateRun.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));
        updateRun.addBindValue(status);
        updateRun.addBindValue(m_processedFileCount);
        updateRun.addBindValue(m_currentRunIndexedCount);
        updateRun.addBindValue(m_currentRunExtractedTextCount);
        updateRun.addBindValue(m_scannedDirectoryCount);
        updateRun.addBindValue(errorMessage);
        updateRun.addBindValue(m_currentRunId);
        if (!updateRun.exec()) {
            setLastErrorMessage(updateRun.lastError().text());
        }
    }

    refreshSummaryData();
    updateSemanticResults(loadSemanticResults(m_semanticQuery));
    refreshRelationGraph(m_currentRootPath);
    m_currentRunId = -1;
    m_runToken.clear();
}

void SmartIndexManager::finishCurrentScan(const QString &statusMessage)
{
    m_scanTimer.stop();
    m_pendingDirectoryCount = qMax(0, m_pendingDirectoryPaths.size() - m_nextPendingDirectoryIndex);

    if (openDatabase() && m_currentScanRunId > 0) {
        QSqlQuery updateRun(m_database);
        updateRun.prepare(QStringLiteral(
            "UPDATE scan_runs "
            "SET finished_at_utc = ?, status = ?, scanned_directories = ?, discovered_directories = ?, "
            "scanned_files = ?, skipped_directories = ?, last_error = ? "
            "WHERE id = ?"));
        updateRun.addBindValue(normalizedTimestamp(QDateTime::currentDateTimeUtc()));
        updateRun.addBindValue(statusMessage.contains(QStringLiteral("停止")) ? QStringLiteral("cancelled")
                                                                             : QStringLiteral("completed"));
        updateRun.addBindValue(m_scannedDirectoryCount);
        updateRun.addBindValue(m_discoveredDirectoryCount);
        updateRun.addBindValue(m_scannedFileCount);
        updateRun.addBindValue(m_skippedDirectoryCount);
        updateRun.addBindValue(m_lastErrorMessage);
        updateRun.addBindValue(m_currentScanRunId);
        if (!updateRun.exec()) {
            setLastErrorMessage(updateRun.lastError().text());
        }
    }

    setScanning(false);
    emit scanProgressChanged();
    setStatusText(statusMessage);
    refreshSummaryData();
    updateFileSearchResults(loadFileSearchResults(m_fileSearchQuery));
    m_currentScanRunId = -1;
}

QStringList SmartIndexManager::collectFilePaths(const QString &rootPath, int *directoryCount) const
{
    QStringList filePaths;
    QSet<QString> directoryPaths;
    directoryPaths.insert(rootPath);

    QDirIterator iterator(rootPath,
                          QDir::Files | QDir::Readable | QDir::NoDotAndDotDot,
                          QDirIterator::Subdirectories);
    while (iterator.hasNext()) {
        const QString nextPath = iterator.next();
        filePaths.push_back(nextPath);
        const QFileInfo info(nextPath);
        directoryPaths.insert(info.absolutePath());
    }

    if (directoryCount) {
        *directoryCount = directoryPaths.size();
    }

    return filePaths;
}

void SmartIndexManager::indexFile(const QString &path)
{
    const QFileInfo info(path);
    if (!info.exists() || !info.isFile() || !info.isReadable()) {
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

SmartIndexManager::SummarySnapshot SmartIndexManager::loadSummarySnapshot() const
{
    SummarySnapshot snapshot;
    if (!m_database.isValid() || !m_database.isOpen()) {
        return snapshot;
    }

    QSqlQuery totalsQuery(m_database);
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
        "          OR LOWER(name) LIKE '%截屏%' THEN 1 ELSE 0 END) "
        "FROM indexed_files"));
    if (totalsQuery.exec() && totalsQuery.next()) {
        snapshot.indexedFileCount = totalsQuery.value(0).toInt();
        snapshot.extractedTextFileCount = totalsQuery.value(1).toInt();
        snapshot.indexedTotalBytes = totalsQuery.value(2).toLongLong();
        snapshot.messyFileCount = totalsQuery.value(3).toInt();
    }

    QSqlQuery duplicateGroupsQuery(m_database);
    if (duplicateGroupsQuery.exec(QStringLiteral(
            "SELECT COUNT(*) FROM ("
            "SELECT content_hash FROM indexed_files "
            "WHERE content_hash IS NOT NULL AND content_hash <> '' "
            "GROUP BY content_hash HAVING COUNT(*) > 1)"))) {
        if (duplicateGroupsQuery.next()) {
            snapshot.duplicateGroupCount = duplicateGroupsQuery.value(0).toInt();
        }
    }

    QSqlQuery duplicateFilesQuery(m_database);
    if (duplicateFilesQuery.exec(QStringLiteral(
            "SELECT COALESCE(SUM(file_count), 0) FROM ("
            "SELECT COUNT(*) AS file_count FROM indexed_files "
            "WHERE content_hash IS NOT NULL AND content_hash <> '' "
            "GROUP BY content_hash HAVING COUNT(*) > 1)"))) {
        if (duplicateFilesQuery.next()) {
            snapshot.duplicateFileCount = duplicateFilesQuery.value(0).toInt();
        }
    }

    snapshot.topDirectories = loadTopDirectories();
    snapshot.topFileTypes = loadTopFileTypes();
    snapshot.recentRuns = loadRecentRuns();
    return snapshot;
}

QVariantList SmartIndexManager::loadTopDirectories() const
{
    QVariantList result;
    if (!m_database.isValid() || !m_database.isOpen()) {
        return result;
    }

    QSqlQuery query(m_database);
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

QVariantList SmartIndexManager::loadTopFileTypes() const
{
    QVariantList result;
    if (!m_database.isValid() || !m_database.isOpen()) {
        return result;
    }

    QSqlQuery query(m_database);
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

QVariantList SmartIndexManager::loadRecentRuns() const
{
    QVariantList result;
    if (!m_database.isValid() || !m_database.isOpen()) {
        return result;
    }

    QSqlQuery query(m_database);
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

void SmartIndexManager::applySummarySnapshot(const SummarySnapshot &snapshot)
{
    const bool changed = m_indexedFileCount != snapshot.indexedFileCount
                         || m_extractedTextFileCount != snapshot.extractedTextFileCount
                         || m_duplicateGroupCount != snapshot.duplicateGroupCount
                         || m_duplicateFileCount != snapshot.duplicateFileCount
                         || m_messyFileCount != snapshot.messyFileCount
                         || m_indexedTotalBytes != snapshot.indexedTotalBytes
                         || m_topDirectories != snapshot.topDirectories
                         || m_topFileTypes != snapshot.topFileTypes
                         || m_recentRuns != snapshot.recentRuns;
    if (!changed) {
        return;
    }

    m_indexedFileCount = snapshot.indexedFileCount;
    m_extractedTextFileCount = snapshot.extractedTextFileCount;
    m_duplicateGroupCount = snapshot.duplicateGroupCount;
    m_duplicateFileCount = snapshot.duplicateFileCount;
    m_messyFileCount = snapshot.messyFileCount;
    m_indexedTotalBytes = snapshot.indexedTotalBytes;
    m_topDirectories = snapshot.topDirectories;
    m_topFileTypes = snapshot.topFileTypes;
    m_recentRuns = snapshot.recentRuns;
    emit summaryChanged();
}

void SmartIndexManager::refreshSummaryData()
{
    if (!openDatabase()) {
        return;
    }

    if (!m_scanning) {
        restoreLastScanState();
    }
    applySummarySnapshot(loadSummarySnapshot());
}

void SmartIndexManager::restoreLastScanState()
{
    if (!m_database.isValid() || !m_database.isOpen()) {
        return;
    }

    QSqlQuery query(m_database);
    if (!query.exec(QStringLiteral(
            "SELECT root_path, scanned_directories, discovered_directories, scanned_files, skipped_directories "
            "FROM scan_runs ORDER BY id DESC LIMIT 1"))) {
        return;
    }

    if (!query.next()) {
        return;
    }

    const QString rootPath = query.value(0).toString();
    const int scannedDirectories = query.value(1).toInt();
    const int discoveredDirectories = query.value(2).toInt();
    const int scannedFiles = query.value(3).toInt();
    const int skippedDirectories = query.value(4).toInt();

    const bool currentRootChanged = m_currentRootPath != rootPath;
    const bool scanChanged = m_currentScanPath != rootPath
                             || m_scannedDirectoryCount != scannedDirectories
                             || m_discoveredDirectoryCount != discoveredDirectories
                             || m_scannedFileCount != scannedFiles
                             || m_skippedDirectoryCount != skippedDirectories
                             || m_pendingDirectoryCount != 0;

    m_currentRootPath = rootPath;
    m_currentScanPath = rootPath;
    m_scannedDirectoryCount = scannedDirectories;
    m_discoveredDirectoryCount = discoveredDirectories;
    m_scannedFileCount = scannedFiles;
    m_skippedDirectoryCount = skippedDirectories;
    m_pendingDirectoryCount = 0;

    if (currentRootChanged) {
        emit currentRootPathChanged();
    }
    if (scanChanged) {
        emit scanProgressChanged();
        emit progressChanged();
    }
}

QVariantList SmartIndexManager::loadSemanticResults(const QString &query) const
{
    QVariantList result;
    if (!m_database.isValid() || !m_database.isOpen()) {
        return result;
    }

    const QString simplifiedQuery = query.simplified();
    const QStringList tokens = tokenizeQuery(simplifiedQuery);

    QString statement;
    QVariantList bindValues;

    if (tokens.isEmpty()) {
        statement = QStringLiteral(
            "SELECT path, name, directory_path, suffix, size_bytes, modified_utc, kind, "
            "COALESCE(extracted_text, ''), extracted_char_count, 0 AS score "
            "FROM indexed_files "
            "ORDER BY modified_utc DESC, indexed_at_utc DESC LIMIT %1")
                        .arg(kSemanticResultLimit);
    } else {
        QStringList scoreParts;
        QStringList whereParts;

        for (const QString &token : tokens) {
            const QString pattern = QStringLiteral("%%1%").arg(token);
            scoreParts << QStringLiteral("CASE WHEN LOWER(name) LIKE ? THEN 90 ELSE 0 END");
            bindValues.push_back(pattern);
            scoreParts << QStringLiteral("CASE WHEN LOWER(path) LIKE ? THEN 36 ELSE 0 END");
            bindValues.push_back(pattern);
            scoreParts << QStringLiteral("CASE WHEN LOWER(COALESCE(extracted_text, '')) LIKE ? THEN 14 ELSE 0 END");
            bindValues.push_back(pattern);

            whereParts << QStringLiteral(
                "(LOWER(name) LIKE ? OR LOWER(path) LIKE ? OR LOWER(COALESCE(extracted_text, '')) LIKE ?)");
            bindValues.push_back(pattern);
            bindValues.push_back(pattern);
            bindValues.push_back(pattern);
        }

        statement = QStringLiteral(
            "SELECT path, name, directory_path, suffix, size_bytes, modified_utc, kind, "
            "COALESCE(extracted_text, ''), extracted_char_count, (%1) AS score "
            "FROM indexed_files "
            "WHERE %2 "
            "ORDER BY score DESC, modified_utc DESC, indexed_at_utc DESC LIMIT %3")
                        .arg(scoreParts.join(QStringLiteral(" + ")),
                             whereParts.join(QStringLiteral(" AND ")),
                             QString::number(kSemanticResultLimit));
    }

    QSqlQuery searchQuery(m_database);
    searchQuery.prepare(statement);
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
        const QString extractedText = searchQuery.value(7).toString();
        const int extractedCharCount = searchQuery.value(8).toInt();
        const int score = searchQuery.value(9).toInt();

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
        item.insert(QStringLiteral("score"), score);
        item.insert(QStringLiteral("extractedCharCount"), extractedCharCount);
        item.insert(QStringLiteral("preview"),
                    makePreviewSnippet(extractedText, tokens).isEmpty()
                        ? QStringLiteral("路径：%1").arg(directoryPath)
                        : makePreviewSnippet(extractedText, tokens));
        result.push_back(item);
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
    QString statement;
    QVariantList bindValues;

    if (normalizedQuery.isEmpty()) {
        statement = QStringLiteral(
            "SELECT path, name, directory_path, suffix, size_bytes, modified_utc, kind, "
            "root_path, 0 AS score "
            "FROM scanned_files "
            "ORDER BY modified_utc DESC, scanned_at_utc DESC, name ASC LIMIT %1")
                        .arg(kFileSearchResultLimit);
    } else {
        const QStringList tokens = tokenizeQuery(normalizedQuery);
        if (tokens.isEmpty()) {
            return result;
        }

        QStringList scoreParts;
        QStringList whereParts;

        for (const QString &token : tokens) {
            const QString containsPattern = QStringLiteral("%%1%").arg(token);
            const QString prefixPattern = QStringLiteral("%1%").arg(token);

            scoreParts << QStringLiteral("CASE WHEN LOWER(name) = ? THEN 280 ELSE 0 END");
            bindValues.push_back(token);
            scoreParts << QStringLiteral("CASE WHEN LOWER(name) LIKE ? THEN 160 ELSE 0 END");
            bindValues.push_back(prefixPattern);
            scoreParts << QStringLiteral("CASE WHEN LOWER(name) LIKE ? THEN 80 ELSE 0 END");
            bindValues.push_back(containsPattern);

            whereParts << QStringLiteral("LOWER(name) LIKE ?");
            bindValues.push_back(containsPattern);
        }

        statement = QStringLiteral(
            "SELECT path, name, directory_path, suffix, size_bytes, modified_utc, kind, "
            "root_path, (%1) AS score "
            "FROM scanned_files "
            "WHERE %2 "
            "ORDER BY score DESC, LENGTH(name) ASC, modified_utc DESC, scanned_at_utc DESC LIMIT %3")
                          .arg(scoreParts.join(QStringLiteral(" + ")),
                               whereParts.join(QStringLiteral(" AND ")),
                               QString::number(kFileSearchResultLimit));
    }

    QSqlQuery searchQuery(m_database);
    searchQuery.prepare(statement);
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
