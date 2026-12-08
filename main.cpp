#include <QApplication>
#include <QQuickWindow>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QtGlobal>
#include <QTimer>
#include <QtQuickControls2/QQuickStyle>

#include "applicationuninstaller.h"
#include "columnbrowsermodel.h"
#include "filebrowsermodel.h"
#include "fileiconprovider.h"
#include "globalsearchmanager.h"
#include "macwindowstylehelper.h"
#include "macsymbolimageprovider.h"
#include "sidebarmodel.h"
#include "smartindexmanager.h"
#include "storagecleanupmanager.h"

int main(int argc, char *argv[])
{
#ifdef Q_OS_MACOS
    QQuickStyle::setStyle("macOS");
#endif
    QQuickStyle::setFallbackStyle("Basic");

    QApplication app(argc, argv);
    app.setApplicationName("StellarFinder");
    app.setApplicationDisplayName("StellarFinder");
    FileBrowserModel fileBrowser;
    ColumnBrowserModel columnBrowser(&fileBrowser);
    GlobalSearchManager globalSearchManager;
    GlobalSearchManager fileQuickSearchManager{QString()};
    SidebarModel sidebarModel;
    SmartIndexManager smartIndexManager(QString(), SmartIndexManager::InitialSummary::OnDemand);
    globalSearchManager.setIndexDatabasePath(smartIndexManager.databasePath());
    fileQuickSearchManager.setIndexDatabasePath(smartIndexManager.databasePath());
    StorageCleanupManager storageCleanupManager;
    ApplicationUninstaller applicationUninstaller;
    QObject::connect(&fileBrowser,
                     &FileBrowserModel::folderActivationFeedbackRequested,
                     &app,
                     []() { playFolderOpenFeedback(); });
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("fileBrowser", &fileBrowser);
    engine.rootContext()->setContextProperty("columnBrowser", &columnBrowser);
    engine.rootContext()->setContextProperty("globalSearchManager", &globalSearchManager);
    engine.rootContext()->setContextProperty("fileQuickSearchManager", &fileQuickSearchManager);
    engine.rootContext()->setContextProperty("sidebarModel", &sidebarModel);
    engine.rootContext()->setContextProperty("smartIndexManager", &smartIndexManager);
    engine.rootContext()->setContextProperty("storageCleanupManager", &storageCleanupManager);
    engine.rootContext()->setContextProperty("applicationUninstaller", &applicationUninstaller);
    engine.addImageProvider("fileicons", new FileIconProvider);
    engine.addImageProvider("macsymbols", new MacSymbolImageProvider);

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);

    engine.loadFromModule("StellarFinder", "Main");

    if (!engine.rootObjects().isEmpty()) {
        if (auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst())) {
            QTimer::singleShot(0, window, [window]() {
                configureMacWindow(window);
            });
        }
    }

    return app.exec();
}
