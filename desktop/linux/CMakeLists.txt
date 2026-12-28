cmake_minimum_required(VERSION 3.21)
set(TYPO_VERSION "0.0.0" CACHE STRING "Application version (injected from Git tag)")
project(typo-gui VERSION ${TYPO_VERSION} LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

# Qt 6.4 is the floor (Ubuntu 24.04 / Debian 13); CI builds against it.
find_package(Qt6 6.4 REQUIRED COMPONENTS Core Gui Network Qml Quick QuickControls2 DBus Test)
include(GNUInstallDirs)

add_library(typo_gui_core STATIC
  src/authcontroller.cpp src/authcontroller.h
  src/cliinstaller.cpp src/cliinstaller.h
  src/clirunner.cpp src/clirunner.h
  src/doctormodel.cpp src/doctormodel.h
  src/flashcardsmodel.cpp src/flashcardsmodel.h
  src/historymodel.cpp src/historymodel.h
  src/picker.cpp src/picker.h
  src/platform.cpp src/platform.h
  src/promptsmodel.cpp src/promptsmodel.h
  src/settingsmodel.cpp src/settingsmodel.h
  src/singleinstance.cpp src/singleinstance.h
  src/systemtheme.cpp src/systemtheme.h
  src/translator.cpp src/translator.h
  src/worddiff.cpp src/worddiff.h)
target_include_directories(typo_gui_core PUBLIC src)
target_compile_definitions(typo_gui_core PUBLIC TYPO_VERSION="${PROJECT_VERSION}")
target_link_libraries(typo_gui_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::DBus)
target_compile_options(typo_gui_core PUBLIC -Wall -Wextra)

add_executable(typo-gui src/main.cpp src/resources.qrc)
target_link_libraries(typo-gui PRIVATE typo_gui_core)

enable_testing()
set(typo_test_env
  "QT_QPA_PLATFORM=offscreen"
  "QT_QPA_PLATFORMTHEME="
  "TZ=UTC"
  "LANG=en_US.UTF-8"
  "TYPO_GUI_REDUCED_MOTION=1"
  "HOME=${CMAKE_BINARY_DIR}/test-home"
  "XDG_CONFIG_HOME=${CMAKE_BINARY_DIR}/test-home/.config"
  "TYPO_CLI=${CMAKE_SOURCE_DIR}/tests/fake-typo")

add_executable(typo_gui_tests tests/typo_gui_tests.cpp src/resources.qrc)
target_link_libraries(typo_gui_tests PRIVATE typo_gui_core Qt6::Test)
add_test(NAME typo_gui_tests COMMAND typo_gui_tests)

add_executable(typo_gui_qml_tests tests/qml_smoke_tests.cpp src/resources.qrc)
target_link_libraries(typo_gui_qml_tests PRIVATE typo_gui_core Qt6::Test)
add_test(NAME typo_gui_qml_tests COMMAND typo_gui_qml_tests)

add_executable(typo_gui_flashcards_tests tests/flashcards_tests.cpp)
target_link_libraries(typo_gui_flashcards_tests PRIVATE typo_gui_core Qt6::Test)
add_test(NAME typo_gui_flashcards_tests COMMAND typo_gui_flashcards_tests)

set_tests_properties(typo_gui_tests typo_gui_qml_tests typo_gui_flashcards_tests PROPERTIES ENVIRONMENT "${typo_test_env}")

install(TARGETS typo-gui RUNTIME DESTINATION ${CMAKE_INSTALL_BINDIR})
install(FILES data/typo-gui.desktop data/typo-pick.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES data/typo.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)

set(CPACK_PACKAGE_NAME typo-gui)
set(CPACK_PACKAGE_VENDOR "yuler")
set(CPACK_PACKAGE_CONTACT "Yu Le <is.yuler@gmail.com>")
set(CPACK_PACKAGE_DESCRIPTION_SUMMARY "Typo desktop window: history, prompts and settings for the typo CLI")
set(CPACK_PACKAGE_HOMEPAGE_URL "https://github.com/yuler/typo")
set(CPACK_PACKAGING_INSTALL_PREFIX /usr)
set(CPACK_STRIP_FILES ON)
set(CPACK_GENERATOR DEB)
find_program(RPMBUILD_EXECUTABLE rpmbuild)
if(RPMBUILD_EXECUTABLE)
  list(APPEND CPACK_GENERATOR RPM)
endif()

set(CPACK_DEBIAN_FILE_NAME DEB-DEFAULT)
set(CPACK_DEBIAN_PACKAGE_SECTION utils)
find_program(DPKG dpkg)
if(NOT DPKG)
  if(CMAKE_SYSTEM_PROCESSOR MATCHES "^(x86_64|AMD64)$")
    set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE amd64)
  elseif(CMAKE_SYSTEM_PROCESSOR MATCHES "^(aarch64|arm64)$")
    set(CPACK_DEBIAN_PACKAGE_ARCHITECTURE arm64)
  endif()
endif()
find_program(DPKG_SHLIBDEPS dpkg-shlibdeps)
if(DPKG_SHLIBDEPS)
  set(CPACK_DEBIAN_PACKAGE_SHLIBDEPS ON)
endif()
set(CPACK_DEBIAN_PACKAGE_DEPENDS
  "typo-cli, qml6-module-qtqml, qml6-module-qtqml-models, qml6-module-qtqml-workerscript, qml6-module-qtquick, qml6-module-qtquick-controls, qml6-module-qtquick-templates, qml6-module-qtquick-layouts, qml6-module-qtquick-window, qt6-wayland")
set(CPACK_DEBIAN_PACKAGE_RECOMMENDS "xdg-desktop-portal")

set(CPACK_RPM_FILE_NAME RPM-DEFAULT)
set(CPACK_RPM_PACKAGE_LICENSE "LicenseRef-Unspecified")
set(CPACK_RPM_PACKAGE_GROUP "Applications/Text")
set(CPACK_RPM_PACKAGE_REQUIRES "typo-cli, qt6-qtdeclarative, qt6-qtwayland")
set(CPACK_RPM_EXCLUDE_FROM_AUTO_FILELIST_ADDITION
  /usr/share/applications /usr/share/icons /usr/share/icons/hicolor /usr/share/icons/hicolor/scalable
  /usr/share/icons/hicolor/scalable/apps)
include(CPack)
