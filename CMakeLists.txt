cmake_minimum_required(VERSION 3.21)

project(StellarFinder VERSION 0.1.0 LANGUAGES CXX OBJCXX)

include(CTest)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

find_package(Qt6 6.11 REQUIRED COMPONENTS Quick QuickControls2 Sql Widgets Network)

qt_standard_project_setup(REQUIRES 6.11)

qt_add_executable(StellarFinder
    main.cpp
    src/columnbrowsermodel.cpp
    src/filebrowsermodel.cpp
    src/fileiconprovider.cpp
    src/licensemanager.cpp
    src/macwindowstylehelper.mm
    src/macsymbolimageprovider.mm
    src/sidebarmodel.cpp
    src/smartindexmanager.cpp
)

target_include_directories(StellarFinder PRIVATE src)

qt_add_qml_module(StellarFinder
    URI StellarFinder
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/components/FinderBreadcrumbBar.qml
        qml/components/FinderGalleryView.qml
        qml/components/FinderModeSwitcher.qml
        qml/components/FinderNavigationControl.qml
        qml/components/FinderSortHeader.qml
        qml/components/FinderToolButton.qml
        qml/components/MacSymbolIcon.qml
        qml/components/SettingsButton.qml
        qml/components/SettingsComboBox.qml
        qml/components/SettingsRadioButton.qml
        qml/components/SettingsSlider.qml
        qml/components/SettingsSwitch.qml
        qml/components/SmartDashboard.qml
        qml/components/SmartDiscoveries.qml
    SOURCES
        src/columnbrowsermodel.h
        src/filebrowsermodel.h
        src/fileiconprovider.h
        src/licensemanager.h
        src/macwindowstylehelper.h
        src/macsymbolimageprovider.h
        src/sidebarmodel.h
        src/smartindexmanager.h
)

target_link_libraries(StellarFinder
    PRIVATE
        Qt6::Quick
        Qt6::QuickControls2
        Qt6::Sql
        Qt6::Widgets
        Qt6::Network
)

if(BUILD_TESTING)
    find_package(Qt6 6.11 REQUIRED COMPONENTS Test)

    add_executable(StellarFinderFileBrowserModelTests
        tests/filebrowsermodel_test.cpp
        src/filebrowsermodel.cpp
        src/filebrowsermodel.h
    )
    target_include_directories(StellarFinderFileBrowserModelTests PRIVATE src)
    target_link_libraries(StellarFinderFileBrowserModelTests
        PRIVATE
            Qt6::Test
            Qt6::Widgets
            Qt6::Network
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
        src/smartindexmanager.cpp
        src/smartindexmanager.h
    )
    target_include_directories(StellarFinderSmartIndexManagerTests PRIVATE src)
    target_link_libraries(StellarFinderSmartIndexManagerTests
        PRIVATE
            Qt6::Test
            Qt6::Sql
            Qt6::Widgets
    )

    add_test(
        NAME smartindexmanager
        COMMAND StellarFinderSmartIndexManagerTests
    )
    set_tests_properties(smartindexmanager PROPERTIES
        ENVIRONMENT "QT_QPA_PLATFORM=offscreen"
        TIMEOUT 60
    )
endif()

if(APPLE)
    find_library(APPKIT_FRAMEWORK AppKit REQUIRED)
    target_link_libraries(StellarFinder PRIVATE ${APPKIT_FRAMEWORK})
    set(STELLARFINDER_APP_ICON "${CMAKE_CURRENT_SOURCE_DIR}/assets/StellarFinder.icns")
    target_sources(StellarFinder PRIVATE "${STELLARFINDER_APP_ICON}")
    set_source_files_properties("${STELLARFINDER_APP_ICON}" PROPERTIES
        MACOSX_PACKAGE_LOCATION "Resources"
    )
    set_source_files_properties(src/macwindowstylehelper.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
    set_source_files_properties(src/macsymbolimageprovider.mm PROPERTIES COMPILE_OPTIONS "-fobjc-arc")
endif()

set_target_properties(StellarFinder PROPERTIES
    MACOSX_BUNDLE TRUE
    WIN32_EXECUTABLE TRUE
    MACOSX_BUNDLE_BUNDLE_NAME "StellarFinder"
    MACOSX_BUNDLE_ICON_FILE "StellarFinder.icns"
)

include(GNUInstallDirs)

install(TARGETS StellarFinder
    BUNDLE DESTINATION .
    RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR}
)
