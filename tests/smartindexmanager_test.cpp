#include "smartindexmanager.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileDevice>
#include <QFileInfo>
#include <QSet>
#include <QSqlDatabase>
#include <QSqlError>
#include <QSqlQuery>
#include <QTemporaryDir>
#include <QUuid>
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

bool writeTextFile(const QString &path, const QString &contents)
{
    return writeFile(path, contents.toUtf8());
}

bool setModificationTime(const QString &path, const QDateTime &dateTime)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadWrite)) {
        return false;
    }

    return file.setFileTime(dateTime, QFileDevice::FileModificationTime);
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

bool executeIndependentSqliteStatement(const QString &databasePath,
                                       const QString &statement,
                                       QString *errorMessage)
{
    const QString connectionName = QStringLiteral("smart_index_test_%1")
                                       .arg(QUuid::createUuid().toString(
                                           QUuid::WithoutBraces));
    bool succeeded = false;
    {
        QSqlDatabase database = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"),
                                                          connectionName);
        database.setDatabaseName(databasePath);
        if (!database.open()) {
            if (errorMessage) {
                *errorMessage = database.lastError().text();
            }
        } else {
            {
                QSqlQuery query(database);
                succeeded = query.exec(statement);
                if (!succeeded && errorMessage) {
                    *errorMessage = query.lastError().text();
                }
            }
            database.close();
        }
    }
    QSqlDatabase::removeDatabase(connectionName);
    return succeeded;
}

} // namespace

class SmartIndexManagerTest : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase();
    void restoresExistingSummaryOnDemand();
    void scanIndexesFilesAndExtractsSearchableText();
    void relationGraphUsesLocalFilesAndTypedLinks();
    void multiWordChineseQueryRanksCombinedMatchFirst();
    void recentTimeQueryExcludesOldFiles();
    void backgroundSearchReplacesPendingQueryAndMatchesLiteralPercent();
    void duplicateInsightsExposeCleanupCandidates();
    void rescanRemovesDeletedFilesFromIndexAndSearch();
    void overlappingRescanRemovesDeletedChildFiles();
    void scanSkipsGeneratedDirectoriesFromContentIndex();
    void operationLockAllowsOnlyOneManagerAtATime();
    void failedRescanPreservesLastCompleteIndex();
};

void SmartIndexManagerTest::initTestCase()
{
    QVERIFY2(QSqlDatabase::isDriverAvailable(QStringLiteral("QSQLITE")),
             qPrintable(QStringLiteral("QSQLITE 驱动不可用；当前驱动：%1")
                            .arg(QSqlDatabase::drivers().join(QStringLiteral(", ")))));
}

void SmartIndexManagerTest::restoresExistingSummaryOnDemand()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QString rootPath = temporaryDir.filePath(QStringLiteral("fixture"));
    QVERIFY(QDir().mkpath(rootPath));
    const QString filePath = QDir(rootPath).filePath(QStringLiteral("observation.md"));
    QVERIFY(writeTextFile(filePath, QStringLiteral("星河观测")));
    const QString databasePath = temporaryDir.filePath(QStringLiteral("database/smart.sqlite"));

    {
        SmartIndexManager manager(databasePath, SmartIndexManager::InitialSummary::OnDemand);
        QVERIFY(!QFileInfo::exists(databasePath));
        manager.startScan(rootPath);
        QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
        QCOMPARE(manager.indexedFileCount(), 1);
    }

    SmartIndexManager restored(databasePath, SmartIndexManager::InitialSummary::OnDemand);
    QVERIFY(!restored.initialSummaryReady());
    QVERIFY(!restored.hasScanResults());
    QSignalSpy ready(&restored, &SmartIndexManager::initialSummaryReadyChanged);
    restored.loadInitialSummary();
    restored.loadInitialSummary();
    QVERIFY(!restored.initialSummaryReady());
    QTRY_COMPARE_WITH_TIMEOUT(ready.size(), 1, 5000);
    QVERIFY(restored.initialSummaryReady());
    QVERIFY(restored.hasScanResults());
    QCOMPARE(restored.scannedFileCount(), 1);
    QCOMPARE(restored.indexedFileCount(), 1);
    QCOMPARE(restored.recentFiles().size(), 1);
    QCOMPARE(restored.recentFiles().constFirst().toMap().value(QStringLiteral("path")).toString(),
             filePath);
}

void SmartIndexManagerTest::scanIndexesFilesAndExtractsSearchableText()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.path()));
    const QString textPath = fixtureRoot.filePath(QStringLiteral("observation.md"));
    const QString binaryPath = fixtureRoot.filePath(QStringLiteral("capture.bin"));
    QVERIFY(writeTextFile(textPath,
                          QStringLiteral("星河观测记录\n深空观测窗口将在周五开启。")));
    QVERIFY(writeFile(binaryPath, QByteArray::fromHex("00010203ff")));

    const QString databasePath = temporaryDir.filePath(QStringLiteral("database/smart.sqlite"));
    SmartIndexManager manager(databasePath);
    QCOMPARE(manager.databasePath(), databasePath);

    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);

    QVERIFY2(manager.lastErrorMessage().isEmpty(),
             qPrintable(QStringLiteral("扫描失败：%1").arg(manager.lastErrorMessage())));
    QCOMPARE(manager.scannedFileCount(), 2);
    QCOMPARE(manager.indexedFileCount(), 2);
    QCOMPARE(manager.extractedTextFileCount(), 1);

    manager.searchSemantic(QStringLiteral("深空观测窗口"));
    const QVariantList results = manager.semanticResults();
    QCOMPARE(results.size(), 1);
    const QVariantMap result = results.constFirst().toMap();
    QCOMPARE(result.value(QStringLiteral("path")).toString(), textPath);
    QVERIFY(result.value(QStringLiteral("extractedCharCount")).toInt() > 0);
    QVERIFY(result.value(QStringLiteral("preview")).toString().contains(
        QStringLiteral("深空观测窗口")));
    QVERIFY(result.value(QStringLiteral("matchReason")).toString().contains(
        QStringLiteral("正文命中")));
}

void SmartIndexManagerTest::relationGraphUsesLocalFilesAndTypedLinks()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("knowledge")));
    QVERIFY(QDir().mkpath(fixtureRoot.filePath(QStringLiteral("project"))));
    const QString firstPath = fixtureRoot.filePath(QStringLiteral("summary.md"));
    const QString secondPath = fixtureRoot.filePath(QStringLiteral("project/copy.md"));
    const QString similarPath = fixtureRoot.filePath(QStringLiteral("draft.md"));
    QVERIFY(writeTextFile(firstPath, QStringLiteral("本机知识图谱的重复内容测试。")));
    QVERIFY(writeTextFile(secondPath, QStringLiteral("本机知识图谱的重复内容测试。")));
    QVERIFY(writeTextFile(similarPath,
                          QStringLiteral("本机知识图谱的重复内容测试，另外附上修订版本。")));

    SmartIndexManager manager(temporaryDir.filePath(QStringLiteral("database/smart.sqlite")));
    manager.refreshRelationGraph(fixtureRoot.path());
    QVERIFY(resultIndexForPath(manager.graphNodes(), firstPath) >= 0);

    manager.startScan(fixtureRoot.path());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));
    manager.refreshRelationGraph(fixtureRoot.path());

    const QVariantList nodes = manager.graphNodes();
    const int folderIndex = resultIndexForPath(nodes, fixtureRoot.filePath(QStringLiteral("project")));
    const int firstIndex = resultIndexForPath(nodes, firstPath);
    const int secondIndex = resultIndexForPath(nodes, secondPath);
    const int similarIndex = resultIndexForPath(nodes, similarPath);
    QVERIFY(folderIndex >= 0);
    QVERIFY(firstIndex >= 0);
    QVERIFY(secondIndex >= 0);
    QVERIFY(similarIndex >= 0);
    QCOMPARE(nodes.at(folderIndex).toMap().value(QStringLiteral("kind")).toString(),
             QStringLiteral("directory"));
    QCOMPARE(nodes.at(firstIndex).toMap().value(QStringLiteral("kind")).toString(),
             QStringLiteral("file"));

    bool foundContainment = false;
    bool foundFileType = false;
    bool foundDuplicate = false;
    bool foundSimilar = false;
    for (const QVariant &value : manager.graphLinks()) {
        const QVariantMap link = value.toMap();
        const QString kind = link.value(QStringLiteral("kind")).toString();
        const int from = link.value(QStringLiteral("from")).toInt();
        const int to = link.value(QStringLiteral("to")).toInt();
        foundContainment |= kind == QStringLiteral("contains")
                            && from == folderIndex && to == secondIndex;
        foundFileType |= kind == QStringLiteral("type")
                         && (from == firstIndex || from == secondIndex);
        foundDuplicate |= kind == QStringLiteral("duplicate")
                          && ((from == firstIndex && to == secondIndex)
                              || (from == secondIndex && to == firstIndex));
        foundSimilar |= kind == QStringLiteral("similar")
                        && ((from == firstIndex && to == similarIndex)
                            || (from == similarIndex && to == firstIndex));
    }
    QVERIFY(foundContainment);
    QVERIFY(foundFileType);
    QVERIFY(foundDuplicate);
    QVERIFY(foundSimilar);
}

void SmartIndexManagerTest::multiWordChineseQueryRanksCombinedMatchFirst()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.path()));
    const QString combinedPath = fixtureRoot.filePath(QStringLiteral("project-notes.md"));
    const QString topicOnlyPath = fixtureRoot.filePath(QStringLiteral("research-notes.md"));
    const QString budgetOnlyPath = fixtureRoot.filePath(QStringLiteral("finance-notes.md"));
    QVERIFY(writeTextFile(combinedPath,
                          QStringLiteral("猎户座计划的下一阶段预算已经通过，等待执行。")));
    QVERIFY(writeTextFile(topicOnlyPath,
                          QStringLiteral("猎户座计划正在整理天文观测数据。")));
    QVERIFY(writeTextFile(budgetOnlyPath,
                          QStringLiteral("预算资料正在等待行政部门归档。")));

    SmartIndexManager manager(
        temporaryDir.filePath(QStringLiteral("database/smart.sqlite")));
    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));

    manager.searchSemantic(QStringLiteral("请帮我找出猎户座和预算相关的文档"));
    const QVariantList results = manager.semanticResults();
    QCOMPARE(results.size(), 3);
    QCOMPARE(results.constFirst().toMap().value(QStringLiteral("path")).toString(),
             combinedPath);
    const int topicOnlyIndex = resultIndexForPath(results, topicOnlyPath);
    const int budgetOnlyIndex = resultIndexForPath(results, budgetOnlyPath);
    QVERIFY(topicOnlyIndex >= 0);
    QVERIFY(budgetOnlyIndex >= 0);

    const QVariantMap combinedResult = results.constFirst().toMap();
    QVERIFY(combinedResult.value(QStringLiteral("score")).toInt()
            > results.at(topicOnlyIndex).toMap().value(QStringLiteral("score")).toInt());
    QVERIFY(combinedResult.value(QStringLiteral("score")).toInt()
            > results.at(budgetOnlyIndex).toMap().value(QStringLiteral("score")).toInt());
    const QString preview = combinedResult.value(QStringLiteral("preview")).toString();
    QVERIFY(preview.contains(QStringLiteral("猎户座")));
    QVERIFY(preview.contains(QStringLiteral("预算")));
    QVERIFY(combinedResult.value(QStringLiteral("matchReason")).toString().contains(
        QStringLiteral("正文命中")));
}

void SmartIndexManagerTest::recentTimeQueryExcludesOldFiles()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.path()));
    const QString recentPath = fixtureRoot.filePath(QStringLiteral("recent.md"));
    const QString oldPath = fixtureRoot.filePath(QStringLiteral("old.md"));
    QVERIFY(writeTextFile(recentPath, QStringLiteral("近期整理的项目记录")));
    QVERIFY(writeTextFile(oldPath, QStringLiteral("历史归档的项目记录")));
    const QDateTime nowUtc = QDateTime::currentDateTimeUtc();
    QVERIFY(setModificationTime(recentPath, nowUtc.addDays(-1)));
    QVERIFY(setModificationTime(oldPath, nowUtc.addDays(-30)));

    SmartIndexManager manager(
        temporaryDir.filePath(QStringLiteral("database/smart.sqlite")));
    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));

    manager.searchSemantic(QStringLiteral("最近 7 天的文件"));
    const QVariantList results = manager.semanticResults();
    QCOMPARE(results.size(), 1);
    QCOMPARE(results.constFirst().toMap().value(QStringLiteral("path")).toString(),
             recentPath);
    QCOMPARE(resultIndexForPath(results, oldPath), -1);
    QVERIFY(results.constFirst().toMap().value(QStringLiteral("matchReason")).toString().contains(
        QStringLiteral("时间符合")));

    const QDate yesterday = QDate::currentDate().addDays(-1);
    QVERIFY(setModificationTime(recentPath, QDateTime(yesterday, QTime(12, 0))));
    manager.startScan(fixtureRoot.path());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    manager.searchSemantic(QStringLiteral("昨天修改的文件"));
    QCOMPARE(manager.semanticResults().size(), 1);
    QCOMPARE(resultIndexForPath(manager.semanticResults(), recentPath), 0);
}

void SmartIndexManagerTest::backgroundSearchReplacesPendingQueryAndMatchesLiteralPercent()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QString root = temporaryDir.filePath(QStringLiteral("fixture"));
    QVERIFY(QDir().mkpath(root));
    const QString percentPath = root + QStringLiteral("/progress.md");
    QVERIFY(writeTextFile(percentPath, QStringLiteral("已完成 100%")));
    QVERIFY(writeTextFile(root + QStringLiteral("/estimate.md"), QStringLiteral("预计完成 100 项")));

    SmartIndexManager manager(temporaryDir.filePath(QStringLiteral("database/smart.sqlite")));
    manager.scanFileNames(root);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning(), 15000);
    QCOMPARE(manager.scannedFileCount(), 2);
    QCOMPARE(manager.indexedFileCount(), 0);
    QVERIFY(!manager.indexing());

    manager.startScan(root);
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);

    manager.searchSemanticInBackground(QStringLiteral("预计完成"));
    QVERIFY(manager.semanticSearching());
    manager.searchSemanticInBackground(QStringLiteral("100%"));
    QTRY_VERIFY_WITH_TIMEOUT(!manager.semanticSearching(), 5000);
    QVERIFY2(manager.semanticSearchError().isEmpty(), qPrintable(manager.semanticSearchError()));
    QCOMPARE(manager.semanticQuery(), QStringLiteral("100%"));
    QCOMPARE(manager.semanticResults().size(), 1);
    QCOMPARE(resultIndexForPath(manager.semanticResults(), percentPath), 0);

    manager.searchSemanticInBackground(QStringLiteral("完成"));
    manager.searchSemanticInBackground(QString());
    QVERIFY(!manager.semanticSearching());
    QVERIFY(manager.semanticResults().isEmpty());
    QCoreApplication::processEvents();
    QVERIFY(manager.semanticResults().isEmpty());
}

void SmartIndexManagerTest::duplicateInsightsExposeCleanupCandidates()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.path()));
    const QString firstPath = fixtureRoot.filePath(QStringLiteral("report-a.txt"));
    const QString secondPath = fixtureRoot.filePath(QStringLiteral("report-b.txt"));
    const QString messyPath = fixtureRoot.filePath(QStringLiteral("notes-final.txt"));
    const QByteArray duplicateContents = QStringLiteral("完全相同的报告正文\n第二行")
                                             .toUtf8();
    QVERIFY(writeFile(firstPath, duplicateContents));
    QVERIFY(writeFile(secondPath, duplicateContents));
    QVERIFY(writeTextFile(messyPath, QStringLiteral("不同的临时说明")));

    SmartIndexManager manager(
        temporaryDir.filePath(QStringLiteral("database/smart.sqlite")));
    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));

    QCOMPARE(manager.duplicateGroupCount(), 1);
    QCOMPARE(manager.duplicateFileCount(), 2);
    QCOMPARE(manager.potentialCleanupBytes(), qint64(duplicateContents.size()));

    QSet<QString> duplicatePaths;
    for (const QVariant &candidateValue : manager.cleanupCandidates()) {
        const QVariantMap candidate = candidateValue.toMap();
        if (candidate.value(QStringLiteral("reasonKey")).toString()
            != QStringLiteral("duplicate")) {
            continue;
        }

        QCOMPARE(candidate.value(QStringLiteral("duplicateCount")).toInt(), 2);
        duplicatePaths.insert(candidate.value(QStringLiteral("path")).toString());
    }

    QCOMPARE(duplicatePaths.size(), 2);
    QVERIFY(duplicatePaths.contains(firstPath));
    QVERIFY(duplicatePaths.contains(secondPath));
}

void SmartIndexManagerTest::rescanRemovesDeletedFilesFromIndexAndSearch()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.path()));
    const QString textPath = fixtureRoot.filePath(QStringLiteral("stale-note.md"));
    const QString searchTerm = QStringLiteral("待清理星尘标记");
    QVERIFY(writeTextFile(textPath,
                          QStringLiteral("这份文件包含%1。").arg(searchTerm)));

    SmartIndexManager manager(
        temporaryDir.filePath(QStringLiteral("database/smart.sqlite")));
    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));
    QCOMPARE(manager.indexedFileCount(), 1);

    manager.searchSemantic(searchTerm);
    QCOMPARE(manager.semanticResults().size(), 1);
    QCOMPARE(manager.semanticResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             textPath);

    QVERIFY(QFile::remove(textPath));
    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));

    QCOMPARE(manager.scannedFileCount(), 0);
    QCOMPARE(manager.indexedFileCount(), 0);
    manager.searchSemantic(searchTerm);
    QVERIFY(manager.semanticResults().isEmpty());
}

void SmartIndexManagerTest::overlappingRescanRemovesDeletedChildFiles()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir parentRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(parentRoot.filePath(QStringLiteral("child"))));
    QDir childRoot(parentRoot.filePath(QStringLiteral("child")));
    const QString textPath = childRoot.filePath(QStringLiteral("nested-note.md"));
    const QString searchTerm = QStringLiteral("重叠范围幽灵标记");
    QVERIFY(writeTextFile(textPath,
                          QStringLiteral("子目录文件包含%1。").arg(searchTerm)));

    SmartIndexManager manager(
        temporaryDir.filePath(QStringLiteral("database/smart.sqlite")));
    manager.startScan(parentRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));
    QCOMPARE(manager.indexedFileCount(), 1);

    manager.searchSemantic(searchTerm);
    QCOMPARE(manager.semanticResults().size(), 1);
    QCOMPARE(manager.semanticResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             textPath);

    QVERIFY(QFile::remove(textPath));
    manager.startScan(childRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));

    QCOMPARE(manager.scannedFileCount(), 0);
    QCOMPARE(manager.indexedFileCount(), 0);
    manager.searchSemantic(searchTerm);
    QVERIFY(manager.semanticResults().isEmpty());
}

void SmartIndexManagerTest::scanSkipsGeneratedDirectoriesFromContentIndex()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.filePath(QStringLiteral(".git"))));
    QVERIFY(QDir().mkpath(fixtureRoot.filePath(QStringLiteral("node_modules"))));
    const QString ordinaryPath = fixtureRoot.filePath(QStringLiteral("ordinary.md"));
    const QString gitSecretPath = fixtureRoot.filePath(QStringLiteral(".git/secret.md"));
    const QString packagePath = fixtureRoot.filePath(QStringLiteral("node_modules/pkg.js"));
    QVERIFY(writeTextFile(ordinaryPath,
                          QStringLiteral("普通正文包含 ordinary-content-marker。")));
    QVERIFY(writeTextFile(gitSecretPath,
                          QStringLiteral("secret repository metadata")));
    QVERIFY(writeTextFile(packagePath,
                          QStringLiteral("const dependencySecret = 'secret';")));

    SmartIndexManager manager(
        temporaryDir.filePath(QStringLiteral("database/smart.sqlite")));
    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));

    QCOMPARE(manager.scannedFileCount(), 1);
    QCOMPARE(manager.indexedFileCount(), 1);
    QCOMPARE(manager.extractedTextFileCount(), 1);
    QCOMPARE(manager.skippedDirectoryCount(), 2);

    manager.searchSemantic(QStringLiteral("ordinary-content-marker"));
    QCOMPARE(manager.semanticResults().size(), 1);
    QCOMPARE(manager.semanticResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             ordinaryPath);

    manager.searchSemantic(QStringLiteral("secret"));
    QVERIFY(manager.semanticResults().isEmpty());
}

void SmartIndexManagerTest::operationLockAllowsOnlyOneManagerAtATime()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    constexpr int kFileCount = 24;
    for (int index = 0; index < kFileCount; ++index) {
        const QString directoryPath = fixtureRoot.filePath(
            QStringLiteral("folder-%1").arg(index, 2, 10, QChar(u'0')));
        QVERIFY(QDir().mkpath(directoryPath));
        QVERIFY(writeTextFile(QDir(directoryPath).filePath(QStringLiteral("note.txt")),
                              QStringLiteral("共享索引锁测试文件 %1").arg(index)));
    }

    const QString databasePath = temporaryDir.filePath(QStringLiteral("database/smart.sqlite"));
    SmartIndexManager firstManager(databasePath);
    SmartIndexManager secondManager(databasePath);

    firstManager.startScan(fixtureRoot.path());
    QVERIFY(firstManager.scanning());

    secondManager.startScan(fixtureRoot.path());
    QVERIFY(!secondManager.scanning());
    QVERIFY(!secondManager.indexing());
    QVERIFY(!secondManager.lastErrorMessage().isEmpty());
    QVERIFY(secondManager.lastErrorMessage().contains(QStringLiteral("实例")));

    firstManager.stopScan();
    QVERIFY(!firstManager.scanning());
    QVERIFY(!firstManager.indexing());

    secondManager.startScan(fixtureRoot.path());
    QVERIFY(secondManager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!secondManager.scanning() && !secondManager.indexing(), 15000);
    QVERIFY2(secondManager.lastErrorMessage().isEmpty(),
             qPrintable(secondManager.lastErrorMessage()));
    QCOMPARE(secondManager.scannedFileCount(), kFileCount);
    QCOMPARE(secondManager.indexedFileCount(), kFileCount);
}

void SmartIndexManagerTest::failedRescanPreservesLastCompleteIndex()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir fixtureRoot(temporaryDir.filePath(QStringLiteral("fixture")));
    QVERIFY(QDir().mkpath(fixtureRoot.path()));
    const QString originalPath = fixtureRoot.filePath(QStringLiteral("original.md"));
    const QString originalMarker = QStringLiteral("完整索引保护标记");
    QVERIFY(writeTextFile(originalPath,
                          QStringLiteral("首次成功索引包含%1。").arg(originalMarker)));

    const QString databasePath = temporaryDir.filePath(QStringLiteral("database/smart.sqlite"));
    SmartIndexManager manager(databasePath);
    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);
    QVERIFY2(manager.lastErrorMessage().isEmpty(), qPrintable(manager.lastErrorMessage()));
    QCOMPARE(manager.indexedFileCount(), 1);

    manager.searchSemantic(originalMarker);
    QCOMPARE(manager.semanticResults().size(), 1);
    QCOMPARE(manager.semanticResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             originalPath);

    QString triggerError;
    QVERIFY2(executeIndependentSqliteStatement(
                 databasePath,
                 QStringLiteral(
                     "CREATE TRIGGER fail_scanned_files_insert "
                     "BEFORE INSERT ON scanned_files "
                     "BEGIN "
                     "SELECT RAISE(FAIL, 'forced scanned_files failure'); "
                     "END"),
                 &triggerError),
             qPrintable(triggerError));

    QVERIFY(QFile::remove(originalPath));
    const QString replacementPath = fixtureRoot.filePath(QStringLiteral("replacement.md"));
    QVERIFY(writeTextFile(replacementPath,
                          QStringLiteral("替换文件不应覆盖上次完整索引。")));

    manager.startScan(fixtureRoot.path());
    QVERIFY(manager.scanning());
    QTRY_VERIFY_WITH_TIMEOUT(!manager.scanning() && !manager.indexing(), 15000);

    QVERIFY(!manager.lastErrorMessage().isEmpty());
    QVERIFY(manager.statusText().contains(QStringLiteral("失败")));
    QVERIFY(!manager.recentRuns().isEmpty());
    QCOMPARE(manager.recentRuns().constFirst().toMap().value(QStringLiteral("status")).toString(),
             QStringLiteral("failed"));

    QCOMPARE(manager.indexedFileCount(), 1);
    manager.searchSemantic(originalMarker);
    QCOMPARE(manager.semanticResults().size(), 1);
    QCOMPARE(manager.semanticResults().constFirst().toMap().value(QStringLiteral("path")).toString(),
             originalPath);
}

QTEST_MAIN(SmartIndexManagerTest)

#include "smartindexmanager_test.moc"
