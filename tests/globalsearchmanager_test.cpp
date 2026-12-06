#include "globalsearchmanager.h"
#include "quicksearchcache.h"

#include <QDir>
#include <QFile>
#include <QFileDevice>
#include <QScopeGuard>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QTemporaryDir>
#include <QtTest>

namespace {

bool writeFile(const QString &path, const QByteArray &contents)
{
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }

    return file.write(contents) == contents.size();
}

QString shellQuote(QString value)
{
    value.replace(u'\'', QStringLiteral("'\"'\"'"));
    return QStringLiteral("'%1'").arg(value);
}

bool writeExecutableScript(const QString &path, const QString &body)
{
    const QByteArray script = QStringLiteral("#!/bin/sh\n%1\n").arg(body).toUtf8();
    if (!writeFile(path, script)) {
        return false;
    }

    return QFile::setPermissions(path,
                                 QFileDevice::ReadOwner | QFileDevice::WriteOwner
                                     | QFileDevice::ExeOwner | QFileDevice::ReadGroup
                                     | QFileDevice::ExeGroup | QFileDevice::ReadOther
                                     | QFileDevice::ExeOther);
}

QString outputPathsScript(const QStringList &paths)
{
    QString body = QStringLiteral("printf '%s\\000'");
    for (const QString &path : paths) {
        body += u' ';
        body += shellQuote(path);
    }
    return body;
}

int resultIndexForPath(const QVariantList &results, const QString &path)
{
    for (int index = 0; index < results.size(); ++index) {
        if (results.at(index).toMap().value(QStringLiteral("path")).toString() == path) {
            return index;
        }
    }
    return -1;
}

bool writeSearchIndex(const QString &path, bool populate)
{
    const QString connection = QStringLiteral("quick-search-fixture");
    const auto removeConnection = qScopeGuard([&] { QSqlDatabase::removeDatabase(connection); });
    QSqlDatabase database = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), connection);
    database.setDatabaseName(path);
    if (!database.open())
        return false;

    QSqlQuery query(database);
    if (!query.exec(QStringLiteral("CREATE TABLE scanned_files (path TEXT PRIMARY KEY, name TEXT, "
                                   "directory_path TEXT, suffix TEXT, size_bytes INTEGER, modified_utc TEXT)"))
        || !query.exec(QStringLiteral("CREATE TABLE scanned_directories (path TEXT PRIMARY KEY, parent_path TEXT)"))) {
        return false;
    }
    if (!query.exec(QStringLiteral("CREATE TABLE scan_runs (id INTEGER PRIMARY KEY, status TEXT, "
                                   "finished_at_utc TEXT, scanned_files INTEGER, scanned_directories INTEGER)"))
        || !query.exec(QStringLiteral("INSERT INTO scan_runs VALUES (1, 'completed', '2025-01-01', 3, 1)"))) {
        return false;
    }
    return !populate
        || (query.exec(QStringLiteral("INSERT INTO scanned_files VALUES "
                                      "('/offline/A.txt', 'A.txt', '/offline', 'txt', 5, '2025-01-01T00:00:00Z'),"
                                      "('/offline/Zebra 合同.pdf', 'Zebra 合同.pdf', '/offline', 'pdf', 120, NULL),"
                                      "('/offline/Zebra_草图.png', 'Zebra_草图.png', '/offline', 'png', 75, NULL)"))
            && query.exec(QStringLiteral("INSERT INTO scanned_directories VALUES ('/offline/design', '/offline')")));
}

} // namespace

class GlobalSearchManagerTest : public QObject
{
    Q_OBJECT

private slots:
    void injectedMdfindParsesNullSeparatedResults();
    void resultLimitSetsTruncatedState();
    void rawResultLimitStopsOverlyBroadFilteredSearch();
    void fileAndFolderCategoryAliasesFilterResults();
    void newerSearchSupersedesSlowSearch();
    void clearCancelsSearchAndDropsResults();
    void processFailureIsReported();
    void unavailableExecutableIsReported();
    void savedIndexCanBeBrowsedAndSearchedWithoutSpotlight();
    void acceleratedIndexUsesCurrentSnapshot();
    void fallsBackToSpotlightWhenTheIndexIsEmpty();
};

void GlobalSearchManagerTest::injectedMdfindParsesNullSeparatedResults()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.filePath(QStringLiteral("资料目录"))));
    const QString reportPath = fixtureRoot.filePath(QStringLiteral("Report Final.txt"));
    const QString unicodePath = fixtureRoot.filePath(QStringLiteral("星图 资料.md"));
    const QString spacedPath = fixtureRoot.filePath(QStringLiteral(" spaced result .txt "));
    const QString directoryPath = fixtureRoot.filePath(QStringLiteral("资料目录"));
    const QString missingPath = fixtureRoot.filePath(QStringLiteral("missing.txt"));
    QVERIFY(writeFile(reportPath, QByteArrayLiteral("report")));
    QVERIFY(writeFile(unicodePath, QStringLiteral("星图").toUtf8()));
    QVERIFY(writeFile(spacedPath, QByteArrayLiteral("spaces are significant")));

    const QString executablePath = temporaryDir.filePath(QStringLiteral("fake-mdfind"));
    QVERIFY(writeExecutableScript(
        executablePath,
        outputPathsScript(
            {reportPath, unicodePath, spacedPath, directoryPath, reportPath, missingPath})));

    GlobalSearchManager manager(executablePath);
    QVERIFY(manager.everythingAvailable());

    manager.searchEverything(QStringLiteral("星"), QStringLiteral("all"), 300);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.everythingSearching(), 5000);

    QVERIFY2(manager.everythingErrorMessage().isEmpty(),
             qPrintable(manager.everythingErrorMessage()));
    QCOMPARE(manager.everythingQuery(), QStringLiteral("星"));
    QCOMPARE(manager.everythingResultCount(), 4);
    QCOMPARE(manager.everythingResults().size(), 4);
    QVERIFY(!manager.everythingTruncated());

    const int reportIndex = resultIndexForPath(manager.everythingResults(), reportPath);
    const int unicodeIndex = resultIndexForPath(manager.everythingResults(), unicodePath);
    const int spacedIndex = resultIndexForPath(manager.everythingResults(), spacedPath);
    const int directoryIndex = resultIndexForPath(manager.everythingResults(), directoryPath);
    QVERIFY(reportIndex >= 0);
    QVERIFY(unicodeIndex >= 0);
    QVERIFY(spacedIndex >= 0);
    QVERIFY(directoryIndex >= 0);
    QCOMPARE(resultIndexForPath(manager.everythingResults(), missingPath), -1);

    const QVariantMap report = manager.everythingResults().at(reportIndex).toMap();
    QCOMPARE(report.value(QStringLiteral("name")).toString(), QStringLiteral("Report Final.txt"));
    QCOMPARE(report.value(QStringLiteral("directoryPath")).toString(), fixtureRoot.path());
    QVERIFY(!report.value(QStringLiteral("isDirectory")).toBool());
    QCOMPARE(report.value(QStringLiteral("source")).toString(), QStringLiteral("spotlight"));

    const QVariantMap directory = manager.everythingResults().at(directoryIndex).toMap();
    QVERIFY(directory.value(QStringLiteral("isDirectory")).toBool());
}

void GlobalSearchManagerTest::resultLimitSetsTruncatedState()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.path()));
    QStringList paths;
    for (int index = 0; index < 5; ++index) {
        const QString path = fixtureRoot.filePath(
            QStringLiteral("candidate-%1.txt").arg(index));
        QVERIFY(writeFile(path, QByteArray::number(index)));
        paths.push_back(path);
    }

    const QString executablePath = temporaryDir.filePath(QStringLiteral("fake-mdfind"));
    QVERIFY(writeExecutableScript(executablePath, outputPathsScript(paths)));

    GlobalSearchManager manager(executablePath);
    manager.searchEverything(QStringLiteral("candidate"), QStringLiteral("file"), 3);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.everythingSearching(), 5000);

    QVERIFY2(manager.everythingErrorMessage().isEmpty(),
             qPrintable(manager.everythingErrorMessage()));
    QCOMPARE(manager.everythingResultCount(), 3);
    QCOMPARE(manager.everythingResults().size(), 3);
    QVERIFY(manager.everythingTruncated());
}

void GlobalSearchManagerTest::rawResultLimitStopsOverlyBroadFilteredSearch()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QString lateAudioPath = temporaryDir.filePath(QStringLiteral("late-result.mp3"));
    QVERIFY(writeFile(lateAudioPath, QByteArrayLiteral("audio")));
    const QString missingPrefix = temporaryDir.filePath(QStringLiteral("missing-result-"));
    const QString outputPath = temporaryDir.filePath(QStringLiteral("broad-output.bin"));
    QByteArray broadOutput;
    for (int index = 0; index < 5100; ++index) {
        broadOutput += missingPrefix.toUtf8();
        broadOutput += QByteArray::number(index);
        broadOutput += '\0';
    }
    broadOutput += lateAudioPath.toUtf8();
    broadOutput += '\0';
    QVERIFY(writeFile(outputPath, broadOutput));

    const QString executablePath = temporaryDir.filePath(QStringLiteral("fake-mdfind"));
    QVERIFY(writeExecutableScript(executablePath,
                                  QStringLiteral("cat %1").arg(shellQuote(outputPath))));

    GlobalSearchManager manager(executablePath);
    manager.searchEverything(QStringLiteral("result"), QStringLiteral("audio"), 200);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.everythingSearching(), 5000);

    QVERIFY2(manager.everythingErrorMessage().isEmpty(),
             qPrintable(manager.everythingErrorMessage()));
    QVERIFY(manager.everythingTruncated());
    QCOMPARE(manager.everythingResultCount(), 0);
}

void GlobalSearchManagerTest::fileAndFolderCategoryAliasesFilterResults()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QString filePath = temporaryDir.filePath(QStringLiteral("search-item.txt"));
    const QString folderPath = temporaryDir.filePath(QStringLiteral("search-items"));
    QVERIFY(writeFile(filePath, QByteArrayLiteral("item")));
    QVERIFY(QDir().mkpath(folderPath));

    const QString executablePath = temporaryDir.filePath(QStringLiteral("fake-mdfind"));
    QVERIFY(writeExecutableScript(executablePath,
                                  outputPathsScript({filePath, folderPath})));

    GlobalSearchManager manager(executablePath);
    manager.searchEverything(QStringLiteral("search item"), QStringLiteral("files"), 300);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.everythingSearching(), 5000);
    QCOMPARE(manager.everythingResultCount(), 1);
    QCOMPARE(manager.everythingResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             filePath);

    manager.searchEverything(QStringLiteral("search item"), QStringLiteral("folders"), 300);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.everythingSearching(), 5000);
    QCOMPARE(manager.everythingResultCount(), 1);
    QCOMPARE(manager.everythingResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             folderPath);
}

void GlobalSearchManagerTest::newerSearchSupersedesSlowSearch()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QString slowPath = temporaryDir.filePath(QStringLiteral("slow-result.txt"));
    const QString fastPath = temporaryDir.filePath(QStringLiteral("fast-result.txt"));
    QVERIFY(writeFile(slowPath, QByteArrayLiteral("slow")));
    QVERIFY(writeFile(fastPath, QByteArrayLiteral("fast")));

    const QString executablePath = temporaryDir.filePath(QStringLiteral("fake-mdfind"));
    const QString body = QStringLiteral(
                             "case \"$*\" in\n"
                             "  *slow*) sleep 1; printf '%s\\000' %1 ;;\n"
                             "  *) printf '%s\\000' %2 ;;\n"
                             "esac")
                             .arg(shellQuote(slowPath), shellQuote(fastPath));
    QVERIFY(writeExecutableScript(executablePath, body));

    GlobalSearchManager manager(executablePath);
    manager.searchEverything(QStringLiteral("slow"), QStringLiteral("all"), 300);
    QVERIFY(manager.everythingSearching());

    manager.searchEverything(QStringLiteral("fast"), QStringLiteral("all"), 300);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.everythingSearching(), 5000);

    QCOMPARE(manager.everythingQuery(), QStringLiteral("fast"));
    QCOMPARE(manager.everythingResultCount(), 1);
    QCOMPARE(manager.everythingResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             fastPath);
    QTest::qWait(1200);
    QCOMPARE(manager.everythingResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             fastPath);
}

void GlobalSearchManagerTest::clearCancelsSearchAndDropsResults()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QString latePath = temporaryDir.filePath(QStringLiteral("late-result.txt"));
    QVERIFY(writeFile(latePath, QByteArrayLiteral("late")));
    const QString executablePath = temporaryDir.filePath(QStringLiteral("fake-mdfind"));
    QVERIFY(writeExecutableScript(
        executablePath,
        QStringLiteral("sleep 1\nprintf '%s\\000' %1").arg(shellQuote(latePath))));

    GlobalSearchManager manager(executablePath);
    manager.searchEverything(QStringLiteral("late"), QStringLiteral("all"), 300);
    QVERIFY(manager.everythingSearching());
    manager.clearEverythingSearch();

    QCOMPARE(manager.everythingQuery(), QString());
    QVERIFY(!manager.everythingSearching());
    QCOMPARE(manager.everythingResultCount(), 0);
    QVERIFY(manager.everythingResults().isEmpty());
    QVERIFY(!manager.everythingTruncated());
    QTest::qWait(1200);
    QVERIFY(manager.everythingResults().isEmpty());
}

void GlobalSearchManagerTest::processFailureIsReported()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QString executablePath = temporaryDir.filePath(QStringLiteral("fake-mdfind"));
    QVERIFY(writeExecutableScript(executablePath,
                                  QStringLiteral("echo 'forced spotlight failure' >&2\nexit 17")));

    GlobalSearchManager manager(executablePath);
    manager.searchEverything(QStringLiteral("failure"), QStringLiteral("all"), 300);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.everythingSearching(), 5000);

    QVERIFY(!manager.everythingErrorMessage().isEmpty());
    QVERIFY(manager.everythingErrorMessage().contains(QStringLiteral("forced spotlight failure"),
                                                      Qt::CaseInsensitive));
    QCOMPARE(manager.everythingResultCount(), 0);
    QVERIFY(manager.everythingResults().isEmpty());
}

void GlobalSearchManagerTest::unavailableExecutableIsReported()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    GlobalSearchManager manager(temporaryDir.filePath(QStringLiteral("does-not-exist")));
    QVERIFY(!manager.everythingAvailable());

    manager.searchEverything(QStringLiteral("anything"), QStringLiteral("all"), 300);
    QVERIFY(!manager.everythingSearching());
    QVERIFY(!manager.everythingErrorMessage().isEmpty());
    QCOMPARE(manager.everythingResultCount(), 0);
}

void GlobalSearchManagerTest::savedIndexCanBeBrowsedAndSearchedWithoutSpotlight()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QString database = temporaryDir.filePath(QStringLiteral("smart_index.sqlite"));
    QVERIFY(writeSearchIndex(database, true));

    GlobalSearchManager manager(temporaryDir.filePath(QStringLiteral("no-spotlight")));
    manager.setIndexDatabasePath(database);
    QVERIFY(!manager.everythingAvailable());
    const auto waitForResults = [&] { return QTest::qWaitFor([&] { return !manager.searching(); }, 5000); };

    manager.searchIndexedFiles({}, QStringLiteral("all"), QStringLiteral("relevance"), 0, 2);
    QVERIFY(waitForResults());
    QVERIFY2(manager.errorMessage().isEmpty(), qPrintable(manager.errorMessage()));
    QVERIFY(manager.showingIndexedFiles());
    QCOMPARE(manager.resultCount(), 2);
    QVERIFY(manager.indexedFilesHaveNextPage());
    QCOMPARE(resultIndexForPath(manager.everythingResults(), QStringLiteral("/offline/A.txt")), 0);

    manager.searchIndexedFiles({}, QStringLiteral("all"), QStringLiteral("relevance"), 1, 2);
    QVERIFY(waitForResults());
    QCOMPARE(manager.resultCount(), 2);
    QVERIFY(!manager.indexedFilesHaveNextPage());
    const auto folder = manager.everythingResults().last().toMap();
    QCOMPARE(folder.value(QStringLiteral("name")).toString(), QStringLiteral("design"));
    QVERIFY(folder.value(QStringLiteral("isDirectory")).toBool());

    manager.searchIndexedFiles(QStringLiteral("ze*ra 草"), QStringLiteral("image"), QStringLiteral("size"), 0, 2);
    QVERIFY(waitForResults());
    QCOMPARE(manager.resultCount(), 1);
    QCOMPARE(resultIndexForPath(manager.everythingResults(), QStringLiteral("/offline/Zebra_草图.png")), 0);

    manager.searchIndexedFiles(QStringLiteral("Zebra_"), QStringLiteral("document"), QStringLiteral("name"), 0, 2);
    QVERIFY(waitForResults());
    QVERIFY(!manager.indexedFilesEmpty());
    QCOMPARE(manager.resultCount(), 0);
    QVERIFY(manager.errorMessage().isEmpty());

    manager.searchIndexedFiles(QStringLiteral("design"), QStringLiteral("file"), QStringLiteral("relevance"), 0, 2);
    QVERIFY(waitForResults());
    QCOMPARE(manager.resultCount(), 0);

    manager.searchIndexedFiles(QStringLiteral("!!"), QStringLiteral("file"), QStringLiteral("relevance"), 0, 2);
    QVERIFY(waitForResults());
    QCOMPARE(manager.resultCount(), 0);
}

void GlobalSearchManagerTest::fallsBackToSpotlightWhenTheIndexIsEmpty()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QString database = temporaryDir.filePath(QStringLiteral("smart_index.sqlite"));
    QVERIFY(writeSearchIndex(database, false));
    const QString file = temporaryDir.filePath(QStringLiteral("Spotlight.txt"));
    QVERIFY(writeFile(file, QByteArrayLiteral("fixture")));
    const QString executable = temporaryDir.filePath(QStringLiteral("fake-mdfind"));
    QVERIFY(writeExecutableScript(executable, outputPathsScript({file})));

    GlobalSearchManager manager(executable);
    manager.setIndexDatabasePath(database);
    manager.searchIndexedFiles({}, QStringLiteral("all"), QStringLiteral("relevance"), 0, 2);
    QVERIFY(QTest::qWaitFor([&] { return !manager.searching(); }, 5000));
    QVERIFY(manager.indexedFilesEmpty());

    manager.searchIndexedFiles(QStringLiteral("spotlight"), QStringLiteral("all"), QStringLiteral("relevance"), 0, 2);
    QVERIFY(QTest::qWaitFor([&] { return !manager.searching(); }, 5000));
    QVERIFY(!manager.showingIndexedFiles());
    QCOMPARE(resultIndexForPath(manager.everythingResults(), file), 0);
}

void GlobalSearchManagerTest::acceleratedIndexUsesCurrentSnapshot()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QString path = temporaryDir.filePath(QStringLiteral("smart_index.sqlite"));
    QVERIFY(writeSearchIndex(path, true));
    const std::atomic_bool cancelled(false);
    QuickSearchCache::prepareCache(path, cancelled);
    {
        auto database = QuickSearchCache::open(path, SQLITE_OPEN_READONLY, cancelled);
        QVERIFY(database);
        QVERIFY(QuickSearchCache::execute(database.get(), "BEGIN"));
        bool trigrams = false;
        QVERIFY(QuickSearchCache::attachCurrent(database.get(), path, trigrams));
    }

    GlobalSearchManager manager(temporaryDir.filePath(QStringLiteral("no-spotlight")));
    manager.setIndexDatabasePath(path);
    const auto waitForResults = [&] { return QTest::qWaitFor([&] { return !manager.searching(); }, 5000); };

    manager.searchIndexedFiles(QStringLiteral("zebra 合同"), QStringLiteral("all"), QStringLiteral("relevance"), 0, 2);
    QVERIFY(waitForResults());
    QVERIFY2(manager.errorMessage().isEmpty(), qPrintable(manager.errorMessage()));
    QCOMPARE(manager.resultCount(), 1);
    QCOMPARE(resultIndexForPath(manager.everythingResults(), QStringLiteral("/offline/Zebra 合同.pdf")), 0);

    manager.searchIndexedFiles(QStringLiteral("sign"), QStringLiteral("folder"), QStringLiteral("name"), 0, 2);
    QVERIFY(waitForResults());
    QVERIFY2(manager.errorMessage().isEmpty(), qPrintable(manager.errorMessage()));
    QCOMPARE(resultIndexForPath(manager.everythingResults(), QStringLiteral("/offline/design")), 0);

    {
        auto database = QuickSearchCache::open(path, SQLITE_OPEN_READWRITE, cancelled);
        QVERIFY(database);
        QVERIFY(QuickSearchCache::execute(database.get(),
            "BEGIN; UPDATE scanned_files SET name = 'New report.pdf', path = '/offline/New report.pdf' "
            "WHERE suffix = 'pdf'; INSERT INTO scan_runs VALUES (2, 'completed', '2025-01-02', 3, 1); COMMIT;"));
    }
    manager.searchIndexedFiles(QStringLiteral("report"), QStringLiteral("all"), QStringLiteral("relevance"), 0, 2);
    QVERIFY(waitForResults());
    QCOMPARE(resultIndexForPath(manager.everythingResults(), QStringLiteral("/offline/New report.pdf")), 0);
}

QTEST_MAIN(GlobalSearchManagerTest)

#include "globalsearchmanager_test.moc"
