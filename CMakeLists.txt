cmake_minimum_required(VERSION 3.21)

project(StellarFinder VERSION 0.1.2 LANGUAGES CXX OBJCXX)

include(CTest)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(Qt6 6.11 REQUIRED COMPONENTS Quick QuickControls2 Sql Widgets)
find_package(SQLite3 REQUIRED)
if(TARGET SQLite3::SQLite3)
    set(STELLARFINDER_SQLITE_TARGET SQLite3::SQLite3)
else()
    set(STELLARFINDER_SQLITE_TARGET SQLite::SQLite3)
endif()

qt_standard_project_setup(REQUIRES 6.11)

qt_add_executable(StellarFinder
    main.cpp
    src/applicationuninstaller.cpp
    src/applicationuninstaller.h
    src/columnbrowsermodel.cpp
    src/filebrowsermodel.cpp
    src/fileiconprovider.cpp
    src/globalsearchmanager.cpp
    src/macairdrop.mm
    src/macwindowstylehelper.mm
    src/macsymbolimageprovider.mm
    src/quicksearchcache.cpp
    src/sidebarmodel.cpp
    src/smartindexmanager.cpp
    src/storagecleanupchanges.cpp
    src/storagecleanupindex.cpp
    src/storagecleanupindex.h
    src/storagecleanupmanager.cpp
)

target_include_directories(StellarFinder PRIVATE src)

qt_add_qml_module(StellarFinder
    URI StellarFinder
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/components/FinderBreadcrumbBar.qml
        qml/components/FinderDialog.qml
        qml/components/FinderDialogField.qml
        qml/components/FinderGalleryView.qml
        qml/components/FinderModeSwitcher.qml
        qml/components/FinderNavigationControl.qml
        qml/components/FinderSearchField.qml
        qml/components/FinderSortHeader.qml
        qml/components/FinderToolButton.qml
        qml/components/LocalSearchPage.qml
        qml/components/MacSymbolIcon.qml
        qml/components/EverythingSearch.qml
        qml/components/SettingsButton.qml
        qml/components/SettingsComboBox.qml
        qml/components/SettingsRadioButton.qml
        qml/components/SettingsSlider.qml
        qml/components/SettingsSwitch.qml
        qml/components/SmartDashboard.qml
        qml/components/SmartDiscoveries.qml
        qml/components/StorageCleanup.qml
    SOURCES
        src/columnbrowsermodel.h
        src/filebrowsermodel.h
        src/fileiconprovider.h
        src/globalsearchmanager.h
        src/macwindowstylehelper.h
        src/macsymbolimageprovider.h
        src/sidebarmodel.h
        src/smartindexmanager.h
        src/storagecleanupmanager.h
)

target_link_libraries(StellarFinder
    PRIVATE
        Qt6::Quick
        Qt6::QuickControls2
        Qt6::Sql
        Qt6::Widgets
        ${STELLARFINDER_SQLITE_TARGET}
)

if(BUILD_TESTING)
    find_package(Qt6 6.11 REQUIRED COMPONENTS Test)

    add_executable(StellarFinderFileBrowserModelTests
        tests/filebrowsermodel_test.cpp
        src/filebrowsermodel.cpp
        src/filebrowsermodel.h
        src/macairdrop.mm
    )
    target_include_directories(StellarFinderFileBrowserModelTests PRIVATE src)
    target_link_libraries(StellarFinderFileBrowserModelTests
        PRIVATE
            Qt6::Test
            Qt6::Widgets
    )

    add_test(
        NAME filebrowsermodel
        COMMAND StellarFinderFileBrowserModelTests
    )
    set_tests_properties(filebrowsermodel PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
    )

    add_executable(StellarFinderSmartIndexManagerTests
        tests/smartindexmanager_test.cpp
        src/quicksearchcache.cpp
        src/smartindexmanager.cpp
        src/smartindexmanager.h
    )
    target_include_directories(StellarFinderSmartIndexManagerTests PRIVATE src)
    target_link_libraries(StellarFinderSmartIndexManagerTests
        PRIVATE
            Qt6::Test
            Qt6::Sql
            Qt6::Widgets
            ${STELLARFINDER_SQLITE_TARGET}
    )

    add_test(
        NAME smartindexmanager
        COMMAND StellarFinderSmartIndexManagerTests
    )
    set_tests_properties(smartindexmanager PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
        TIMEOUT 60
    )

    add_executable(StellarFinderGlobalSearchManagerTests
        tests/globalsearchmanager_test.cpp
        src/globalsearchmanager.cpp
        src/globalsearchmanager.h
        src/quicksearchcache.cpp
    )
    target_include_directories(StellarFinderGlobalSearchManagerTests PRIVATE src)
    target_link_libraries(StellarFinderGlobalSearchManagerTests
        PRIVATE
            Qt6::Sql
            Qt6::Test
            Qt6::Widgets
            ${STELLARFINDER_SQLITE_TARGET}
    )

    add_test(
        NAME globalsearchmanager
        COMMAND StellarFinderGlobalSearchManagerTests
    )
    set_tests_properties(globalsearchmanager PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
        TIMEOUT 30
    )

    add_executable(StellarFinderStorageCleanupManagerTests
        tests/storagecleanupmanager_test.cpp
        src/storagecleanupchanges.cpp
        src/storagecleanupindex.cpp
        src/storagecleanupindex.h
        src/storagecleanupmanager.cpp
        src/storagecleanupmanager.h
    )
    target_include_directories(StellarFinderStorageCleanupManagerTests PRIVATE src)
    target_link_libraries(StellarFinderStorageCleanupManagerTests
        PRIVATE
            Qt6::Test
            Qt6::Widgets
    )

    add_test(
        NAME storagecleanupmanager
        COMMAND StellarFinderStorageCleanupManagerTests
    )
    set_tests_properties(storagecleanupmanager PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
        TIMEOUT 30
    )
endif()

if(APPLE)
    find_library(APPKIT_FRAMEWORK AppKit REQUIRED)
    find_library(CORESERVICES_FRAMEWORK CoreServices REQUIRED)
    target_link_libraries(StellarFinder PRIVATE ${APPKIT_FRAMEWORK} ${CORESERVICES_FRAMEWORK})
    if(BUILD_TESTING)
        target_link_libraries(StellarFinderFileBrowserModelTests PRIVATE ${APPKIT_FRAMEWORK})
        target_link_libraries(StellarFinderStorageCleanupManagerTests PRIVATE ${CORESERVICES_FRAMEWORK})
    endif()
    set(STELLARFINDER_APP_ICON "${CMAKE_CURRENT_SOURCE_DIR}/assets/StellarFinder.icns")
    target_sources(StellarFinder PRIVATE "${STELLARFINDER_APP_ICON}")
    set_source_files_properties("${STELLARFINDER_APP_ICON}" PROPERTIES
        MACOSX_PACKAGE_LOCATION "Resources"
    )
    set_source_files_properties(src/macairdrop.mm src/macwindowstylehelper.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
    set_source_files_properties(src/macsymbolimageprovider.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
endif()

set_target_properties(StellarFinder PROPERTIES
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
    MACOSX_BUNDLE_BUNDLE_NAME "StellarFinder"
    MACOSX_BUNDLE_ICON_FILE "StellarFinder.icns"
    MACOSX_BUNDLE_GUI_IDENTIFIER "xiexu.StellarFinder"
    MACOSX_BUNDLE_SHORT_VERSION_STRING "${PROJECT_VERSION}"
    MACOSX_BUNDLE_BUNDLE_VERSION "${PROJECT_VERSION}"
)

include(GNUInstallDirs)

install(TARGETS StellarFinder
    BUNDLE DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
