#include "filebrowsermodel.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileDevice>
#include <QFileInfo>
#include <QTemporaryDir>
#include <QUrl>
#include <QtTest>

namespace {

bool writeFileWithSize(const QString &path, qsizetype size)
{
    QFile file(path);
    if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        return false;
    }

    return file.write(QByteArray(size, 'x')) == size;
}

bool setModificationTime(const QString &path, const QDateTime &dateTime)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadWrite)) {
        return false;
    }

    return file.setFileTime(dateTime, QFileDevice::FileModificationTime);
}

QStringList namesInModel(const FileBrowserModel &model)
{
    QStringList names;
    names.reserve(model.rowCount());
    for (int row = 0; row < model.rowCount(); ++row) {
        names.push_back(model.data(model.index(row, 0), FileBrowserModel::NameRole).toString());
    }
    return names;
}

} // namespace

class FileBrowserModelTest : public QObject
{
    Q_OBJECT

private slots:
    void duplicateCurrentPathDoesNotPolluteBackHistory();
    void sortsByNameSizeAndModificationTime();
    void togglesHiddenFiles();
    void mapsPathsAndIndexesAfterResorting();
    void filtersCachedEntriesWithoutLosingStablePaths();
    void navigationClearsScopedFilter();
    void requestsFeedbackOnlyForSuccessfulFolderActivation();
    void observesExternalDirectoryChanges();
    void duplicatesFilesAndFoldersWithoutOverwriting();
    void pastesAndMovesClipboardFiles();
};

void FileBrowserModelTest::duplicateCurrentPathDoesNotPolluteBackHistory()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir root(temporaryDir.path());
    QVERIFY(root.mkdir(QStringLiteral("first")));
    QVERIFY(root.mkdir(QStringLiteral("second")));

    const QString firstPath = root.absoluteFilePath(QStringLiteral("first"));
    const QString secondPath = root.absoluteFilePath(QStringLiteral("second"));

    FileBrowserModel model;
    model.setCurrentPath(firstPath);
    model.setCurrentPath(secondPath);
    model.setCurrentPath(secondPath);

    QVERIFY(model.canGoBack());
    model.goBack();
    QCOMPARE(model.currentPath(), QDir(firstPath).absolutePath());

    QVERIFY(model.canGoForward());
    model.goForward();
    QCOMPARE(model.currentPath(), QDir(secondPath).absolutePath());
}

void FileBrowserModelTest::sortsByNameSizeAndModificationTime()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QDir directory(temporaryDir.path());
    const QString aPath = directory.absoluteFilePath(QStringLiteral("a.txt"));
    const QString bPath = directory.absoluteFilePath(QStringLiteral("b.txt"));
    const QString cPath = directory.absoluteFilePath(QStringLiteral("c.txt"));

    QVERIFY(writeFileWithSize(aPath, 30));
    QVERIFY(writeFileWithSize(bPath, 10));
    QVERIFY(writeFileWithSize(cPath, 20));

    const QDateTime baseTime = QDateTime::currentDateTime().addDays(-10);
    QVERIFY(setModificationTime(aPath, baseTime.addDays(1)));
    QVERIFY(setModificationTime(bPath, baseTime.addDays(3)));
    QVERIFY(setModificationTime(cPath, baseTime.addDays(2)));

    FileBrowserModel model;
    model.setCurrentPath(temporaryDir.path());

    const QStringList nameAscending{QStringLiteral("a.txt"),
                                   QStringLiteral("b.txt"),
                                   QStringLiteral("c.txt")};
    const QStringList nameDescending{QStringLiteral("c.txt"),
                                    QStringLiteral("b.txt"),
                                    QStringLiteral("a.txt")};
    const QStringList sizeAscending{QStringLiteral("b.txt"),
                                   QStringLiteral("c.txt"),
                                   QStringLiteral("a.txt")};
    const QStringList sizeDescending{QStringLiteral("a.txt"),
                                    QStringLiteral("c.txt"),
                                    QStringLiteral("b.txt")};
    const QStringList modifiedAscending{QStringLiteral("a.txt"),
                                       QStringLiteral("c.txt"),
                                       QStringLiteral("b.txt")};
    const QStringList modifiedDescending{QStringLiteral("b.txt"),
                                        QStringLiteral("c.txt"),
                                        QStringLiteral("a.txt")};

    model.setSortField(QStringLiteral("name"));
    model.setSortAscending(true);
    QCOMPARE(namesInModel(model), nameAscending);

    model.setSortAscending(false);
    QCOMPARE(namesInModel(model), nameDescending);

    model.setSortField(QStringLiteral("size"));
    model.setSortAscending(true);
    QCOMPARE(namesInModel(model), sizeAscending);

    model.setSortAscending(false);
    QCOMPARE(namesInModel(model), sizeDescending);

    model.setSortField(QStringLiteral("modified"));
    model.setSortAscending(true);
    QCOMPARE(namesInModel(model), modifiedAscending);

    model.setSortAscending(false);
    QCOMPARE(namesInModel(model), modifiedDescending);
}

void FileBrowserModelTest::togglesHiddenFiles()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QDir directory(temporaryDir.path());
    const QString visiblePath = directory.absoluteFilePath(QStringLiteral("visible.txt"));
    const QString hiddenPath = directory.absoluteFilePath(QStringLiteral(".hidden.txt"));
    QVERIFY(writeFileWithSize(visiblePath, 1));
    QVERIFY(writeFileWithSize(hiddenPath, 1));

    FileBrowserModel model;
    model.setCurrentPath(temporaryDir.path());

    QCOMPARE(model.indexForPath(visiblePath) >= 0, true);
    QCOMPARE(model.indexForPath(hiddenPath), -1);

    model.setShowHiddenFiles(true);
    const int hiddenIndex = model.indexForPath(hiddenPath);
    QVERIFY(hiddenIndex >= 0);
    QCOMPARE(model.data(model.index(hiddenIndex, 0), FileBrowserModel::IsHiddenRole).toBool(), true);

    model.setShowHiddenFiles(false);
    QCOMPARE(model.indexForPath(hiddenPath), -1);
    QCOMPARE(model.indexForPath(visiblePath) >= 0, true);
}

void FileBrowserModelTest::mapsPathsAndIndexesAfterResorting()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QDir directory(temporaryDir.path());
    const QString alphaPath = directory.absoluteFilePath(QStringLiteral("alpha.txt"));
    const QString betaPath = directory.absoluteFilePath(QStringLiteral("beta.txt"));
    const QString gammaPath = directory.absoluteFilePath(QStringLiteral("gamma.txt"));
    QVERIFY(writeFileWithSize(alphaPath, 300));
    QVERIFY(writeFileWithSize(betaPath, 100));
    QVERIFY(writeFileWithSize(gammaPath, 200));

    FileBrowserModel model;
    model.setCurrentPath(temporaryDir.path());

    const QStringList paths{alphaPath, betaPath, gammaPath};
    for (const QString &path : paths) {
        const int index = model.indexForPath(path);
        QVERIFY(index >= 0);
        QCOMPARE(model.pathAt(index), QFileInfo(path).absoluteFilePath());
        QCOMPARE(model.indexForPath(QUrl::fromLocalFile(path).toString()), index);
    }

    model.setSortField(QStringLiteral("size"));
    model.setSortAscending(false);
    for (const QString &path : paths) {
        const int index = model.indexForPath(path);
        QVERIFY(index >= 0);
        QCOMPARE(model.pathAt(index), QFileInfo(path).absoluteFilePath());
    }

    model.refresh();
    for (int index = 0; index < model.rowCount(); ++index) {
        const QString path = model.pathAt(index);
        QVERIFY(!path.isEmpty());
        QCOMPARE(model.indexForPath(path), index);
    }

    QVERIFY(model.pathAt(-1).isEmpty());
    QVERIFY(model.pathAt(model.rowCount()).isEmpty());
    QCOMPARE(model.indexForPath(directory.absoluteFilePath(QStringLiteral("missing.txt"))), -1);
}

void FileBrowserModelTest::filtersCachedEntriesWithoutLosingStablePaths()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QDir directory(temporaryDir.path());
    const QString alphaPath = directory.absoluteFilePath(QStringLiteral("Alpha Report.txt"));
    const QString betaPath = directory.absoluteFilePath(QStringLiteral("Beta Notes.txt"));
    QVERIFY(writeFileWithSize(alphaPath, 5));
    QVERIFY(writeFileWithSize(betaPath, 7));

    FileBrowserModel model;
    model.setCurrentPath(temporaryDir.path());
    QCOMPARE(model.rowCount(), 2);

    model.setFilterText(QStringLiteral("report"));
    QCOMPARE(model.rowCount(), 1);
    QCOMPARE(model.pathAt(0), alphaPath);
    QCOMPARE(model.indexForPath(betaPath), -1);

    model.setFilterText({});
    QCOMPARE(model.rowCount(), 2);
    QVERIFY(model.indexForPath(alphaPath) >= 0);
    QVERIFY(model.indexForPath(betaPath) >= 0);
}

void FileBrowserModelTest::navigationClearsScopedFilter()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir root(temporaryDir.path());
    QVERIFY(root.mkdir(QStringLiteral("first")));
    QVERIFY(root.mkdir(QStringLiteral("second")));
    const QString firstPath = root.absoluteFilePath(QStringLiteral("first"));
    const QString secondPath = root.absoluteFilePath(QStringLiteral("second"));
    QVERIFY(writeFileWithSize(QDir(firstPath).absoluteFilePath(QStringLiteral("report.txt")), 1));
    QVERIFY(writeFileWithSize(QDir(secondPath).absoluteFilePath(QStringLiteral("notes.txt")), 1));

    FileBrowserModel model;
    model.setCurrentPath(firstPath);
    model.setFilterText(QStringLiteral("report"));
    QCOMPARE(model.rowCount(), 1);

    model.setCurrentPath(secondPath);
    QVERIFY(model.filterText().isEmpty());
    QCOMPARE(model.rowCount(), 1);
    QCOMPARE(model.pathAt(0), QDir(secondPath).absoluteFilePath(QStringLiteral("notes.txt")));
}

void FileBrowserModelTest::requestsFeedbackOnlyForSuccessfulFolderActivation()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir root(temporaryDir.path());
    QVERIFY(root.mkdir(QStringLiteral("Destination")));
    const QString destinationPath = root.absoluteFilePath(QStringLiteral("Destination"));

    FileBrowserModel model;
    model.setCurrentPath(temporaryDir.path());
    QSignalSpy feedbackSpy(&model, &FileBrowserModel::folderActivationFeedbackRequested);

    const int destinationIndex = model.indexForPath(destinationPath);
    QVERIFY(destinationIndex >= 0);
    model.openEntry(destinationIndex);

    QCOMPARE(model.currentPath(), QDir(destinationPath).absolutePath());
    QCOMPARE(feedbackSpy.count(), 1);

    QVERIFY(!model.activatePath(root.absoluteFilePath(QStringLiteral("Missing"))));
    QCOMPARE(feedbackSpy.count(), 1);
}

void FileBrowserModelTest::observesExternalDirectoryChanges()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    const QDir directory(temporaryDir.path());
    const QString watchedPath = directory.absoluteFilePath(QStringLiteral("appears.txt"));

    FileBrowserModel model;
    model.setCurrentPath(temporaryDir.path());
    QCOMPARE(model.indexForPath(watchedPath), -1);

    QVERIFY(writeFileWithSize(watchedPath, 3));
    QTRY_VERIFY_WITH_TIMEOUT(model.indexForPath(watchedPath) >= 0, 3000);

    QVERIFY(QFile::remove(watchedPath));
    QTRY_COMPARE_WITH_TIMEOUT(model.indexForPath(watchedPath), -1, 3000);
}

void FileBrowserModelTest::duplicatesFilesAndFoldersWithoutOverwriting()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir directory(temporaryDir.path());
    const QString filePath = directory.absoluteFilePath(QStringLiteral("draft.txt"));
    const QString folderPath = directory.absoluteFilePath(QStringLiteral("Assets"));
    QVERIFY(writeFileWithSize(filePath, 11));
    QVERIFY(directory.mkdir(QStringLiteral("Assets")));
    QVERIFY(writeFileWithSize(QDir(folderPath).absoluteFilePath(QStringLiteral("icon.dat")), 13));

    FileBrowserModel model;
    model.setCurrentPath(temporaryDir.path());
    QVERIFY(model.duplicateEntries({filePath, folderPath}));
    QCOMPARE(model.lastOperationPaths().size(), 2);

    const QString copiedFile = directory.absoluteFilePath(QStringLiteral("draft 副本.txt"));
    const QString copiedFolder = directory.absoluteFilePath(QStringLiteral("Assets 副本"));
    QVERIFY(QFileInfo::exists(copiedFile));
    QVERIFY(QFileInfo(copiedFolder).isDir());
    QVERIFY(QFileInfo::exists(QDir(copiedFolder).absoluteFilePath(QStringLiteral("icon.dat"))));
    QCOMPARE(QFileInfo(copiedFile).size(), 11);

    QVERIFY(model.duplicateEntries({filePath}));
    QVERIFY(QFileInfo::exists(directory.absoluteFilePath(QStringLiteral("draft 副本 2.txt"))));
}

void FileBrowserModelTest::pastesAndMovesClipboardFiles()
{
    QTemporaryDir temporaryDir;
    QVERIFY(temporaryDir.isValid());

    QDir root(temporaryDir.path());
    QVERIFY(root.mkdir(QStringLiteral("source")));
    QVERIFY(root.mkdir(QStringLiteral("copy-target")));
    QVERIFY(root.mkdir(QStringLiteral("move-target")));
    const QString sourcePath = root.absoluteFilePath(QStringLiteral("source/original.txt"));
    const QString copyTarget = root.absoluteFilePath(QStringLiteral("copy-target"));
    const QString moveTarget = root.absoluteFilePath(QStringLiteral("move-target"));
    QVERIFY(writeFileWithSize(sourcePath, 19));

    FileBrowserModel model;
    QVERIFY(model.copyEntriesToClipboard({sourcePath}));
    QVERIFY(model.canPaste());

    model.setCurrentPath(copyTarget);
    QVERIFY(model.pasteEntries(copyTarget, false));
    const QString copiedPath = QDir(copyTarget).absoluteFilePath(QStringLiteral("original.txt"));
    QVERIFY(QFileInfo::exists(sourcePath));
    QVERIFY(QFileInfo::exists(copiedPath));
    QCOMPARE(model.lastOperationPaths(), QStringList{copiedPath});

    QVERIFY(model.copyEntriesToClipboard({copiedPath}));
    model.setCurrentPath(moveTarget);
    QVERIFY(model.pasteEntries(moveTarget, true));
    const QString movedPath = QDir(moveTarget).absoluteFilePath(QStringLiteral("original.txt"));
    QVERIFY(!QFileInfo::exists(copiedPath));
    QVERIFY(QFileInfo::exists(movedPath));
    QCOMPARE(model.lastOperationPaths(), QStringList{movedPath});
}

QTEST_MAIN(FileBrowserModelTest)

#include "filebrowsermodel_test.moc"
