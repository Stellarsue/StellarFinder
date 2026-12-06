#include "storagecleanupmanager.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QtTest>

#include <unistd.h>

namespace {

bool createFile(const QString &path, qint64 size)
{
    if (!QDir().mkpath(QFileInfo(path).absolutePath())) {
        return false;
    }

    QFile file(path);
    return file.open(QIODevice::WriteOnly) && file.resize(size);
}

QVariantMap entryForPath(const QVariantList &entries, const QString &path)
{
    for (const QVariant &entry : entries) {
        const QVariantMap values = entry.toMap();
        if (values.value(QStringLiteral("path")).toString() == path) {
            return values;
        }
    }
    return {};
}

} // namespace

class StorageCleanupManagerTest : public QObject
{
    Q_OBJECT

private slots:
    void scanKeepsSystemFilesReadOnlyAndSkipsLinks();
    void moveToTrashOnlyMovesSelectedCandidates();
    void moveToTrashRejectsChangedFilesAndRedirectedParents();
    void restoresSnapshotAndRefreshesNestedChanges();
    void cachedSelectionRejectsReplacementAndPersistsCleanup();
};

void StorageCleanupManagerTest::scanKeepsSystemFilesReadOnlyAndSkipsLinks()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QDir root(QFileInfo(temporaryDir.path()).canonicalFilePath());
    const QString cacheFile = root.filePath(QStringLiteral("home/Library/Caches/app/cache.bin"));
    const QString systemFile = root.filePath(QStringLiteral("volume/System/Library/system.bin"));
    const QString outsideFile = root.filePath(QStringLiteral("outside/private.bin"));
    const QString fileLink = root.filePath(QStringLiteral("home/Library/Caches/file-link"));
    const QString directoryLink = root.filePath(QStringLiteral("home/Library/Caches/folder-link"));
    const QString largeDownload = root.filePath(QStringLiteral("home/Downloads/large.zip"));
    const QString smallDownload = root.filePath(QStringLiteral("home/Downloads/small.zip"));
    constexpr qint64 downloadThreshold = 100 * 1024 * 1024;

    QVERIFY(createFile(cacheFile, 123));
    QVERIFY(createFile(systemFile, 456));
    QVERIFY(createFile(outsideFile, 789));
    QVERIFY(createFile(largeDownload, downloadThreshold));
    QVERIFY(createFile(smallDownload, downloadThreshold - 1));
    QVERIFY(QFile::link(outsideFile, fileLink));
    QVERIFY(QFile::link(QFileInfo(outsideFile).absolutePath(), directoryLink));

    StorageCleanupManager manager(root.filePath(QStringLiteral("home")),
                                  root.filePath(QStringLiteral("volume")),
                                  [](const QString &) { return false; });
    manager.startScan();
    QVERIFY(QTest::qWaitFor([&manager] { return !manager.scanning(); }, 5000));
    QVERIFY2(manager.hasScanned(), qPrintable(manager.errorMessage()));

    const QVariantList entries = manager.entries();
    const QVariantMap cache = entryForPath(entries, cacheFile);
    QCOMPARE(cache.value(QStringLiteral("categoryId")).toString(), QStringLiteral("caches"));
    QCOMPARE(cache.value(QStringLiteral("bytes")).toLongLong(), 123);
    QVERIFY(cache.value(QStringLiteral("canTrash")).toBool());

    const QVariantMap system = entryForPath(entries, systemFile);
    QCOMPARE(system.value(QStringLiteral("categoryId")).toString(), QStringLiteral("system"));
    QVERIFY(!system.value(QStringLiteral("canTrash")).toBool());

    const QVariantMap download = entryForPath(entries, largeDownload);
    QCOMPARE(download.value(QStringLiteral("categoryId")).toString(), QStringLiteral("downloads"));
    QVERIFY(download.value(QStringLiteral("canTrash")).toBool());
    QVERIFY(entryForPath(entries, smallDownload).isEmpty());
    QVERIFY(!entryForPath(entries, fileLink).value(QStringLiteral("canTrash")).toBool());
    QVERIFY(!entryForPath(entries, directoryLink).value(QStringLiteral("canTrash")).toBool());
    QVERIFY(entryForPath(entries, directoryLink + QStringLiteral("/private.bin")).isEmpty());
    QVERIFY(entryForPath(entries, outsideFile).isEmpty());
}

void StorageCleanupManagerTest::moveToTrashOnlyMovesSelectedCandidates()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QDir root(QFileInfo(temporaryDir.path()).canonicalFilePath());
    const QString selected = root.filePath(QStringLiteral("home/Library/Caches/selected.bin"));
    const QString unselected = root.filePath(QStringLiteral("home/Library/Caches/unselected.bin"));
    const QString unknown = root.filePath(QStringLiteral("home/Library/Caches/after-scan.bin"));
    const QString hardLink = root.filePath(QStringLiteral("home/Library/Caches/hard-link.bin"));
    const QString original = root.filePath(QStringLiteral("original.bin"));
    const QString system = root.filePath(QStringLiteral("volume/System/Library/system.bin"));
    const QDir trash(root.filePath(QStringLiteral("trash")));

    QVERIFY(createFile(selected, 123));
    QVERIFY(createFile(unselected, 456));
    QVERIFY(createFile(original, 567));
    QCOMPARE(::link(QFile::encodeName(original).constData(), QFile::encodeName(hardLink).constData()),
             0);
    QVERIFY(createFile(system, 789));
    QVERIFY(root.mkdir(QStringLiteral("trash")));

    StorageCleanupManager manager(root.filePath(QStringLiteral("home")),
                                  root.filePath(QStringLiteral("volume")),
                                  [trash](const QString &path) {
                                      return QFile::rename(
                                          path, trash.filePath(QFileInfo(path).fileName()));
                                  });
    manager.startScan();
    QVERIFY(QTest::qWaitFor([&manager] { return !manager.scanning(); }, 5000));
    QVERIFY2(manager.hasScanned(), qPrintable(manager.errorMessage()));
    const QVariantMap hardLinkedEntry = entryForPath(manager.entries(), hardLink);
    QVERIFY(!hardLinkedEntry.isEmpty());
    QVERIFY(!hardLinkedEntry.value(QStringLiteral("canTrash")).toBool());
    QVERIFY(createFile(unknown, 123));

    manager.moveToTrash({selected, selected, unknown, system, hardLink});
    QVERIFY(QTest::qWaitFor([&manager] { return !manager.cleaning(); }, 5000));

    const QVariantMap result = manager.cleanupResult();
    QCOMPARE(result.value(QStringLiteral("movedCount")).toInt(), 1);
    QCOMPARE(result.value(QStringLiteral("movedBytes")).toLongLong(), 123);
    QCOMPARE(result.value(QStringLiteral("failedCount")).toInt(), 3);
    QVERIFY(!QFile::exists(selected));
    QVERIFY(QFile::exists(unselected));
    QVERIFY(QFile::exists(unknown));
    QVERIFY(QFile::exists(system));
    QVERIFY(QFile::exists(hardLink));
    QVERIFY(QFile::exists(original));
    QCOMPARE(trash.entryList(QDir::Files | QDir::NoDotAndDotDot),
             QStringList{QStringLiteral("selected.bin")});
}

void StorageCleanupManagerTest::moveToTrashRejectsChangedFilesAndRedirectedParents()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QDir root(QFileInfo(temporaryDir.path()).canonicalFilePath());
    const QString replaced = root.filePath(QStringLiteral("home/Library/Caches/replaced.bin"));
    const QString oldFile = root.filePath(QStringLiteral("old-file.bin"));
    const QString cacheDirectory = root.filePath(QStringLiteral("home/Library/Caches/nested"));
    const QString redirected = cacheDirectory + QStringLiteral("/candidate.bin");
    const QString oldDirectory = root.filePath(QStringLiteral("old-nested"));
    const QDir trash(root.filePath(QStringLiteral("trash")));

    QVERIFY(createFile(replaced, 123));
    QVERIFY(createFile(redirected, 456));
    QVERIFY(root.mkdir(QStringLiteral("trash")));

    StorageCleanupManager manager(root.filePath(QStringLiteral("home")),
                                  root.filePath(QStringLiteral("volume")),
                                  [trash](const QString &path) {
                                      return QFile::rename(
                                          path, trash.filePath(QFileInfo(path).fileName()));
                                  });
    manager.startScan();
    QVERIFY(QTest::qWaitFor([&manager] { return !manager.scanning(); }, 5000));
    QVERIFY2(manager.hasScanned(), qPrintable(manager.errorMessage()));
    QVERIFY(entryForPath(manager.entries(), replaced).value(QStringLiteral("canTrash")).toBool());
    QVERIFY(entryForPath(manager.entries(), redirected).value(QStringLiteral("canTrash")).toBool());

    QVERIFY(QFile::rename(replaced, oldFile));
    QVERIFY(createFile(replaced, 123));
    QVERIFY(QDir().rename(cacheDirectory, oldDirectory));
    QVERIFY(QFile::link(oldDirectory, cacheDirectory));
    QVERIFY(QFileInfo(redirected).exists());

    manager.moveToTrash({replaced, redirected});
    QVERIFY(QTest::qWaitFor([&manager] { return !manager.cleaning(); }, 5000));

    const QVariantMap result = manager.cleanupResult();
    QCOMPARE(result.value(QStringLiteral("movedCount")).toInt(), 0);
    QCOMPARE(result.value(QStringLiteral("failedCount")).toInt(), 2);
    QVERIFY(QFile::exists(replaced));
    QVERIFY(QFile::exists(oldFile));
    QVERIFY(QFile::exists(oldDirectory + QStringLiteral("/candidate.bin")));
    QVERIFY(trash.entryList(QDir::Files | QDir::NoDotAndDotDot).isEmpty());
}

void StorageCleanupManagerTest::restoresSnapshotAndRefreshesNestedChanges()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QDir root(QFileInfo(temporaryDir.path()).canonicalFilePath());
    const QString home = root.filePath(QStringLiteral("home"));
    const QString volume = root.filePath(QStringLiteral("volume"));
    const QString snapshot = root.filePath(QStringLiteral("storage-snapshot"));
    const QDir caches(root.filePath(QStringLiteral("home/Library/Caches")));
    const QString removedFirst = caches.filePath(QStringLiteral("changed/removed-first.bin"));
    const QString removedSecond = caches.filePath(QStringLiteral("changed/removed-second.bin"));
    const QString added = caches.filePath(QStringLiteral("changed/added.bin"));
    const QString initiallyHidden = caches.filePath(QStringLiteral("changed/small.bin"));
    const QString download = root.filePath(QStringLiteral("home/Downloads/subfolder/archive.zip"));
    const QString system = root.filePath(QStringLiteral("volume/System/Library/system.bin"));
    constexpr qint64 downloadThreshold = 100 * 1024 * 1024;
    constexpr int unchangedFileCount = 298;

    QVERIFY(createFile(removedFirst, 300));
    QVERIFY(createFile(removedSecond, 200));
    QVERIFY(createFile(initiallyHidden, 1));
    QVERIFY(createFile(download, downloadThreshold - 1));
    QVERIFY(createFile(system, 456));
    for (int index = 0; index < unchangedFileCount; ++index) {
        const QString path = caches.filePath(QStringLiteral("unchanged/cache-%1.bin").arg(index));
        QVERIFY(createFile(path, 100));
    }

    StorageCleanupManager restarted(home, volume, [](const QString &) { return false; }, snapshot);
    restarted.restoreAndRefresh();
    QVERIFY(!restarted.hasScanned());
    QVERIFY(!restarted.scanning());

    int firstEnumerated = 0;
    {
        StorageCleanupManager initial(home, volume, [](const QString &) { return false; }, snapshot);
        initial.startScan();
        QVERIFY(QTest::qWaitFor([&initial] { return !initial.scanning(); }, 5000));
        QVERIFY2(initial.hasScanned(), qPrintable(initial.errorMessage()));
        firstEnumerated = initial.scanStatistics()
                              .value(QStringLiteral("enumeratedDirectories")).toInt();
        QVERIFY(firstEnumerated > 0);
        QVERIFY(entryForPath(initial.entries(), initiallyHidden).isEmpty());
        QVERIFY(entryForPath(initial.entries(), download).isEmpty());
    }

    const QDateTime cachesModified = QFileInfo(caches.path()).lastModified();
    const QString downloadParent = QFileInfo(download).absolutePath();
    const QDateTime downloadParentModified = QFileInfo(downloadParent).lastModified();
    QVERIFY(QFile::remove(removedFirst));
    QVERIFY(QFile::remove(removedSecond));
    QVERIFY(createFile(added, 2));
    QVERIFY(createFile(download, downloadThreshold));
    QCOMPARE(QFileInfo(caches.path()).lastModified(), cachesModified);
    QCOMPARE(QFileInfo(downloadParent).lastModified(), downloadParentModified);

    QVariantList restored;
    QVariantList restoredCategories;
    connect(&restarted, &StorageCleanupManager::resultsChanged, &restarted, [&] {
        if (restored.isEmpty()) {
            restored = restarted.entries();
            restoredCategories = restarted.categories();
        }
    });
    restarted.restoreAndRefresh();
    QVERIFY(restarted.scanning());
    QVERIFY(restarted.incrementalScan());
    QVERIFY(QTest::qWaitFor([&restarted] { return !restarted.scanning(); }, 5000));
    QVERIFY(restarted.hasScanned());
    QVERIFY(!entryForPath(restored, removedFirst).isEmpty());
    QVERIFY(entryForPath(restored, added).isEmpty());
    QVERIFY(entryForPath(restored, download).isEmpty());
    const QVariantMap before = entryForPath(restoredCategories, caches.path());
    QCOMPARE(before.value(QStringLiteral("fileCount")).toInt(), unchangedFileCount + 3);
    QCOMPARE(before.value(QStringLiteral("bytes")).toLongLong(), unchangedFileCount * 100 + 501);
    QVERIFY(before.value(QStringLiteral("truncated")).toBool());
    const QVariantMap restoredSystem = entryForPath(restored, system);
    QVERIFY(!restoredSystem.isEmpty());
    QVERIFY(!restoredSystem.value(QStringLiteral("canTrash")).toBool());

    const QVariantList refreshed = restarted.entries();
    QVERIFY(entryForPath(refreshed, removedFirst).isEmpty());
    QVERIFY(entryForPath(refreshed, removedSecond).isEmpty());
    QVERIFY(!entryForPath(refreshed, initiallyHidden).isEmpty());
    QVERIFY(!entryForPath(refreshed, added).isEmpty());
    const QVariantMap grown = entryForPath(refreshed, download);
    QCOMPARE(grown.value(QStringLiteral("categoryId")).toString(), QStringLiteral("downloads"));
    QCOMPARE(grown.value(QStringLiteral("bytes")).toLongLong(), downloadThreshold);
    const QVariantMap after = entryForPath(restarted.categories(), caches.path());
    QCOMPARE(after.value(QStringLiteral("fileCount")).toInt(), unchangedFileCount + 2);
    QCOMPARE(after.value(QStringLiteral("bytes")).toLongLong(), unchangedFileCount * 100 + 3);
    QVERIFY(!after.value(QStringLiteral("truncated")).toBool());

    const QVariantMap changedStatistics = restarted.scanStatistics();
    const int enumerated = changedStatistics.value(QStringLiteral("enumeratedDirectories")).toInt();
    QVERIFY(enumerated > 0);
    QVERIFY(enumerated < firstEnumerated);
    QVERIFY(changedStatistics.value(QStringLiteral("reusedDirectories")).toInt() > 0);

    restarted.startScan();
    QVERIFY(QTest::qWaitFor([&restarted] { return !restarted.scanning(); }, 5000));
    QCOMPARE(restarted.entries(), refreshed);
    const QVariantMap unchangedStatistics = restarted.scanStatistics();
    QCOMPARE(unchangedStatistics.value(QStringLiteral("enumeratedDirectories")).toInt(), 0);
    QVERIFY(unchangedStatistics.value(QStringLiteral("reusedDirectories")).toInt() > 0);
}

void StorageCleanupManagerTest::cachedSelectionRejectsReplacementAndPersistsCleanup()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());
    const QDir root(QFileInfo(temporaryDir.path()).canonicalFilePath());
    const QString home = root.filePath(QStringLiteral("home"));
    const QString volume = root.filePath(QStringLiteral("volume"));
    const QString snapshot = root.filePath(QStringLiteral("storage-snapshot"));
    const QString replaced = root.filePath(QStringLiteral("home/Library/Caches/replaced.bin"));
    const QString original = root.filePath(QStringLiteral("original.bin"));
    const QString selected = root.filePath(QStringLiteral("home/Library/Caches/selected.bin"));
    const QDir trash(root.filePath(QStringLiteral("trash")));

    QVERIFY(createFile(replaced, 123));
    QVERIFY(createFile(selected, 456));
    QVERIFY(root.mkdir(QStringLiteral("trash")));

    const auto moveToTemporaryTrash = [trash](const QString &path) {
        return QFile::rename(path, trash.filePath(QFileInfo(path).fileName()));
    };
    {
        StorageCleanupManager initial(home, volume, moveToTemporaryTrash, snapshot);
        initial.startScan();
        QVERIFY(QTest::qWaitFor([&initial] { return !initial.scanning(); }, 5000));
        QVERIFY(initial.hasScanned());
    }

    QVERIFY(QFile::rename(replaced, original));
    QVERIFY(createFile(replaced, 123));
    {
        StorageCleanupManager restarted(home, volume, moveToTemporaryTrash, snapshot);
        QVERIFY(restarted.hasScanned());
        QVERIFY(!entryForPath(restarted.entries(), replaced).isEmpty());
        restarted.moveToTrash({replaced});
        QVERIFY(QTest::qWaitFor([&restarted] { return !restarted.cleaning(); }, 5000));
        QCOMPARE(restarted.cleanupResult().value(QStringLiteral("failedCount")).toInt(), 1);
        QVERIFY(QFile::exists(replaced));
        QVERIFY(QFile::exists(original));
        QVERIFY(trash.entryList(QDir::Files | QDir::NoDotAndDotDot).isEmpty());

        restarted.startScan();
        QVERIFY(QTest::qWaitFor([&restarted] { return !restarted.scanning(); }, 5000));
        restarted.moveToTrash({selected});
        QVERIFY(QTest::qWaitFor([&restarted] { return !restarted.cleaning(); }, 5000));
        QCOMPARE(restarted.cleanupResult().value(QStringLiteral("movedCount")).toInt(), 1);
        QVERIFY(!QFile::exists(selected));
        QVERIFY(QFile::exists(trash.filePath(QStringLiteral("selected.bin"))));
    }

    StorageCleanupManager reopened(home, volume, moveToTemporaryTrash, snapshot);
    QVERIFY(reopened.hasScanned());
    QVERIFY(entryForPath(reopened.entries(), selected).isEmpty());
    QVERIFY(!entryForPath(reopened.entries(), replaced).isEmpty());
}

QTEST_MAIN(StorageCleanupManagerTest)
#include "storagecleanupmanager_test.moc"
