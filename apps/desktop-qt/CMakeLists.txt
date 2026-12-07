cmake_minimum_required(VERSION 3.21)
project(typo VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTORCC ON)
if(NOT CMAKE_BUILD_TYPE)
  set(CMAKE_BUILD_TYPE Release)
endif()

find_package(Qt6 REQUIRED COMPONENTS
  Core Gui Network Widgets Qml Quick QuickControls2 DBus Test)

file(GLOB typo_sources CONFIGURE_DEPENDS src/*.cpp src/*.h)
list(REMOVE_ITEM typo_sources ${CMAKE_SOURCE_DIR}/src/main.cpp)
add_library(typo_core STATIC ${typo_sources})
target_include_directories(typo_core PUBLIC src)
target_compile_definitions(typo_core PUBLIC
  TYPO_VERSION="${PROJECT_VERSION}"
  TYPO_API_BASE_URL="https://app.typo.yuler.cc")
target_link_libraries(typo_core PUBLIC
  Qt6::Core Qt6::Gui Qt6::Network Qt6::Widgets
  Qt6::Qml Qt6::Quick Qt6::QuickControls2 Qt6::DBus)
target_compile_options(typo_core PUBLIC -Wall -Wextra)

add_executable(typo src/main.cpp src/resources.qrc)
target_link_libraries(typo PRIVATE typo_core)
set_target_properties(typo PROPERTIES OUTPUT_NAME typo)

enable_testing()
add_executable(typo_qt_tests tests/typo_qt_tests.cpp)
target_link_libraries(typo_qt_tests PRIVATE typo_core Qt6::Test)
add_test(NAME typo_qt_tests COMMAND typo_qt_tests)
set_tests_properties(typo_qt_tests PROPERTIES
  ENVIRONMENT "QT_QPA_PLATFORM=offscreen;QT_QPA_PLATFORMTHEME=;HOME=${CMAKE_BINARY_DIR}/test-home")
