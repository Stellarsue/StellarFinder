#pragma once

#include <QElapsedTimer>
#include <QObject>
#include <QSet>
#include <QThreadPool>
#include <QVariantList>

#include <atomic>
#include <memory>

class QProcess;

class GlobalSearchManager : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString everythingQuery READ everythingQuery NOTIFY everythingQueryChanged)
    Q_PROPERTY(QVariantList everythingResults READ everythingResults NOTIFY everythingResultsChanged)
    Q_PROPERTY(int everythingResultCount READ everythingResultCount NOTIFY everythingResultsChanged)
    Q_PROPERTY(bool everythingSearching READ everythingSearching NOTIFY everythingSearchingChanged)
    Q_PROPERTY(bool everythingAvailable READ everythingAvailable CONSTANT)
    Q_PROPERTY(QString everythingStatusText READ everythingStatusText NOTIFY everythingStatusTextChanged)
    Q_PROPERTY(QString everythingErrorMessage READ everythingErrorMessage NOTIFY everythingErrorMessageChanged)
    Q_PROPERTY(bool everythingTruncated READ everythingTruncated NOTIFY everythingResultsChanged)
    Q_PROPERTY(bool showingIndexedFiles READ showingIndexedFiles NOTIFY everythingResultsChanged)
    Q_PROPERTY(bool indexedFilesEmpty READ indexedFilesEmpty NOTIFY everythingResultsChanged)
    Q_PROPERTY(bool indexedFilesHaveNextPage READ indexedFilesHaveNextPage NOTIFY everythingResultsChanged)

public:
    explicit GlobalSearchManager(QObject *parent = nullptr);
    explicit GlobalSearchManager(const QString &mdfindExecutable, QObject *parent = nullptr);
    ~GlobalSearchManager() override;

    QString everythingQuery() const;
    QVariantList everythingResults() const;
    int everythingResultCount() const;
    bool everythingSearching() const;
    bool everythingAvailable() const;
    QString everythingStatusText() const;
    QString everythingErrorMessage() const;
    bool everythingTruncated() const;
    bool showingIndexedFiles() const;
    bool indexedFilesEmpty() const;
    bool indexedFilesHaveNextPage() const;
    void setIndexDatabasePath(const QString &path);

    // Conventional C++ aliases keep tests and non-QML callers concise while the
    // QML-facing property names remain explicit and collision-free.
    bool available() const { return everythingAvailable(); }
    bool searching() const { return everythingSearching(); }
    QString errorMessage() const { return everythingErrorMessage(); }
    int resultCount() const { return everythingResultCount(); }
    bool truncated() const { return everythingTruncated(); }

    Q_INVOKABLE void searchEverything(const QString &query,
                                      const QString &category = QStringLiteral("all"),
                                      int limit = 300);
    Q_INVOKABLE void clearEverythingSearch();
    Q_INVOKABLE void cancelEverythingSearch();
    Q_INVOKABLE void searchIndexedFiles(const QString &query, const QString &category,
                                       const QString &sortKey, int page, int pageSize);

signals:
    void everythingQueryChanged();
    void everythingResultsChanged();
    void everythingSearchingChanged();
    void everythingStatusTextChanged();
    void everythingErrorMessageChanged();

private:
    void beginSearch(const QString &query, const QString &category, int limit, bool indexed);
    void abandonIndexQuery();
    void prepareIndexInBackground();
    void consumeOutput(QProcess *process);
    void appendCandidate(const QString &path);
    void completeSearch(QProcess *process, int exitCode, bool crashed);
    void failSearch(QProcess *process, const QString &message);
    void detachAndStopCurrentProcess();
    void publishCandidates();
    void setEverythingSearching(bool searching);
    void setEverythingStatusText(const QString &text);
    void setEverythingErrorMessage(const QString &message);
    bool matchesCategory(const QString &suffix, bool isDirectory) const;
    int scorePath(const QString &path, const QString &name) const;

    QString m_mdfindExecutable;
    QString m_indexDatabasePath;
    QThreadPool m_indexSearchPool;
    QThreadPool m_indexPreparationPool;
    QElapsedTimer m_lastIndexPreparation;
    std::atomic_bool m_stopIndexPreparation{false};
    bool m_preparingIndex = false;
    std::shared_ptr<std::atomic_bool> m_indexQueryCancelled;
    QProcess *m_process = nullptr;
    QByteArray m_outputBuffer;
    QSet<QString> m_seenPaths;
    QVariantList m_candidates;
    QVariantList m_results;
    QString m_query;
    QString m_category = QStringLiteral("all");
    QString m_statusText;
    QString m_errorMessage;
    int m_limit = 300;
    int m_candidateLimit = 1200;
    int m_rawResultLimit = 6000;
    int m_processedRawResultCount = 0;
    bool m_searching = false;
    bool m_available = false;
    bool m_truncated = false;
    bool m_showingIndexedFiles = false;
    bool m_indexedFilesEmpty = false;
    bool m_indexedFilesHaveNextPage = false;
    bool m_stoppedAfterEnoughCandidates = false;
};
