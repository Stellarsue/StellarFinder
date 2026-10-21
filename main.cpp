#include <QApplication>
#include <QQuickWindow>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QtGlobal>
#include <QTimer>
#include <QtQuickControls2/QQuickStyle>

#include "columnbrowsermodel.h"
#include "filebrowsermodel.h"
#include "fileiconprovider.h"
#include "licensemanager.h"
#include "macwindowstylehelper.h"
#include "macsymbolimageprovider.h"
#include "sidebarmodel.h"
#include "smartindexmanager.h"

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
    LicenseManager licenseManager;
    SidebarModel sidebarModel;
    SmartIndexManager smartIndexManager;
    QObject::connect(&fileBrowser,
                     &FileBrowserModel::folderActivationFeedbackRequested,
                     &app,
                     []() { playFolderOpenFeedback(); });
    const bool developerModeEnabled =
#ifdef QT_DEBUG
        true;
#else
        qEnvironmentVariableIntValue("STELLARFINDER_DEVELOPER_MODE") > 0;
#endif

    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty("fileBrowser", &fileBrowser);
    engine.rootContext()->setContextProperty("columnBrowser", &columnBrowser);
    engine.rootContext()->setContextProperty("licenseManager", &licenseManager);
    engine.rootContext()->setContextProperty("sidebarModel", &sidebarModel);
    engine.rootContext()->setContextProperty("smartIndexManager", &smartIndexManager);
    engine.rootContext()->setContextProperty("developerModeEnabled", developerModeEnabled);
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
