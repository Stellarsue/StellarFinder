#pragma once

#include <QFileInfo>
#include <QFileIconProvider>
#include <QObject>
#include <QSqlDatabase>
#include <QThreadPool>
#include <QTimer>
#include <QVariantList>

#include <atomic>
#include <memory>
#include <optional>

class QLockFile;

class SmartIndexManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool indexing READ indexing NOTIFY indexingChanged)
    Q_PROPERTY(bool scanning READ scanning NOTIFY scanningChanged)
    Q_PROPERTY(bool initialSummaryReady READ initialSummaryReady NOTIFY initialSummaryReadyChanged)
    Q_PROPERTY(QString statusText READ statusText NOTIFY statusTextChanged)
    Q_PROPERTY(QString currentRootPath READ currentRootPath NOTIFY currentRootPathChanged)
    Q_PROPERTY(QString homeDirectory READ homeDirectory CONSTANT)
    Q_PROPERTY(QString fullScanRoot READ fullScanRoot CONSTANT)
    Q_PROPERTY(QString databasePath READ databasePath CONSTANT)
    Q_PROPERTY(QString semanticQuery READ semanticQuery WRITE setSemanticQuery NOTIFY semanticQueryChanged)
    Q_PROPERTY(QString fileSearchQuery READ fileSearchQuery WRITE setFileSearchQuery NOTIFY fileSearchQueryChanged)
    Q_PROPERTY(QString lastIndexedPath READ lastIndexedPath NOTIFY progressChanged)
    Q_PROPERTY(QString currentScanPath READ currentScanPath NOTIFY scanProgressChanged)
    Q_PROPERTY(QString lastErrorMessage READ lastErrorMessage NOTIFY lastErrorMessageChanged)
    Q_PROPERTY(int queuedFileCount READ queuedFileCount NOTIFY progressChanged)
    Q_PROPERTY(int processedFileCount READ processedFileCount NOTIFY progressChanged)
    Q_PROPERTY(int scannedDirectoryCount READ scannedDirectoryCount NOTIFY progressChanged)
    Q_PROPERTY(int scannedFileCount READ scannedFileCount NOTIFY scanProgressChanged)
    Q_PROPERTY(int discoveredDirectoryCount READ discoveredDirectoryCount NOTIFY scanProgressChanged)
    Q_PROPERTY(int pendingDirectoryCount READ pendingDirectoryCount NOTIFY scanProgressChanged)
    Q_PROPERTY(int skippedDirectoryCount READ skippedDirectoryCount NOTIFY scanProgressChanged)
    Q_PROPERTY(int scanProgressMaximum READ scanProgressMaximum NOTIFY scanProgressChanged)
    Q_PROPERTY(int scanProgressValue READ scanProgressValue NOTIFY scanProgressChanged)
    Q_PROPERTY(bool hasScanResults READ hasScanResults NOTIFY scanProgressChanged)
    Q_PROPERTY(int currentRunIndexedCount READ currentRunIndexedCount NOTIFY progressChanged)
    Q_PROPERTY(int currentRunExtractedTextCount READ currentRunExtractedTextCount NOTIFY progressChanged)
    Q_PROPERTY(int indexedFileCount READ indexedFileCount NOTIFY summaryChanged)
    Q_PROPERTY(int extractedTextFileCount READ extractedTextFileCount NOTIFY summaryChanged)
    Q_PROPERTY(int duplicateGroupCount READ duplicateGroupCount NOTIFY summaryChanged)
    Q_PROPERTY(int duplicateFileCount READ duplicateFileCount NOTIFY summaryChanged)
    Q_PROPERTY(int messyFileCount READ messyFileCount NOTIFY summaryChanged)
    Q_PROPERTY(int recentFileCount READ recentFileCount NOTIFY summaryChanged)
    Q_PROPERTY(int largeFileCount READ largeFileCount NOTIFY summaryChanged)
    Q_PROPERTY(int intelligenceScore READ intelligenceScore NOTIFY summaryChanged)
    Q_PROPERTY(qint64 indexedTotalBytes READ indexedTotalBytes NOTIFY summaryChanged)
    Q_PROPERTY(qint64 largeFileBytes READ largeFileBytes NOTIFY summaryChanged)
    Q_PROPERTY(qint64 potentialCleanupBytes READ potentialCleanupBytes NOTIFY summaryChanged)
    Q_PROPERTY(QVariantList topDirectories READ topDirectories NOTIFY summaryChanged)
    Q_PROPERTY(QVariantList topFileTypes READ topFileTypes NOTIFY summaryChanged)
    Q_PROPERTY(QVariantList recentRuns READ recentRuns NOTIFY summaryChanged)
    Q_PROPERTY(QVariantList cleanupCandidates READ cleanupCandidates NOTIFY summaryChanged)
    Q_PROPERTY(QVariantList recentFiles READ recentFiles NOTIFY summaryChanged)
    Q_PROPERTY(QVariantList semanticResults READ semanticResults NOTIFY semanticResultsChanged)
    Q_PROPERTY(bool semanticSearching READ semanticSearching NOTIFY semanticSearchStateChanged)
    Q_PROPERTY(bool semanticResultsTruncated READ semanticResultsTruncated NOTIFY semanticSearchStateChanged)
    Q_PROPERTY(QString semanticSearchError READ semanticSearchError NOTIFY semanticSearchStateChanged)
    Q_PROPERTY(QVariantList fileSearchResults READ fileSearchResults NOTIFY fileSearchResultsChanged)
    Q_PROPERTY(QString graphFocusPath READ graphFocusPath NOTIFY graphChanged)
    Q_PROPERTY(QString graphFocusLabel READ graphFocusLabel NOTIFY graphChanged)
    Q_PROPERTY(QVariantList graphNodes READ graphNodes NOTIFY graphChanged)
    Q_PROPERTY(QVariantList graphLinks READ graphLinks NOTIFY graphChanged)
    Q_PROPERTY(QVariantList graphHighlights READ graphHighlights NOTIFY graphChanged)
    Q_PROPERTY(QVariantList graphRelatedItems READ graphRelatedItems NOTIFY graphChanged)

public:
    enum class InitialSummary { Immediate, OnDemand };

    explicit SmartIndexManager(QObject *parent = nullptr);
    explicit SmartIndexManager(const QString &databasePath, QObject *parent = nullptr);
    SmartIndexManager(const QString &databasePath, InitialSummary initialSummary, QObject *parent = nullptr);
    ~SmartIndexManager() override;

    bool indexing() const;
    bool scanning() const;
    bool initialSummaryReady() const;
    QString statusText() const;
    QString currentRootPath() const;
    QString homeDirectory() const;
    QString fullScanRoot() const;
    QString databasePath() const;
    QString semanticQuery() const;
    QString fileSearchQuery() const;
    QString lastIndexedPath() const;
    QString currentScanPath() const;
    QString lastErrorMessage() const;
    int queuedFileCount() const;
    int processedFileCount() const;
    int scannedDirectoryCount() const;
    int scannedFileCount() const;
    int discoveredDirectoryCount() const;
    int pendingDirectoryCount() const;
    int skippedDirectoryCount() const;
    int scanProgressMaximum() const;
    int scanProgressValue() const;
    bool hasScanResults() const;
    int currentRunIndexedCount() const;
    int currentRunExtractedTextCount() const;
    int indexedFileCount() const;
    int extractedTextFileCount() const;
    int duplicateGroupCount() const;
    int duplicateFileCount() const;
    int messyFileCount() const;
    int recentFileCount() const;
    int largeFileCount() const;
    int intelligenceScore() const;
    qint64 indexedTotalBytes() const;
    qint64 largeFileBytes() const;
    qint64 potentialCleanupBytes() const;
    QVariantList topDirectories() const;
    QVariantList topFileTypes() const;
    QVariantList recentRuns() const;
    QVariantList cleanupCandidates() const;
    QVariantList recentFiles() const;
    QVariantList semanticResults() const;
    bool semanticSearching() const;
    bool semanticResultsTruncated() const;
    QString semanticSearchError() const;
    QVariantList fileSearchResults() const;
    QString graphFocusPath() const;
    QString graphFocusLabel() const;
    QVariantList graphNodes() const;
    QVariantList graphLinks() const;
    QVariantList graphHighlights() const;
    QVariantList graphRelatedItems() const;

    Q_INVOKABLE void startIndexing(const QString &rootPath);
    Q_INVOKABLE void indexHomeDirectory();
    Q_INVOKABLE void stopIndexing();
    Q_INVOKABLE void startScan(const QString &rootPath);
    Q_INVOKABLE void scanFileNames(const QString &rootPath);
    Q_INVOKABLE void startFullScan();
    Q_INVOKABLE void stopScan();
    Q_INVOKABLE void loadInitialSummary();
    Q_INVOKABLE void refreshSummary();
    Q_INVOKABLE QString formatBytes(qint64 bytes) const;
    Q_INVOKABLE void searchSemantic(const QString &query);
    Q_INVOKABLE void searchSemanticInBackground(const QString &query);
    Q_INVOKABLE void searchFiles(const QString &query);
    Q_INVOKABLE void clearFileSearchResults();
    Q_INVOKABLE void refreshRelationGraph(const QString &focusPath = QString());

public slots:
    void setSemanticQuery(const QString &query);
    void setFileSearchQuery(const QString &query);

signals:
    void indexingChanged();
    void scanningChanged();
    void initialSummaryReadyChanged();
    void statusTextChanged();
    void currentRootPathChanged();
    void progressChanged();
    void scanProgressChanged();
    void summaryChanged();
    void semanticQueryChanged();
    void semanticResultsChanged();
    void semanticSearchStateChanged();
    void fileSearchQueryChanged();
    void fileSearchResultsChanged();
    void graphChanged();
    void lastErrorMessageChanged();

private slots:
    void processNextBatch();
    void processNextScanBatch();

private:
    struct LastScanState {
        QString rootPath;
        int scannedDirectories;
        int discoveredDirectories;
        int scannedFiles;
        int skippedDirectories;
    };

    struct SummarySnapshot {
        int indexedFileCount = 0;
        int extractedTextFileCount = 0;
        int duplicateGroupCount = 0;
        int duplicateFileCount = 0;
        int messyFileCount = 0;
        int recentFileCount = 0;
        int largeFileCount = 0;
        qint64 indexedTotalBytes = 0;
        qint64 largeFileBytes = 0;
        qint64 potentialCleanupBytes = 0;
        QVariantList topDirectories;
        QVariantList topFileTypes;
        QVariantList recentRuns;
        QVariantList cleanupCandidates;
        QVariantList recentFiles;
    };

    bool openDatabase();
    void scanDirectory(const QString &rootPath, bool includeContent);
    bool initializeSchema();
    QString normalizeDirectoryPath(const QString &path) const;
    QString defaultDatabasePath() const;
    void setIndexing(bool indexing);
    void setScanning(bool scanning);
    void setStatusText(const QString &text);
    void setLastErrorMessage(const QString &message);
    bool acquireOperationLock();
    void releaseOperationLock();
    bool finishCurrentRun(const QString &status, const QString &errorMessage = QString());
    void finishCurrentScan(const QString &statusMessage);
    bool prepareIndexQueue(int scanRunId);
    bool pruneStaleScanRows(int scanRunId);
    void indexFile(const QString &path);
    QString detectKind(const QFileInfo &info) const;
    bool shouldExtractText(const QFileInfo &info) const;
    QString extractTextContent(const QFileInfo &info, QByteArray *rawData, bool *binaryLike) const;
    QString computeContentHash(const QFileInfo &info, const QByteArray &preferredData) const;
    static SummarySnapshot loadSummarySnapshot(const QSqlDatabase &database);
    static QVariantList loadTopDirectories(const QSqlDatabase &database);
    static QVariantList loadTopFileTypes(const QSqlDatabase &database);
    static QVariantList loadRecentRuns(const QSqlDatabase &database);
    static QVariantList loadCleanupCandidates(const QSqlDatabase &database);
    static QVariantList loadRecentFiles(const QSqlDatabase &database);
    static std::optional<LastScanState> loadLastScanState(const QSqlDatabase &database);
    void applyLastScanState(const LastScanState &state);
    void applySummarySnapshot(const SummarySnapshot &snapshot);
    void refreshSummaryData();
    void updateInitialStatus(bool databaseReady);
    void setInitialSummaryReady();
    struct SemanticSearchResult {
        QVariantList rows;
        QString error;
        bool truncated = false;
    };
    static SemanticSearchResult loadSemanticResults(const QString &databasePath, const QString &query,
                                                     const std::atomic_bool &cancelled);
    void cancelSemanticSearch();
    void publishSemanticResults(SemanticSearchResult result);
    QVariantList loadFileSearchResults(const QString &query) const;
    void updateSemanticResults(const QVariantList &results);
    void updateFileSearchResults(const QVariantList &results);
    void updateGraphData(const QString &focusPath,
                         const QString &focusLabel,
                         const QVariantList &nodes,
                         const QVariantList &links,
                         const QVariantList &highlights,
                         const QVariantList &relatedItems);

    QFileIconProvider m_iconProvider;
    QSqlDatabase m_database;
    QString m_connectionName;
    QString m_databasePath;
    std::unique_ptr<QLockFile> m_operationLock;
    QTimer m_batchTimer;
    QTimer m_scanTimer;
    QStringList m_pendingDirectoryPaths;
    QString m_currentRootPath;
    QString m_statusText;
    QString m_lastIndexedPath;
    QString m_currentScanPath;
    QString m_lastErrorMessage;
    QString m_runToken;
    int m_currentRunId = -1;
    int m_currentScanRunId = -1;
    int m_indexSourceScanRunId = -1;
    qint64 m_indexCursorRowId = 0;
    int m_nextPendingDirectoryIndex = 0;
    int m_queuedFileCount = 0;
    int m_processedFileCount = 0;
    int m_scannedDirectoryCount = 0;
    int m_scannedFileCount = 0;
    int m_discoveredDirectoryCount = 0;
    int m_pendingDirectoryCount = 0;
    int m_skippedDirectoryCount = 0;
    int m_currentRunIndexedCount = 0;
    int m_currentRunExtractedTextCount = 0;
    int m_indexedFileCount = 0;
    int m_extractedTextFileCount = 0;
    int m_duplicateGroupCount = 0;
    int m_duplicateFileCount = 0;
    int m_messyFileCount = 0;
    int m_recentFileCount = 0;
    int m_largeFileCount = 0;
    qint64 m_indexedTotalBytes = 0;
    qint64 m_largeFileBytes = 0;
    qint64 m_potentialCleanupBytes = 0;
    QVariantList m_topDirectories;
    QVariantList m_topFileTypes;
    QVariantList m_recentRuns;
    QVariantList m_cleanupCandidates;
    QVariantList m_recentFiles;
    QString m_semanticQuery;
    QVariantList m_semanticResults;
    QString m_semanticSearchError;
    bool m_semanticResultsTruncated = false;
    QThreadPool m_semanticSearchPool;
    std::shared_ptr<std::atomic_bool> m_semanticSearchCancelled;
    QString m_fileSearchQuery;
    QVariantList m_fileSearchResults;
    QString m_graphFocusPath;
    QString m_graphFocusLabel;
    QVariantList m_graphNodes;
    QVariantList m_graphLinks;
    QVariantList m_graphHighlights;
    QVariantList m_graphRelatedItems;
    bool m_indexing = false;
    bool m_scanning = false;
    bool m_initialSummaryLoading = false;
    bool m_initialSummaryReady = false;
    bool m_contentIndexingEnabled = false;
    bool m_runHadDatabaseError = false;
    QThreadPool m_initialSummaryPool;
};
